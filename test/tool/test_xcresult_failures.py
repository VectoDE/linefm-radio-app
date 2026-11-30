"""Tests for tool/a11y/xcresult_failures.py."""

import importlib.util
import unittest
from pathlib import Path

_SPEC = importlib.util.spec_from_file_location(
    "xcresult_failures",
    Path(__file__).resolve().parents[2] / "tool" / "a11y" / "xcresult_failures.py",
)
assert _SPEC is not None and _SPEC.loader is not None
xf = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(xf)


class XcresultFailuresTest(unittest.TestCase):
    def test_lists_failure_messages_per_test(self) -> None:
        data = {"testNodes": [{"nodeType": "Test Plan", "name": "Runner", "children": [
            {"nodeType": "Test Case", "name": "testAudit()", "children": [
                {"nodeType": "Failure Message", "name": "Contrast: Text 'X' has low contrast"},
                {"nodeType": "Failure Message", "name": "Hit Region: Button is too small"},
            ]},
            {"nodeType": "Test Case", "name": "testOk()", "children": []},
        ]}]}
        md = xf.markdown(data)
        self.assertIn("2 failure message(s)", md)
        self.assertIn("- `testAudit()`: Contrast: Text 'X' has low contrast", md)

    def test_no_failures(self) -> None:
        self.assertIn("no failure messages", xf.markdown({"testNodes": []}))


if __name__ == "__main__":
    unittest.main()
