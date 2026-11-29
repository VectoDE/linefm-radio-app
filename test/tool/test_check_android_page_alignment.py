"""Unit tests for tool/check_android_page_alignment.py (standard library only).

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
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("cap", ROOT / "tool/check_android_page_alignment.py")
assert _spec is not None and _spec.loader is not None
cap = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cap)


def make_elf(segments: list[tuple[int, int, int, int]]) -> bytes:
    """Minimal ELF64 with program headers (type, vaddr, memsz, align)."""
    ehdr = bytearray(64)
    ehdr[0:4] = b"\x7fELF"
    ehdr[4], ehdr[5], ehdr[6] = 2, 1, 1
    struct.pack_into("<Q", ehdr, 0x20, 64)
    struct.pack_into("<HH", ehdr, 0x36, 56, len(segments))
    body = b""
    for p_type, vaddr, memsz, align in segments:
        body += struct.pack("<IIQQQQQQ", p_type, 6, 0, vaddr, vaddr, memsz, memsz, align)
    return bytes(ehdr) + body


LOAD, RELRO = cap.PT_LOAD, cap.PT_GNU_RELRO
GOOD = make_elf([(LOAD, 0, 0x1000, 0x4000), (LOAD, 0x4000, 0x800, 0x4000)])
BAD = make_elf([(LOAD, 0, 0x1000, 0x1000)])


class ElfTest(unittest.TestCase):
    def test_aligned(self) -> None:
        self.assertEqual(cap.check_elf(GOOD), [])

    def test_four_kb_fails(self) -> None:
        self.assertEqual(len(cap.check_elf(BAD)), 1)

    def test_larger_alignment_ok(self) -> None:
        self.assertEqual(cap.check_elf(make_elf([(LOAD, 0, 0x10, 0x10000)])), [])

    def test_relro_misaligned_with_trailing_data_fails(self) -> None:
        elf = make_elf([(LOAD, 0x4680, 0x980 + 0x100, 0x4000), (RELRO, 0x4680, 0x980, 1)])
        self.assertEqual(len(cap.check_elf(elf)), 1)

    def test_relro_filling_load_segment_ok(self) -> None:
        elf = make_elf([(LOAD, 0x4680, 0x980, 0x4000), (RELRO, 0x4680, 0x980, 1)])
        self.assertEqual(cap.check_elf(elf), [])

    def test_not_elf(self) -> None:
        with self.assertRaises(ValueError):
            cap.check_elf(b"nope" * 20)


class PackageTest(unittest.TestCase):
    def build(self, files: dict[str, bytes]) -> str:
        tmp = tempfile.mkdtemp()
        path = str(Path(tmp) / "app.aab")
        with zipfile.ZipFile(path, "w") as zf:
            for name, data in files.items():
                zf.writestr(name, data)
        return path

    def test_abi_detection(self) -> None:
        self.assertEqual(cap.abi_of("base/lib/arm64-v8a/libapp.so"), "arm64-v8a")
        self.assertEqual(cap.abi_of("lib/x86_64/libflutter.so"), "x86_64")
        self.assertIsNone(cap.abi_of("assets/a.so"))

    def test_good_package(self) -> None:
        path = self.build({"base/lib/arm64-v8a/libapp.so": GOOD})
        self.assertEqual(cap.check_package(path), (1, []))

    def test_bad_package_names_the_file(self) -> None:
        path = self.build({"base/lib/arm64-v8a/libapp.so": GOOD, "base/lib/x86_64/libold.so": BAD})
        checked, errors = cap.check_package(path)
        self.assertEqual(checked, 2)
        self.assertEqual(len(errors), 1)
        self.assertIn("libold.so", errors[0])

    def test_32_bit_abis_are_skipped(self) -> None:
        path = self.build({"base/lib/armeabi-v7a/libold.so": BAD, "base/lib/arm64-v8a/libapp.so": GOOD})
        self.assertEqual(cap.check_package(path), (1, []))

    def test_main_fails_without_native_libs(self) -> None:
        path = self.build({"base/manifest/AndroidManifest.xml": b"x"})
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = cap.main([path])
        self.assertEqual(code, 1)
        self.assertIn("no 64-bit native library found", out.getvalue() + err.getvalue())


if __name__ == "__main__":
    unittest.main()
