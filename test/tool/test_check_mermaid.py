"""Unit tests for tool/check_mermaid.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import io
import runpy
import subprocess
import sys
import tempfile
import types
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool/check_mermaid.py"
_SPEC = importlib.util.spec_from_file_location("check_mermaid", SCRIPT)
assert _SPEC is not None and _SPEC.loader is not None
cm = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(cm)

DIAGRAM = "# Title\n\n```mermaid\ngraph TD\n  A-->B\n```\n\ntext\n\n```mermaid\ngraph LR\n  C-->D\n```\n"


def make_tree(root: Path) -> None:
    (root / "docs" / "sub").mkdir(parents=True)
    (root / "README.md").write_text(DIAGRAM, encoding="utf-8")
    (root / "NOTES.md").write_text("no diagrams here\n", encoding="utf-8")
    (root / "docs" / "sub" / "a.md").write_text("```mermaid\ngraph TD\n```\n", encoding="utf-8")
    (root / "docs" / "plain.md").write_text("```python\nprint(1)\n```\n", encoding="utf-8")


class DiagramFilesTest(unittest.TestCase):
    def test_counts_fences_in_root_and_docs_only(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            make_tree(root)
            found = cm.diagram_files(root)
        self.assertEqual({p.relative_to(root).as_posix(): n for p, n in found.items()},
                         {"README.md": 2, "docs/sub/a.md": 1})

    def test_repository_has_diagrams(self) -> None:
        self.assertTrue(cm.diagram_files(ROOT))


class MmdcCommandTest(unittest.TestCase):
    def test_uses_cmd_wrapper_on_windows(self) -> None:
        with mock.patch.object(cm, "os", types.SimpleNamespace(name="nt")):
            command = cm.mmdc_command(Path("/r"))
        self.assertEqual(Path(command[0]).name, "mmdc.cmd")

    def test_uses_plain_binary_elsewhere(self) -> None:
        with mock.patch.object(cm, "os", types.SimpleNamespace(name="posix")):
            command = cm.mmdc_command(Path("/r"))
        self.assertEqual(Path(command[0]).name, "mmdc")
        self.assertIn("mermaid", command[0])


class CheckFileTest(unittest.TestCase):
    def run_check(self, result: subprocess.CompletedProcess[str]) -> tuple[str | None, list[str]]:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            make_tree(root)
            with mock.patch.object(cm.subprocess, "run", return_value=result) as run:
                error = cm.check_file(root, root / "docs" / "sub" / "a.md", root / "work", root / "p.json")
        return error, run.call_args.args[0]

    def test_success_returns_none_and_names_output_file(self) -> None:
        error, command = self.run_check(subprocess.CompletedProcess([], 0, "", ""))
        self.assertIsNone(error)
        self.assertIn("docs__sub__a.md.out.md", command[command.index("--output") + 1])
        self.assertIn("--quiet", command)

    def test_failure_returns_stderr(self) -> None:
        error, _ = self.run_check(subprocess.CompletedProcess([], 1, "out", "parse error\n"))
        self.assertEqual(error, "parse error")

    def test_failure_falls_back_to_stdout_then_exit_code(self) -> None:
        error, _ = self.run_check(subprocess.CompletedProcess([], 1, "stdout text\n", ""))
        self.assertEqual(error, "stdout text")
        error, _ = self.run_check(subprocess.CompletedProcess([], 3, "", ""))
        self.assertEqual(error, "exit code 3")


class MainTest(unittest.TestCase):
    def run_main(self, argv: list[str], root: Path, *, installed: bool = True,
                 check=None) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        binary = root / "mmdc"
        if installed:
            binary.write_text("", encoding="utf-8")
        patches = [mock.patch.object(cm, "ROOT", root),
                   mock.patch.object(cm, "mmdc_command", return_value=[str(binary)])]
        if check is not None:
            patches.append(mock.patch.object(cm, "check_file", side_effect=check))
        with redirect_stdout(out), redirect_stderr(err):
            for patch in patches:
                patch.start()
            try:
                code = cm.main(argv)
            finally:
                mock.patch.stopall()
        return code, out.getvalue(), err.getvalue()

    def test_list_prints_files_without_browser(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            make_tree(root)
            code, out, _ = self.run_main(["--list"], root, installed=False)
        self.assertEqual(code, 0)
        self.assertIn("README.md: 2", out)
        self.assertIn("3 diagram(s) in 2 file(s).", out)

    def test_missing_binary_is_reported(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            make_tree(root)
            code, _, err = self.run_main([], root, installed=False)
        self.assertEqual(code, 2)
        self.assertIn("npm ci --ignore-scripts --prefix tool/mermaid", err)

    def test_empty_command_is_reported(self) -> None:
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err), \
                mock.patch.object(cm, "mmdc_command", return_value=[""]):
            code = cm.main([])
        self.assertEqual(code, 2)

    def test_all_files_render(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            make_tree(root)
            code, out, _ = self.run_main([], root, check=lambda *_args: None)
        self.assertEqual(code, 0)
        self.assertIn("ok    README.md (2 diagram(s))", out)
        self.assertIn("All 3 Mermaid diagrams in 2 files render.", out)

    def test_failure_is_counted_and_reported(self) -> None:
        def check(_root, path, _work, config):
            self.assertEqual(json_args(config), ["--no-sandbox", "--disable-setuid-sandbox"])
            return "boom" if path.name == "a.md" else None

        def json_args(config: Path) -> list[str]:
            import json
            return json.loads(config.read_text(encoding="utf-8"))["args"]

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            make_tree(root)
            code, out, err = self.run_main([], root, check=check)
        self.assertEqual(code, 1)
        self.assertIn("FAIL  docs/sub/a.md\nboom", out)
        self.assertIn("ok    README.md", out)
        self.assertIn("1 file(s) with a Mermaid syntax error.", err)


class EntryPointTest(unittest.TestCase):
    def test_script_exits_with_main_status(self) -> None:
        with mock.patch.object(sys, "argv", ["check_mermaid.py", "--list"]), \
                redirect_stdout(io.StringIO()) as out:
            with self.assertRaises(SystemExit) as raised:
                runpy.run_path(str(SCRIPT), run_name="__main__")
        self.assertEqual(raised.exception.code, 0)
        self.assertIn("diagram(s)", out.getvalue())

    def test_module_constants(self) -> None:
        self.assertEqual(cm.ROOT, ROOT)
        self.assertTrue(cm.FENCE.search("```mermaid\n"))
        self.assertIsNone(cm.FENCE.search("```python\n"))


if __name__ == "__main__":
    unittest.main()
