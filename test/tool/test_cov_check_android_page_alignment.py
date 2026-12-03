"""Coverage tests for tool/check_android_page_alignment.py (ELF parsing and CLI)."""

from __future__ import annotations

import importlib.util
import runpy
import struct
import zipfile
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "tool" / "check_android_page_alignment.py"
_spec = importlib.util.spec_from_file_location("capa_cov", SCRIPT)
assert _spec is not None and _spec.loader is not None
capa = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(capa)

LOAD = capa.PT_LOAD
RELRO = capa.PT_GNU_RELRO


def elf64(headers: list[tuple[int, int, int, int]], endian: int = 1, cls: int = 2) -> bytes:
    """Minimal ELF with the given (type, vaddr, memsz, align) program headers."""
    data = bytearray(0x40 + 56 * len(headers))
    data[0:4] = b"\x7fELF"
    data[4], data[5] = cls, endian
    struct.pack_into("<Q", data, 0x20, 0x40)
    struct.pack_into("<HH", data, 0x36, 56, len(headers))
    for i, (kind, vaddr, memsz, align) in enumerate(headers):
        struct.pack_into("<IIQQQQQQ", data, 0x40 + 56 * i, kind, 0, 0, vaddr, 0, 0, memsz, align)
    return bytes(data)


def elf32(headers: list[tuple[int, int, int, int]]) -> bytes:
    data = bytearray(0x34 + 32 * len(headers))
    data[0:4] = b"\x7fELF"
    data[4], data[5] = 1, 1
    struct.pack_into("<I", data, 0x1C, 0x34)
    struct.pack_into("<HH", data, 0x2A, 32, len(headers))
    for i, (kind, vaddr, memsz, align) in enumerate(headers):
        struct.pack_into("<IIIIIIII", data, 0x34 + 32 * i, kind, 0, vaddr, 0, 0, memsz, 0, align)
    return bytes(data)


def test_not_an_elf() -> None:
    with pytest.raises(ValueError, match="not an ELF"):
        capa._program_headers(b"nope")


def test_big_endian_is_rejected() -> None:
    with pytest.raises(ValueError, match="little-endian"):
        capa._program_headers(elf64([], endian=2))


def test_unknown_class_is_rejected() -> None:
    with pytest.raises(ValueError, match="unknown ELF class"):
        capa._program_headers(elf64([], cls=3))


def test_32_bit_headers() -> None:
    headers = [(LOAD, 0x1000, 0x2000, 0x4000)]
    assert capa._program_headers(elf32(headers)) == headers
    assert capa.check_elf(elf32(headers)) == []


def test_no_load_segment() -> None:
    assert capa.check_elf(elf64([(RELRO, 0, 0, 0)])) == ["no LOAD segment"]


def test_small_alignment_is_reported() -> None:
    problems = capa.check_elf(elf64([(LOAD, 0x1000, 0x1000, 0x1000)]))
    assert len(problems) == 1 and "alignment 0x1000" in problems[0]


def test_relro_page_aligned_end_is_fine() -> None:
    headers = [(LOAD, 0, 0x8000, 0x4000), (RELRO, 0x4000, 0x4000, 1)]
    assert capa.check_elf(elf64(headers)) == []


def test_relro_unaligned_with_writable_data_following() -> None:
    headers = [(LOAD, 0, 0x8000, 0x4000), (RELRO, 0x1000, 0x1000, 1)]
    problems = capa.check_elf(elf64(headers))
    assert len(problems) == 1 and "GNU_RELRO ends at 0x2000" in problems[0]


def test_relro_unaligned_but_ending_the_segment() -> None:
    headers = [(LOAD, 0, 0x2000, 0x4000), (RELRO, 0x1000, 0x1000, 1)]
    assert capa.check_elf(elf64(headers)) == []


def test_relro_outside_every_load_segment() -> None:
    headers = [(LOAD, 0, 0x1000, 0x4000), (RELRO, 0x9000, 0x100, 1)]
    assert capa.check_elf(elf64(headers)) == []


def test_abi_of() -> None:
    assert capa.abi_of("lib/arm64-v8a/liba.so") == "arm64-v8a"
    assert capa.abi_of("lib/liba.so") is None
    assert capa.abi_of("assets/liba.so") is None
    assert capa.abi_of("lib") is None


def _apk(path: Path, files: dict[str, bytes]) -> str:
    with zipfile.ZipFile(path, "w") as z:
        for name, data in files.items():
            z.writestr(name, data)
    return str(path)


GOOD = elf64([(LOAD, 0, 0x4000, 0x4000)])
BAD = elf64([(LOAD, 0, 0x4000, 0x1000)])


def test_check_package_mixed_files(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    apk = _apk(
        tmp_path / "a.apk",
        {
            "classes.dex": b"x",
            "lib/arm64-v8a/ok.so": GOOD,
            "lib/x86_64/bad.so": BAD,
            "lib/x86_64/broken.so": b"garbage",
            "lib/armeabi-v7a/old.so": BAD,
        },
    )
    checked, errors = capa.check_package(apk)
    out = capsys.readouterr().out
    assert checked == 3
    assert len(errors) == 2
    assert "OK    lib/arm64-v8a/ok.so" in out
    assert "FAIL  lib/x86_64/bad.so" in out
    assert "SKIP  lib/armeabi-v7a/old.so" in out
    assert any("unreadable ELF" in e for e in errors)


def test_main_usage(capsys: pytest.CaptureFixture[str]) -> None:
    assert capa.main([]) == 2
    assert capsys.readouterr().out.strip()


def test_main_success_and_failures(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    good = _apk(tmp_path / "good.apk", {"lib/arm64-v8a/ok.so": GOOD})
    bad = _apk(tmp_path / "bad.apk", {"lib/arm64-v8a/bad.so": BAD})
    empty = _apk(tmp_path / "empty.apk", {"classes.dex": b"x"})
    assert capa.main([good]) == 0
    assert capa.main([good, bad]) == 1
    assert capa.main([empty]) == 1
    assert "no 64-bit native library found" in capsys.readouterr().out


def test_script_entry_point(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("sys.argv", ["x"])
    with pytest.raises(SystemExit) as exc:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    assert exc.value.code == 2
