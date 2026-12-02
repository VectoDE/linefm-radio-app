"""Unit tests for tool/ci_diagrams.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import contextlib
import importlib.util
import io
import runpy
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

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


class YamlEdgeCaseTest(unittest.TestCase):
    def test_flow_lists_with_quotes_and_nesting(self) -> None:
        data = cd.load_yaml("a: ['x,y', \"z\", [1, 2], {k: v}]\n")
        self.assertEqual(data["a"], ["x,y", "z", [1, 2], {"k": "v"}])

    def test_flow_mapping(self) -> None:
        self.assertEqual(cd.load_yaml("a: {x: 1, y: 'two', z: ~}\n"), {"a": {"x": 1, "y": "two", "z": None}})

    def test_flow_mapping_without_colon_fails(self) -> None:
        with self.assertRaises(cd.YamlError):
            cd.load_yaml("a: {x}\n")

    def test_scalars(self) -> None:
        data = cd.load_yaml("a: null\nb: ~\nc: true\nd: False\ne: 42\nf: -7\ng: 'it''s'\nh: \"tab\\tq\"\ni: plain text\nj: \"\u00e4\"\n")
        self.assertEqual(
            data, {"a": None, "b": None, "c": True, "d": False, "e": 42, "f": -7, "g": "it's",
                   "h": "tab\tq", "i": "plain text", "j": "\u00e4"})

    def test_unsupported_scalar_starts_fail(self) -> None:
        for bad in ("a: *alias\n", "a: !tag x\n"):
            with self.assertRaises(cd.YamlError, msg=bad):
                cd.load_yaml(bad)

    def test_comments_are_stripped_outside_quotes_only(self) -> None:
        data = cd.load_yaml("a: x # comment\nb: 'y # kept'\nc: \"z # kept\" # gone\nd: e#f\n")
        self.assertEqual(data, {"a": "x", "b": "y # kept", "c": "z # kept", "d": "e#f"})

    def test_tab_indentation_fails(self) -> None:
        with self.assertRaises(cd.YamlError):
            cd.load_yaml("a:\n\tb: 1\n")

    def test_empty_document_is_none(self) -> None:
        self.assertIsNone(cd.load_yaml(""))
        self.assertIsNone(cd.load_yaml("# only a comment\n---\n"))

    def test_less_indented_second_block_fails(self) -> None:
        with self.assertRaises(cd.YamlError):
            cd.load_yaml("  a: 1\nb: 2\n")

    def test_block_scalar_to_end_of_document_and_folded(self) -> None:
        data = cd.load_yaml("run: |\n  one\n\n  two\nfold: >-\n  a\n  b\n\n  c\nlast: |-\n  tail")
        self.assertEqual(data["run"], "one\n\ntwo\n")
        self.assertEqual(data["fold"], "a b\n\nc")
        self.assertEqual(data["last"], "tail")

    def test_multiline_plain_scalar(self) -> None:
        self.assertEqual(cd.load_yaml("a: hello\n  world\nb: 1\n"), {"a": "hello world", "b": 1})

    def test_multiline_flow_list(self) -> None:
        self.assertEqual(cd.load_yaml("a: [x,\n  y]\nb: 1\n"), {"a": ["x", "y"], "b": 1})

    def test_text_after_a_finished_flow_list_is_bad_indentation(self) -> None:
        with self.assertRaises(cd.YamlError):
            cd.load_yaml("a: [x]\n  b: 1\n")

    def test_key_without_value_at_end_and_before_trailing_comment(self) -> None:
        self.assertEqual(cd.load_yaml("a:\n"), {"a": None})
        self.assertEqual(cd.load_yaml("a: 1\n# trailing\n"), {"a": 1})
        self.assertEqual(cd.load_yaml("- a\n# trailing\n"), ["a"])

    def test_sequence_at_the_indent_of_its_key(self) -> None:
        self.assertEqual(cd.load_yaml("steps:\n- run: x\n- run: y\nname: n\n"),
                         {"steps": [{"run": "x"}, {"run": "y"}], "name": "n"})

    def test_line_without_key_fails(self) -> None:
        with self.assertRaises(cd.YamlError):
            cd.load_yaml("just text\n")

    def test_bare_dash_items(self) -> None:
        data = cd.load_yaml("- \n  a: 1\n-\n- b\n- - x\n  - y\n- [p, q]\n")
        self.assertEqual(data, [{"a": 1}, None, "b", ["x", "y"], ["p", "q"]])

    def test_quoted_key_and_colon_inside_value(self) -> None:
        data = cd.load_yaml("'a b': 1\n\"c\": http://x:80\nd: a:b\n")
        self.assertEqual(data, {"a b": 1, "c": "http://x:80", "d": "a:b"})

    def test_crlf_input(self) -> None:
        self.assertEqual(cd.load_yaml("a: 1\r\nb: 2\r\n"), {"a": 1, "b": 2})

    def test_comment_after_a_block_scalar_ends_mapping_and_sequence(self) -> None:
        self.assertEqual(cd.load_yaml("run: |\n  x\n# c\n"), {"run": "x\n"})
        self.assertEqual(cd.load_yaml("- |\n  x\n# c\n"), ["x\n"])

    def test_sequence_item_after_a_mapping_at_the_same_indent_fails(self) -> None:
        with self.assertRaises(cd.YamlError):
            cd.load_yaml("a: 1\n- x\n")

    def test_flow_item_in_sequence_is_not_a_key(self) -> None:
        self.assertEqual(cd.load_yaml("- {a: 1}\n"), [{"a": 1}])
        self.assertIsNone(cd._key_split("[a, b]"))
        self.assertIsNone(cd._key_split("no colon here"))
        self.assertEqual(cd._key_split("key: value"), ("key", "value"))
        self.assertEqual(cd._key_split("key:"), ("key", ""))
        self.assertIsNone(cd._key_split("'quoted: still quoted'"))


WIDE = """\
name: Wide
on:
  push:
    tags: ['v*', 'x*']
  schedule:
    - cron: '0 3 * * 1'
  workflow_call:
  workflow_run:
    workflows: [Sample, Missing]
  branch_protection_rule:
  TICKET:
  release:
