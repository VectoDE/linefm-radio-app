#!/usr/bin/env python3
"""Privacy report for a built Apple app bundle (iOS .app or macOS .app).

tool/check_privacy_manifests.py covers the targets of this repository. Plugins
and Swift packages bring their own frameworks and resource bundles; Xcode only
shows their manifests in the privacy report of an archive (Organizer, no
command line). This script reads the built bundle instead and writes the same
information as Markdown and JSON:

  - every embedded code bundle (app, app extensions, frameworks) and whether a
    PrivacyInfo.xcprivacy belongs to it (inside the framework or in a resource
    bundle named after it),
  - the declared required-reason API categories, tracking flag and collected
    data types of every manifest found,
  - frameworks that Apple lists as commonly used third-party SDKs,
  - the code signature of every embedded framework (codesign --verify
    --strict, macOS only) and its signer (Authority, TeamIdentifier).

It fails (exit 1) when

  - a manifest is not a well-formed property list,
  - the app itself or an app extension has no manifest,
  - a framework on Apple's SDK list has no manifest,
  - a binary links CoreBluetooth but the app has no
    NSBluetoothAlwaysUsageDescription (only checked where otool exists),
  - a framework carries a code signature that does not verify (only checked
    where codesign exists).

An unsigned framework is reported, not failed: a build without code signing
(iOS --no-codesign) leaves frameworks built from source unsigned or with the
linker's ad-hoc seal only (counted as unsigned); binary
SDKs keep their vendor signature, and a broken one fails the check.

Frameworks outside Apple's list without a manifest are listed in the report;
Apple does not require one for them.

Sources (Apple):
  https://developer.apple.com/support/third-party-SDK-requirements/
  https://developer.apple.com/documentation/bundleresources/privacy-manifest-files
  https://developer.apple.com/documentation/xcode/verifying-the-origin-of-your-xcframeworks

Usage:
  python3 tool/check_bundle_privacy.py <path/to/App.app> --out <dir>
"""
from __future__ import annotations

import argparse
import json
import plistlib
import shutil
import subprocess
import sys
from collections.abc import Callable
from pathlib import Path

MANIFEST = "PrivacyInfo.xcprivacy"

# Apple's list of commonly used third-party SDKs (page above, as of 2026-11).
APPLE_SDK_LIST = frozenset(
    """
    Abseil AFNetworking Alamofire AppAuth BoringSSL-GRPC Capacitor Charts
    connectivity_plus Cordova device_info_plus DKImagePickerController
    DKPhotoGallery FBAEMKit FBLPromises FBSDKCoreKit FBSDKCoreKit_Basics
    FBSDKLoginKit FBSDKShareKit file_picker FirebaseABTesting FirebaseAuth
    FirebaseCore FirebaseCoreDiagnostics FirebaseCoreExtension
    FirebaseCoreInternal FirebaseCrashlytics FirebaseDynamicLinks
    FirebaseFirestore FirebaseInstallations FirebaseMessaging
    FirebaseRemoteConfig Flutter flutter_inappwebview
    flutter_local_notifications fluttertoast FMDB geolocator_apple
    GoogleDataTransport GoogleSignIn GoogleToolboxForMac GoogleUtilities
    grpcpp GTMAppAuth GTMSessionFetcher hermes image_picker_ios
    IQKeyboardManager IQKeyboardManagerSwift Kingfisher leveldb Lottie
    MBProgressHUD nanopb OneSignal OneSignalCore OneSignalExtension
    OneSignalOutcomes OpenSSL OrderedSet package_info package_info_plus
    path_provider path_provider_ios Promises Protobuf Reachability RealmSwift
    RxCocoa RxRelay RxSwift SDWebImage share_plus shared_preferences_ios
    SnapKit sqflite Starscream SVProgressHUD SwiftyGif SwiftyJSON Toast
    UnityFramework url_launcher url_launcher_ios video_player_avfoundation
    wakelock webview_flutter_wkwebview
    """.split()
)

Linker = Callable[[Path], list[str]]
Signer = Callable[[Path], dict]


def otool_linker(binary: Path) -> list[str]:
    """Linked libraries of [binary] via otool -L (macOS only)."""
    out = subprocess.run(
        ["otool", "-L", str(binary)], capture_output=True, text=True, check=False
    ).stdout
    return [line.strip().split(" ")[0] for line in out.splitlines()[1:]]


