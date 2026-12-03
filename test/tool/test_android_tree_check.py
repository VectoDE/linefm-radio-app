"""Unit tests for tool/a11y/android_tree_check.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

import importlib.util
import io
import runpy
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

SCRIPT = Path(__file__).resolve().parents[2] / "tool" / "a11y" / "android_tree_check.py"
_SPEC = importlib.util.spec_from_file_location("android_tree_check", SCRIPT)
assert _SPEC is not None and _SPEC.loader is not None
c = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(c)

PKG = "de.linefm.app"


def tree(*nodes):
    return "<hierarchy>" + "".join(nodes) + "</hierarchy>"


def node(text="", desc="", clickable="true", bounds="[0,0][168,168]", inner=""):
    return ('<node package="%s" class="android.view.View" text="%s" content-desc="%s" '
            'clickable="%s" checkable="false" enabled="true" bounds="%s">%s</node>'
            % (PKG, text, desc, clickable, bounds, inner))


class CheckTest(unittest.TestCase):
    def test_labelled_and_large_enough(self):
        problems, _, n = c.check(tree(node(desc="Play")), PKG, 3.5)
        self.assertEqual(problems, [])
        self.assertEqual(n, 1)

    def test_unlabelled(self):
        problems, _, _ = c.check(tree(node()), PKG, 3.5)
        self.assertEqual(len(problems), 1)
        self.assertIn("unlabelled", problems[0])

    def test_label_on_child_counts(self):
        problems, _, _ = c.check(tree(node(inner=node(desc="Play", clickable="false"))), PKG, 3.5)
        self.assertEqual(problems, [])

    def test_small_target(self):
        problems, _, _ = c.check(tree(node(desc="x", bounds="[0,0][100,100]")), PKG, 3.5)
        self.assertEqual(len(problems), 1)
        self.assertIn("touch target", problems[0])

    def scroller(self, inner):
        return ('<node package="%s" class="android.widget.ScrollView" text="" content-desc="" '
                'clickable="false" checkable="false" enabled="true" scrollable="true" '
                'bounds="[0,0][1000,1000]">%s</node>' % (PKG, inner))

    def test_item_clipped_at_scroll_edge_is_not_judged_on_that_axis(self):
        clipped = node(desc="x", bounds="[0,940][200,1000]")
        problems, _, _ = c.check(tree(self.scroller(clipped)), PKG, 3.5)
        self.assertEqual(problems, [])

    def test_small_item_inside_scroll_view_still_fails(self):
        small = node(desc="x", bounds="[0,400][200,460]")
        problems, _, _ = c.check(tree(self.scroller(small)), PKG, 3.5)
        self.assertEqual(len(problems), 1)

    def test_wrong_package(self):
        problems, _, _ = c.check(tree(node(desc="x")), "other.app", 3.5)
        self.assertEqual(len(problems), 1)

    def test_refuses_dtd(self):
        bomb = '<!DOCTYPE h [<!ENTITY a "aaaa">]>' + tree(node(desc="&a;"))
        with self.assertRaises(ValueError):
            c.check(bomb, PKG, 3.5)

    def test_element_without_attribute_value_gets_empty_string(self):
        problems, _, _ = c.check('<hierarchy><node package="%s" clickable="true" content-desc="x" '
                                 'enabled bounds="[0,0][168,168]"/></hierarchy>' % PKG, PKG, 3.5)
        self.assertEqual(problems, [])

    def test_self_closing_nodes_do_not_swallow_siblings(self):
        xml = ('<hierarchy><node package="%s" clickable="true" content-desc="a" bounds="[0,0][168,168]"/>'
               '<node package="%s" clickable="true" content-desc="b" bounds="[0,0][168,168]"/></hierarchy>'
               % (PKG, PKG))
        _, total, interactive = c.check(xml, PKG, 3.5)
        self.assertEqual((total, interactive), (2, 2))

    def test_stray_and_misnested_end_tags_are_tolerated(self):
        stray = tree(node(desc="x")) + "</stray>"
        self.assertEqual(c.check(stray, PKG, 3.5)[0], [])
        misnested = ('<hierarchy><node package="%s" clickable="true" content-desc="x" bounds="[0,0][168,168]">'
                     '<inner></node></inner></hierarchy>' % PKG)
        self.assertEqual(c.check(misnested, PKG, 3.5)[2], 1)

    def test_lowercase_doctype_and_marked_sections_are_refused(self):
        with self.assertRaises(ValueError):
            c.parse_dump("<!doctype html>" + tree(node(desc="x")))
        with self.assertRaises(ValueError):
            c.parse_dump("<![CDATA[x]]>" + tree(node(desc="x")))

    def test_empty_dump_is_refused(self):
        with self.assertRaises(ValueError):
            c.parse_dump("just text")

    def test_scroller_without_bounds_and_disabled_or_boundless_nodes(self):
        scroller = ('<node package="%s" scrollable="true" clickable="false" enabled="true">%s</node>'
                    % (PKG, node(desc="x")))
        self.assertEqual(c.check(tree(scroller), PKG, 3.5)[0], [])
        disabled = ('<node package="%s" clickable="true" enabled="false" content-desc="x" '
                    'bounds="[0,0][1,1]"/>' % PKG)
        self.assertEqual(c.check(tree(disabled), PKG, 3.5)[2], 0)
        boundless = '<node package="%s" clickable="true" enabled="true" content-desc="x"/>' % PKG
        self.assertEqual(c.check(tree(boundless), PKG, 3.5)[0], [])

    def test_scroll_edges_exempt_each_axis_separately(self):
        wide_left = node(desc="x", bounds="[0,400][60,568]")
        self.assertEqual(c.check(tree(self.scroller(wide_left)), PKG, 3.5)[0], [])
        right_edge = node(desc="x", bounds="[940,400][1000,568]")
        self.assertEqual(c.check(tree(self.scroller(right_edge)), PKG, 3.5)[0], [])
        top_edge = node(desc="x", bounds="[400,0][568,60]")
        self.assertEqual(c.check(tree(self.scroller(top_edge)), PKG, 3.5)[0], [])

    def test_nameless_small_target_is_reported_as_no_name(self):
        inner = node(clickable="false", desc="label")
        problems, _, _ = c.check(tree(node(bounds="[0,0][10,10]", inner=inner)), PKG, 3.5)
        self.assertEqual(len(problems), 1)
        self.assertIn("no name", problems[0])


class AdbTest(unittest.TestCase):
    def completed(self, stdout=b""):
        return subprocess.CompletedProcess([], 0, stdout=stdout, stderr=b"")

    def test_dump_without_serial(self):
        with mock.patch.object(c.subprocess, "run",
                               side_effect=[self.completed(), self.completed("<h/>".encode())]) as run:
            self.assertEqual(c.dump_via_adb("adb", None), "<h/>")
        self.assertEqual(run.call_args_list[0].args[0],
                         ["adb", "shell", "uiautomator", "dump", "/sdcard/a11y.xml"])
        self.assertEqual(run.call_args_list[1].args[0], ["adb", "exec-out", "cat", "/sdcard/a11y.xml"])

    def test_dump_with_serial(self):
        with mock.patch.object(c.subprocess, "run",
                               side_effect=[self.completed(), self.completed(b"<h/>")]) as run:
            c.dump_via_adb("adb", "emulator-5554")
        self.assertEqual(run.call_args_list[0].args[0][:3], ["adb", "-s", "emulator-5554"])

    def test_density_is_read_from_last_line(self):
        out = b"Physical density: 420\nOverride density: 420\n"
        with mock.patch.object(c.subprocess, "run", return_value=self.completed(out)) as run:
            self.assertEqual(c.density_via_adb("adb", "s1"), 420 / 160.0)
        self.assertEqual(run.call_args.args[0], ["adb", "-s", "s1", "shell", "wm", "density"])

    def test_density_falls_back_without_number(self):
        with mock.patch.object(c.subprocess, "run", return_value=self.completed(b"Physical density: ?\n")):
            self.assertEqual(c.density_via_adb("adb", None), 2.625)


class MainTest(unittest.TestCase):
    def run_main(self, argv):
        out = io.StringIO()
        with mock.patch.object(sys, "argv", ["android_tree_check.py", *argv]), redirect_stdout(out):
            return c.main(), out.getvalue()

    def write_dump(self, root, xml):
        path = Path(root) / "dump.xml"
        path.write_text(xml, encoding="utf-8")
        return str(path)

    def test_xml_ok(self):
        with tempfile.TemporaryDirectory() as tmp:
            code, out = self.run_main(["--xml", self.write_dump(tmp, tree(node(desc="Play")))])
        self.assertEqual(code, 0)
        self.assertIn("nodes of de.linefm.app: 1, interactive: 1, density: 2.625", out)
        self.assertTrue(out.rstrip().endswith("OK"))

    def test_xml_with_problems_fails_and_density_option_is_used(self):
        with tempfile.TemporaryDirectory() as tmp:
            code, out = self.run_main(["--xml", self.write_dump(tmp, tree(node())), "--density", "1.0"])
        self.assertEqual(code, 1)
        self.assertIn("density: 1.000", out)
        self.assertIn("FAIL unlabelled interactive node", out)
        self.assertNotIn("\nOK", out)

    def test_adb_mode_reads_density_from_device(self):
        with mock.patch.object(c, "dump_via_adb", return_value=tree(node(desc="Play"))) as dump, \
                mock.patch.object(c, "density_via_adb", return_value=3.5) as density:
            code, out = self.run_main(["--adb", "adb", "--serial", "s1"])
        self.assertEqual(code, 0)
        dump.assert_called_once_with("adb", "s1")
        density.assert_called_once_with("adb", "s1")
        self.assertIn("density: 3.500", out)

    def test_adb_mode_with_explicit_density_does_not_ask_the_device(self):
        with mock.patch.object(c, "dump_via_adb", return_value=tree(node(desc="Play"))), \
                mock.patch.object(c, "density_via_adb") as density:
            code, _ = self.run_main(["--adb", "adb", "--density", "3.5"])
        self.assertEqual(code, 0)
        density.assert_not_called()

    def test_without_source_is_a_usage_error(self):
        with mock.patch.object(sys, "stderr", io.StringIO()), self.assertRaises(SystemExit) as raised:
            self.run_main([])
        self.assertEqual(raised.exception.code, 2)

    def test_script_entry_point_exits_with_main_status(self):
        with tempfile.TemporaryDirectory() as tmp:
            argv = ["android_tree_check.py", "--xml", self.write_dump(tmp, tree(node(desc="Play")))]
            with mock.patch.object(sys, "argv", argv), redirect_stdout(io.StringIO()):
                with self.assertRaises(SystemExit) as raised:
                    runpy.run_path(str(SCRIPT), run_name="__main__")
        self.assertEqual(raised.exception.code, 0)


if __name__ == "__main__":
    unittest.main()