jobs:
  stray:
  caller:
    uses: ./.github/workflows/sample.yml
  external:
    uses: owner/repo/.github/workflows/x.yml@v1
  plain:
    steps:
      - run: flutter build apk
      - run: flutter build apk
      - run: flutter build web
"""


class WorkflowModelTest(unittest.TestCase):
    def test_on_as_string_and_list(self) -> None:
        self.assertEqual(_workflow("name: S\non: push\njobs: {}\n").on, {"push": None})
        self.assertEqual(_workflow("name: S\non: [push, pull_request]\njobs: {}\n").on,
                         {"push": None, "pull_request": None})

    def test_missing_name_uses_file_stem_and_empty_document(self) -> None:
        wf = _workflow("on: push\njobs:\n  a:\n    steps: []\n")
        self.assertEqual(wf.name, "sample")
        empty = _workflow("# nothing\n")
        self.assertEqual((empty.on, empty.jobs, empty.labels), ({}, {}, []))

    def test_push_branches_and_tags(self) -> None:
        wf = _workflow(WIDE)
        self.assertEqual(wf.push_branches(), ["*"])
        self.assertEqual(wf.push_tags(), ["v*", "x*"])
        main = _workflow(WORKFLOW)
        self.assertEqual(main.push_branches(), ["main"])
        self.assertEqual(main.push_tags(), [])
        self.assertEqual(_workflow("name: S\non:\n  pull_request:\njobs: {}\n").push_branches(), [])
        self.assertEqual(_workflow("name: S\non: push\njobs: {}\n").push_tags(), [])

    def test_call_target_needs_and_steps(self) -> None:
        wf = _workflow(WIDE)
        self.assertEqual(wf.call_target(wf.jobs["caller"]), "sample.yml")
        self.assertIsNone(wf.call_target(wf.jobs["external"]))
        self.assertIsNone(wf.call_target(wf.jobs["plain"]))
        self.assertEqual(wf.needs({"needs": "a"}), ["a"])
        self.assertEqual(wf.needs({"needs": ["a", "b"]}), ["a", "b"])
        self.assertEqual(wf.needs({}), [])
        self.assertEqual(wf.steps({"steps": [{"run": "x"}, "stray", None]}), [{"run": "x"}])
        self.assertEqual(wf.steps({}), [])

    def test_trigger_keys_cover_every_event_kind(self) -> None:
        wide = WIDE.replace("TICKET:", cd.TICKET_EVENT + ":")
        keys = {k: (text, paths) for k, text, paths in cd.trigger_keys(_workflow(wide), "en")}
        self.assertEqual(keys["t_push__"], ("Push to *", False))
        self.assertEqual(keys["t_tag_v___x_"], ("Tag v*, x*", False))
        self.assertEqual(keys["t_schedule"][0], "Schedule (cron)")
        self.assertEqual(keys["t_call"][0], "Called by another workflow")
        self.assertEqual(keys["t_workflow_run"][0], "After other workflows finish")
        self.assertEqual(keys["t_branch_protection_rule"][0], "Branch protection changed")
        self.assertEqual(keys["t_" + cd.TICKET_EVENT][0], "Ticket closed")
        self.assertEqual(keys["t_release"][0], "Event release")

    def test_trigger_keys_for_pull_request_with_paths_and_dispatch(self) -> None:
        keys = cd.trigger_keys(_workflow(WORKFLOW), "de")
        self.assertEqual(keys[0], ("t_pr", cd.TEXT["de"]["pr"], True))
        self.assertIn(("t_label_ci_apple", "Label ci:apple", False), keys)
        self.assertIn(("t_push_main", "Push auf main", False), keys)
        self.assertIn(("t_dispatch", cd.TEXT["de"]["dispatch"], False), keys)

    def test_label_escapes_expressions_and_quotes(self) -> None:
        self.assertEqual(cd.label('a ${{ x }} "b"'), '"a * #quot;b#quot;"')


class DedupeTest(unittest.TestCase):
    def test_duplicates_are_dropped_but_end_markers_stay(self) -> None:
        self.assertEqual(cd.dedupe(["a", "a", "  end", "b", "  end", "b"]), ["a", "  end", "b", "  end"])


class ViewEdgeTest(unittest.TestCase):
    def workflows(self, **files: str) -> list:
        with tempfile.TemporaryDirectory() as tmp:
            out = []
            for name, text in files.items():
                path = Path(tmp) / f"{name}.yml"
                path.write_text(text, encoding="utf-8")
                out.append(cd.Workflow(path))
        return out

    def test_triggers_group_workflows_and_link_calls_and_runs(self) -> None:
        wfs = self.workflows(sample=WORKFLOW, wide=WIDE)
        full = cd.view_triggers(wfs, "en", compact=False)
        self.assertIn("wf_wide -->|\"calls\"| wf_sample", full)
        self.assertIn("wf_sample -.-> t_workflow_run", full)
        self.assertIn("t_push_main -->", full)
        compact = cd.view_triggers(wfs, "en", compact=True)
        self.assertIn('t_pr --> t_pr_list["sample.yml *"]', compact)
        self.assertNotIn("calls", compact)
        self.assertLess(full.index("t_pr(["), full.index("t_schedule(["))

    def test_jobs_view_handles_calls_non_dict_jobs_and_needs(self) -> None:
        wf = self.workflows(wide=WIDE)[0]
        out = cd.view_jobs(wf)
        self.assertIn('j_caller[["caller -> sample.yml"]]', out)
        self.assertIn('j_plain["plain"]', out)
        self.assertNotIn("j_stray", out)
        self.assertNotIn("classDef", out)

    def test_path_view_without_release_workflow(self) -> None:
        out = cd.view_path(self.workflows(sample=WORKFLOW), "en")
        self.assertNotIn("r_start", out)
        self.assertIn("pr --> checks", out)

    RELEASE = """\
