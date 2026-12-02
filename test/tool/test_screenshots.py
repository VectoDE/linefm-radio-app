"""Tests for tool/screenshots/shots.py."""

import importlib.util
import json
import shutil
import struct
import tempfile
import unittest
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("shots", ROOT / "tool/screenshots/shots.py")
assert SPEC is not None and SPEC.loader is not None
shots = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(shots)


def png(width: int = 4, height: int = 8) -> bytes:
    def chunk(kind: bytes, data: bytes) -> bytes:
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    raw = b"".join(b"\x00" + b"\x00\x00\x00" * width for _ in range(height))
    return (
        shots.PNG_SIGNATURE
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw))
        + chunk(b"IEND", b"")
    )


class InventoryTest(unittest.TestCase):
    def setUp(self):
        self.inventory = shots.load_inventory()

    def test_every_platform_has_surfaces_with_states(self):
        for name, spec in self.inventory["platforms"].items():
            self.assertTrue(spec["surfaces"], name)
            for surface in spec["surfaces"]:
                self.assertTrue(surface["states"], f"{name}/{surface['id']}")

    def test_expected_names_are_unique_and_parse(self):
        names = shots.expected(self.inventory)
        self.assertEqual(len(names), len(set(names)))
        for name in names:
            self.assertIsNotNone(shots.parse(name), name)

    def test_all_requested_platforms_are_covered(self):
        platforms = set(self.inventory["platforms"])
        for needed in ("android", "ios", "windows", "macos", "linux", "web"):
            self.assertIn(needed, platforms)
        self.assertTrue(any(p.startswith("installer-") for p in platforms))

    def test_states_cover_empty_and_error(self):
        states = {s for spec in self.inventory["platforms"].values() for sf in spec["surfaces"] for s in sf["states"]}
        self.assertTrue({"empty", "loading", "error"} <= states)

    def test_curated_states_exist_in_the_surface(self):
        for spec in self.inventory["platforms"].values():
            for surface in spec["surfaces"]:
                if "curated" in surface:
                    self.assertIn(surface["curated"], surface["states"])

    def test_both_themes_and_languages_are_expected_by_default(self):
        names = shots.expected(self.inventory)
        for theme in ("light", "dark"):
            self.assertTrue(any(f"__{theme}__" in n for n in names))
        for lang in ("de", "en"):
            self.assertTrue(any(n.endswith(f"__{lang}.png") for n in names))


class ParseTest(unittest.TestCase):
    def test_parse(self):
        entry = shots.parse("android/player__default__dark__de.png")
        self.assertEqual(entry["surface"], "player")
        self.assertEqual(entry["theme"], "dark")

    def test_rejects_other_names(self):
        for name in ("a.png", "a/b.png", "a/b__c__d.png", "a/b__c__d__e.jpg", "a/x/b__c__d__e.png"):
            self.assertIsNone(shots.parse(name), name)


class TreeTest(unittest.TestCase):
    def make(self, tmp: Path, rels: list[str]) -> None:
        for rel in rels:
            path = tmp / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(png())

    def test_scan_ignores_non_png_and_odd_names(self):
        with tempfile.TemporaryDirectory() as t:
            tmp = Path(t)
            self.make(tmp, ["web/start-shell__default__dark__de.png", "web/odd.png"])
            (tmp / "web" / "fake__default__dark__de.png").write_bytes(b"not a png")
            found = shots.scan(tmp)
            self.assertEqual([e["path"] for e in found], ["web/start-shell__default__dark__de.png"])
            self.assertEqual((found[0]["width"], found[0]["height"]), (4, 8))

    def test_coverage_counts_and_reports_unexpected(self):
        inventory = shots.load_inventory()
        with tempfile.TemporaryDirectory() as t:
            tmp = Path(t)
            self.make(tmp, ["web/start-shell__default__dark__de.png", "web/extra__default__dark__de.png"])
            report = shots.coverage(inventory, tmp)
            self.assertEqual(report["found"], 1)
            self.assertEqual(report["platforms"]["web"]["found"], 1)
            self.assertEqual(report["unexpected"], ["web/extra__default__dark__de.png"])
            self.assertIn("1 of", shots.coverage_markdown(report))

    def test_gallery_has_filters_images_alt_and_dimensions(self):
        inventory = shots.load_inventory()
        with tempfile.TemporaryDirectory() as t:
            tmp = Path(t)
            self.make(tmp, ["web/start-shell__default__dark__de.png", "android/player__error__light__en.png"])
            self.assertEqual(shots.write_gallery(tmp, inventory), 2)
            page = (tmp / "index.html").read_text(encoding="utf-8")
            for key in ("platform", "lang", "theme", "state"):
                self.assertIn(f'id="f-{key}"', page)
            self.assertIn('data-platform="android"', page)
            self.assertIn('alt="Android phone: player, error, light theme, language en"', page)
            self.assertIn('width="4" height="8"', page)
            self.assertNotIn("<script>", page)  # no inline script, works under a strict CSP
            self.assertTrue((tmp / "gallery.js").is_file() and (tmp / "gallery.css").is_file())
            manifest = json.loads((tmp / "manifest.json").read_text(encoding="utf-8"))
            self.assertEqual(len(manifest), 2)

    def test_curate_replaces_the_target_and_copies_only_curated(self):
        inventory = shots.load_inventory()
        with tempfile.TemporaryDirectory() as t:
            tmp = Path(t)
            root, out = tmp / "all", tmp / "curated"
            self.make(root, ["android/stations__default__dark__de.png", "android/history__default__dark__de.png"])
            out.mkdir()
            (out / "old.png").write_bytes(png())
            names = shots.curate(root, out, inventory)
            self.assertEqual(names, ["android-stations-dark-de.png"])
            self.assertEqual(sorted(p.name for p in out.iterdir()), ["android-stations-dark-de.png"])


