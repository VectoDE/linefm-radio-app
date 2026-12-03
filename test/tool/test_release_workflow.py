"""Guards of the manual release run in release.yml (pinned version and commit)."""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TEXT = (ROOT / ".github/workflows/release.yml").read_text(encoding="utf-8")


class ReleaseWorkflowPinTest(unittest.TestCase):
    def test_ref_must_be_a_full_commit_hash(self):
        self.assertIn('=~ ^[0-9a-f]{40}$', TEXT)
        self.assertIn('"$sha" != "$PIN_REF"', TEXT)

    def test_only_the_validated_hash_is_used_after_the_check(self):
        # inputs.ref appears only in the version job: the first checkout and
        # the PIN_REF value that is validated. Every other use is the output.
        uses = [m.start() for m in re.finditer(r"inputs\.ref", TEXT)]
        self.assertEqual(len(uses), 2, "inputs.ref used outside the validation")
        version_job_end = TEXT.index("  build:\n")
        self.assertTrue(all(u < version_job_end for u in uses))
        self.assertGreaterEqual(TEXT.count("needs.version.outputs.sha"), 6)

    def test_existing_tag_is_refused(self):
        self.assertIn("already exists", TEXT)
        self.assertIn("is not a commit on main", TEXT)


if __name__ == "__main__":
    unittest.main()