name: Release
on:
  push:
    tags: ['v*']
jobs:
  stray:
  build:
    name: Build
    uses: ./.github/workflows/sample.yml
  sign:
    needs: [build]
    if: needs.build.outputs.prerelease == 'false'
    steps:
      - uses: anchore/sbom-action@x
      - uses: actions/attest-build-provenance@x
      - run: cosign sign --yes x
      - run: gh release create v1
  verify:
    needs: [build, sign, log-gate]
    steps:
      - run: echo
  log-gate:
    needs: [verify]
    steps:
      - run: echo
"""

    def test_path_view_release_chain_and_extras(self) -> None:
        pages = ("name: Pages\non: push\njobs:\n  deploy:\n    steps:\n"
                 "      - uses: actions/deploy-pages@x\n      - uses: other\n")
        wfs = self.workflows(sample=WORKFLOW, tagrelease=self.RELEASE, pages=pages)
        out = cd.view_path(wfs, "en")
        self.assertIn("merge --> r_start", out)
        self.assertIn('r_build["Build (sample.yml)"]', out)
        self.assertIn("stable version only", out)
        self.assertIn("r_build --> r_sign", out)
        self.assertIn("r_sign --> r_verify", out)
        self.assertNotIn("r_build --> r_verify", out)
        self.assertNotIn("r_log_gate", out)
        self.assertIn("r_start --> r_build", out)
        self.assertIn("r_sign_sbom", out)
        self.assertIn("r_sign_prov", out)
        self.assertIn("r_sign_cosign", out)
        self.assertIn("r_sign --> gh_release", out)
        self.assertIn("main --> pages", out)

    def test_release_workflow_prefers_release_yml_then_tag_workflow(self) -> None:
        tagged = self.workflows(sample=WORKFLOW, tagrelease=self.RELEASE)
        self.assertEqual(cd._release_workflow(tagged).file, "tagrelease.yml")
        named = self.workflows(release=self.RELEASE, other=self.RELEASE)
        self.assertEqual(cd._release_workflow(named).file, "release.yml")
        self.assertIsNone(cd._release_workflow(self.workflows(sample=WORKFLOW)))

    ARTIFACTS = """\