class StoreFormatsTest(unittest.TestCase):
    def test_formats_reference_known_platforms_with_curated_captures(self):
        inventory = shots.load_inventory()
        formats = json.loads((ROOT / "tool/screenshots/store_formats.json").read_text(encoding="utf-8"))["formats"]
        curated_platforms = {shots.parse(p)["platform"] for p in shots.curated(inventory)}
        ids = [f["id"] for f in formats]
        self.assertEqual(len(ids), len(set(ids)))
        for fmt in formats:
            self.assertIn(fmt["source"], inventory["platforms"], fmt["id"])
            self.assertIn(fmt["source"], curated_platforms, fmt["id"])
            if fmt.get("mode") == "window":
                win = fmt["window"]
                # Flathub: window of at most 1000x700 (2000x1400 on HiDPI).
                self.assertLessEqual(win["width"] * win["scale"], 2000, fmt["id"])
                self.assertLessEqual(win["height"] * win["scale"], 1400, fmt["id"])
            else:
                self.assertTrue(fmt.get("mode") == "copy" or fmt["width"] > 0)

    @unittest.skipUnless(shutil.which("magick") or shutil.which("convert"), "ImageMagick missing")
    def test_window_frame_adds_only_the_shadow_margin(self):
        spec = importlib.util.spec_from_file_location("store_formats", ROOT / "tool/screenshots/store_formats.py")
        assert spec is not None and spec.loader is not None
        store = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(store)
        with tempfile.TemporaryDirectory() as t:
            tmp = Path(t)
            source = tmp / "in.png"
            source.write_bytes(png(400, 300))
            target = tmp / "out.png"
            store.frame_window(store.magick(), source, target, 1000, 700, "light", "LINEFM Radio")
            width, height = shots.png_size(target)
            self.assertEqual((width, height), (1000 + 2 * 40, 700 + 2 * 40))

    @unittest.skipUnless(shutil.which("magick") or shutil.which("convert"), "ImageMagick missing")
    def test_render_fits_to_the_exact_size(self):
        spec = importlib.util.spec_from_file_location("store_formats", ROOT / "tool/screenshots/store_formats.py")
        assert spec is not None and spec.loader is not None
        store = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(store)
        with tempfile.TemporaryDirectory() as t:
            tmp = Path(t)
            source = tmp / "in.png"
            source.write_bytes(png(40, 20))
            target = tmp / "out.png"
            store.render(store.magick(), source, target, 100, 200)
            self.assertEqual(shots.png_size(target), (100, 200))


class InstallerMappingTest(unittest.TestCase):
    def setUp(self):
        spec = importlib.util.spec_from_file_location("map_installer", ROOT / "tool/screenshots/map_installer.py")
        assert spec is not None and spec.loader is not None
        self.mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(self.mod)

    def test_windows_has_no_prefix(self):
        self.assertEqual(
            self.mod.map_name("01-willkommen-de-dark.png"),
            "installer-windows/welcome__default__dark__de.png",
        )

    def test_macos_and_linux_prefix_and_error_state(self):
        self.assertEqual(
            self.mod.map_name("macos-07-fehler-en-light.png"),
            "installer-macos/finish__error__light__en.png",
        )
        self.assertEqual(
            self.mod.map_name("linux-09-deinstallieren-de-dark.png"),
            "installer-linux/uninstall__default__dark__de.png",
        )

    def test_unknown_names_are_skipped(self):
        self.assertIsNone(self.mod.map_name("notes.png"))
        self.assertIsNone(self.mod.map_name("99-x-de-dark.png"))

    def test_every_mapped_target_is_in_the_inventory(self):
        inventory = set(shots.expected(shots.load_inventory()))
        for prefix in ("", "macos-", "linux-"):
            for page in self.mod.PAGES:
                for lang in ("de", "en"):
                    for mode in ("dark", "light"):
                        target = self.mod.map_name(f"{prefix}{page}-{lang}-{mode}.png")
                        self.assertIn(target, inventory, target)


if __name__ == "__main__":
    unittest.main()
