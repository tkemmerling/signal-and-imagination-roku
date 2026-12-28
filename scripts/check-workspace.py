"""Read-only workspace checks. Run with Python 3.12 -I -B -S."""
import argparse
import os
from pathlib import Path
import re
import runpy
import stat
import subprocess
from urllib.parse import unquote

ROOT = Path(__file__).absolute().parent.parent
UPSTREAM = "tkemmerling/signal-and-imagination-roku"
PRIVATE = {
    "pin.txt", "test_pin.txt", "dev-password.txt", "test-password.txt",
    "test-token.txt", "test-config.json", "lab-config.json", "secrets.json",
    "api-url.txt", "credentials", "device.json", "backdrop-levels.json", ".env",
}
IGNORED = {".local", ".private", ".lab", ".aws", "artifacts-local", ".venv",
           "node_modules", "__pycache__", ".idea", ".vscode", ".pytest_cache"}
SOURCE = {".py", ".ps1", ".brs", ".cjs", ".js", ".xml", ".json", ".yml", ".yaml"}


class Violation(Exception):
    """Messages contain fixed descriptions only."""


def require(ok, reason):
    if not ok:
        raise Violation(reason)


def check_entry(path):
    info = path.lstat()
    linked = (stat.S_ISLNK(info.st_mode) or
              getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT)
    require(not linked, "Linked or redirected workspace entry.")
    if stat.S_ISDIR(info.st_mode):
        return True
    require(stat.S_ISREG(info.st_mode) and info.st_nlink == 1,
            "Shared or nonregular workspace file.")
    return False


def private(path):
    parts = path.as_posix().lower().split("/")
    name = parts[-1]
    return (bool(IGNORED.intersection(parts)) or name in PRIVATE
            or (len(parts) == 1 and name in {"config.json", "deployment.json"})
            or (name.startswith(".env.") and name != ".env.example")
            or name.endswith(("-token.txt", ".dpapi", ".pem", ".p12", ".key",
                              ".pfx", ".zip", ".pkg", ".log", ".mp4", ".m4v", ".mkv")))


def check_path(value, depth):
    value = unquote(value).replace("\\", "/")
    require(not re.match(r"(?i)^(?:[a-z]:/|//|file:|~/|/(?:home|users|mnt|opt|tmp|var)/"
                         r"|\$(?:env:\w+|\{[\w:]+\}|HOME|USERPROFILE|(?-i:[A-Z_]{2,}))/|%[\w]+%/)", value),
            "Host-specific dependency path.")
    for part in value.split("/"):
        if part == "..":
            depth -= 1
            require(depth >= 0, "Path leaves the source tree.")
        elif part not in {"", "."}:
            depth += 1


def check_text(path, text):
    depth = len(path.parts) - 1
    if path.suffix.lower() == ".md":
        for value in re.findall(r"\]\(([^)\n]+)\)", text):
            if not value.startswith(("https://", "http://", "mailto:", "#")):
                check_path(value.strip("<>").split("#")[0], depth)
    else:
        # XPath arguments select XML elements, not filesystem locations.
        if path.suffix == ".ps1":
            text = re.sub(r'\.SelectSingleNode\("[^"\n]*"\)', "", text)
        for value in re.findall(r'''["']([^"'\r\n]+)["']''', text):
            if not value.strip("\\"):
                continue
            if "/" in value or "\\" in value:
                if value.startswith(("$env:RUNNER_TEMP/", "$PWD\\", "$root/")):
                    # CI temporary paths and repository-root PowerShell variables.
                    value = value[5:] if value.startswith("$PWD") else value.split("/", 1)[1]
                    check_path(value, 0)
                else:
                    check_path(value, depth)


