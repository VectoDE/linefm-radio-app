# Build and run

German original: [BUILD-AND-RUN.md](../BUILD-AND-RUN.md).

This guide shows you how to build, open and use LINEFM Radio yourself, without asking the developer. There are two ways. Part A lets GitHub build the app, and you only download it. Part B builds on your own computer. Part C is a script that does Part B with one command.

The information is current as of 21 Nov 2026. Where something was not replayed this way, it says "not verified".

Unfamiliar words (workflow, branch, secret and others) are explained in the glossary table at the start of the [setup guide](setup-guide.md). The workflows "SonarCloud" and "Snyk" in the Actions list only check the code and are irrelevant for building. They skip themselves as long as the repository owner has not created accounts for them (step 12.6 in the setup guide).

## Where do I go for my goal?

| I want to ... | Go to |
|---|---|
| try the app without installing anything | [A1 to A3](#a1-start-the-build-on-github) |
| start the Windows app | [A5 Windows](#windows) |
| get the app onto an Android phone | [A5 Android](#android) |
| look at the web version on my computer | [A5 Web](#web) and [B6](#b6-build-and-view-the-web-version) |
| build everything on my own computer | [Part B](#part-b-build-locally-yourself) |
| do that with a single command | [Part C](#part-c-start-scripts) |
| know what to do when something fails | [If something goes wrong](#if-something-goes-wrong) |
| get a verified version to distribute | [A4 Release](#a4-using-a-release) |

## Part A: Let GitHub build it, no installation

You only need a browser and a GitHub account that is allowed to work in the repository. If you do not see the "Run workflow" button in A1, you lack write access. In that case, ask the developer to invite you as a collaborator (the step is in the [setup guide](setup-guide.md)).

### A1 Start the build on GitHub

1. Open <https://github.com/VectoDE/linefm-radio-app> and sign in to GitHub.
2. Click the **Actions** tab at the top.
3. In the list on the left, click **Build**.
4. Click **Run workflow** on the right. A small window opens.
5. Leave `main` under **Use workflow from**.
6. At the switch **macOS- und iOS-Build einschliessen** (include macOS and iOS build), tick the box if you also want the Mac app and the iOS check. Without the tick, GitHub builds Android, Web, Windows and Linux.
7. Click the green **Run workflow** button.

A **run** is a single pass of an automatic process. You can tell it has started when, after a few seconds, a new entry with a yellow dot appears at the top of the list (after reloading the page). The dot turns green when everything is done and red when something went wrong.

How long it takes: the run of 21 Nov 2026 needed about 13 minutes. The longest part was Android, at a little over 13 minutes. The individual platforms run at the same time.

If the button is missing: you are not signed in, or you lack write access (see above).

### A2 Download the results

1. Wait until the run has a green check mark. Then click its title (**Build**).
2. Scroll to the very bottom of the page, to the **Artifacts** section.
3. Click the name you need (table below). The browser downloads a ZIP file.
4. Unpack this ZIP file. The actual files are inside.

Good to know:

- The files can only be downloaded by signed-in GitHub users. There is no public link to pass on.
- GitHub keeps them for **14 days** (`retention-days: 14` in `build.yml`). After that they are deleted and you start a new build.
- An artifact is always a ZIP file with the actual files inside, even if the file inside is itself a ZIP or an EXE.
- In a manual build, the version in the file names looks like this: `0.0.0-dev+1a2b3c4`. After the plus sign is the short ID of the commit (the name for a saved change state in the repository). Real version numbers exist only through releases (A4).

What is in which artifact, matched against the run of 21 Nov 2026 ([run 44909292173](https://github.com/VectoDE/linefm-radio-app/actions/runs/44909292173), branch `main`):

| Artifact | Contents (file names with an example version) | ZIP size in the run |
|---|---|---|
| `dist-android` | `linefm-radio-0.0.0-dev+1a2b3c4-android.apk` (to install), `...-android.aab` (for the Play Store only) | 110 MB |
| `dist-web` | `...-web.zip` (the web version), `...-web-hosting.zip` (server settings files, 14 KB) | 49 MB |
| `dist-windows` | `...-windows-x64.zip` (portable app), `...-windows-x64-setup.exe` (installer) | 42 MB |
| `dist-linux` | `...-linux-x64.tar.gz`, `...-linux-x64.deb`, `...-linux-x64.rpm`, `...-linux-x64.AppImage` (the app), `...-linux-x64-setup.AppImage` (installer) | 14 MB (state before deb, rpm and AppImage; larger since) |
| `dist-macos` | `...-macos.dmg` (only with the tick at macOS and iOS) | 29 MB |

State of this run: Android, Web, Windows, Linux and macOS were green. The iOS check was red. It is a compile check only and delivers no file (see A5, iOS). The error is being fixed in a separate change proposal; the fix sets iOS 16 as the minimum version. Whether it is green afterwards, you can see in the run list under Actions.

Windows MSIX: `build.yml` puts an MSIX file into the artifact (shown in [run 44953548872](https://github.com/VectoDE/linefm-radio-app/actions/runs/44953548872)). If it is missing, the step fails. Without a signature it cannot be installed (see below). Use the installer (`...-setup.exe`) or the ZIP.

### A3 The same on the command line

This is for people who can work with a terminal (a window where you type commands). Everything in A1 and A2 also works without a browser. You need the [GitHub CLI](https://cli.github.com/) (`gh`) and must sign in once with `gh auth login`.

```bash
gh workflow run build.yml --repo VectoDE/linefm-radio-app --ref main -f apple=true
gh run list --repo VectoDE/linefm-radio-app --workflow build.yml --limit 3
gh run watch --repo VectoDE/linefm-radio-app
gh run download <Lauf-Nummer> --repo VectoDE/linefm-radio-app
```

Replace `apple=true` with `apple=false` if you do not need a Mac build. `gh run watch` shows progress and asks which run you mean. `gh run download` creates a folder for each artifact (`dist-android`, `dist-web` and so on), with the files already unpacked inside. The run number (`<Lauf-Nummer>`) is in the run's address and in the output of `gh run list`.

### A4 Using a release

Every merge to `main` (a checked change is taken into the main line) automatically creates a release (`release.yml`). You do not set a tag for this. The process builds all platforms and puts the files, with checksums (`SHA256SUMS.txt`), cosign signatures (`*.sigstore.json`), provenance and SBOM (SPDX and CycloneDX), into a GitHub release. The release notes are generated from the titles of the merged change proposals. How to check release files for authenticity is described in [Release verification](release-verification.md).

The version number is in no file. `pubspec.yaml` carries only the placeholder `0.0.0-dev`. The process calculates it from the last release, the closed milestones and the open tickets:

| Trigger | Example |
| --- | --- |
| first release after the old tags `0.1.0-alpha.N` (or no release yet) | `0.1.0` |
| every further merge to `main` | `0.1.1`, `0.1.2` |
| a milestone titled `0.N` (or `v0.N`) is closed | `0.2.0`, at most `0.9.x` |
| only tickets labeled `nur-noch:linefm-studios` are open, version already `0.9.x` | `1.0.0-rc.1`, `1.0.0-rc.2` |
| only these tickets are open, version still below `0.9` | stays 0.x (next milestone or patch), a note in the summary |
| no ticket open any more, last version is a release candidate | `1.0.0` |

In 0.x there are no more suffixes such as `-alpha` or `-beta`. A release candidate never falls back, even if a ticket is reopened. After `1.0.0`, the next number follows the commit titles (`fix:` gives 1.0.1, `feat:` 1.1.0, `feat!:` first 2.0.0-beta.1; further runs count the beta up until nothing is open, then 2.0.0). The Android app shows the full version (for example `1.0.0-rc.1`), and the build number for the stores goes up with every run. A release without an Android upload key aborts instead of publishing an unsigned APK.

All 0.x versions and RC versions are GitHub pre-releases and go to no store. The updater of a 0.x installation also offers RC versions. Only from `1.0.0` do the store workflows upload to Google Play, Snap, Microsoft, Apple and Flathub, and the web version is updated where set up. The Windows installer (`setup.exe`), the MSIX package and the ZIP are part of every release already.

**Which file for which device.** Every release contains these files (`X.Y.Z` stands for the version). Each file has a cosign signature `<file>.sigstore.json`. All checksums are in `SHA256SUMS.txt` (itself signed as `SHA256SUMS.txt.sigstore.json`).

| Device | File | Route |
| --- | --- | --- |
| Windows | `linefm-radio-X.Y.Z-windows-x64-setup.exe` | Installer with its own interface, recommended |
| Windows | `linefm-radio-X.Y.Z-windows-x64.msix` | Package for the Microsoft Store, locally only with a trusted certificate |
| Windows | `linefm-radio-X.Y.Z-windows-x64.zip` | Unpack and start, no installation |
| macOS | `linefm-radio-X.Y.Z-macos-setup.dmg` | Installer with its own interface, also for all users |
| macOS | `linefm-radio-X.Y.Z-macos.dmg` | Drag the app into the Applications window, instructions in the DMG background |
| Linux | `linefm-radio-X.Y.Z-linux-x64-setup.AppImage` | Installer with its own interface |
| Linux | `linefm-radio-X.Y.Z-linux-x64.deb` | Debian, Ubuntu, Linux Mint |
| Linux | `linefm-radio-X.Y.Z-linux-x64.rpm` | Fedora, openSUSE, RHEL |
| Linux | `linefm-radio-X.Y.Z-linux-x64.AppImage` | Any distribution, no installation |
| Linux | `linefm-radio-X.Y.Z-linux-x64.tar.gz` | Archive to unpack |
| Android | `linefm-radio-X.Y.Z-android.apk` | Straight onto the phone (see A5); regularly through Google Play |
| Android | `linefm-radio-X.Y.Z-android.aab` | Only for upload to the Play Console |
| iOS | no file | Only through the App Store (see A5, iOS) |
| Web | `linefm-radio-X.Y.Z-web.zip`, `...-web-hosting.zip` | Put on a web server (see A5, Web) |
| all | `linefm-radio-X.Y.Z-sbom.spdx.json`, `...-sbom.cdx.json` | Bill of materials of the dependencies |

Flatpak (Flathub) and Snap come through their stores, not as a release file. The process aborts if one of the three installers or one of the Linux packages is missing.

A self-built app (A2) shows "Entwicklungsversion" (development version) under "About" instead of a number, with the short commit ID.

### A5 Open and use the results

#### Windows

There are two ways.

**Portable ZIP** (`...-windows-x64.zip`), no installation:

1. Unpack the ZIP into a folder, for example `C:\LINEFM`. Right-click the file, **Extract All**.
2. Open the folder and start `linefm_radio.exe` with a double-click.
3. Keep the folder contents together. The EXE runs only with the files next to it. Do not copy it away on its own.

**Installer** (`...-windows-x64-setup.exe`): see the next section.

How you know it works: the "LINEFM Radio" window opens with the station list.

#### Windows: using the installer

The installer has its own window in the look of the app, in German or English (depending on the Windows language) and light or dark (depending on the Windows setting). You can operate it entirely with the keyboard: Tab moves between fields, Enter presses the highlighted button, Esc asks whether you want to cancel. Screen readers such as Windows Narrator or NVDA read out steps, buttons and progress. This is checked automatically with Axe.Windows (Microsoft) and with tests of the screen reader labels. A test with a real screen reader is still outstanding.

1. Double-click `...-windows-x64-setup.exe`.
2. **Welcome**: shows the version, publisher (LineFM Studios), maker (Tim Hauke) and the space needed. If LINEFM Radio is already installed, this page says which version is updated to which. If a newer version is installed, you cannot continue (no accidental downgrade).
3. **License**: read the terms and tick "I accept".
4. **Options**:
   - **Just for me** (default, recommended): no administrator rights, target `%LOCALAPPDATA%\Programs\LINEFM Radio`.
   - **All users of this PC**: target `C:\Program Files\LINEFM Radio`. Windows asks for administrator rights (UAC) only when you click **Install**, never otherwise.
   - Target folder (selectable with **Browse …**), desktop shortcut, Start menu entry, autostart at sign-in.
   - For an update, scope and folder are fixed, and your previous options are preselected.
5. **Installation**: progress bar. If the app is still running, the setup asks whether it may close it. **Cancel** reverses all changes.
6. **Done**: leave "Start LINEFM Radio now" ticked or untick it, then click **Finish**.

What the installer sets up: an entry under **Settings > Apps > Installed apps**, the shortcuts, the link scheme `linefm://` (links such as `linefm://play?station=...` open the app) and the app path (start through **Win+R** with `linefm_radio`). Settings, favorites and alarms are stored apart from the program files and survive every update.

**Uninstall**: **Settings > Apps > Installed apps > LINEFM Radio > Uninstall**. A window in the same look opens. There you decide whether settings, favorites and alarms are deleted too. Without the tick, they stay for a later installation.

**For admins (silent installation)**, for example for software distribution:

```powershell
# Nur für den angemeldeten Benutzer, ohne Fenster
.\linefm-radio-X.Y.Z-windows-x64-setup.exe /S
# Für alle Benutzer (Administrator-Konsole), ohne Desktop-Verknüpfung, mit Protokoll
.\linefm-radio-X.Y.Z-windows-x64-setup.exe /S /ALLUSERS /DESKTOPSHORTCUT=0 /LOG="C:\Temp\linefm-setup.log"
# Still deinstallieren (steht auch in der Registry als QuietUninstallString)
& "$env:LOCALAPPDATA\Programs\LINEFM Radio\uninstall.exe" /S
```

All parameters and exit codes are in [packaging/windows/README.md](../../packaging/windows/README.md). `setup.exe /?` shows them as well. (The comments in the code block above, in German, mean: for the signed-in user only, without a window; for all users, from an administrator console, without a desktop shortcut, with a log; uninstall silently, also stored in the registry as `QuietUninstallString`.)

Windows warning "Windows protected your PC" (SmartScreen): the files are not signed with a certificate as long as none is set up. Click **More info** and then **Run anyway**. When downloading from GitHub, this is normal.

MSIX: an MSIX file can only be installed if it is signed and Windows trusts the certificate. Windows rejects an unsigned MSIX. That is why it exists here only in connection with the Microsoft Store (see [packaging/windows/README.md](../../packaging/windows/README.md)). For you, the ZIP and the installer count.

#### macOS and Linux: using the installer

On the Mac and on Linux there is the same installer as on Windows: the same window, the same steps (Welcome, License, Options, Installation, Done), the same texts. An option is named differently only where the system differs. On all three systems the window has the same custom title bar in the LINEFM design: minimize and close on the right, move by dragging the bar, operable with keyboard and screen reader. There is no system title bar.

During installation, update and uninstall, the setup shows the real progress in percent, the elapsed time and, once it can be estimated, the remaining time. 100 % appears only when everything is really done.

**macOS** (`...-macos-setup.dmg`):

1. Open the DMG and double-click **LINEFM Radio Setup**. Without an Apple developer account, the installer is not notarized. In that case, right-click **LINEFM Radio Setup** once and choose **Open**.
2. **Options**:
   - **All users of this Mac**: target `/Applications/LINEFM Radio.app`. macOS asks once for an administrator's password.
   - **Just for me**: target `~/Applications/LINEFM Radio.app`, no password.
   - **Alias on the desktop**, **Keep in the Dock**, **Start automatically at login** (login item).
3. **Uninstall**: with **Just for me**, open `~/Library/Application Support/LINEFM Radio Setup/Uninstall LINEFM Radio.app`. With **All users**, open `/Library/Application Support/LINEFM Radio Setup/Uninstall LINEFM Radio.app` (asks for the administrator password again). The same window as on Windows appears, with the choice of whether to delete settings, favorites and alarms as well.

**Linux** (`...-linux-x64-setup.AppImage`):

1. Make the file executable and start it: `chmod +x linefm-radio-X.Y.Z-linux-x64-setup.AppImage && ./linefm-radio-X.Y.Z-linux-x64-setup.AppImage`. If FUSE is missing, put `APPIMAGE_EXTRACT_AND_RUN=1` in front.
2. **Options**:
   - **Just for me** (no root rights): target `~/.local/share/linefm-radio`, autostart through `~/.config/autostart`.
   - **All users**: target `/opt/linefm-radio`, plus an entry in `/usr/share/applications`, icons in `/usr/share/icons/hicolor`, the command `linefm-radio` (`/usr/local/bin`) and, if you want, autostart for everyone (`/etc/xdg/autostart`). The system asks for the administrator password through polkit (pkexec). If no polkit agent is running, the setup aborts with a clear message and changes nothing.
   - You can choose **Shortcut on the desktop**, **Entry in the app menu** and **Start automatically at login**. Afterwards, links such as `linefm://play` open the app.
3. **Uninstall**: right-click LINEFM Radio in the app menu and choose **Uninstall LINEFM Radio**. Alternatively, with **Just for me** start `~/.local/share/linefm-radio-setup/uninstaller/linefm_setup`, and with **All users** start `/var/lib/linefm-radio-setup/uninstaller/linefm_setup`.

On both systems, the setup checks the SHA-256 of the bundled app before copying, prevents a downgrade to an older version, and reverses everything on **Cancel**. With **All users**, only a small helper part runs with administrator rights. It writes only to fixed system folders, checks the SHA-256 there once more and follows no symbolic links. The `.tar.gz` (Linux) and the app DMG (macOS) still exist for everyone who wants to unpack without an installer. Structure and security: [installer/ui/README.md](../../installer/ui/README.md).

#### Android

1. Download `dist-android` and unpack it on your computer. Copy the file `...-android.apk` to the phone (USB cable, cloud folder, or an email to yourself).
2. On the phone, tap the APK file.
3. Android asks whether this source may install apps. Tap **Settings** and turn on **Allow from this source** (the name depends on the manufacturer, often "Install unknown apps").
4. Go back and tap **Install**.

How you know it works: the app "LINEFM Radio" appears in the app list.

The file `...-android.aab` is an app bundle. It is meant only for the Play Store and cannot be installed on a phone. Releases always carry the signature of the upload key. Only test builds from change proposals are unsigned, and they install anyway.

#### Web

1. Unpack `dist-web`, and inside it `...-web.zip`, into a folder, for example `C:\LINEFM-web`.
2. You must load the page through a small server. A double-click on `index.html` does **not** work, because the browser then blocks the program files.
3. Open a terminal in the folder (a window where you type commands): go into the folder in Explorer, type `powershell` in the address bar, press Enter. Start the server there, assuming Python 3:

```powershell
python -m http.server 8090 --bind 127.0.0.1
```

4. Open <http://localhost:8090> in the browser. You can stop the server with Ctrl+C.

Note: the files from the artifact are built for the address `https://app.linefm.de`. Whether the page is fully usable under `localhost` this way was not verified. The build with a local address in B6 is the verified way. For real hosting on a server, see [Hosting overview](hosting-overview.md). The server settings files for this are in `...-web-hosting.zip`.

#### Linux

1. Unpack the archive into its own folder:

```bash
mkdir -p ~/linefm-radio && tar -xzf linefm-radio-*-linux-x64.tar.gz -C ~/linefm-radio
cd ~/linefm-radio && ./linefm_radio
```

2. The archive contains the contents of the bundle directly, with no subfolder. That is why you use your own target folder.
3. If the app does not start and reports a missing library, a system package is missing. On Debian and Ubuntu, `sudo apt install libmpv2 libgtk-3-0 libayatana-appindicator3-1` usually helps. These package names are not verified. CI runs only with the development packages (see B8).

Instead of the archive there are three packages of the app. All of them place the app the same way: program in `/usr/lib/linefm-radio`, command `linefm-radio`, entry in the app menu, icons and the handler for `linefm://` links. Take either one package or the installer (section above), not both: with **All users**, the installer writes the same menu entry.

**.deb** (Debian, Ubuntu, Linux Mint):

```bash
sudo apt install ./linefm-radio-X.Y.Z-linux-x64.deb
linefm-radio
```

`apt` fetches the needed libraries (GTK 3, libmpv, AppIndicator, Keybinder, libcurl) itself. The package is built on Ubuntu 24.04 and requires its glibc level, so it runs from Ubuntu 24.04, Debian 13 and Linux Mint 22. On older systems, `apt` rejects the package with a message about `libc6`. Update: install a newer package the same way. Uninstall: `sudo apt remove linefm-radio`.

**.rpm** (Fedora, openSUSE, RHEL and derivatives):

```bash
sudo dnf install ./linefm-radio-X.Y.Z-linux-x64.rpm      # Fedora, RHEL
sudo zypper install ./linefm-radio-X.Y.Z-linux-x64.rpm   # openSUSE
```

The package names its libraries by their file names (for example `libmpv.so.2`), so every distribution finds the matching package itself. On RHEL and derivatives, libmpv and some other libraries are not in the base sources. There you first need EPEL and RPM Fusion (not replayed on RHEL). Uninstall: `sudo dnf remove linefm-radio` or `sudo zypper remove linefm-radio`.

**AppImage** (any distribution, no installation):

```bash
chmod +x linefm-radio-X.Y.Z-linux-x64.AppImage
./linefm-radio-X.Y.Z-linux-x64.AppImage
```

If FUSE is missing, put `APPIMAGE_EXTRACT_AND_RUN=1` in front. The AppImage contains the app but not libmpv, GTK and the other system libraries. These must be installed (Debian, Ubuntu: `sudo apt install libmpv2 libayatana-appindicator3-1 libkeybinder-3.0-0`). The AppImage does not create a menu entry itself. If you want one, use a tool such as Gear Lever or AppImageLauncher, or use the installer right away. To remove it, delete the file.

What CI checks on every build: the .deb is installed in a fresh Ubuntu 24.04 container, the .rpm in a fresh Fedora 42 container. Each time it checks the installation including dependencies, all files, the menu entry (`desktop-file-validate`), the registered `linefm://` handler, that every library is found, that the app starts and runs for 10 seconds, the update to a package with a higher version from the same bundle, that an older package does not silently downgrade, and that nothing is left behind after uninstalling. For the AppImage, CI checks the contents, menu entry, icons and the start. openSUSE, RHEL, Debian and Mint are not tested separately. English version: [packaging/linux/README.md](../../packaging/linux/README.md). Build and check: [packaging/linux/build-packages.sh](../../packaging/linux/build-packages.sh) and [packaging/linux/test-packages.sh](../../packaging/linux/test-packages.sh).

#### macOS

The DMG is neither signed nor checked by Apple ("notarized"). For this reason macOS warns at the first launch. This is expected. The same instructions are also inside the DMG as `README.txt`.

1. Open the DMG with a double click and drag **LINEFM Radio** into **Applications**. The background of the DMG window shows these steps as a picture ([source](../../packaging/macos/dmg-background.svg)).
2. Start the app from the Applications folder. A warning appears. Close it with **Done**.
3. Open **System Settings > Privacy & Security**.
4. Scroll to **Security**. It says that "LINEFM Radio" was blocked. Click **Open Anyway** and confirm with your password or Touch ID.
5. From now on the app starts normally.

Screenshots of steps 2 to 4, created automatically on a macOS runner of the CI:

| | Light | Dark |
|---|---|---|
| Warning at the first launch (step 2) | ![macOS warning at the first launch of the unsigned app LINEFM Radio, light appearance](../assets/macos/gatekeeper-dialog-light.png) | ![macOS warning at the first launch of the unsigned app LINEFM Radio, dark appearance](../assets/macos/gatekeeper-dialog-dark.png) |
| System Settings, Privacy & Security (steps 3 and 4) | ![System Settings Privacy and Security with the notice about LINEFM Radio, light appearance](../assets/macos/privacy-security-light.png) | ![System Settings Privacy and Security with the notice about LINEFM Radio, dark appearance](../assets/macos/privacy-security-dark.png) |

GitHub does not document whether Gatekeeper is switched on for the runner. If an image shows no warning dialog, the reason is in `gatekeeper.txt` in the artifact `desktop-evidence-macos`.

Up to macOS 14, a right click on the app and **Open** was enough. From macOS 15 on, it only works through System Settings. Source: [packaging/macos/README.txt](../../packaging/macos/README.txt). This has not yet been replayed on a real Mac in this project.

**Image evidence from CI.** The workflow **Widget evidence** (`.github/workflows/widget-evidence.yml`, job *macOS Gatekeeper, title bar and icon*) builds the app unsigned, packs it into a DMG with a quarantine flag as after a browser download, copies it to Applications and tries to open it. Before an image is taken, the job closes the system message about the network extension of Harden-Runner and sets the quarantine flag on the copied app if it was lost during copying. The DMG window, launch attempt, System Settings and title bars are cropped to the window bounds (through System Events), otherwise they are the full screen. The artifact `desktop-evidence-macos` contains screenshots of the DMG window, the launch attempt, **Privacy & Security**, the title bar light and dark, and the icon in the Dock and Finder. It also contains `gatekeeper.txt` with `spctl --status` and `spctl --assess`. GitHub does not document whether Gatekeeper is switched on on its runners. If the image shows no warning dialog, the reason is in `gatekeeper.txt`. For Linux, the job *Linux title bar light and dark* delivers the artifact `desktop-evidence-linux` (Xvfb with Openbox).

The four Gatekeeper images above are in `docs/assets/macos/`. They come from a real CI run (artifact `gatekeeper-screenshots`, run 46147813021 of 28 Nov 2026). To regenerate and adopt them:

```bash
gh workflow run widget-evidence.yml --ref main
gh run download <Lauf-ID> -n gatekeeper-screenshots -D docs/assets/macos
gh run download <Lauf-ID> -n desktop-evidence-macos -D docs/bilder/macos
gh run download <Lauf-ID> -n desktop-evidence-linux -D docs/bilder/linux
```

Then look at the images and check in only what really shows the process. (`<Lauf-ID>` is the run ID.)

#### iOS

There is no installable iOS file. The iOS part of the build is only a compile check without a signature and uploads nothing. An installable iOS app needs an Apple developer account. This is deliberately postponed, see section 15 in the [setup guide](setup-guide.md).

## Part B: Build locally yourself

This part is for everyone who wants to build on their own computer. It helps if you have opened a terminal before. You need no more background than that. Plan one to two hours for the setup, mainly downloads.

### B1 Requirements

Choose your operating system. You do not need everything, only what your target needs.

For everyone:

| What | Version | Where from |
|---|---|---|
| Git | current | <https://git-scm.com/downloads> |
| Flutter | **3.50.0** (stable), with Dart 3.14 | <https://docs.flutter.dev/install/archive> |

Version 3.50.0 is in `.github/actions/setup-flutter/action.yml` (CI builds with it there) and in `pubspec.yaml` (`flutter: ">=3.50.0"`). Unpack Flutter into a folder without spaces, for example `C:\dev\flutter`, and add the subfolder `flutter\bin` to the PATH (Windows: search for **Edit the system environment variables**, variable **Path**, **New**).

Additionally per target:

| Target | You need | Where from |
|---|---|---|
| Windows | **Visual Studio 2022** or the "Build Tools" with the workload **Desktop development with C++** | <https://visualstudio.microsoft.com/downloads/> |
| Windows | **Rust** through rustup (without Rust, the build fails) | <https://rustup.rs> |
| Android | **JDK 17** and the **Android SDK** (Android Studio brings both) | <https://developer.android.com/studio> |
| Linux | clang, cmake, ninja, pkg-config, GTK 3 and further development packages (B8) | Package manager |
| macOS and iOS | **Xcode** and CocoaPods | App Store, `brew install cocoapods` |
| Web | Chrome to view it, Python 3 for the local server | <https://www.python.org/downloads/> |

For Android, you confirm the licenses once:

```bash
flutter doctor --android-licenses
```

To check, open a new terminal and run:

```bash
flutter doctor
```

For your target, the list must show a green check mark (for example "Visual Studio" for Windows, "Android toolchain" for Android). If something is missing, `flutter doctor` says in that line what to do. A missing check mark for a target you do not build does not matter.

### B2 Get the project

Either with Git:

```bash
git clone https://github.com/VectoDE/linefm-radio-app.git C:\linefm
cd C:\linefm
```

Or without Git: on the repository page, click **Code**, then **Download ZIP**, and unpack it. The repository is public, so you need no sign-in for this.

Choose a **short folder path** such as `C:\linefm`. Windows aborts with paths over 260 characters, and a deeply nested folder leads to errors during the build.

Then fetch the packages once:

```bash
flutter pub get
```

You know it worked from the last line, `Got dependencies!` (or `Changed N dependencies!`).

### B3 Configuration (optional)

The app also builds without a configuration file, using default values. This was verified on 21 Nov 2026 (Windows build without `config/app.json`). Statistics and crash reports then stay off.

If you need your own values, for example a different web address, copy the template:

```powershell
copy config\app.example.yaml config\app.yaml
```

```bash
cp config/app.example.yaml config/app.yaml
```

Then enter the values in `config/app.yaml`. A comment above every key says what it means, which values are allowed, and gives an example; more in [Configuration](configuration.md). The file stays on your computer and is not uploaded to the repository. The script from Part C checks it and generates the build values `config/app.json` from it. If you build without the script, generate them with `dart run tool/check_config.dart --defines config/app.json` and append ` --dart-define-from-file=config/app.json` to every build command below.

### B4 Targets at a glance

| Target | Command | Result | Verified |
|---|---|---|---|
| Windows | `flutter build windows --release` | `build\windows\x64\runner\Release\linefm_radio.exe` | locally on 21 Nov 2026 |
| Web | see B6 | folder `build\web` | locally on 21 Nov 2026 |
| Android APK | `flutter build apk --release` | `build\app\outputs\flutter-apk\app-release.apk` | CI only ([run](https://github.com/VectoDE/linefm-radio-app/actions/runs/44909292173)) |
| Android bundle | `flutter build appbundle --release` | `build\app\outputs\bundle\release\app-release.aab` | CI only |
| Linux | `flutter build linux --release` | `build/linux/x64/release/bundle/linefm_radio` | CI only |
| macOS | `flutter build macos --release` | `build/macos/Build/Products/Release/LINEFM Radio.app` | CI only |
| iOS | `flutter build ios --release --no-codesign` | no installation package | CI only, currently red |

"Locally on 21 Nov 2026" means: built and started on the developer's computer under Windows 11 with Flutter 3.50.0. "CI only" means: the commands come from `build.yml` and ran green there (iOS red), but were not replayed locally. The output paths of the CI targets were read from `build.yml`.

### B5 Build and start Windows

Requirements: Visual Studio with C++ and Rust (B1), short project path (B2).

```powershell
cd C:\linefm
flutter pub get
flutter build windows --release
```

Duration: 282 seconds (about 5 minutes) on 21 Nov 2026, without `config/app.json`, Windows 11, Flutter 3.50.0. The first build on a new computer can take longer.

Result: `build\windows\x64\runner\Release\linefm_radio.exe`. Start it with a double-click in Explorer or like this:

```powershell
.\build\windows\x64\runner\Release\linefm_radio.exe
```

The **whole `Release` folder** belongs together. The EXE runs only with the files and folders next to it. If you want to copy the app elsewhere, copy the whole folder.

Typical errors:

| Message or symptom | Cause and solution |
|---|---|
| `cargo` or `rustc` not found, build aborts at `smtc_windows` | Rust is missing. Install it from <https://rustup.rs> and open a new terminal. |
| "Unable to find suitable Visual Studio toolchain" | The C++ workload is missing. In the Visual Studio Installer, click **Modify** and tick **Desktop development with C++**. |
| Error with very long paths, file not found | Path too long (MAX_PATH). Put the project in a short folder such as `C:\linefm`. |

You build the installer (`setup.exe`) afterwards with one command. It needs the same tools (Visual Studio with C++, which includes CMake) and compiles the setup engine and the setup window:

```powershell
pwsh installer\windows\build.ps1 -Version 1.0.0 -Out dist\linefm-radio-setup.exe
```

Structure and security measures of the installer are in [installer/windows/README.md](../../installer/windows/README.md).

### B6 Build and view the web version

This way was used to build and open it in the browser on 21 Nov 2026 (Windows 11, Flutter 3.50.0). The commands in PowerShell:

```powershell
flutter build web --release --wasm --no-web-resources-cdn
dart run tool/fetch_font_fallback.dart build/web
dart run tool/web_postbuild.dart build/web --targets none --base-url http://localhost:8090
python -m http.server 8090 --directory build/web
```

What the steps do:

1. The first command builds the web app. The switch `--wasm` uses the faster format. `--no-web-resources-cdn` puts all fonts and building blocks into the folder instead of loading them from Google.
2. The second fetches fallback fonts for rare characters and puts them into the folder. It needs internet and checks every file against a checksum.
3. The third tidies up the files (names with a hash, removing ballast). `--targets none` leaves out the server files for hosting. `--base-url` sets the local address.
4. The fourth starts the server. The terminal stays open as long as the server runs.

Afterwards, open <http://localhost:8090> in the browser. You know it worked when you see the app's station list. Stop the server with Ctrl+C.

**A double-click on `build\web\index.html` does not work.** The browser loads the program files only through a server. Always open it through `http://localhost:...`.

In Git Bash on Windows there is a known trap: if you pass `--base-href /`, Git Bash rewrites the `/` to `C:/Program Files/Git/`, and the build aborts. Just leave out `--base-href` (the default is `/`), use PowerShell, or set `MSYS_NO_PATHCONV=1` first:

```bash
MSYS_NO_PATHCONV=1 flutter build web --release --wasm --no-web-resources-cdn --base-href /
```

On Linux and macOS, the steps are the same. Start the server there with `python3 -m http.server 8090 --directory build/web`. If `dart run tool/...` does not start cleanly on Linux (it additionally builds native helper code and needs GTK), first copy the two files from `tool/` into a folder outside the project and start them from there, as CI does. The script in Part C does this automatically.

### B7 Build and install Android

Requirements: JDK 17, Android SDK, confirmed licenses (B1).

```bash
flutter build apk --release
```

Result: `build\app\outputs\flutter-apk\app-release.apk`. Copy it to the phone and install it as described in A5. Alternatively, with a phone connected by USB (developer options and USB debugging on):

```bash
flutter devices
flutter install
```

Without `android/key.properties`, the APK is not signed with your own key, but it can still be installed. For the Play Store you need the bundle (`flutter build appbundle --release`) and the upload key, see [packaging/android/SIGNING.md](../../packaging/android/SIGNING.md). That is an operator topic and is in the [setup guide](setup-guide.md).

On the first Android build, Gradle downloads a lot (Gradle itself, NDK, CMake). Plan time and internet for it. CI freed extra space on the runner for this. You need several GB free on the disk.

### B8 Build Linux, macOS and iOS

So far, this project has built these only in CI, not on its own Linux computer or Mac.

**Linux.** On Debian and Ubuntu, install the packages CI uses as well (`.github/actions/linux-deps/action.yml`):

```bash
sudo apt-get update
sudo apt-get install -y clang cmake ninja-build pkg-config libgtk-3-dev libx11-dev libxi-dev \
  libmpv-dev libayatana-appindicator3-dev libkeybinder-3.0-dev libcurl4-openssl-dev
flutter build linux --release
./build/linux/x64/release/bundle/linefm_radio
```

**macOS.** Install Xcode from the App Store and start it once (confirm the license), then `brew install cocoapods`:

```bash
flutter build macos --release
open "build/macos/Build/Products/Release/LINEFM Radio.app"
```

The app is unsigned. At launch, the notes from A5 (macOS) apply.

**iOS.** Only on a Mac with Xcode. Without an Apple developer account, you get only a compile check:

```bash
flutter build ios --release --no-codesign
```

An installable app needs an Apple account, see section 15 in the [setup guide](setup-guide.md).

### B9 Start the app to try it and to develop

With `flutter run`, the app starts directly, without building it fully first. This is the fastest way while developing.

```bash
flutter devices
flutter run -d windows
flutter run -d chrome
flutter run -d <gerät-aus-der-liste>
```

`flutter devices` shows which targets are available. (`<gerät-aus-der-liste>` is the device from the list.) In the running session, `r` reloads the code, `R` restarts the app, `q` quits. For Android, connect a phone by USB or start an emulator from Android Studio.

With your own configuration: `flutter run -d windows --dart-define-from-file=config/app.json`.

Before a change proposal, these three checks run (developers, see [Development](development.md)):

```bash
dart format --set-exit-if-changed .
flutter analyze --fatal-infos
flutter test
```

### B10 More Windows traps

- A message that files in `lib/l10n/gen/` have changed is harmless. `flutter build` rewrites them with different line endings. Do not commit them.
- Do not start heavy builds (APK, Windows, Web) at the same time as `flutter test`. Both need a lot of memory.
- The Windows build with Rust pins version `2.11.1` of `flutter_rust_bridge`. This is intentional, see [Development](development.md).

## Part C: Start scripts

Instead of the commands from Part B, you can start a script. It checks the requirements, fetches the packages, builds, shows you the output path, and opens the result on request. It installs nothing and needs no administrator rights.

| Script | For | Targets |
|---|---|---|
| `tool\build.ps1` | Windows (PowerShell 5.1 or newer, no extra modules) | `windows`, `web`, `apk`, `aab` |
| `tool/build.sh` | Linux and macOS (bash) | `linux`, `macos`, `web`, `apk`, `aab` |

What was verified: the scripts run in CI in the workflow `Build scripts` (`build-scripts.yml`) and build the web version there on Windows (with Windows PowerShell 5.1) and on Ubuntu. The other targets (windows, apk, aab, linux, macos) were not built with the scripts. Only their input validation was tested. The commands behind them are the same as in Part B.

### Windows

Open PowerShell in the project folder (go into the folder in Explorer, type `powershell` in the address bar, press Enter). Then:

```powershell
powershell -File tool\build.ps1 -Target windows
```

Build only is the default. With `-Open`, the script starts the result afterwards:

```powershell
powershell -File tool\build.ps1 -Target windows -Open
powershell -File tool\build.ps1 -Target web -Open
powershell -File tool\build.ps1 -Target apk -Open
powershell -File tool\build.ps1 -Hilfe
```

What `-Open` does: for `windows` it starts the app. For `web` it starts a local server on a free port (from 8090) and opens the browser. For `apk` and `aab` it opens the folder with the file. The web server runs in the same window. Stop it with Ctrl+C. (`-Hilfe` is the German name of the help switch.)

You know it worked from the green line `DONE after ... seconds.` with the path to the result. On an error, a red `bauen: ERROR:` with an explanation appears, and the script ends with exit code 1 (wrong input: 2).

**If Windows blocks the script** ("running scripts is disabled on this system" or "is not digitally signed"): this happens mainly with a ZIP download from GitHub, because Windows marks the files as "from the internet". Two official ways:

```powershell
# Weg 1: nur diese Dateien freigeben, einmalig
Get-ChildItem -Recurse tool\build.ps1 | Unblock-File
powershell -File tool\build.ps1 -Target windows

# Weg 2: die Richtlinie nur für diesen einen Aufruf lockern
powershell -ExecutionPolicy Bypass -File tool\build.ps1 -Target windows
```

(Way 1: unblock only these files, once. Way 2: relax the policy for this one call only.) Way 2 applies only to this one call and changes nothing on your system. With `git clone` (B2), the problem normally does not occur. Background: [Microsoft on execution policies](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_execution_policies).

### Linux and macOS

```bash
tool/build.sh linux
tool/build.sh web --open
tool/build.sh macos --open
tool/build.sh --hilfe
```

If the script is not executable (after a ZIP download), start it with `bash tool/build.sh web` or set the permission with `chmod +x tool/build.sh`.

The behavior is as on Windows. `--open` starts the app for `linux`, the `.app` for `macos`, the server together with the browser for `web`, and the file manager in the folder for `apk` and `aab`. With `--port 9000`, you choose a different start port number for web.

### What the scripts require and check

- `flutter` is in the PATH. Otherwise the script aborts with a note on where to get Flutter 3.50.0.
- Windows target: Rust (`cargo`) and Visual Studio with C++. If Rust is missing, it aborts. It finds Visual Studio through `vswhere`. If that is missing, it warns and lets `flutter` decide.
- Linux target: the development packages from B8. macOS target: Xcode and CocoaPods.
- Android targets: only a note if no Java is found.
- Web with opening: Python.
- If `config/app.json` exists, the script appends `--dart-define-from-file=config/app.json`. Without the file, it builds with default values.

## If something goes wrong

| Symptom | What to do |
|---|---|
| `flutter` is not found | Add `flutter\bin` to the PATH, open a **new** terminal, check `flutter --version` (it should show 3.50.0). |
| `flutter doctor` shows a red cross | The line below names the solution. Usually Visual Studio with C++, Rust or the Android license is missing (B1). |
| Windows build aborts, path too long | Put the project in a short folder such as `C:\linefm`. |
| `--base-href` turns into `C:/Program Files/Git/` | Git Bash trap, see B6. Leave out the argument or use PowerShell. |
| The web page stays white when you double-click `index.html` | Open it through `http://localhost:...` with the server (B6). |
| Port 8090 is in use | Choose another port: `-Port 9000` for the script, or `--port 9000`. |
| Windows SmartScreen warning | **More info**, **Run anyway**. |
| macOS does not let you open the app | **Privacy & Security**, **Open Anyway** (A5). |
| Android: "App not installed" | Uninstall an older version with a different signature and try again. |
| The run on GitHub is red | Open the run, click the red job, copy the line with the error and send it to the developer. |
| The artifacts are gone | They are deleted after 14 days. Start a new build (A1). |

What is not covered here: you can get help in the [Discussions](https://github.com/VectoDE/linefm-radio-app/discussions) or through [SUPPORT.md](../../SUPPORT.md).

## CI on stacked change proposals

A `gh stack` stack is a chain of `stack/…` branches, each built on the one below. The top change proposal contains every change of the stack. So that not every change proposal in the stack starts the full CI of about 60 jobs:

- Every change proposal runs the nine required checks of the `main-schutz` ruleset in full: Analyze (format + analyzer), Tests, Golden tests (Windows), Check translations, Web build (smoke), axe (WCAG 2.2, Web), CodeQL actions, OSV (pubspec.lock, a11y tool), Secret scan (gitleaks). They carry no stack condition and are never skipped.
- Heavy jobs that are not required (platform builds, macOS, iOS, emulator, performance, Lighthouse, probes, DAST, load, Flatpak, Snap, widget evidence, release verification) run on a change proposal from a `stack/…` branch only when it carries the label `full-ci`. Put that label on the top change proposal of the stack.
- Pushes to `main`, schedules and manual runs are unchanged.
- The log gates stay green: skipped jobs have no log and are not scanned.
- Add the label before the next push. A label added later only restarts the Build workflow; the other workflows see it on the next push.

## Type check of the Python tooling

The Python scripts in `tool/` and their tests in `test/tool/` are also checked with Pyright in the CI (mode `standard`, `pyrightconfig.json`, version pinned exactly through `tool/pyright/package-lock.json`). Locally: `cd tool/pyright && npm ci --ignore-scripts && npx --no-install pyright --project ../../pyrightconfig.json`. Type errors are fixed in the code, not silenced with ignore comments.
