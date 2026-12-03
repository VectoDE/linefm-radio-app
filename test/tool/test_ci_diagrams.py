"""Unit tests for tool/ci_diagrams.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import importlib.util
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("ci_diagrams", ROOT / "tool/ci_diagrams.py")
assert _spec is not None and _spec.loader is not None
cd = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cd)


WORKFLOW = """\
name: Sample
on:
  pull_request:
    paths: [lib/**]
  push:
    branches: [main]
  workflow_dispatch:
jobs:
  build:
    name: Build "all"
    if: contains(github.event.pull_request.labels.*.name, 'ci:apple')
    runs-on: ubuntu-latest
    steps:
      - run: |
          mkdir dist
          cp app.apk dist/app.apk
      - uses: actions/upload-artifact@0000000000000000000000000000000000000000 # v4
        with:
          name: dist-${{ github.sha }}
          path: dist/
  log-gate:
    needs: [build]
    if: always()
    runs-on: ubuntu-latest
    steps:
      - run: echo ok
"""


def _workflow(text: str = WORKFLOW):
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "sample.yml"
        path.write_text(text, encoding="utf-8")
        return cd.Workflow(path)


class YamlTest(unittest.TestCase):
    def test_subset(self) -> None:
        data = cd.load_yaml(WORKFLOW)
        self.assertEqual(data["on"]["pull_request"], {"paths": ["lib/**"]})
        self.assertIsNone(data["on"]["workflow_dispatch"])
        steps = data["jobs"]["build"]["steps"]
        self.assertEqual(steps[0]["run"], "mkdir dist\ncp app.apk dist/app.apk\n")
        self.assertEqual(steps[1]["with"]["path"], "dist/")
        self.assertEqual(data["jobs"]["log-gate"]["needs"], ["build"])

    def test_unsupported_construct_fails(self) -> None:
        with self.assertRaises(cd.YamlError):
            cd.load_yaml("a: &anchor 1\n")

    def test_repository_workflows_parse(self) -> None:
        for wf in cd.load_workflows():
            self.assertTrue(wf.jobs, wf.file)


class ViewTest(unittest.TestCase):
    def test_triggers_and_label(self) -> None:
        out = cd.view_triggers([_workflow()], "en", compact=False)
        self.assertIn("t_pr -.-> wf_sample", out)
        self.assertIn('t_label_ci_apple(["Label ci:apple"])', out)
        self.assertIn("t_push_main --> wf_sample", out)

    def test_jobs_gate_and_quotes(self) -> None:
        out = cd.view_jobs(_workflow())
        self.assertIn('j_build["Build #quot;all#quot;"]', out)
        self.assertIn("j_build -.-> j_log_gate", out)
        self.assertIn("class j_log_gate gate", out)

    def test_artifacts(self) -> None:
        out = cd.view_artifacts([_workflow()], "en")
        self.assertIn("dist-*", out)
        self.assertIn(".apk", out)
        self.assertIn("\n  end", out)

    def test_ids_are_ascii(self) -> None:
        self.assertEqual(cd.node_id("wf_store-apple.yml"), "wf_store_apple_yml")


class RenderTest(unittest.TestCase):
    def test_markers_replaced_and_idempotent(self) -> None:
        wfs = [_workflow()]
        for lang in ("de", "en"):
            start = f"<!-- ci-diagrams:{lang}:start -->\n"
            doc = cd.CI_DOC_TEMPLATES[lang].replace(start, start + "old\n")
            d1 = cd.render(doc, wfs, lang)
            self.assertNotIn("old", d1)
            self.assertIn("```mermaid", d1)
            self.assertEqual(d1, cd.render(d1, wfs, lang))

    def test_readme_overview_replaced_and_idempotent(self) -> None:
        wfs = [_workflow()]
        text = "intro\n<!-- ci-diagrams:readme:start -->\nold\n<!-- ci-diagrams:readme:end -->\noutro\n"
        for lang in ("de", "en"):
            out = cd.render_readme(text, wfs, lang)
            self.assertNotIn("old", out)
            self.assertIn("```mermaid", out)
            self.assertTrue(out.startswith("intro\n") and out.endswith("outro\n"))
            self.assertEqual(out, cd.render_readme(out, wfs, lang))

    def test_missing_marker_fails(self) -> None:
        with self.assertRaises(SystemExit):
            cd.render("no markers", [_workflow()])

    def test_committed_files_are_current(self) -> None:
        self.assertEqual(cd.main(["--check"]), 0)


if __name__ == "__main__":
    unittest.main()