def portable(root):
    require(check_entry(root), "Invalid root.")
    pending = [root]
    while pending:
        for item in pending.pop().iterdir():
            relative = item.relative_to(root)
            if item.name == ".git":
                continue
            directory = check_entry(item)
            if item.name.lower() in IGNORED or private(relative):
                continue
            if directory:
                pending.append(item)
            elif item.suffix.lower() in SOURCE | {".md"} or item.name == "manifest":
                check_text(relative, item.read_text(encoding="utf-8-sig"))
    require((root / "scripts/package-files.txt").is_file(), "Missing package list.")
    # Load the trusted validator only after checking its own path for redirection.
    helper = ROOT / "scripts/package_files.py"
    check_entry(helper)
    runpy.run_path(str(helper))["package_files"](root)


def git(root, *args):
    result = subprocess.run(
        ["git", "--no-optional-locks", "--no-lazy-fetch", "-c", "core.fsmonitor=false",
         "-C", str(root), *args], capture_output=True, timeout=20, check=True)
    return result.stdout.decode("utf-8")


def repository(root):
    require((root / ".git").exists(), "Git checkout required.")
    require(Path(git(root, "rev-parse", "--show-toplevel").strip()) == root,
            "Unexpected repository root.")
    require(not git(root, "ls-files", "--cached", "--ignored", "--exclude-per-directory=.gitignore", "-z"),
            "Tracked file matches project exclusions.")
    for row in git(root, "ls-files", "--stage", "-z").split("\0"):
        if row:
            meta, name = row.split("\t", 1)
            require(meta.startswith(("100644 ", "100755 ")), "Linked or nested Git entry.")
            require(not private(Path(name)), "Private or generated file in the index.")
    exclusions = ("pin.txt", "test_pin.txt", "dev-password.txt", "test-password.txt",
                 "test-token.txt", "test-config.json", "lab-config.json",
                 ".local/example", ".private/example", ".lab/example", "artifacts-local/example")
    ignored = git(root, "check-ignore", "--no-index", "--", *exclusions)
    require(set(ignored.splitlines()) == set(exclusions), "Missing private file exclusion.")


def operator(root):
    admin = root / ".git"
    require(check_entry(admin), "Independent Git directory required.")
    for key in ("GIT_DIR", "GIT_COMMON_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE",
                "GIT_OBJECT_DIRECTORY", "GIT_ALTERNATE_OBJECT_DIRECTORIES"):
        require(not os.environ.get(key), "External Git override.")
    pending = [admin / "objects"]
    while pending:
        folder = pending.pop()
        require(check_entry(folder), "Invalid object directory.")
        for entry in folder.iterdir():
            if stat.S_ISDIR(entry.lstat().st_mode):
                pending.append(entry)
            else:
                check_entry(entry)
    for name in ("commondir", "objects/info/alternates", "objects/info/http-alternates"):
        require(not os.path.lexists(admin / name), "Shared Git storage.")
    trees = git(root, "worktree", "list", "--porcelain", "-z").split("\0")
    require([Path(t[9:]) for t in trees if t.startswith("worktree ")] == [root],
            "Unexpected worktree registration.")
    require(git(root, "remote").strip() == "origin", "Unexpected remote list.")
    urls = {prefix + UPSTREAM + suffix for prefix in ("git@github.com:", "https://github.com/")
            for suffix in ("", ".git")}
    for flags in ([], ["--push"]):
        values = git(root, "remote", "get-url", "--all", *flags, "origin").splitlines()
        require(len(values) == 1 and values[0] in urls, "Unexpected Git destination.")


def main(argv=None, root=ROOT):
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--repository", action="store_true")
    modes.add_argument("--operator", action="store_true")
    args = parser.parse_args(argv)
    try:
        portable(root)
        print("[PASS] Portable source and package checks")
        if args.operator:
            operator(root)
        if args.repository or args.operator:
            repository(root)
            print("[PASS] Git index and exclusions")
        if args.operator:
            print("[PASS] Independent operator checkout")
    except Violation as exc:
        print("[FAIL]", exc)
        return 1
    except (OSError, UnicodeError, subprocess.SubprocessError, RuntimeError, ValueError):
        print("[FAIL] Cannot verify workspace. Check tools, exclusions and package inputs.")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