name: Build
on: push
jobs:
  stray:
  pack:
    name: Pack
    steps:
      - run: cp a.apk dist/a.apk
      - uses: actions/upload-artifact@x
        with:
          path: dist/
      - uses: actions/upload-artifact@x
        with:
          name: other
          path: build/
  compile:
    steps:
      - run: flutter build web
      - run: flutter build web
      - run: flutter build linux
  uploads-elsewhere:
    steps:
      - run: flutter build ios
      - uses: actions/upload-artifact@x
        with:
          name: x
          path: out/
  bare:
    steps:
      - run: echo
"""

    def test_artifacts_view(self) -> None:
        wfs = self.workflows(build=self.ARTIFACTS, tagrelease=self.RELEASE)
        out = cd.view_artifacts(wfs, "en")
        self.assertIn('subgraph wf_build["Build / build.yml"]', out)
        self.assertIn('a_build_yml_pack["Pack<br/>pack<br/>.apk"]', out)
        self.assertIn("a_build_yml_compile_web", out)
        self.assertIn("a_build_yml_compile_linux", out)
        self.assertNotIn("uploads_elsewhere", out)
        self.assertNotIn("a_build_yml_bare", out)
        # The release workflow calls sample.yml, which has no subgraph here, so no edge and no signed box.
        self.assertNotIn("rel_signed", out)

    def test_artifacts_view_links_release_to_called_workflow(self) -> None:
        called = self.workflows(sample=WORKFLOW)[0]
        release = self.workflows(release=self.RELEASE.replace("uses: ./.github/workflows/sample.yml",
                                                              "uses: ./.github/workflows/sample.yml")
                                 )[0]
        # Give the release workflow its own dist upload so that a subgraph exists for it as well.
        release.jobs["pack"] = {"name": "Pack", "steps": [
            {"run": "cp a.zip dist/a.zip"},
            {"uses": "actions/upload-artifact@x", "with": {"name": "rel", "path": "dist/"}}]}
        out = cd.view_artifacts([called, release], "en")
        self.assertIn("wf_sample --> wf_release", out)
        self.assertIn("wf_release --> rel_signed", out)

    def test_artifacts_view_without_release_workflow(self) -> None:
        out = cd.view_artifacts(self.workflows(build=self.ARTIFACTS.replace("on: push", "on: pull_request")), "de")
        self.assertNotIn("rel_signed", out)
        self.assertIn("a_build_yml_pack", out)


class MainTest(unittest.TestCase):
    def setUp(self) -> None:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        (self.root / ".github/workflows").mkdir(parents=True)
        (self.root / ".github/workflows/sample.yml").write_text(WORKFLOW, encoding="utf-8")
        marker = "<!-- ci-diagrams:readme:start -->\nold\n<!-- ci-diagrams:readme:end -->\n"
        (self.root / "README.md").write_text("# de\n" + marker, encoding="utf-8")
        (self.root / "README.en.md").write_text("# en\n" + marker, encoding="utf-8")
        patches = [
            mock.patch.object(cd, "ROOT", self.root),
            mock.patch.object(cd, "WORKFLOW_DIR", self.root / ".github/workflows"),
            mock.patch.object(cd, "CI_DOCS", {"de": self.root / "docs/CI.md", "en": self.root / "docs/en/ci.md"}),
            mock.patch.object(cd, "README_DOCS", {"de": self.root / "README.md", "en": self.root / "README.en.md"}),
        ]
        for patch in patches:
            patch.start()
            self.addCleanup(patch.stop)

    def run_main(self, argv: list[str]) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            return cd.main(argv), out.getvalue(), err.getvalue()

    def test_check_reports_missing_documents_as_stale(self) -> None:
        code, _, err = self.run_main(["--check"])
        self.assertEqual(code, 1)
        self.assertIn("docs/CI.md, docs/en/ci.md, README.md, README.en.md stale", err)

    def test_write_then_check_is_clean(self) -> None:
        code, out, _ = self.run_main([])
        self.assertEqual(code, 0)
        self.assertEqual(out.splitlines(), ["updated docs/CI.md", "updated docs/en/ci.md",
                                            "updated README.md", "updated README.en.md"])
        self.assertIn("```mermaid", (self.root / "docs/en/ci.md").read_text(encoding="utf-8"))
        self.assertIn("German original", (self.root / "docs/en/ci.md").read_text(encoding="utf-8"))
        code, out, _ = self.run_main(["--check"])
        self.assertEqual((code, out.strip()), (0, "CI diagrams are up to date."))
        code, out, _ = self.run_main([])
        self.assertEqual((code, out), (0, ""))

    def test_check_names_only_the_stale_document(self) -> None:
        self.run_main([])
        readme = self.root / "README.md"
        readme.write_text(readme.read_text(encoding="utf-8").replace("Welche", "Which"), encoding="utf-8")
        code, _, err = self.run_main(["--check"])
        self.assertEqual(code, 1)
        self.assertTrue(err.startswith("README.md stale"), err)

    def test_script_entry_point_exits_with_main_status(self) -> None:
        with mock.patch.object(sys, "argv", ["ci_diagrams.py", "--check"]), \
                contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaises(SystemExit) as raised:
                runpy.run_path(str(ROOT / "tool/ci_diagrams.py"), run_name="__main__")
        self.assertEqual(raised.exception.code, 0)


if __name__ == "__main__":
    unittest.main()