def codesign_signer(bundle: Path) -> dict:
    """Signature state of [bundle] via codesign (macOS only).

    state: "valid", "unsigned" or "invalid"; signer: Authority chain
    (empty for ad-hoc signatures); team: TeamIdentifier or None.
    """
    shown = subprocess.run(
        ["codesign", "-d", "--verbose=2", str(bundle)],
        capture_output=True, text=True, check=False,
    )
    text = shown.stdout + shown.stderr
    if "not signed at all" in text:
        return {"state": "unsigned", "signer": [], "team": None, "detail": ""}
    lines = text.splitlines()
    # The linker signs every Mach-O ad hoc ("linker-signed") when the build
    # itself does not sign; that seal covers no resources and is no
    # signature of a vendor, so it counts as unsigned.
    if any("linker-signed" in line for line in lines if line.startswith("CodeDirectory")):
        return {"state": "unsigned", "signer": [], "team": None,
                "detail": "linker-signed ad hoc"}
    authority = [line.split("=", 1)[1].strip() for line in lines
                 if line.startswith("Authority=")]
    team = next((line.split("=", 1)[1].strip() for line in lines
                 if line.startswith("TeamIdentifier=")), None)
    if team == "not set":
        team = None
    verify = subprocess.run(
        ["codesign", "--verify", "--strict", "--verbose=2", str(bundle)],
        capture_output=True, text=True, check=False,
    )
    detail = (verify.stderr or verify.stdout).strip()
    state = "valid" if verify.returncode == 0 else "invalid"
    return {"state": state, "signer": authority, "team": team, "detail": detail}


def signer_text(sig: dict | None) -> str:
    """Signature column of the report."""
    if sig is None:
        return "not checked"
    if sig["state"] == "unsigned":
        return "unsigned"
    who = sig["signer"][0] if sig["signer"] else "ad-hoc"
    team = f" ({sig['team']})" if sig["team"] else ""
    return f"{sig['state']}: {who}{team}"


def is_macos_bundle(app: Path) -> bool:
    return (app / "Contents" / "Info.plist").is_file()


def contents(app: Path) -> Path:
    return app / "Contents" if is_macos_bundle(app) else app


def read_info(bundle: Path) -> dict:
    for p in (bundle / "Contents" / "Info.plist", bundle / "Info.plist",
              bundle / "Resources" / "Info.plist",
              bundle / "Versions" / "A" / "Resources" / "Info.plist"):
        if p.is_file():
            try:
                with p.open("rb") as f:
                    return plistlib.load(f)
            except (plistlib.InvalidFileException, ValueError, OSError):
                return {}
    return {}


def executable(bundle: Path) -> Path | None:
    name = read_info(bundle).get("CFBundleExecutable") or bundle.stem
    for p in (bundle / "Contents" / "MacOS" / name, bundle / name,
              bundle / "Versions" / "A" / name):
        if p.is_file():
            return p
    return None


def parse_manifest(path: Path) -> dict:
    """Summary of one manifest; key "error" when it is not a property list."""
    try:
        with path.open("rb") as f:
            data = plistlib.load(f)
    except (plistlib.InvalidFileException, ValueError, OSError) as e:
        return {"path": str(path), "error": str(e) or type(e).__name__}
    if not isinstance(data, dict):
        return {"path": str(path), "error": "root is not a dictionary"}
    apis = sorted(
        str(e.get("NSPrivacyAccessedAPIType", "")).removeprefix(
            "NSPrivacyAccessedAPICategory")
        for e in data.get("NSPrivacyAccessedAPITypes") or []
        if isinstance(e, dict)
    )
    collected = sorted(
        str(e.get("NSPrivacyCollectedDataType", "")).removeprefix(
            "NSPrivacyCollectedDataType")
        for e in data.get("NSPrivacyCollectedDataTypes") or []
        if isinstance(e, dict)
    )
    return {
        "path": str(path),
        "tracking": bool(data.get("NSPrivacyTracking", False)),
        "apis": apis,
        "collected": collected,
    }


def manifests_in(root: Path) -> list[Path]:
    return sorted(root.rglob(MANIFEST)) if root.is_dir() else []


def code_bundles(app: Path) -> list[tuple[str, str, Path]]:
    """(kind, name, path) of the app, its extensions and its frameworks."""
    c = contents(app)
    result = [("app", app.stem, app)]
    result += [("extension", p.stem, p) for p in sorted((c / "PlugIns").glob("*.appex"))]
    result += [("framework", p.stem, p) for p in sorted((c / "Frameworks").glob("*.framework"))]
    return result


def resource_bundles(app: Path) -> list[Path]:
    """Resource bundles of Swift packages and CocoaPods in the app."""
    c = contents(app)
    found = list(c.glob("*.bundle")) + list((c / "Resources").glob("*.bundle"))
    return sorted(set(found))


def own_manifests(kind: str, bundle: Path, app: Path) -> list[Path]:
    if kind != "app":
        return manifests_in(bundle)
    c = contents(app)
    top = [c / MANIFEST, c / "Resources" / MANIFEST]
    return [p for p in top if p.is_file()]


