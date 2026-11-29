#!/usr/bin/env python3
"""Fails if a native library in an Android APK/AAB is not 16 KB page aligned.

Usage: python3 -I tool/check_android_page_alignment.py FILE.apk|FILE.aab [...]

Rules (Android developers, "Support 16 KB page sizes",
https://developer.android.com/guide/practices/page-sizes):
- Only 64-bit ABIs are checked (arm64-v8a, x86_64). Google Play requires 16 KB
  support on 64-bit devices.
- Every PT_LOAD segment must have p_align >= 0x4000 (llvm-objdump shows
  "align 2**14" or higher).
- RELRO rule: a GNU_RELRO segment is fine if it ends on a 16 KB boundary or
  fills the rest of its LOAD segment.

The ELF headers are parsed directly, so no NDK or llvm tools are needed. In the
workflow the APK is additionally checked with the official
"zipalign -v -c -P 16 4 APK" (zip alignment of stored libraries).

Standard library only.
"""

from __future__ import annotations

import struct
import sys
import zipfile

PAGE = 0x4000
CHECKED_ABIS = ("arm64-v8a", "x86_64")
PT_LOAD = 1
PT_GNU_RELRO = 0x6474E552


def _program_headers(data: bytes) -> list[tuple[int, int, int, int]]:
    """Returns (type, vaddr, memsz, align) per program header."""
    if data[:4] != b"\x7fELF":
        raise ValueError("not an ELF file")
    cls, endian = data[4], data[5]
    if endian != 1:
        raise ValueError("only little-endian ELF is supported")
    if cls == 2:
        (phoff,) = struct.unpack_from("<Q", data, 0x20)
        phentsize, phnum = struct.unpack_from("<HH", data, 0x36)
    elif cls == 1:
        (phoff,) = struct.unpack_from("<I", data, 0x1C)
        phentsize, phnum = struct.unpack_from("<HH", data, 0x2A)
    else:
        raise ValueError("unknown ELF class")
    out = []
    for i in range(phnum):
        base = phoff + i * phentsize
        if cls == 2:
            p_type, _flags, _off, vaddr, _paddr, _filesz, memsz, align = struct.unpack_from("<IIQQQQQQ", data, base)
        else:
            p_type, _off, vaddr, _paddr, _filesz, memsz, _flags, align = struct.unpack_from("<IIIIIIII", data, base)
        out.append((p_type, vaddr, memsz, align))
    return out


def check_elf(data: bytes) -> list[str]:
    """Returns the problems of one ELF file (empty list means OK)."""
    problems: list[str] = []
    headers = _program_headers(data)
    loads = [h for h in headers if h[0] == PT_LOAD]
    if not loads:
        return ["no LOAD segment"]
    for _t, vaddr, _m, align in loads:
        if align < PAGE:
            problems.append(f"LOAD segment at 0x{vaddr:x} has alignment 0x{align:x}, needs at least 0x{PAGE:x}")
    for _t, rvaddr, rmemsz, _a in (h for h in headers if h[0] == PT_GNU_RELRO):
        rend = rvaddr + rmemsz
        if rend % PAGE == 0:
            continue
        for _t2, lvaddr, lmemsz, _a2 in loads:
            if lvaddr <= rvaddr < lvaddr + lmemsz:
                if lvaddr + lmemsz != rend:
                    problems.append(
                        f"GNU_RELRO ends at 0x{rend:x} (not 16 KB aligned) "
                        "and writable data follows in the same LOAD segment"
                    )
                break
    return problems


def abi_of(name: str) -> str | None:
    parts = name.split("/")
    if "lib" in parts[:-1]:
        i = parts.index("lib")
        if i + 1 < len(parts) - 1:
            return parts[i + 1]
    return None


def check_package(path: str) -> tuple[int, list[str]]:
    """Returns (checked library count, list of error lines)."""
    errors: list[str] = []
    checked = 0
    with zipfile.ZipFile(path) as zf:
        for info in zf.infolist():
            if not info.filename.endswith(".so"):
                continue
            abi = abi_of(info.filename)
            if abi not in CHECKED_ABIS:
                print(f"SKIP  {info.filename} (ABI {abi}: no 16 KB requirement)")
                continue
            checked += 1
            try:
                problems = check_elf(zf.read(info))
            except (ValueError, struct.error) as exc:
                problems = [f"unreadable ELF: {exc}"]
            if problems:
                for p in problems:
                    errors.append(f"{path}: {info.filename}: {p}")
                print(f"FAIL  {info.filename}")
            else:
                print(f"OK    {info.filename}")
    return checked, errors


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    failed = False
    for path in argv:
        checked, errors = check_package(path)
        if checked == 0:
            errors.append(f"{path}: no 64-bit native library found; unexpected for a Flutter app")
        for line in errors:
            print(f"::error::{line}")
        failed = failed or bool(errors)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
