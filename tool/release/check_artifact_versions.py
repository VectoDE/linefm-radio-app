#!/usr/bin/env python3
"""Check that every built release file carries the version of the release tag.

The version exists only in the tag; build.yml passes it to every build as
--build-name (X.Y.Z), --build-number (one number for the whole run) and the
APP_VERSION define (full label, e.g. 1.0.0-rc.2). This script opens the files
in dist/ and compares what they contain:

  web.zip, web-hosting.zip   version.json (version, build_number), label in main.*.dart.js
  windows-x64.zip            linefm_radio.exe ProductVersion "X.Y.Z+N", label in data/app.so
  windows-x64-setup.exe      ProductVersion "X.Y.Z" of the installer
  *.msix (when present)      AppxManifest.xml Identity Version "X.Y.Z.0"
  linux-x64.tar.gz           version.json, label in lib/libapp.so
  android.apk                versionName X.Y.Z and versionCode N (aapt2), label in libapp.so

The macOS DMG is not opened (HFS+ needs macOS); its Info.plist comes from the
same --build-name/--build-number in build.yml.

Usage: python3 tool/release/check_artifact_versions.py <dist-dir> <tag>
Exit 1 on any mismatch or missing file. Report on stdout (Markdown).
"""
import glob
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import zipfile

REQUIRED = (
    "-web.zip",
    "-windows-x64.zip",
    "-windows-x64-setup.exe",
    "-linux-x64.tar.gz",
    "-android.apk",
)


def pe_string(data, key):
    """Value of a VS_VERSION_INFO string (UTF-16) such as ProductVersion."""
    marker = (key + "\0").encode("utf-16-le")
    pos = data.find(marker)
    if pos < 0:
        return None
    rest = data[pos + len(marker):pos + len(marker) + 200]
    i = 0
    while rest[i:i + 2] == b"\0\0":
        i += 2
    return rest[i:].decode("utf-16-le", "replace").split("\0")[0].strip()


def aapt2_badging(apk):
    """(versionName, versionCode) from `aapt2 dump badging`."""
    tool = shutil.which("aapt2")
    if tool is None:
        home = os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT")
        found = sorted(glob.glob(os.path.join(home or "", "build-tools", "*", "aapt2*")))
        tool = found[-1] if found else None
    if tool is None:
        raise RuntimeError("aapt2 not found (ANDROID_HOME/build-tools)")
    out = subprocess.run([tool, "dump", "badging", apk], check=True,
                         capture_output=True, text=True).stdout
    m = re.search(r"versionCode='(\d+)' versionName='([^']*)'", out)
    if m is None:
        raise RuntimeError("no version in aapt2 output")
    return m.group(2), m.group(1)


