# FAQ

Short answers to the questions that come up most. Each one links to the guide with the details. Deutsch: [Häufige Fragen](../de/faq.md).

## For listeners

### What is LINEFM Radio?

An app for listening live to the LINEFM stations: LineFM +MAIN, +RAP, +GAMING, +LOFI, plus Radio3FM and FobFM. The stations run on laut.fm, a public radio platform. More in the [README](../../README.en.md).

### Which devices does it run on?

Android, Windows, macOS, Linux and the browser. iOS is prepared in the code but not published. The full list is on [Platforms](platforms.md).

### Does it cost anything, do I need an account?

The app is free and needs no account. There is no server of our own that stores data about you ([ADR 0001](adr/0001-no-backend-no-accounts.md)).

### Where do I find it in a store?

Not yet in any store. Until launch, every change produces a test version you can download from [Releases](https://github.com/VectoDE/linefm-radio-app/releases). [Build and run](build-and-run.md) tells you which file fits your device.

### What happens to my data?

Favourites, history and settings stay on your device. With statistics off, the app only talks to laut.fm (API and streams), Apple (looks up the album cover for the current song, can be turned off) and cdn.linefm.de (station logos). See [Consent data flow](consent-data-flow.md).

### Does the app collect statistics or crash reports?

Only if LINEFM switches them on in the app, and then only after you agree. Withdrawing consent stops both. The web version can add Google Analytics, again only with its own consent. Details: [Telemetry](telemetry.md).

### Which languages are there?

German and English. If your device uses another language, the app shows English. You can pin the language in the settings.

### Can I use it with a screen reader or keyboard?

The app works with the keyboard, and the controls have labels for screen readers. A test with real screen readers is still to come. What works and what is missing: [Accessibility](../../.github/ACCESSIBILITY.md).

### How do I check that a download is genuine?

Every file is digitally signed and comes with a checksum that tells you whether it is unchanged. How to check is in [Verifying release files](release-verification.md).

### Why does macOS warn me when I open it?

The Mac file (DMG) is not registered with Apple, so macOS warns. The [opening guide](../../packaging/macos/README.txt) shows how to open it anyway.

### Does the desktop app update itself?

Not by default. The downloads from GitHub include an update function that is switched off. When it is on, it asks before downloading and again before installing, and checks first that the file is genuine. Store versions are updated by the store. Details: [Desktop updater](desktop-updater.md).

## For operators

### What do I need to do before launch?

Set up accounts and give written approvals. You do not have to write any code. The steps are in the [Operator path](operator-path.md), the [setup guide](setup-guide.md) and the [release checklist](release-checklist.md).

### How do I change the station list?

In `config/stations.yaml`. [Managing stations](managing-stations.md) covers adding, ordering, colours and hiding. With `STATIONS_URL` the app also reloads the list at start from a fixed https address, see the [configuration reference](config-reference.md#appyaml).

### How do I switch on Trustpilot?

Create `config/trustpilot.yaml` with `profileUrl`. Adding `businessUnitId` and `templateId` enables the widget in the web version, behind its own consent. Without the file nothing Trustpilot shows up. Details: [Configuration](configuration.md).

### How do I switch on statistics and crash reports?

Through `UMAMI_URL`, `UMAMI_WEBSITE_ID` and `SENTRY_DSN` in `config/app.yaml` or in the variables of the automatic builds on GitHub (CI). All keys are in the [configuration reference](config-reference.md#appyaml); operations are covered in [Telemetry](telemetry.md).

### Can I put passwords in the configuration?

No. Every value ends up readable in the finished app. Enter public identifiers only. Where secrets go is described in [Secrets](secrets.md).

### How do I publish to the stores?

Through automated jobs on GitHub for Google Play, Microsoft Store and Snap Store, plus a preparation step for Flathub. They run only once the store account credentials are stored as secrets. Order and limits: [Store pipelines](stores-pipelines.md).

### Where do I host the web version?

The [hosting overview](hosting-overview.md) has guides for nginx, Traefik, Cloudflare Pages, Netlify, Vercel, GitHub Pages and Plesk.

## For developers

### What do I need to build it?

Flutter 3.50 and Git; for Android also Android Studio, for Windows Visual Studio with C++ and Rust. Start with [Development](development.md) and [Build and run](build-and-run.md).

### Does the app start without any configuration?

Yes. If a real file in `config/` is missing, the defaults apply and statistics and optional features stay off. Check your files with `dart run tool/check_config.dart`. All keys: [configuration reference](config-reference.md).

### What has to pass before I open a change proposal?

`dart format .`, `flutter analyze --fatal-infos` and `flutter test`. What CI checks on top of that is in [CI and releases](ci.md).

## Help

### Where do I ask questions or report bugs?

Questions go to [Discussions](https://github.com/VectoDE/linefm-radio-app/discussions), bugs and ideas to a ticket. Report security problems privately as described in [SECURITY.md](../../SECURITY.md). Questions about the programme or the music go to LINEFM directly. Everything else: [SUPPORT.md](../../SUPPORT.md).
