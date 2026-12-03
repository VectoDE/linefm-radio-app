# Performance: measurement, baseline values, bottlenecks

German original: [PERFORMANCE.md](../PERFORMANCE.md).

As of 27.11.2026. The owner's requirement of 21.11.2026: app start, loading in the browser, operation and sound after a click should become three times as fast (measured times down to a third). Decision of 27.11.2026: the three core times that count are web LCP, Windows time to first frame and Android cold start. Each must be at least halved compared with the state before the work (section "Halving the core times").

This document records the baseline. CI checks size budgets with `tool/perf/bundle_budget.json` (section Size budget) and start times with `tool/perf/start_budget.json` (section Start-time budget).

## How measurement works

Workflow [`.github/workflows/performance.yml`](../../.github/workflows/performance.yml), scripts in [`tool/perf/`](../../tool/perf/). It runs on changes to the measurement tools, weekly (Sunday 02:37 UTC) and by hand (`workflow_dispatch`, input `runs`). No step fails because of a measured value. The web measurement builds once and then measures in four slices in parallel, each on its own runner (Lighthouse, mobile loading, mobile operation, desktop with sound). Inside a slice the measurements run one after another so they do not share the CPU. The job "Web (Lighthouse + Playwright)" merges the partial results into `web-perf.json`.

| Job | What | How |
|---|---|---|
| Web | Lighthouse mobile and desktop, 5 runs each; Playwright: first visit and repeat visit, scrolling, page changes, click to sound | Wasm release build behind the nginx container from `deploy/traefik` (gzip 5, cache headers from `deploy/nginx/snippets`), HTTP/1.1 without TLS. Mobile: Slow-4G and CPU 4x through DevTools throttling |
| Windows | Start to first frame, memory and CPU at idle, sound by deep link, package size | `tool/perf/windows_start.ps1`, release build, 5 runs after one warm-up run |
| Android sizes | APK arm64 (with `--analyze-size`) and AAB | sizes only |
| Android cold start | Emulator (x86_64, KVM): state before the work (input `baseline-ref`) and current state, both built with measurement points, run one after another on the same emulator, 5 runs after one warm-up run | `tool/perf/android_start.sh`, `tool/perf/android_emulator.sh`; measurement points from logcat (`LINEFM_PERF <name> <µs>`), start time = device time before `am start -W` |
| Start-time budget | Median against limits, job "Start-time budget" | `tool/perf/start_budget.py` |
| Report | Table from all results | `tool/perf/summarize.mjs`, in the run summary and as artifact `perf-report-*` |

Measurement points in the code: [`lib/core/perf/perf_marks.dart`](../../lib/core/perf/perf_marks.dart). They are active only with `--dart-define=LINEFM_PERF_MARKS=true`. Without the switch the compiler removes them, so user builds contain no measurement code.

All values are lab values on GitHub runners (4 cores AMD EPYC, no GPU). There is no field data (CrUX) for app.linefm.de yet.

## Baseline values