class Checker:
    def __init__(self, label):
        self.label = label
        self.core = label.split("-")[0].split("+")[0]
        self.number = None
        self.rows = []
        self.failed = False

    def record(self, name, what, found, expected):
        ok = found == expected
        self.failed |= not ok
        self.rows.append((name, what, found, expected, ok))

    def build_number(self, name, found):
        if self.number is None:
            self.number = found
        self.record(name, "build number", found, self.number)

    def version_json(self, name, raw):
        v = json.loads(raw)
        self.record(name, "version.json version", v.get("version"), self.core)
        self.build_number(name, str(v.get("build_number")))

    def contains_label(self, name, what, data):
        found = self.label if self.label.encode() in data else "(missing)"
        self.record(name, what, found, self.label)

    def web(self, path):
        name = os.path.basename(path)
        with zipfile.ZipFile(path) as z:
            names = z.namelist()
            vj = [n for n in names if n.rstrip("/").endswith("version.json")
                  and n.count("/") <= 1]
            if not vj:
                self.record(name, "version.json", "(missing)", "present")
                return
            self.version_json(name, z.read(vj[0]))
            js = [n for n in names if re.search(r"(^|/)main\.[^/]*dart\.js$", n)]
            data = b"".join(z.read(n) for n in js)
            self.contains_label(name, "APP_VERSION in main.dart.js", data)

    def windows_zip(self, path):
        name = os.path.basename(path)
        with zipfile.ZipFile(path) as z:
            names = z.namelist()
            # Flutter writes no version.json on Windows; the version resource
            # of the executable holds "X.Y.Z+N".
            exe = z.read(_one(names, "linefm_radio.exe"))
            pv = pe_string(exe, "ProductVersion") or ""
            core, _, number = pv.partition("+")
            self.record(name, "linefm_radio.exe ProductVersion", core, self.core)
            self.build_number(name, number)
            self.contains_label(name, "APP_VERSION in app.so", z.read(_one(names, "data/app.so")))

    def setup_exe(self, path):
        with open(path, "rb") as f:
            data = f.read()
        self.record(os.path.basename(path), "installer ProductVersion",
                    pe_string(data, "ProductVersion"), self.core)

    def msix(self, path):
        with zipfile.ZipFile(path) as z:
            xml = z.read("AppxManifest.xml").decode("utf-8", "replace")
        m = re.search(r"<Identity\b[^>]*\bVersion=\"([^\"]+)\"", xml)
        self.record(os.path.basename(path), "MSIX Identity Version",
                    m.group(1) if m else None, f"{self.core}.0")

    def linux(self, path):
        name = os.path.basename(path)
        with tarfile.open(path, "r:gz") as t:
            members = {m.name.lstrip("./"): m for m in t.getmembers() if m.isfile()}
            self.version_json(name, _tar_read(t, members[_one(list(members), "data/flutter_assets/version.json")]))
            self.contains_label(name, "APP_VERSION in libapp.so",
                                _tar_read(t, members[_one(list(members), "lib/libapp.so")]))

    def apk(self, path, badging=aapt2_badging):
        name = os.path.basename(path)
        version_name, version_code = badging(path)
        self.record(name, "versionName", version_name, self.core)
        self.build_number(name, version_code)
        with zipfile.ZipFile(path) as z:
            libs = [n for n in z.namelist() if n.endswith("/libapp.so")]
            self.contains_label(name, "APP_VERSION in libapp.so",
                                z.read(libs[0]) if libs else b"")

    def report(self):
        out = io.StringIO()
        out.write(f"### Version in the release files ({self.label}, build {self.number})\n\n")
        out.write("| File | Check | Found | Expected | |\n|---|---|---|---|---|\n")
        for name, what, found, expected, ok in self.rows:
            out.write(f"| `{name}` | {what} | `{found}` | `{expected}` | {'ok' if ok else 'MISMATCH'} |\n")
        out.write("\nmacOS DMG: not opened on Linux; built from the same build name and number.\n")
        return out.getvalue()


def _tar_read(t, member):
    f = t.extractfile(member)
    if f is None:
        raise KeyError(f"{member.name} is not a regular file")
    return f.read()


def _one(names, suffix):
    hits = [n for n in names if n == suffix or n.endswith("/" + suffix)]
    if not hits:
        raise KeyError(f"{suffix} missing")
    return sorted(hits, key=len)[0]


def run(dist, tag, badging=aapt2_badging):
    label = tag[1:] if tag.startswith("v") else tag
    c = Checker(label)
    prefix = os.path.join(dist, f"linefm-radio-{label}")
    for suffix in REQUIRED:
        if not os.path.isfile(prefix + suffix):
            c.record(os.path.basename(prefix + suffix), "file", "(missing)", "present")
    handlers = [
        ("-web.zip", c.web),
        ("-web-hosting.zip", c.web),
        ("-windows-x64.zip", c.windows_zip),
        ("-windows-x64-setup.exe", c.setup_exe),
        ("-linux-x64.tar.gz", c.linux),
        ("-android.apk", lambda p: c.apk(p, badging)),
    ]
    for suffix, fn in handlers:
        if os.path.isfile(prefix + suffix):
            try:
                fn(prefix + suffix)
            except (KeyError, RuntimeError, ValueError, zipfile.BadZipFile,
                    tarfile.TarError, subprocess.CalledProcessError) as e:
                c.record(os.path.basename(prefix + suffix), "readable", str(e), "ok")
    for path in sorted(glob.glob(os.path.join(dist, "*.msix"))):
        c.msix(path)
    return c


def main(argv):
    if len(argv) != 3:
        print(__doc__)
        return 2
    c = run(argv[1], argv[2])
    print(c.report())
    return 1 if c.failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