def build_report(app: Path, linker: Linker | None,
                 signer: Signer | None = None) -> dict:
    bundles = []
    claimed: set[Path] = set()
    res = resource_bundles(app)
    for kind, name, path in code_bundles(app):
        paths = own_manifests(kind, path, app)
        # Resource bundles named after the framework (SPM: <Package>_<Target>.bundle).
        if kind == "framework":
            key = name.lower()
            for rb in res:
                if rb.stem.lower() == key or rb.stem.lower().startswith(key + "_"):
                    paths += manifests_in(rb)
                    claimed.add(rb)
        bundles.append({
            "kind": kind,
            "name": name,
            "apple_list": kind == "framework" and name in APPLE_SDK_LIST,
            "manifests": [parse_manifest(p) for p in paths],
            "signature": signer(path) if signer and kind == "framework" else None,
        })
    for rb in res:
        if rb not in claimed:
            ms = manifests_in(rb)
            if ms:
                bundles.append({"kind": "resource bundle", "name": rb.stem,
                                "apple_list": rb.stem in APPLE_SDK_LIST,
                                "manifests": [parse_manifest(p) for p in ms]})

    info = read_info(app)
    bluetooth = {"checked": linker is not None, "linked_by": [],
                 "usage_description": bool(info.get("NSBluetoothAlwaysUsageDescription"))}
    if linker is not None:
        for kind, name, path in code_bundles(app):
            exe = executable(path)
            if exe and any("CoreBluetooth" in lib for lib in linker(exe)):
                bluetooth["linked_by"].append(name)
    return {"app": app.name, "bundles": bundles, "bluetooth": bluetooth}


def findings(report: dict) -> list[str]:
    out = []
    for b in report["bundles"]:
        for m in b["manifests"]:
            if "error" in m:
                out.append(f"{b['name']}: malformed manifest {m['path']}: {m['error']}")
        if b["kind"] in ("app", "extension") and not b["manifests"]:
            out.append(f"{b['name']} ({b['kind']}): no {MANIFEST}")
        if b["apple_list"] and not b["manifests"]:
            out.append(f"{b['name']}: on Apple's SDK list but no {MANIFEST}")
        sig = b.get("signature")
        if sig and sig["state"] == "invalid":
            out.append(f"{b['name']}: code signature does not verify: {sig['detail']}")
    bt = report["bluetooth"]
    if bt["linked_by"] and not bt["usage_description"]:
        out.append("CoreBluetooth linked by " + ", ".join(bt["linked_by"])
                   + " but NSBluetoothAlwaysUsageDescription is missing")
    return out


def markdown(report: dict, problems: list[str]) -> str:
    lines = [f"# Privacy report: {report['app']}", "",
             "| Bundle | Kind | Apple SDK list | Manifest | Tracking | Required-reason APIs | Collected data | Signature |",
             "|---|---|---|---|---|---|---|---|"]
    for b in report["bundles"]:
        ms = [m for m in b["manifests"] if "error" not in m]
        lines.append("| {} | {} | {} | {} | {} | {} | {} | {} |".format(
            b["name"], b["kind"], "yes" if b["apple_list"] else "no",
            len(b["manifests"]) or "none",
            "yes" if any(m["tracking"] for m in ms) else "no",
            ", ".join(sorted({a for m in ms for a in m["apis"]})) or "-",
            ", ".join(sorted({d for m in ms for d in m["collected"]})) or "-",
            signer_text(b.get("signature")) if b["kind"] == "framework" else "-",
        ))
    bt = report["bluetooth"]
    lines += ["", "CoreBluetooth: " + (
        ("linked by " + ", ".join(bt["linked_by"])) if bt["linked_by"]
        else ("not linked" if bt["checked"] else "not checked (no otool)"))
        + f"; NSBluetoothAlwaysUsageDescription {'set' if bt['usage_description'] else 'not set'}"]
    lines += ["", "Result: " + ("ok" if not problems else "FAILED")]
    lines += [f"- {p}" for p in problems]
    return "\n".join(lines) + "\n"


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    ap.add_argument("app", type=Path)
    ap.add_argument("--out", type=Path, required=True)
    a = ap.parse_args(argv)
    if not a.app.is_dir():
        print(f"bundle not found: {a.app}", file=sys.stderr)
        return 1
    linker = otool_linker if shutil.which("otool") else None
    signer = codesign_signer if shutil.which("codesign") else None
    report = build_report(a.app, linker, signer)
    problems = findings(report)
    a.out.mkdir(parents=True, exist_ok=True)
    stem = a.app.stem.lower()
    (a.out / f"privacy-report-{stem}.json").write_text(
        json.dumps({**report, "findings": problems}, indent=2), encoding="utf-8")
    md = markdown(report, problems)
    (a.out / f"privacy-report-{stem}.md").write_text(md, encoding="utf-8")
    print(md)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