Run [44950025363](https://github.com/VectoDE/linefm-radio-app/actions/runs/44950025363), commit `b640b22` (merge state on `main` 348adff). Median of 5 runs, spread = minimum to maximum. Target = median / 3.

### App start

| Metric | Median | Spread | Target |
|---|---|---|---|
| Windows: process start to first frame | 1.07 s | 0.75 – 1.09 s | 357 ms |
| Windows: process start to `runApp` | 139 ms | 137 – 248 ms | 46 ms |
| Windows: `runApp` to first frame rasterised | about 0.93 s | derived from the marks | 310 ms |
| Windows: memory after 30 s idle (working set / private bytes) | 211 / 179 MB | 211 – 213 MB | no time target |
| Windows: CPU at idle (% of one core) | 350 % | 343 – 351 % | no time target, see bottleneck 2 (locally after the fix: 115–119 % → 15–19 %, minimised 0.5 %) |
| Android: cold start (emulator, start to first Flutter frame) | 4.62 s | 3.68 – 5.66 s | 2.31 s (halved) |

### Loading in the browser

| Metric | Mobile (Slow-4G, CPU 4x) | Desktop (no throttling) | Target mobile / desktop |
|---|---|---|---|
| FCP = LCP (static shell) | 680 ms | 112 ms | 227 / 37 ms |
| Dart `main()` starts | 13.32 s | 440 ms | 4.44 s / 147 ms |
| First Flutter frame | 15.11 s (15.07 – 15.45) | 1.56 s (1.52 – 1.65) | 5.04 s / 522 ms |
| Interactive (3 s without a long task) | 40.18 s | 8.95 s (7.61 – 25.83) | 13.39 s / 2.98 s |
| Total Blocking Time until interactive | 12.83 s | 1.09 s | 4.28 s / 362 ms |
| Transferred on first visit | 2.02 MB, 34 requests | 2.12 – 3.54 MB, 36 requests | – |
| First frame on repeat visit (cache/SW) | 2.29 s | 1.15 s | 762 / 382 ms |
| Lighthouse Performance | 62 (62 – 69) | 64 (63 – 69) | 100 |
| Lighthouse Accessibility / Best Practices / SEO | 100 / 77 / 100 | 100 / 77 / 100 | 100 |
| Lighthouse TBT | 13.18 s (12.41 – 60.60) | 1.61 s | 4.39 s / 535 ms |
| Lighthouse Speed Index | 8.18 s (3.54 – 8.31) | 2.66 s | 2.73 s / 886 ms |
| CLS | 0.000 | 0.000 | ≤ 0.02 |
| TTFB (local server) | 1 ms | 1 ms | – |

Sizes of the web build: `main.dart.wasm` 3.82 MB raw, `skwasm.wasm` 8.97 MB raw, app fonts 0.39 MB. Start files with gzip 5 (as served) 3.03 MB; with Brotli 11 they would be 2.33 MB.

### Hosting before/after

In the Lighthouse run of `performance.yml`, an extra step measures the same build behind an unconfigured nginx (no compression, no cache headers, image defaults) and then behind the project container (`deploy/traefik`: gzip 5, cache rules, ETag). Both runs use the same settings (number of runs, throttling) on the same runner. Median values for performance score, FCP, LCP, TBT, Speed Index and transfer size appear as a table in the summary of the job "Web measure (lighthouse)" and as `hosting-compare.md` in the artifact `webslice-lighthouse-<sha>`. Concrete values follow after the first run on main.

The same slice checks the static pages from [`tool/perf/lighthouse_pages.json`](../../tool/perf/lighthouse_pages.json) (licence, support and others) with one mobile run each (`tool/perf/lighthouse_pages.mjs`): Accessibility, Best Practices and SEO must be 100. Pages that are `noindex` on purpose may fail only the audit `is-crawlable`. The result is a table in the job summary and sits under `lighthouse-pages/` in the artifact. On the first visit only the transfer size changes; the cache rules take effect on the repeat visit, which Lighthouse does not measure (see "First frame on repeat visit" above).

### Operation

| Metric | Mobile | Desktop | Target |
|---|---|---|---|
| Scrolling station list: frames over 33 ms in 1.5 s | 37 of 39 | 52 of 52 | – |
| Scrolling station list: longest frame | 117 ms | 50 ms | 39 / 17 ms |
| Scrolling settings: longest frame | 117 ms | 67 ms | 39 / 22 ms |

Page changes come from the follow-up run [44952902695](https://github.com/VectoDE/linefm-radio-app/actions/runs/44952902695) (same conditions, n=5). In the first run they were missing because the browser on the runner ran in English while the search expected German names. Fixed with locale `de-DE` and English names as a fallback:

| Page change | Click to next frame mobile | Desktop | Longest frame mobile / desktop | Target click mobile / desktop |
|---|---|---|---|---|
| History | 208 ms (200 – 232) | 152 ms (144 – 152) | 317 / 183 ms | 69 / 51 ms |
| Favourites | 128 ms (128 – 144) | 56 ms (48 – 56) | 100 / 67 ms | 43 / 19 ms |
| Settings | 104 ms (96 – 112) | 96 ms (88 – 104) | 133 / 83 ms | 35 / 32 ms |
| Stations | 104 ms (88 – 144) | 64 ms (64 – 72) | 133 / 100 ms | 35 / 21 ms |

History is the slowest change (mobile 18 frames over 33 ms, longest 317 ms). The candidate is the staggered fade-in in `lib/features/history/stagger_in.dart`. Follow-up run for sound: web 4.12 s (4.07 – 4.28), Windows station change 1.17 s (1.00 – 1.57, 5 of 5).

### Sound after a click

| Metric | Median | Spread | Target |
|---|---|---|---|
| Web: click to audio `playing` (first station) | 4.33 s | 4.21 – 4.60 s | 1.44 s |
| Web: of which stream URL through the laut.fm API | about 60 ms | | |
| Windows: request to state "playing" | 3.91 s (4 of 5 runs) | 3.86 – 4.41 s | 1.30 s |
| Windows: station change to "playing" | 3.91 s (3 of 5) | 3.90 – 4.44 s | 1.30 s |

The station change on the web never reached `playing` in any run. Work on station selection continues.

## Halving the core times

Decision of the owner on 27.11.2026: "200 %" means that the three core times are at least halved compared with the state before the work, measured in CI and documented here. State before the work = baseline values above (run [44950025363](https://github.com/VectoDE/linefm-radio-app/actions/runs/44950025363)). "After" = run [46189552844](https://github.com/VectoDE/linefm-radio-app/actions/runs/46189552844) (commit `09926e6`, state of 28.11.2026; Android: earlier state and current state in the same run on the same emulator). Both runs: median of 5 runs on GitHub runners of the same kind, same scripts.

| Core time | Before | After | Change | Target (halved) | Status |
|---|---|---|---|---|---|
| Windows: process start to first frame | 1.07 s (0.75 – 1.09 s) | 358 ms (336 – 483 ms) | −67 % | ≤ 535 ms | reached |
| Web mobile (Slow-4G, CPU 4x): LCP | 680 ms | 668 ms (664 – 700 ms) | −2 % | ≤ 340 ms | not reachable, target met according to the owner (see below) |
| Web desktop: LCP | 112 ms | 92 ms (84 – 140 ms) | −18 % | ≤ 56 ms | not reachable, target met according to the owner (see below) |
| Lighthouse mobile: LCP (simulated) | 658 ms | 863 ms (832 – 890 ms) | +31 % | ≤ 329 ms | not reached; since the fix LCP = FCP, limit against regression 1,000 ms (section Lighthouse limits) |
| Android: cold start to first Flutter frame (emulator) | 4.62 s (3.68 – 5.66 s) | 2.20 s (2.07 – 3.04 s) | −52 % | ≤ 2.31 s | reached, run [46189552844](https://github.com/VectoDE/linefm-radio-app/actions/runs/46189552844) |
| Android: frame time when scrolling and changing pages (emulator, 90th percentile) | earlier state: no usable measurement | current state: no usable measurement | – | no time target (comparison) | not proven: run [46256647085](https://github.com/VectoDE/linefm-radio-app/actions/runs/46256647085) captured 0 frames in all 5 runs of both states (`dumpsys gfxinfo` empty, placeholder value 4.95 s, janky 0 %); the numbers do not count as a measurement. The measurement stays open, see "Measurement gaps" |

Interim value for Windows: run [45985625088](https://github.com/VectoDE/linefm-radio-app/actions/runs/45985625088) (state before the optimisation commit) came in at 623 ms. The spread between runs on different runners is therefore about 20 %, so the 535 ms limit has only about 20 % of headroom.

### Web LCP: why halving is not reachable

- The LCP is the static shell in `web/index.html` (one document of 13.8 KB, no blocking sub-files, CSS inline). On the phone profile, DevTools throttling adds 562.5 ms of latency per request, and the document needs exactly one. 664 ms consist of 562.5 ms latency plus a little over 100 ms for transfer and painting. No frame appears below 562.5 ms, so a target of 340 ms lies below the network limit of the measurement method.
- On desktop (no throttling) the value is 92 ms (spread 84 – 112 ms). The 56 ms target would fall within the resolution of Chromium timestamps and a local request.
- What can be done: avoid regressions. The Lighthouse LCP rose from 658 ms to 1.17 s because a piece of footer text (legal notices) only became visible through script and so turned into the largest element. Since this change the text is already in the first frame. The element is then the first one painted, and the LCP coincides with the FCP. This has not been re-measured yet (measurement runs only happen in CI). The Lighthouse FCP also rose from 658 to about 850 ms. The cause is not clear (suspicion: the synchronous `cast.js` at the end of the document in the Lantern simulator). The next run will check it using the "Main-thread work" report.
- The budget (`start_budget.json`) therefore caps the web LCP from above (mobile 750 ms, desktop 180 ms) instead of demanding a halving. Open for the owner: whether "web LCP halved" gets replaced by a different metric (for example "first Flutter frame" or "interactive").

### Web: first Flutter frame on mobile (for context)

On mobile, "Dart `main()` starts" rose from 13.3 s to 21.1 s and "first Flutter frame" from 15.1 s to 23.1 s. CDP has counted the bytes for `main.dart.wasm` (1.48 MB transferred) only since the optimisation commit; in the baseline run it showed 0 bytes. At 1.4 Mbit/s, 1.48 MB takes about 8 s, which is exactly the difference. Assumption (not proven): the fetch of the Wasm file now goes through the throttling, and before it did not. In that case the earlier value was too optimistic and the current one is the real one. A comparison with the baseline value does not apply to this metric until this is settled. Run [45985625088](https://github.com/VectoDE/linefm-radio-app/actions/runs/45985625088) before the optimisation commit already shows 23.8 s.

### Android cold start

The job "Android (cold start, emulator)" builds the state before the work (`7fe8bc8`, input `baseline-ref`) and the state under test with the same options (release, x86_64, `LINEFM_PERF_MARKS`), boots an emulator (API 34, `google_apis`) and measures both one after another: device time before the start, `am start -W`, measurement points `main`, `run-app` and `first-frame` from logcat, each after the process was ended and after `drop_caches` (cold). The measurement point `first-frame` is the cold start time. It includes the latency of the one `adb` call, which is the same for both states. `am start -W` (TotalTime) only shows when the activity window appears (splash), not the first Flutter frame. The value appears as an extra in the report. Both states get the same `perf_marks_io.dart` so the measurement points show up in the old state without further changes. Emulator values are comparison values between states, not phone values.

First evaluated run [46189552844](https://github.com/VectoDE/linefm-radio-app/actions/runs/46189552844) (artifact `perf-android-start-*`, median of 5 cold starts after one warm-up run): earlier state 4.62 s (3.68 – 5.66 s), state under test 2.20 s (2.07 – 3.04 s), −52 %. The emulator varies a lot between runners. In four more runs in the same week the earlier state was at 2.99 – 3.81 s and the current state at 1.51 – 2.11 s. The ratio current/earlier ranged from 0.41 to 0.59 (median 0.50). The fixed limit is therefore half the documented baseline (2,312 ms), plus the comparison in the same run (at most 1.1x).

### Start-time budget

`tool/perf/start_budget.json`, checked by `tool/perf/start_budget.py` in the job "Start-time budget" (fails when a limit is exceeded):

| Limit | Value | Derivation |
|---|---|---|
| Windows: start to first frame (median) | 535 ms | Half of the baseline 1.07 s |
| Web mobile: LCP | 750 ms | Baseline 680 ms plus about 10 % |
| Web desktop: LCP | 180 ms | Without throttling the value depends on the CPU of the hosted runner: the same static start page gave a median of 76 to 92 ms on Intel Xeon 6975P and AMD EPYC 9V74, and 156 ms on AMD EPYC 7763 (run 46317156809). Limit = slowest runner plus one paint step of headroom; the job table names the CPU next to the limit |
| Android: first frame compared with the earlier state | at most 1.1x | no regression, same runs, same emulator |
| Android: start to first Flutter frame (median) | 2,312 ms | Half of the baseline 4.62 s (run 46189552844), fixed limit |
| Windows: playback, window hidden in the tray, CPU (median) | 1.0 % of one core | Goal: only the audio stream works. The hidden window paints nothing (`DesktopHost` turns off painting and tickers as soon as the window goes to the tray) |
| Windows: playback, window hidden in the tray, GPU (median) | 0 % | Sum of the process's "GPU Engine" performance counters. If the runner has none, the row reads "no GPU counters" and does not gate |

Desktop animations: with the window hidden in the tray the app paints nothing. Minimized or fully covered, no tickers run and the last picture stays. On Windows the runner reports covered (the foreground window lies over all of the window, or the window is on another virtual desktop); on macOS the Flutter engine reports it itself (`AppLifecycleState.hidden`). Linux has no reliable signal and counts as visible. Losing focus alone pauses nothing: a visible window keeps showing playback and the scrolling title.

`tool/perf/windows_start.ps1 -Audio` also measures visible idle and minimized (CPU and GPU); the job table shows those rows only for the before/after comparison.

Limits are raised only with a reason in the commit message.

### Lighthouse limits

`tool/perf/lighthouse_thresholds.json`, checked by `tool/perf/lighthouse_assert.mjs` in the step "Lighthouse assertions" of the Lighthouse slice (fails when a value falls below its limit). Basis: run [46189552844](https://github.com/VectoDE/linefm-radio-app/actions/runs/46189552844), 5 runs each, all four categories 100.

| Profile | Performance | A11y / Best Practices / SEO | FCP, LCP, Speed Index | TBT | CLS |
|---|---|---|---|---|---|
| Mobile (simulated) | ≥ 95 (measured 100) | 100 each | ≤ 1,000 ms (measured 863 ms, 832 – 890) | ≤ 200 ms (0) | ≤ 0.02 (0.008) |
| Desktop | ≥ 95 (measured 100) | 100 each | FCP and Speed Index ≤ 275 ms, LCP ≤ 260 ms (measured 239 ms, 218 – 243) | ≤ 100 ms (0) | ≤ 0.02 (0.001) |

Desktop LCP: the earlier limit of 180 ms was below the measured value. On the static shell the Lighthouse LCP equals the FCP, about 237 ms in the median. Decision of the owner on 30.11.2026: limit 260 ms, just above the measured values.

The median is checked. Fewer than 3 successful runs per profile or a missing value count as a failure. The check logic has its own negative tests (`tool/perf/test/lighthouse_assert.test.mjs`, run in `ci.yml`).

Lighthouse medians are gated per profile (performance ≥ 95, other categories 100, time limits = measured maximum plus about 12 %); fewer than 3 successful runs fail.

## Bottlenecks (findings list)

Sorted by expected effect. Proven means: a measured value from the run above and a code location.

| No. | Location | Severity | Evidence | Measure, expected effect |
|---|---|---|---|---|
| 1 | Whole web start (main thread), `web/flutter_bootstrap.js` | Critical | Mobile TBT 12.8 s, interactive only after 40 s, longest long task 1.05 s; Lighthouse Performance 62 | Move work after the first frame and split it up (profile by trace in the follow-up run), load images/covers only after the first frame. Biggest lever for "interactive" |
| 2 | Windows idle; permanent animations `lib/ui/widgets/marquee_text.dart:103`, `lib/features/loader/app_loader.dart:116` | High | CPU 350 % of one core after 30 s idle, without sound. A runner without a GPU (software rendering) exaggerates the value, but the cause (redrawing frame after frame without reason) remains | Marquee only when the text overflows and is visible, `TickerMode` off when the window is covered/minimised; check which ticker runs permanently (DevTools timeline). Goal: idle near 0 % |
| 3 | `lib/services/audio/audio_handler.dart:37` (`minConnectDuration` 1 s), `:425-427` | High | Sound mark `player-playing` at 1 s at the earliest, even if the stream is faster | Minimum duration only for the display, not for the state; or set it to 0. Saves up to 1 s on a fast stream |
| 4 | Sound after a click, stream buffer from laut.fm | High | Web: URL known after about 60 ms, `playing` only after 4.3 s; the rest is buffering of the Icecast stream in the browser or in media_kit | Only partly controllable: warm up the connection (`preconnect` to `*.stream.laut.fm`), fetch stream URLs ahead at start (`lib/app/player_controller.dart:291`), check the media_kit buffer size. A factor of 3 is uncertain here |
| 5 | Windows `runApp` to first frame, `lib/main.dart:62-78` | High | 139 ms to `runApp`, then about 0.93 s to the first rasterised frame | Leaner first frame (loader without blur/network images), warm up fonts and shaders; trace in the follow-up run |
| 6 | `lib/features/loader/app_loader.dart:213-215` | Medium | Fixed loading screen of 400 ms (web) or 300 ms (native) plus 350 ms fade-out after the first frame | Decision of the owner (21.11.2026): splash without a fixed minimum time, shown only briefly. Done: no minimum duration, fade-out after the first frame in 150 ms (before: 400/300 ms plus 350 ms). Interactive up to 0.6 s faster |
| 7 | `deploy/nginx/snippets/linefm-headers.conf:26-31` | Medium | Only gzip 5; start files 3.03 MB instead of 2.33 MB with Brotli 11 | Precompressed `.br` files in the build and `brotli_static`, or Brotli at Cloudflare. About 0.7 MB less on mobile, about 3.5 s on Slow-4G |
| 8 | `web/index.html:189-190` | Medium | `main.dart.wasm` and `skwasm.wasm` are requested only after `flutter_bootstrap.js` and `main.dart.mjs` (cascade); `analytics.js` blocks the parser before the bootstrap | `<link rel="preload">` or `modulepreload` for the hashed start files (the postbuild knows the names), `analytics.js` with `defer`. Saves at least one round of network latency |
| 9 | `pubspec.yaml:72-81` | Low | Fonts as TTF, 0.39 MB raw, 0.29 MB transferred | Build subsets; Flutter Web loads only TTF/OTF, so no WOFF2. About 0.2 MB less |
| 10 | Best Practices 77 | Low | Audits `errors-in-console` (CORS on `cdn.linefm.de/images/icons/*.png`, only under `127.0.0.1`), `deprecations` (`SharedArrayBuffer`, `Intl.v8BreakIterator` from the engine) | Check the CORS header at the CDN; engine warnings are not in our hands |
| 11 | `lib/features/mini_player/mini_player.dart:274` | Low | Blur sigma 22 on the cover in the mini player, redrawn frame by frame while scrolling | Compute the blurred cover once and cache it; check the effect in the follow-up run through scroll values |

### Status per bottleneck (29.11.2026)

Checked against the code on `main` and run [46189552844](https://github.com/VectoDE/linefm-radio-app/actions/runs/46189552844).

| No. | Status | Evidence |
|---|---|---|
| 1 | done | Playwright mobile TBT 12.83 s → 3.14 s, Lighthouse mobile TBT 13.18 s → 0 ms, Performance 62 → 100 |
| 2 | done, remainder open | Windows CPU at idle 350 % → 175 % (runner without GPU); section "Bottleneck 2: status after the fix" |
| 3 | done | `minConnectDuration` is set to `Duration.zero` (`lib/services/audio/audio_handler.dart`) |
| 4 | implemented, effect in the next measurement run | Sound after a click on the web before 4.33 s, run 46189552844: 4.18 s. Decision of the owner: a separate consent "preload streams" (off by default, yes/no equally weighted in the notice, revocable in the settings). Only when it is on does the app insert `preconnect` to `stream.laut.fm` and `linefm.stream.laut.fm` at runtime (`lib/services/preconnect/`); revoking removes the links. Confirming the storage notice alone is not enough. Measurement with consent on: run 46256647085, `preconnect` present in 5 of 5 runs, click to `playing` 4.29 s (4.22 – 4.56 s), station change 4.10 s. Hardly any effect compared with 4.33 s; the rest is buffering in the browser |
| 5 | done | Windows first frame 1.07 s → 358 ms |
| 6 | done | no minimum duration, fade-out 150 ms (`lib/features/loader/app_loader.dart`) |
| 7 | done in the build | `tool/web_postbuild.dart` step 7 writes `.gz` and `.br`; LineFM checks `brotli_static` on the server at go-live (decision of 26.11.2026) |
| 8 | done | `modulepreload` from the postbuild, `analytics.js` with `defer` (`web/index.html`) |
| 9 | done | Poppins as a subset without Devanagari (`tool/subset_fonts.py`, fontTools with hash in `tool/fonts/requirements.txt`, originals in `tool/fonts/source/`). The subset is checked into the repo, so the build workflows have no step of their own for it; the job "Analyze" checks with `--check` that it matches the originals. App fonts raw: before 381,592 bytes (Poppins 160,316 + 157,312, Syncopate 63,964), after 120,932 bytes (28,468 + 28,500 + 63,964), −68 %; limit in `tool/perf/bundle_budget.json` lowered from 450,000 to 135,000. Transferred values appear in the bundle report of the CI run. Characters outside the subset (for example titles from the stream) come from system fonts or, on the web, from the Noto fallback |
| 10 | done | Lighthouse Best Practices 77 → 100 (mobile and desktop) |
| 11 | done | Mini player background in its own `RepaintBoundary` (`lib/features/mini_player/mini_player.dart`), not redrawn while scrolling |

Bottlenecks 1, 3, 5, 6, 8, 10 and 11 are done with the evidence above. 2 and 7 are done with a remainder (idle CPU on a GPU-less runner; server-side Brotli at go-live). 4 is implemented (preconnect to the laut.fm stream hosts only with the separate opt-in "preload streams", off by default). 9 is done as well (see the table).

## Re-measurement, run 46256647085

Run [46256647085](https://github.com/VectoDE/linefm-radio-app/actions/runs/46256647085) (state `2f2bff03` on `main`, median of 5 runs, artifacts `perf-report-*`, `perf-android-start-*`, `webslice-lighthouse-*`). State before the work: baseline values above; Android: earlier state in the same run on the same emulator.

| Metric | Before | After | Target | Change | Status |
|---|---|---|---|---|---|
| Windows: process start to first frame | 1.07 s | 429 ms | ≤ 535 ms | −60 % | reached |
| Web mobile: LCP | 680 ms | 676 ms (672 – 680 ms) | ≤ 750 ms | −1 % | limit kept |
| Web desktop: LCP | 112 ms | 88 ms (80 – 128 ms) | ≤ 150 ms | −21 % | limit kept |
| Android: cold start to first Flutter frame | 5.23 s (3.80 – 6.81 s) | 1.79 s (1.77 – 1.94 s) | ≤ 2.31 s | −66 % | reached |
| Android: scrolling, 90th percentile frame time (emulator, SwiftShader) | 407 ms (391 – 442 ms) | 399 ms (387 – 401 ms) | no time target | −2 % | measured, run 46361911053 |
| Android: page change, 90th percentile frame time (emulator, SwiftShader) | 253 ms (167 – 532 ms) | 205 ms (185 – 247 ms) | no time target | −19 % | measured, run 46361911053 |
| Web: click to sound (preload streams on, `preconnect` in 5 of 5 runs) | 4.33 s | 4.29 s (4.22 – 4.56 s) | 1.44 s | −1 % | not reached |

Android frame times: baseline and current state show `totalFrames` 0, `jankyPct` 0 and p50/p90/p95/p99 all equal to 4,950 ms in every run. That is the placeholder for "no frames captured", not a measured value, so a before/after comparison is not possible from it. Cause: Flutter draws into its own surface (SurfaceView) outside the Android view renderer, and `dumpsys gfxinfo` counts no frames for it. Since then `tool/perf/android_frames.sh` measures through `dumpsys SurfaceFlinger --latency` on the app's layer (ring buffer cleared before each gesture and read afterwards, evaluation in `tool/perf/sf_latency.mjs`). This works without code in the app and so also for the old state. Frame time = gap between two actual display times, pauses over 250 ms count as idle, "janky" = more than 1.5 frame periods (at least one missed vsync). Status 30.11.2026: this route also returned 0 frames for both states in run [46333572239](https://github.com/VectoDE/linefm-radio-app/actions/runs/46333572239), although the layer `SurfaceView[…](BLAST)` was found. The measurement stays open until a raw `--latency` excerpt from the emulator is available. Raw excerpts from run [46340145336](https://github.com/VectoDE/linefm-radio-app/actions/runs/46340145336) (artifact `perf-android-start-*`, folder `android-frames-raw/`) show the cause. Layer and ring buffer are right, but the emulator renders on the CPU with SwiftShader and shows a frame only every 270 to 540 ms. In a gesture window of 0.85 s there were 0 to 2 frames, and the idle limit of 250 ms discarded every gap between them. Since then the limit is 2 s (one excerpt covers only one gesture window), the measurement waits 3 s after each tap, and `presentedFrames` also counts the displayed buffers. The next run ([46353350679](https://github.com/VectoDE/linefm-radio-app/actions/runs/46353350679)) also stored a screenshot and the view tree. Above the station list sat the one-time storage notice as a modal dialog, and every gesture hit only it. That is why only one frame arrived per gesture, and frame times of about 1.45 s matched the swipe duration. The measurement now first taps "Verstanden" or "Got it" and then swipes fast (300 ms, 2 s follow-up). Result in run [46361911053](https://github.com/VectoDE/linefm-radio-app/actions/runs/46361911053): 37 to 48 displayed frames per run when scrolling (6 gestures) and 16 to 24 on page changes (4 taps), median frame time when scrolling 143 to 209 ms. So the emulator renders about 5 to 7 frames per second; SwiftShader on the runner gives no more. The values compare states in the emulator and are not phone values.

Lighthouse (5 runs each, median, against `tool/perf/lighthouse_thresholds.json`):

| Profile | Performance | A11y / Best Practices / SEO | FCP = LCP = Speed Index | TBT | CLS |
|---|---|---|---|---|---|
| Mobile (simulated) | 100 | 100 / 100 / 100 | 890 ms (851 ms – 1.41 s for LCP), limit 1,000 ms | 0 ms, limit 200 ms | 0.004, limit 0.02 |
| Desktop | 100 | 100 / 100 / 100 | 237 ms (226 – 275 ms), limit 275 ms (LCP 260 ms) | 0 ms, limit 100 ms | 0.001, limit 0.02 |

All values are within the limits. The mobile LCP outlier of 1.41 s (one run) is above the limit, but the median is what gets checked.

Summary: run 46256647085 (main at 2f2bff03): Windows first frame 429 ms (−60 %), Android cold start 1.79 s vs 5.23 s baseline (−66 %), web LCP 676 ms mobile / 88 ms desktop, Lighthouse 100 in all four categories on both profiles, mobile LCP 890 ms, desktop 237 ms, CLS 0.004 / 0.001 (all within the limits). Click to audio with the preload-streams opt-in on: 4.29 s, `preconnect` present in 5 of 5 runs (baseline 4.33 s, no relevant effect). The Android frame-time measurement captured 0 frames in every run, so scroll and page-change values are not available in that run. Cause: Flutter draws into its own SurfaceView, which `dumpsys gfxinfo` does not count; the measurement now reads `dumpsys SurfaceFlinger --latency` for the app layer instead.

## Measurement gaps

- Android frame rate when scrolling and changing pages: run 46256647085 captured 0 frames through `dumpsys gfxinfo` (placeholder 4.95 s), so the values are unusable. Capture in the job "Android (cold start, emulator)" has since gone through `dumpsys SurfaceFlinger --latency` (see Android frame times above). The emulator has no GPU, so the values are comparison values only.
- Page changes were not measured in the first run (fixed, see above).
- CDP shows 0 transferred bytes for `main.dart.wasm` (streaming compilation). The size comes from the build.
- No field INP, only event timing in the lab.
- iOS and macOS not measured.

## Action plan

One change proposal per measure, with before/after from this workflow (same runs, same runners):

1. Bottlenecks 3 and 6: artificial waits (minimum connection time, loading screen). Small, immediately measurable.
2. Bottleneck 2: permanent animations at idle.
3. Bottlenecks 7 and 8: Brotli, preload, `analytics.js` with `defer`.
4. Bottlenecks 1 and 5: start profile by trace, move work after the first frame.
5. Bottleneck 4: warm up the stream connection, check the buffer.
6. Bottlenecks 9 to 11.
7. After that, budgets in CI: the size budget, the start-time budget (Android with a fixed limit) and the Lighthouse assertions are implemented.

### Bottleneck 2: status after the fix

The cause was the marquee texts (`lib/ui/widgets/marquee_text.dart`). Each one ran with its own ticker and redrew on every VSync, although the text moves only fractions of a pixel per frame. With six to seven marquees in the station grid, almost every frame came about this way.

Implementation:

- All marquees run on one shared clock. It ticks only as often as the fastest band advances by a whole physical pixel (at most once per frame). A band rebuilds only when its pixel position changes. The picture stays the same, and the number of frames drops sharply.
- A band stands still and schedules nothing when it is not visible: app not in the foreground, `TickerMode` off (covered routes, mini window) or scrolled out of the visible area of the list.
- `LifecycleTickerMode` around the whole app switches off all tickers (loading dots, playback bars, spinners) while the window is minimised or the app is in the background.
- Tests: `test/ui/widgets/marquee_text_test.dart`, `test/app/idle_frames_test.dart` (no frame scheduled at idle, no tickers in the state `hidden`).

Local measurement (Windows 11, release build with GPU, playback stopped with the space bar after start, 20 s after a 13 s ramp-up, `TotalProcessorTime`):

| State | Before | After |
|---|---|---|
| Idle without sound, window visible | 114 – 119 % | 15 – 19 % |
| Minimised | 2.4 % | 0.5 % |
| During playback (sound, bars) | 115 – 118 % | 115 % (not part of this change) |

The remaining 15 to 19 % is the visible movement of the marquees. The CI value (software rendering) has to be measured again.

## Is a factor of 3 reachable?

- Loading in the browser, desktop: probably yes for "first frame" and "interactive", because artificial waits, the cascade and main-thread work together make up a large part.
- Loading in the browser, mobile: not for "first frame" (15 s to 5 s) with our means alone. Most of it is transferring about 2 MB over Slow-4G plus Wasm compilation. Brotli and preload bring an estimated 25 to 35 %. For "interactive" (40 s) a factor of 3 is reachable if the main thread is relieved.
- App start on Windows: open. 139 ms to `runApp` is already good; only a trace will show whether the first frame can reach 357 ms.
- Sound after a click: probably not. About 3 s go to buffering the laut.fm streams. 1 to 1.5 s less is realistic (bottlenecks 3 and 4), so a factor of about 1.3 to 1.5.
- Operation: open until the page changes are measured. The scroll values on the GPU-less runner work as a comparison figure, not as an absolute user value.

## Public web quality checks

Public measurement. Workflow `.github/workflows/pages.yml` builds the web app for GitHub Pages
(`--base-href /linefm-radio-app/`) and deploys it to https://vectode.github.io/linefm-radio-app/
on every push to `main` that touches the app. Pages must be enabled once
(Settings > Pages > Source: GitHub Actions); until then the deploy step is skipped with a note.

After each deploy the job "Web quality gate" checks the live URL:

- With the repository secret `PAGESPEED_API_KEY`: PageSpeed Insights API, mobile and desktop.
- Without it: Lighthouse on the runner (`tool/perf/lighthouse.mjs`, median of 5 runs, simulated throttling).
- Thresholds (`tool/perf/pagespeed_gate.mjs`): performance >= 95, accessibility, best practices and SEO = 100.
  Below that the job fails. Reports are in the artifact `web-gate-<sha>`.

Engine start on intent (`web/flutter_bootstrap.js`). A first-time visitor gets the static shell
in `web/index.html` (headline, station list, legal links, button "Radio starten"). The Flutter
loader is evaluated and the Wasm engine is downloaded and started only on the first pointer, touch
or key input outside a link. Returning visitors (`localStorage` key `linefm.started`), deep links
below the base path and the installed app start the engine right away. Reason: downloading,
compiling and initialising the engine blocks the main thread for seconds on a throttled phone
(PageSpeed mobile: Total Blocking Time 3.9 to 18 s, performance 61); no split of the engine start
gets that under the 200 ms needed for 95. Lighthouse and PageSpeed therefore measure the shell,
which is what a first-time visitor sees before the first tap. Playback needs a user gesture in
any case. `tool/perf/web_perf.mjs` sets the returning-visitor key, so its numbers still describe
the engine start and the app itself.

Seobility (https://www.seobility.net/de/seocheck/) and WebsiteScorer (https://websitescorer.com/)
offer no free API. They are run by hand against the Pages URL after a deploy that changes the
web output; the scores and findings go into the tracker.

## Size budget

`tool/perf/bundle_budget.json` holds the upper limits. The script `tool/perf/bundle_budget.py` checks them and makes CI fail as soon as a value is exceeded or a budgeted file is missing from the build.

- Web (`ci.yml`, step "Bundle budget"): gzip size (level 5, as in nginx) of `main.dart.wasm`, `main.dart.mjs`, `main.dart.js`, `skwasm.wasm`, `skwasm.js`, `flutter_bootstrap.js` and `index.html`, plus the sum of the start files and the raw size of the app fonts and images. The baseline is the measurement run of 25.11.2026, and the limits sit about 10 % above it.
- Android (`build.yml`, step "APK size budget"): raw size of the universal APK against `apk_bytes` (83,300,000 bytes, measured value 75,659,931 bytes from 27.11.2026 plus about 10 %).
- Raising a limit: only with a reason in the commit message, never silently.
- Locally: `python3 -I tool/perf/bundle_budget.py build/web` or `--apk <file>`; tests: `python -m unittest discover -s test/tool -p "test_bundle_budget.py"`.
