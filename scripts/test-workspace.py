"""WS-01 through WS-36. Only synthetic workspace data is written."""
from contextlib import redirect_stdout
import hashlib
from io import StringIO
from pathlib import Path
import runpy
import stat
import subprocess
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch

module = runpy.run_path(str(Path(__file__).with_name("check-workspace.py")))
ws = SimpleNamespace(**module)


class WorkspaceTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        for folder in ("scripts", "source", ".git/objects/info"):
            (self.root / folder).mkdir(parents=True)
        names = ["manifest", "LICENSE", "NOTICE", "THIRD_PARTY_NOTICES.md", "source/main.brs"]
        for name in names:
            self.put(name, "sample")
        self.put("scripts/package-files.txt", "\n".join(names))
        self.url = "https://github.com/" + ws.UPSTREAM
        self.urls = [self.url, self.url]
        self.index = ""
        self.trees = "worktree " + str(self.root) + "\0"
        self.env = patch.dict("os.environ", {}, clear=True)
        self.env.start()
        self.addCleanup(self.env.stop)
        # Replace only the Git boundary. Portable mode must never call it.
        self.mock = Mock(side_effect=self.git)
        stub = patch.dict(ws.main.__globals__, git=self.mock)
        stub.start()
        self.addCleanup(stub.stop)

    def put(self, name, value):
        (self.root / name).write_text(value, encoding="utf-8")

    def git(self, root, *args):
        self.assertEqual(root, self.root)
        if args[0] == "rev-parse":
            return str(root)
        if args[0] == "worktree":
            return self.trees
        if args == ("remote",):
            return "origin"
        if args[0] == "remote":
            return self.urls[int("--push" in args)]
        if args[0] == "ls-files":
            return "" if "--ignored" in args else self.index
        if args[0] == "check-ignore":
            return "\n".join(args[args.index("--") + 1:])
        self.fail("Unexpected Git operation")

    def result(self, *args, code=1):
        stream = StringIO()
        with redirect_stdout(stream):
            actual = ws.main(list(args), self.root)
        self.assertEqual(actual, code, stream.getvalue())
        return stream.getvalue()

    def test_01_wrong_root(self):
        self.mock.side_effect = lambda *_: str(self.root.parent)
        self.result("--repository")

    def test_02_linked_admin(self):
        (self.root / ".git").rename(self.root / "admin")
        self.put(".git", "gitdir: elsewhere")
        self.result("--operator")

    def test_03_extra_tree(self):
        self.trees += "worktree elsewhere\0"
        self.result("--operator")

    def test_04_alternate_objects(self):
        self.put(".git/objects/info/alternates", "elsewhere")
        self.result("--operator")

    def test_05_fetch_destination(self):
        self.urls[0] += "-other"
        self.result("--operator")

    def test_06_multiple_push_urls(self):
        self.urls[1] += "\nhttps://example.invalid/other"
        self.result("--operator")

    def path_case(self, value, code=1):
        self.put("source/main.brs", 'path = "' + value + '"')
        self.result(code=code)

    def test_07_windows_absolute(self):
        self.path_case("X:" + "/sample/lib")

    def test_08_sibling(self):
        self.path_case("../" * 2 + "sibling/file")

    def test_09_environment(self):
        for prefix in ("$env:EXTERNAL", "%EXTERNAL%", "$" + "{HOME}"):
            self.path_case(prefix + "/lib")

    def test_10_in_tree(self):
        self.path_case("../manifest", 0)

    def test_11_encoded_link(self):
        self.put("guide.md", "[sample](" + "%2e%2e/sample)")
        self.result()

    def test_12_nested_traversal(self):
        self.path_case("child/" + "../" * 3 + "sample")

    def entry_case(self, mode, attributes=0, links=1):
        entry = Mock()
        entry.lstat.return_value = SimpleNamespace(
            st_mode=mode, st_file_attributes=attributes, st_nlink=links)
        with self.assertRaises(ws.Violation):
            ws.check_entry(entry)

    def test_13_symlink(self):
        self.entry_case(stat.S_IFLNK)

    def test_14_junction(self):
        self.entry_case(stat.S_IFDIR, stat.FILE_ATTRIBUTE_REPARSE_POINT)

    def test_15_hard_link(self):
        self.entry_case(stat.S_IFREG, links=2)

    def test_16_redirected_file(self):
        self.entry_case(stat.S_IFREG, stat.FILE_ATTRIBUTE_REPARSE_POINT)

    def test_17_package_escape(self):
        self.put("scripts/package-files.txt", "../outside")
        self.result()

    def test_18_missing_input(self):
        (self.root / "manifest").unlink()
        self.result()

    def tracked(self, name):
        self.index = "100644 abc 0\t" + name + "\0"
        self.result("--repository")

    def test_19_credentials(self):
        self.tracked("keys/example.dpapi")

    def test_20_pin_exclusion(self):
        original = self.git
        self.mock.side_effect = lambda *args: original(*args).replace("test_pin.txt", "")
        self.result("--repository")

    def test_21_lab_config(self):
        self.tracked("test-config.json")

    def test_22_local_data(self):
        self.tracked(".local/settings.json")

    def test_23_packages(self):
        for name in ("demo.ZIP", "demo.pkg"):
            self.tracked(name)

    def test_24_tracked_link(self):
        self.index = "120000 abc 0\tfile\0"
        self.result("--repository")

    def test_25_checkout(self):
        self.result("--operator", code=0)

    def test_26_archive(self):
        (self.root / ".git").rename(self.root / "admin")
        self.result(code=0)
        self.mock.assert_not_called()

    def test_27_fork(self):
        self.urls = ["fork", "fork"]
        self.result("--repository", code=0)
        self.result("--operator")

    def test_28_missing_git(self):
        self.mock.side_effect = FileNotFoundError()
        self.result("--repository")

    def test_29_ignored_tools(self):
        (self.root / ".local").mkdir()
        self.put(".local/fixture.py", 'path = "' + "../" * 3 + 'other"')
        self.result(code=0)

    def test_30_ordinary_links(self):
        self.put("guide.md", "[Guide](https://example.invalid/guide)")
        self.result(code=0)

    def test_31_error_redaction(self):
        self.mock.side_effect = subprocess.CalledProcessError(1, "SYNTHETIC_PRIVATE")
        self.assertNotIn("SYNTHETIC_PRIVATE", self.result("--repository"))

    def test_32_value_redaction(self):
        self.urls[1] = "SYNTHETIC_PRIVATE"
        self.assertNotIn("SYNTHETIC_PRIVATE", self.result("--operator"))

    def test_33_success_exit(self):
        self.assertIn("[PASS]", self.result(code=0))

    def test_34_read_only(self):
        def inventory():
            return {p: hashlib.sha256(p.read_bytes()).digest()
                    for p in self.root.rglob("*") if p.is_file()}
        before = inventory()
        self.result("--operator", code=0)
        self.assertEqual(before, inventory())

    def test_35_git_override(self):
        with patch.dict("os.environ", GIT_OBJECT_DIRECTORY="elsewhere"):
            self.result("--operator")

    def test_36_template(self):
        self.index = "100644 abc 0\tconfig.example.json\0"
        self.result("--repository", code=0)


if __name__ == "__main__":
    unittest.main()
