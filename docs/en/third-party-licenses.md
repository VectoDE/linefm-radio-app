# Licences of third-party components (libmpv, FFmpeg and others)

German original: [THIRD-PARTY-LICENSES.md](../THIRD-PARTY-LICENSES.md).

LINEFM Radio itself is "All rights reserved". The app does contain third-party components with their own licences. This page lists which ones apply on Linux and Windows and what the operator has to do. It is a technical pre-check and not legal advice.

## Why this matters

Windows and Linux play audio through `just_audio_media_kit` and `media_kit`. These use **libmpv**, and libmpv uses **FFmpeg** for decoding. Both are free software with copyleft rules:

- LGPL (for example FFmpeg in the default build, libplacebo): the library may be part of proprietary software if it stays replaceable (dynamically linked), the licence text is included and the source of the library is named.
- GPL (mpv and FFmpeg once GPL parts are enabled): if a program ships together with a GPL library and counts as one work, the whole program would have to be under the GPL. For a proprietary app this would be a problem.

Whether a dynamically loaded GPL library turns the app into a "work under the GPL" is disputed in law. The safe route is to ship only LGPL builds.

## Status per platform

| Platform | Source of libmpv and FFmpeg | Licence as of the review | Open |
|---|---|---|---|
| Linux (Flatpak) | built in the manifest `packaging/flathub/flatpak-flutter.yml`: mpv 0.42.0, FFmpeg 8.0, libass, libplacebo | **LGPL**: mpv with `-Dgpl=false` (LGPL 2.1 or later), FFmpeg without `--enable-gpl` and without `--enable-version3` (LGPL 2.1 or later), libass ISC, libplacebo LGPL 2.1 or later. Checked in the manifest on 2026-11-27 | Build and playback with these options not yet tested on Linux |
| Linux (Snap) | built inside the Snap itself (`packaging/snap/snapcraft.yaml`, parts `ffmpeg`, `libplacebo`, `mpv`): mpv 0.42.0, FFmpeg 8.0, libplacebo v7.387.0, same sources and checksums as in the Flatpak. libass from Ubuntu (`libass9`). The GPL packages `libmpv2` and `libmpv-dev` from Ubuntu are no longer used | **LGPL**: mpv with `-Dgpl=false` (LGPL 2.1 or later), FFmpeg with `--disable-gpl --disable-nonfree --enable-version3` (LGPL 3 or later), libass ISC. Proof only in CI: `store-snap.yml` unpacks the finished Snap and checks the embedded build configuration with `tool/check_native_lgpl.py`. The job fails on any GPL part | The Snap build has never run (no Linux build, no store account). Only the first green run confirms build, playback and the LGPL check |
| Linux (tarball) | the user's system libmpv | the user's responsibility, we do not ship it | name it as a prerequisite in the guide |
| Windows | prebuilt `libmpv-2.dll` of the media-kit project (audio build of 2023-09-24, archive `mpv-dev-x86_64-20230924-git-652a1dd.7z`), loaded by the package `media_kit_libs_windows_audio` 1.0.9 | **LGPL**: mpv built with `-Dgpl=false` (LGPL 2.1 or later), FFmpeg with `--disable-gpl --disable-nonfree --enable-version3` (LGPL 3 or later). Together, LGPL 3 applies in practice. Evidence: see the section "Windows: libmpv check" | Include licence texts and source notice in the installer. Have a lawyer confirm |
| Android, iOS, macOS, web | use the platform players (ExoPlayer, AVPlayer, HTML audio) | not affected | none |

## Windows: libmpv check

As of 2026-11-27. Not legal advice. Have a lawyer confirm the result.

**Where the file comes from.** The package `media_kit_libs_windows_audio` (version 1.0.9 according to `pubspec.lock`, itself MIT-licensed) downloads a prebuilt archive during the Windows build and checks its MD5 sum. From the package's `windows/CMakeLists.txt`:

- Archive: `mpv-dev-x86_64-20230924-git-652a1dd.7z`
- Address: <https://github.com/media-kit/libmpv-win32-audio-build/releases/download/2023-09-24/mpv-dev-x86_64-20230924-git-652a1dd.7z>
- MD5 of the archive: `cd738e16e2a19626d7cfa48801524f8c`
- Release page: <https://github.com/media-kit/libmpv-win32-audio-build/releases/tag/2023-09-24>, built from mpv commit [652a1dd](https://github.com/mpv-player/mpv/commit/652a1dd90711839acdccc08004056d25514ef2d8) (mpv v0.36.0-403)

The build repository `media-kit/libmpv-win32-audio-build` (derived from `zhongfly/mpv-winbuild`) has no licence statement of its own. Its package files on the main branch are not reliable, because they changed after the build. That is why the file itself counts.

**What is inside the DLL.** The build configuration is embedded as text in every mpv and FFmpeg library. Read from the `build/windows/x64/libmpv/libmpv-2.dll` created by the local Windows build (14.8 MB, MD5 `4eda7466f01800ef8a35ea6587a2fa96`):

- mpv: `Configuration: -Dgpl=false -Db_lto=true -Db_ndebug=true -Dlibmpv=true ... -Dlua=disabled -Djavascript=enabled -Dlibarchive=enabled -Dlcms2=enabled -Dopenal=enabled -Dgl=disabled ...`, version `mpv v0.36.0-403-g652a1dd907`
- FFmpeg: `--disable-gpl --disable-nonfree --enable-version3 --enable-static --disable-shared ...`
- FFmpeg reports for all sub-libraries: `libavcodec license: LGPL version 3 or later` (likewise libavfilter, libavformat, libavutil, libswresample, libswscale)

