"""Validate package inputs without credentials or third-party dependencies."""
from pathlib import Path
import re


def package_files(root, mode="off"):
    names = (root / "scripts/package-files.txt").read_text(encoding="utf-8").splitlines()
    required = {"manifest", "LICENSE", "NOTICE", "THIRD_PARTY_NOTICES.md"}
    allowed = r"source/[\w-]+\.brs|components/[\w-]+\.(?:brs|xml)|images/[\w-]+\.(?:png|jpg)"
    if (len(names) != len(set(names)) or not required.issubset(names)
            or any(not re.fullmatch(allowed, name) for name in set(names) - required)):
        raise RuntimeError("Invalid entry in scripts/package-files.txt.")
    if "images/tmdb.png" in names:
        raise RuntimeError("The attribution mark must stay outside the base package list.")
    if mode == "tmdb":
        names.append("images/tmdb.png")
    missing = []
    for name in names:
        path = root / name
        if not path.is_file() or path.resolve() != path:
            missing.append(name)
    if missing:
        raise RuntimeError("Missing or linked package files. Supply approved assets first: " + ", ".join(missing))
    return names


if __name__ == '__main__':
    print(len(package_files(Path(__file__).resolve().parents[1])))
