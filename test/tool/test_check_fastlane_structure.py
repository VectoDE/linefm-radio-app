"""Unit tests for tool/check_fastlane_structure.py (standard library only).

Run from the repository root:
  python -m unittest discover -s test/tool -p "test_*.py"
"""

from __future__ import annotations

import contextlib
import importlib.util
import io
import struct
import tempfile
import unittest
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("cfs", ROOT / "tool/check_fastlane_structure.py")
assert _spec is not None and _spec.loader is not None
cfs = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cfs)

DELIVER = """skip_binary_upload(true)
submit_for_review(false)
run_precheck_before_submit(true)
api_key_path(ENV.fetch("APP_STORE_CONNECT_API_KEY_PATH", nil))
"""
FAST = """platform :ios do
  lane :metadata do
  end
end

platform :mac do
  lane :metadata do
  end
end
"""


def png(width: int, height: int, color_type: int = 2) -> bytes:
    ihdr = struct.pack(">IIBBBBB", width, height, 8, color_type, 0, 0, 0)
    chunk = b"IHDR" + ihdr
    return (
        b"\x89PNG\r\n\x1a\n"
        + struct.pack(">I", len(ihdr))
        + chunk
        + struct.pack(">I", zlib.crc32(chunk))
    )


def jpeg(width: int, height: int) -> bytes:
    app0 = b"\xff\xe0" + struct.pack(">H", 4) + b"JF"
    sof = b"\xff\xc0" + struct.pack(">HBHHB", 11, 8, height, width, 3) + b"\x00" * 6
    return b"\xff\xd8" + app0 + sof + b"\xff\xd9"


def make_repo(deliver: str = DELIVER, fast: str = FAST) -> Path:
    root = Path(tempfile.mkdtemp())
    (root / "fastlane").mkdir()
    (root / "fastlane" / "Deliverfile").write_text(deliver, encoding="utf-8")
    (root / "fastlane" / "Fastfile").write_text(fast, encoding="utf-8")
    meta = root / "fastlane" / "metadata"
    for rel in cfs.ROOT_FILES:
        (meta / rel).parent.mkdir(parents=True, exist_ok=True)
        (meta / rel).write_text("x\n", encoding="utf-8")
    for locale in cfs.LOCALES:
        (meta / locale).mkdir(parents=True, exist_ok=True)
        for name in cfs.LOCALE_FILES:
            (meta / locale / name).write_text("x\n", encoding="utf-8")
    return root


def shot(root: Path, locale: str, name: str, data: bytes) -> None:
    folder = root / "fastlane" / "screenshots" / locale
    folder.mkdir(parents=True, exist_ok=True)
    (folder / name).write_bytes(data)


class StructureTest(unittest.TestCase):
    def test_complete_repo_passes_with_screenshots_pending(self) -> None:
        problems, notes = cfs.check(make_repo())
        self.assertEqual(problems, [])
        self.assertIn("screenshots pending", notes[0])

    def test_repository_itself_passes(self) -> None:
        problems, _ = cfs.check(ROOT)
        self.assertEqual(problems, [])

    def test_deliverfile_rules(self) -> None:
        problems, _ = cfs.check(make_repo(deliver="api_key('secret')\n"))
        self.assertEqual(len(problems), 5)

    def test_fastfile_lanes(self) -> None:
        problems, _ = cfs.check(make_repo(fast="platform :ios do\n  lane :metadata do\n  end\nend\n"))
        self.assertEqual(problems, ["Fastfile: lane metadata for platform mac is missing"])

    def test_missing_files(self) -> None:
        root = Path(tempfile.mkdtemp())
        problems, _ = cfs.check(root)
        self.assertIn("fastlane/Deliverfile is missing", problems)
        self.assertIn("fastlane/metadata/copyright.txt is missing", problems)
        self.assertIn("fastlane/metadata/de-DE/name.txt is missing", problems)


class ScreenshotTest(unittest.TestCase):
    def test_valid_sizes_count(self) -> None:
        root = make_repo()
        shot(root, "de-DE", "1.png", png(1320, 2868))
        shot(root, "de-DE", "2.png", png(2778, 1284))
        shot(root, "de-DE", "3.png", png(2064, 2752))
        problems, notes = cfs.check(root)
        self.assertEqual(problems, [])
        self.assertFalse(any(n.startswith("de-DE") for n in notes))
        self.assertTrue(any(n.startswith("en-US") for n in notes))

    def test_bad_screenshots(self) -> None:
        root = make_repo()
        shot(root, "en-US", "a.png", png(1000, 1000))
        shot(root, "en-US", "b.png", png(1320, 2868, color_type=6))
        shot(root, "en-US", "c.jpg", b"not an image")
        (root / "fastlane" / "screenshots" / "en-US" / "sub").mkdir()
        problems, _ = cfs.check(root)
        self.assertEqual(len(problems), 3)

    def test_too_many(self) -> None:
        root = make_repo()
        for i in range(11):
            shot(root, "de-DE", f"{i}.png", png(1284, 2778))
        problems, _ = cfs.check(root)
        self.assertEqual(problems, ["de-DE: 11 iPhone 6.5 inch screenshots, at most 10"])

    def test_jpeg_sizes(self) -> None:
        root = make_repo()
        shot(root, "de-DE", "1.jpg", jpeg(1290, 2796))
        shot(root, "de-DE", "2.jpg", jpeg(100, 100))
        problems, _ = cfs.check(root)
        self.assertEqual(len(problems), 1)
        self.assertIn("100x100", problems[0])

    def test_jpeg_info_rejects_broken_data(self) -> None:
        self.assertIsNone(cfs.jpeg_info(b"\xff\xd8\x00\x00" + b"\x00" * 10))
        self.assertIsNone(cfs.jpeg_info(b"\xff\xd8\xff\xe0\x00\x04" + b"\x00" * 6))

    def test_png_info_rejects_short_data(self) -> None:
        self.assertIsNone(cfs.png_info(b"\x89PNG"))


class MainTest(unittest.TestCase):
    def run_main(self, args: list[str]) -> tuple[int, str]:
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = cfs.main(args)
        return code, out.getvalue()

    def test_ok(self) -> None:
        code, out = self.run_main([str(make_repo())])
        self.assertEqual(code, 0)
        self.assertIn("pending:", out)

    def test_fail(self) -> None:
        code, out = self.run_main([tempfile.mkdtemp()])
        self.assertEqual(code, 1)
        self.assertIn("::error::", out)


if __name__ == "__main__":
    unittest.main()