You can verify this with Python, no extra tools needed:

```sh
python -I -c "import re,sys; b=open(sys.argv[1],'rb').read(); [print(m.group().decode()[:200]) for m in re.finditer(rb'(Configuration: -D[ -~]{20,}|lib[a-z]+ license: [ -~]+|--disable-gpl[ -~]{0,60})', b)]" build/windows/x64/libmpv/libmpv-2.dll
```

**What it means.** With `-Dgpl=false`, mpv is under the LGPL 2.1 or later (see [mpv: Copyright](https://github.com/mpv-player/mpv/blob/master/Copyright)). FFmpeg with `--enable-version3` and without `--enable-gpl` is under the LGPL 3 or later (see [FFmpeg: License and Legal Considerations](https://ffmpeg.org/legal.html)). Because FFmpeg is statically linked into the same DLL, the LGPL 3 applies to the DLL as a whole. Also statically included are zlib, libpng, libjpeg-turbo, libarchive, lcms2, OpenAL Soft (LGPL 2 or later) and mujs (ISC), among others. None of them is GPL.

**Duties under LGPL 3** (short version, a lawyer confirms): include the LGPL 3 and GPL 3 texts, give a notice naming the library and its source (the address above plus the mpv and FFmpeg source code), ship the DLL as a separate, replaceable file (it is), and do not prohibit reverse engineering for debugging the library in the terms of use. The lawyer checks the last point against the repository's `LICENSE`.

**On every update** of `media_kit_libs_windows_audio`, compare the address and MD5 in its `CMakeLists.txt` and read out the embedded configuration again.

## What to do

- [ ] **Flatpak:** `-Dgpl=false` is set in the manifest, FFmpeg without GPL (checked 2026-11-27). Test build in CI: `flatpak-check.yml` builds the Flatpak on every change proposal to the manifest with the local Linux bundle, checks libmpv/FFmpeg with `tool/check_native_lgpl.py` and the files under `/app/share/licenses/de.linefm.app/`. Open: first green run and a playback test of laut.fm streams (MP3/AAC/Ogg).
- [x] **Windows:** licence of the shipped `libmpv-2.dll` checked (2026-11-27): LGPL build, no GPL part enabled. Evidence in the section "Windows: libmpv check". Still open: including the licence texts (item below) and the lawyer's confirmation.
- [ ] **Snap:** switched to self-built LGPL libraries (2026-11-27), CI check `tool/check_native_lgpl.py` in the job `store-snap.yml`. Open: first Snap build in CI and a playback test. The earlier release block because of the GPL packages from Ubuntu lapses once this run is green.
- [x] **Include licence texts:** LGPL 3, GPL 3 and the source notice `NATIVE-LIBRARIES.txt` are in `assets/licenses/`. They are part of every build (Flutter assets), on Windows they are also installed to `licenses/` next to the EXE (`windows/CMakeLists.txt`) and packed by the installer (`installer/windows/build.ps1`). In the Flatpak they are also under `/app/share/licenses/de.linefm.app/`. The test `test/tool/native_licenses_files_test.dart` checks this in CI. The lawyer checks the wording of the source code offer in `NATIVE-LIBRARIES.txt`.
- [ ] **Replaceability:** the libraries stay as separate files (`.so`, `.dll`) and are not linked into the executable. This lets a user replace them. Mention it briefly in the documentation.
- [x] **In the app:** on Windows and Linux the licence page lists libmpv, FFmpeg, libass and libplacebo with licence and source, plus the full texts of LGPL 3, GPL 3 and the source notice (`lib/ui/theme/native_licenses.dart`). The entries apply to Windows, Flatpak and Snap.

## Other components

- Google Cast SDK (Android, through `flutter_chrome_cast`): the SDK is part of Google Play services and has its own terms of use. According to Google it sends usage data, see the privacy policy, section 7. Known problem upstream: on Android the plugin may initialise the SDK when the app exits, even without Cast use (details in [DEVELOPMENT.md](development.md), section Google Cast).
- Fonts: Poppins is under the Open Font License, Syncopate under Apache 2.0. Both licence texts are in the app (`assets/fonts/`). The app contains Poppins as a subset without Devanagari, created with `tool/subset_fonts.py` from the unchanged originals in `tool/fonts/source/`. The OFL allows modified versions under the same licence, and Poppins has no reserved font name.
- Fallback fonts of the web version (Noto families such as Noto Color Emoji, Noto Sans, Noto Sans Symbols, Noto Sans SC/TC/HK/JP/KR, and Roboto): SIL Open Font License 1.1. The source is Google Fonts (`fonts.gstatic.com`), but the files sit on our own server under `assets/fonts/fallback/`. The browser loads them only if a text contains characters that Poppins and Syncopate do not have. Which files these are and their SHA-256 checksums are listed in `tool/font_fallback.lock.json`. The OFL allows redistribution and self-hosting as long as the fonts are not sold on their own and the licence text is included. The tool places the OFL text with the copyright notices next to them as `assets/fonts/fallback/OFL.txt`.
- Flutter and Dart packages: mostly BSD, MIT and Apache 2.0. Flutter generates the full list during the build (file `assets/NOTICES` on the web).

This list is as of 2026-11-19. Check it again on every update of `media_kit_libs_*`, mpv or FFmpeg.
