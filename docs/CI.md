# CI und Releases

Diese Seite wird aus `.github/workflows/` erzeugt: `python3 tool/ci_diagrams.py`. Die CI prüft mit `--check`, dass sie aktuell ist. Bitte nur außerhalb der Markierungen von Hand ändern.

## Stacks: schwere Jobs nur oben

Bei Änderungsvorschlägen aus Branches `stack/…` laufen die neun Pflichtprüfungen des Rulesets `main-schutz` immer. Schwere Jobs ohne Pflichtstatus (Plattform-Builds, macOS, iOS, Emulator, Performance, Lighthouse, Proben, DAST, Last, Flatpak, Snap, Widget-Nachweise, Release-Prüfung) laufen nur mit dem Label `full-ci`, das auf dem obersten Änderungsvorschlag des Stacks sitzt. Push auf `main`, Zeitpläne und manuelle Starts sind nicht betroffen; die Log-Gates überspringen Jobs ohne Protokoll. Details: [DEVELOPMENT.md](DEVELOPMENT.md#ci-bei-gestapelten-änderungsvorschlägen-stacks).

## Laufzeit messen

`python3 tool/ci/workflow_durations.py` liest die letzten erfolgreichen Läufe auf `main` und an Änderungsvorschlägen (nur lesend über `gh`) und gibt je Workflow und Job den Median samt den drei langsamsten Schritten aus. Vor und nach einer Beschleunigung messen und beide Tabellen vergleichen. Eine Beschleunigung darf keine Prüfung, keinen Pflichtstatus und keinen Jobnamen entfernen; Release-Builds stellen nie einen Cache wieder her.

Die Konfigurationsprüfung im Job „Analyze“ startet die Dart-VM direkt mit `--packages=.dart_tool/package_config.json`. `dart run` würde vorher alle Native-Asset-Hooks gegen GTK bauen (Systempakete plus gut eine Minute), obwohl die Prüfung nur reinen Dart-Code liest. Lokal funktioniert weiterhin `dart run tool/check_config.dart`.

## Nur auf main

Diese Jobs und Workflows laufen bewusst nicht an Änderungsvorschlägen. Ihr Fehlschlag zeigt sich erst nach dem Merge, deshalb gehören rote `main`-Läufe in den nächsten Änderungsvorschlag.

| Job oder Workflow | Bedingung | Grund |
| --- | --- | --- |
| Release (`release.yml`, Job „Compute version“ und alles danach) | `github.ref == 'refs/heads/main'` | Releases entstehen nur aus `main`, auch bei manuellem Start. Signieren und Veröffentlichen brauchen Geheimnisse und die Umgebung `release`. |
| Pages (`pages.yml`, Job „Deploy to GitHub Pages“) | kein Änderungsvorschlag und `main` | Der Bau läuft am Vorschlag, die Veröffentlichung nur von `main`, weil die Umgebung `github-pages` auf diesen Branch beschränkt ist. |
| CodeQL (`codeql.yml`, Job „CodeQL java-kotlin“) | nur Zeitplan und manueller Start | Die Analyse dauert bis zu 60 Minuten und würde jeden Vorschlag blockieren. |
| Store Snap (`store-snap.yml`, Schritte zum Hochladen) | kein Änderungsvorschlag | Der Bau läuft an Vorschlägen als Probe, Zugangsdaten für den Store gibt es nur außerhalb davon. |
| Wiki sync (`wiki-sync.yml`) | Push auf `main` mit Änderungen unter `docs/` | Das Wiki wird aus `docs/` erzeugt; ein Vorschlag darf es nicht verändern. |
| OpenSSF Scorecard (`scorecard.yml`) | Push auf `main`, Zeitplan, Schutzregel geändert | Scorecard bewertet den Standard-Branch und veröffentlicht nur von dort. |
| Security findings (`security-alerts.yml`) | `workflow_run` auf `main`, Zeitplan | Gleicht die Funde der Scanner mit den Tickets ab, nachdem sie auf `main` gelaufen sind. |
| Reopen unfinished tickets (`reopen-unfinished-tickets.yml`) | Ticket geschlossen | Hängt am Ticket, nicht am Code. |
| Uptime, Stale, Store policy watch | Zeitplan und manueller Start | Prüfen den Betrieb und fremde Richtlinien, nicht den Code. |
| Deploy Web, Flathub preparation, Store Apple, Google, Microsoft | Aufruf aus dem Release | Reine Wiederverwendung; ohne Release-Tag laufen sie nicht. |

Alle schweren Jobs ohne Pflichtstatus laufen an Vorschlägen aus `stack/…`-Branches außerdem nur mit dem Label `full-ci` (siehe oben).

<!-- ci-diagrams:de:start -->
### Auslöser und Workflows

Gestrichelte Pfeile: Der Workflow startet nur, wenn sich passende Pfade ändern. Aufrufe anderer Workflows sind beschriftet.

```mermaid
flowchart LR
  t_pr(["Änderungsvorschlag (pull_request)"])
  t_pr --> wf_a11y["Accessibility / a11y.yml"]
  t_pr --> wf_branch_cleanup["Branch Cleanup / branch-cleanup.yml"]
  t_pr -.-> wf_build_scripts["Build scripts / build-scripts.yml"]
  t_pr --> wf_build["Build / build.yml"]
  t_pr --> wf_ci["CI / ci.yml"]
  t_pr --> wf_codeql["CodeQL / codeql.yml"]
  t_pr -.-> wf_dast["DAST / dast.yml"]
  t_pr -.-> wf_flatpak_check["Flatpak check / flatpak-check.yml"]
  t_pr -.-> wf_hosting_headers["Hosting headers / hosting-headers.yml"]
  t_pr -.-> wf_itest_linux["Linux integration test / itest-linux.yml"]
  t_pr -.-> wf_itest_windows["Windows integration test / itest-windows.yml"]
  t_pr --> wf_labeler["Labeler / labeler.yml"]
  t_pr -.-> wf_load["Load test / load.yml"]
  t_pr -.-> wf_pages["Pages / pages.yml"]
  t_pr -.-> wf_performance["Performance / performance.yml"]
  t_pr --> wf_pr_meta["Proposal title and release note / pr-meta.yml"]
  t_pr -.-> wf_repo_settings["Repository settings / repo-settings.yml"]
  t_pr -.-> wf_screenshots["Screenshots / screenshots.yml"]
  t_pr --> wf_semgrep["Semgrep / semgrep.yml"]
  t_pr --> wf_snyk["Snyk / snyk.yml"]
  t_pr --> wf_sonar["SonarCloud / sonar.yml"]
  t_pr --> wf_store_snap["Store Snap / store-snap.yml"]
  t_pr --> wf_supply_chain["Supply Chain / supply-chain.yml"]
  t_pr -.-> wf_verify_release["Verify release signatures / verify-release.yml"]
  t_pr -.-> wf_widget_evidence["Widget evidence / widget-evidence.yml"]
  t_pr -.-> wf_zap["ZAP / zap.yml"]
  t_label_ci_apple(["Label ci:apple"])
  t_label_ci_apple --> wf_build["Build / build.yml"]
  t_label_full_ci(["Label full-ci"])
  t_label_full_ci --> wf_a11y["Accessibility / a11y.yml"]
  t_label_full_ci --> wf_build_scripts["Build scripts / build-scripts.yml"]
  t_label_full_ci --> wf_build["Build / build.yml"]
  t_label_full_ci --> wf_ci["CI / ci.yml"]
  t_label_full_ci --> wf_dast["DAST / dast.yml"]
  t_label_full_ci --> wf_flatpak_check["Flatpak check / flatpak-check.yml"]
  t_label_full_ci --> wf_itest_linux["Linux integration test / itest-linux.yml"]
  t_label_full_ci --> wf_itest_windows["Windows integration test / itest-windows.yml"]
  t_label_full_ci --> wf_load["Load test / load.yml"]
  t_label_full_ci --> wf_pages["Pages / pages.yml"]
  t_label_full_ci --> wf_performance["Performance / performance.yml"]
  t_label_full_ci --> wf_store_snap["Store Snap / store-snap.yml"]
  t_label_full_ci --> wf_verify_release["Verify release signatures / verify-release.yml"]
  t_label_full_ci --> wf_widget_evidence["Widget evidence / widget-evidence.yml"]
  t_label_full_ci --> wf_zap["ZAP / zap.yml"]
  t_push_main(["Push auf main"])
  t_push_main --> wf_a11y["Accessibility / a11y.yml"]
  t_push_main -.-> wf_build_scripts["Build scripts / build-scripts.yml"]
  t_push_main --> wf_ci["CI / ci.yml"]
  t_push_main --> wf_codeql["CodeQL / codeql.yml"]
  t_push_main --> wf_dast["DAST / dast.yml"]
  t_push_main -.-> wf_hosting_headers["Hosting headers / hosting-headers.yml"]
  t_push_main -.-> wf_pages["Pages / pages.yml"]
  t_push_main --> wf_release["Release / release.yml"]
  t_push_main --> wf_scorecard["OpenSSF Scorecard / scorecard.yml"]
  t_push_main -.-> wf_screenshots["Screenshots / screenshots.yml"]
  t_push_main --> wf_semgrep["Semgrep / semgrep.yml"]
  t_push_main --> wf_snyk["Snyk / snyk.yml"]
  t_push_main --> wf_sonar["SonarCloud / sonar.yml"]
  t_push_main --> wf_supply_chain["Supply Chain / supply-chain.yml"]
  t_push_main -.-> wf_wiki_sync["Wiki sync / wiki-sync.yml"]
  t_push_main --> wf_zap["ZAP / zap.yml"]
  t_schedule(["Zeitplan (cron)"])
  t_schedule --> wf_a11y["Accessibility / a11y.yml"]
  t_schedule --> wf_branch_cleanup["Branch Cleanup / branch-cleanup.yml"]
  t_schedule --> wf_ci["CI / ci.yml"]
  t_schedule --> wf_codeql["CodeQL / codeql.yml"]
  t_schedule --> wf_dast["DAST / dast.yml"]
  t_schedule --> wf_itest_linux["Linux integration test / itest-linux.yml"]
  t_schedule --> wf_itest_windows["Windows integration test / itest-windows.yml"]
  t_schedule --> wf_load["Load test / load.yml"]
  t_schedule --> wf_observatory["HTTP Observatory / observatory.yml"]
  t_schedule --> wf_performance["Performance / performance.yml"]
  t_schedule --> wf_release["Release / release.yml"]
  t_schedule --> wf_repo_settings["Repository settings / repo-settings.yml"]
  t_schedule --> wf_scorecard["OpenSSF Scorecard / scorecard.yml"]
  t_schedule --> wf_security_alerts["Security findings / security-alerts.yml"]
  t_schedule --> wf_semgrep["Semgrep / semgrep.yml"]
  t_schedule --> wf_snyk["Snyk / snyk.yml"]
  t_schedule --> wf_sonar["SonarCloud / sonar.yml"]
  t_schedule --> wf_stale["Stale / stale.yml"]
  t_schedule --> wf_store_policy_watch["Store policy watch / store-policy-watch.yml"]
  t_schedule --> wf_supply_chain["Supply Chain / supply-chain.yml"]
  t_schedule --> wf_uptime["Uptime / uptime.yml"]
  t_schedule --> wf_zap["ZAP / zap.yml"]
  t_dispatch(["Manuell (workflow_dispatch)"])
  t_dispatch --> wf_a11y["Accessibility / a11y.yml"]
  t_dispatch --> wf_branch_cleanup["Branch Cleanup / branch-cleanup.yml"]
  t_dispatch --> wf_build_scripts["Build scripts / build-scripts.yml"]
  t_dispatch --> wf_build["Build / build.yml"]
  t_dispatch --> wf_ci["CI / ci.yml"]
  t_dispatch --> wf_codeql["CodeQL / codeql.yml"]
  t_dispatch --> wf_dast["DAST / dast.yml"]
  t_dispatch --> wf_deploy_web["Deploy Web / deploy-web.yml"]
  t_dispatch --> wf_flathub_prep["Flathub preparation / flathub-prep.yml"]
  t_dispatch --> wf_flatpak_check["Flatpak check / flatpak-check.yml"]
  t_dispatch --> wf_hosting_headers["Hosting headers / hosting-headers.yml"]
  t_dispatch --> wf_itest_linux["Linux integration test / itest-linux.yml"]
  t_dispatch --> wf_itest_windows["Windows integration test / itest-windows.yml"]
  t_dispatch --> wf_load["Load test / load.yml"]
  t_dispatch --> wf_observatory["HTTP Observatory / observatory.yml"]
  t_dispatch --> wf_pages["Pages / pages.yml"]
  t_dispatch --> wf_performance["Performance / performance.yml"]
  t_dispatch --> wf_release["Release / release.yml"]
  t_dispatch --> wf_repo_settings["Repository settings / repo-settings.yml"]
  t_dispatch --> wf_scorecard["OpenSSF Scorecard / scorecard.yml"]
  t_dispatch --> wf_screenshots["Screenshots / screenshots.yml"]
  t_dispatch --> wf_security_alerts["Security findings / security-alerts.yml"]
  t_dispatch --> wf_semgrep["Semgrep / semgrep.yml"]
  t_dispatch --> wf_snyk["Snyk / snyk.yml"]
  t_dispatch --> wf_sonar["SonarCloud / sonar.yml"]
  t_dispatch --> wf_stale["Stale / stale.yml"]
  t_dispatch --> wf_store_apple["Store Apple / store-apple.yml"]
  t_dispatch --> wf_store_google["Store Google Play / store-google.yml"]
  t_dispatch --> wf_store_microsoft["Store Microsoft / store-microsoft.yml"]
  t_dispatch --> wf_store_policy_watch["Store policy watch / store-policy-watch.yml"]
  t_dispatch --> wf_store_snap["Store Snap / store-snap.yml"]
  t_dispatch --> wf_supply_chain["Supply Chain / supply-chain.yml"]
  t_dispatch --> wf_uptime["Uptime / uptime.yml"]
  t_dispatch --> wf_verify_release["Verify release signatures / verify-release.yml"]
  t_dispatch --> wf_widget_evidence["Widget evidence / widget-evidence.yml"]
  t_dispatch --> wf_wiki_sync["Wiki sync / wiki-sync.yml"]
  t_dispatch --> wf_zap["ZAP / zap.yml"]
  t_call(["Aufruf durch anderen Workflow"])
  t_call --> wf_build["Build / build.yml"]
  t_call --> wf_deploy_web["Deploy Web / deploy-web.yml"]
  t_call --> wf_flathub_prep["Flathub preparation / flathub-prep.yml"]
  t_call --> wf_store_apple["Store Apple / store-apple.yml"]
  t_call --> wf_store_google["Store Google Play / store-google.yml"]
  t_call --> wf_store_microsoft["Store Microsoft / store-microsoft.yml"]
  t_call --> wf_store_snap["Store Snap / store-snap.yml"]
  t_workflow_run(["Nach Abschluss anderer Workflows"])
  t_workflow_run --> wf_security_alerts["Security findings / security-alerts.yml"]
  t_branch_protection_rule(["Branch-Schutzregel geändert"])
  t_branch_protection_rule --> wf_scorecard["OpenSSF Scorecard / scorecard.yml"]
  t_issues(["Ticket geschlossen"])
  t_issues --> wf_reopen_unfinished_tickets["Reopen unfinished tickets / reopen-unfinished-tickets.yml"]
  t_release(["Ereignis release"])
  t_release --> wf_verify_release["Verify release signatures / verify-release.yml"]
  wf_release -->|"ruft auf"| wf_build
  wf_release -->|"ruft auf"| wf_store_google
  wf_release -->|"ruft auf"| wf_store_snap
  wf_release -->|"ruft auf"| wf_store_microsoft
  wf_release -->|"ruft auf"| wf_flathub_prep
  wf_release -->|"ruft auf"| wf_store_apple
  wf_release -->|"ruft auf"| wf_deploy_web
  wf_codeql -.-> t_workflow_run
  wf_semgrep -.-> t_workflow_run
  wf_scorecard -.-> t_workflow_run
  wf_supply_chain -.-> t_workflow_run
```

### Jobs je Workflow

Jobs ohne Pfeil dazwischen laufen parallel. Das gelbe Sechseck ist das Log-Gate: Es läuft immer zuletzt und lässt den Lauf scheitern, wenn ein Job Warnungen oder Fehler im Log hat. Doppelt umrandete Kästen rufen einen anderen Workflow auf.

#### Accessibility (`a11y.yml`)

```mermaid
flowchart LR
  j_axe["axe (WCAG 2.2, Web)"]
  j_analytics["Google tag check (test IDs)"]
  j_stations_variant["Stations variant (Web)"]
  j_android_tree["Android accessibility tree and TalkBack (emulator)"]
  j_ios_audit["iOS accessibility audit (simulator)"]
  j_log_gate{{"Log gate"}}
  j_axe -.-> j_log_gate
  j_analytics -.-> j_log_gate
  j_stations_variant -.-> j_log_gate
  j_android_tree -.-> j_log_gate
  j_ios_audit -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Branch Cleanup (`branch-cleanup.yml`)

```mermaid
flowchart LR
  j_cleanup["Branch Cleanup"]
```

#### Build scripts (`build-scripts.yml`)

```mermaid
flowchart LR
  j_windows["build.ps1 (Windows, web)"]
  j_linux["build.sh (Linux, web)"]
  j_log_gate{{"Log gate"}}
  j_windows -.-> j_log_gate
  j_linux -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Build (`build.yml`)

```mermaid
flowchart LR
  j_meta["Version and secret gates"]
  j_android["Android (APK + AAB)"]
  j_android_scan["Android security scan (MobSF, apkleaks)"]
  j_web["Web"]
  j_linux["Linux (x64 tar.gz, deb, rpm, AppImage, installer)"]
  j_windows["Windows (ZIP, MSIX, Installer)"]
  j_macos_setup_ui["macOS setup UI"]
  j_macos_app["macOS app"]
  j_macos["macOS (DMG)"]
  j_ios["iOS (compile check, no signing)"]
  j_log_gate{{"Build log gate"}}
  j_meta --> j_android
  j_meta --> j_android_scan
  j_android --> j_android_scan
  j_meta --> j_web
  j_meta --> j_linux
  j_meta --> j_windows
  j_meta --> j_macos_setup_ui
  j_meta --> j_macos_app
  j_meta --> j_macos
  j_macos_app --> j_macos
  j_macos_setup_ui --> j_macos
  j_meta --> j_ios
  j_meta -.-> j_log_gate
  j_android -.-> j_log_gate
  j_android_scan -.-> j_log_gate
  j_web -.-> j_log_gate
  j_linux -.-> j_log_gate
  j_windows -.-> j_log_gate
  j_macos_setup_ui -.-> j_log_gate
  j_macos_app -.-> j_log_gate
  j_macos -.-> j_log_gate
  j_ios -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### CI (`ci.yml`)

```mermaid
flowchart LR
  j_analyze["Analyze (format + analyzer)"]
  j_mermaid["Mermaid diagrams"]
  j_test["Tests"]
  j_integration["Integration test (playback flow)"]
  j_goldens["Golden tests (Windows)"]
  j_l10n_check["Check translations"]
  j_web_smoke["Web build (smoke)"]
  j_hosting_config["Hosting config"]
  j_hosting_smoke["Hosting smoke (*)"]
  j_flathub_metadata["Flathub metadata"]
  j_log_gate{{"Build log gate"}}
  j_web_smoke --> j_hosting_smoke
  j_analyze -.-> j_log_gate
  j_test -.-> j_log_gate
  j_integration -.-> j_log_gate
  j_goldens -.-> j_log_gate
  j_l10n_check -.-> j_log_gate
  j_web_smoke -.-> j_log_gate
  j_hosting_config -.-> j_log_gate
  j_hosting_smoke -.-> j_log_gate
  j_flathub_metadata -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### CodeQL (`codeql.yml`)

```mermaid
flowchart LR
  j_actions["CodeQL actions"]
  j_java_kotlin["CodeQL java-kotlin"]
  j_swift["CodeQL swift"]
  j_log_gate{{"Log gate"}}
  j_actions -.-> j_log_gate
  j_java_kotlin -.-> j_log_gate
  j_swift -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### DAST (`dast.yml`)

```mermaid
flowchart LR
  j_nikto["nikto (web build on localhost)"]
  j_testssl["testssl.sh (nginx TLS config on localhost)"]
  j_dependency_check["OWASP dependency-check"]
  j_log_gate{{"Log gate"}}
  j_nikto -.-> j_log_gate
  j_testssl -.-> j_log_gate
  j_dependency_check -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Deploy Web (`deploy-web.yml`)

```mermaid
flowchart LR
  j_plan["Determine targets"]
  j_cloudflare["Cloudflare Pages"]
  j_ssh["SSH (nginx/Traefik)"]
  j_plesk["Plesk (SSH)"]
  j_log_gate{{"Log gate"}}
  j_plan --> j_cloudflare
  j_plan --> j_ssh
  j_plan --> j_plesk
  j_plan -.-> j_log_gate
  j_cloudflare -.-> j_log_gate
  j_ssh -.-> j_log_gate
  j_plesk -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Flathub preparation (`flathub-prep.yml`)

```mermaid
flowchart LR
  j_pin_screenshots["Pin screenshots"]
  j_prep["Fill manifest"]
  j_log_gate{{"Log gate"}}
  j_pin_screenshots --> j_prep
  j_prep -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Flatpak check (`flatpak-check.yml`)

```mermaid
flowchart LR
  j_sources["Generate offline sources"]
  j_flatpak["Build Flatpak and check licenses"]
  j_log_gate{{"Log gate"}}
  j_sources --> j_flatpak
  j_sources -.-> j_log_gate
  j_flatpak -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Hosting headers (`hosting-headers.yml`)

```mermaid
flowchart LR
  j_consistency["Header consistency"]
```

#### Linux integration test (`itest-linux.yml`)

```mermaid
flowchart LR
  j_linux_keyboard["Linux keyboard shortcuts (Xvfb)"]
  j_log_gate{{"Log gate"}}
  j_linux_keyboard -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Windows integration test (`itest-windows.yml`)

```mermaid
flowchart LR
  j_windows_integration["Windows integration test"]
  j_title_bar_probe["Windows title bar probe"]
  j_stations_variant["Windows stations variant"]
  j_log_gate{{"Log gate"}}
  j_windows_integration -.-> j_log_gate
  j_title_bar_probe -.-> j_log_gate
  j_stations_variant -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Labeler (`labeler.yml`)

```mermaid
flowchart LR
  j_label["Label by paths"]
```

#### Load test (`load.yml`)

```mermaid
flowchart LR
  j_k6["k6 (web build on localhost)"]
  j_log_gate{{"Log gate"}}
  j_k6 -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### HTTP Observatory (`observatory.yml`)

```mermaid
flowchart LR
  j_scan["Observatory grade"]
  j_log_gate{{"Log gate"}}
  j_scan -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Pages (`pages.yml`)

```mermaid
flowchart LR
  j_docs["Build docs site"]
  j_build["Build web for Pages"]
  j_deploy["Deploy to GitHub Pages"]
  j_gate["Web quality gate"]
  j_competitors["Competitor comparison (PageSpeed API)"]
  j_log_gate{{"Log gate"}}
  j_docs --> j_build
  j_build --> j_deploy
  j_deploy --> j_gate
  j_docs -.-> j_log_gate
  j_build -.-> j_log_gate
  j_deploy -.-> j_log_gate
  j_gate -.-> j_log_gate
  j_competitors -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Performance (`performance.yml`)

```mermaid
flowchart LR
  j_web_build["Web build"]
  j_web_measure["Web measure (*)"]
  j_web["Web (Lighthouse + Playwright)"]
  j_web_autoplay["Web autoplay (*)"]
  j_windows["Windows (start, memory, CPU, audio)"]
  j_android["Android (sizes)"]
  j_android_start["Android (cold start, emulator)"]
  j_report["Report"]
  j_budget["Start-time budget"]
  j_log_gate{{"Log gate"}}
  j_web_build --> j_web_measure
  j_web_measure --> j_web
  j_web_build --> j_web_autoplay
  j_web --> j_report
  j_windows --> j_report
  j_android --> j_report
  j_android_start --> j_report
  j_web --> j_budget
  j_windows --> j_budget
  j_android_start --> j_budget
  j_web_build -.-> j_log_gate
  j_web_measure -.-> j_log_gate
  j_web -.-> j_log_gate
  j_web_autoplay -.-> j_log_gate
  j_windows -.-> j_log_gate
  j_android -.-> j_log_gate
  j_android_start -.-> j_log_gate
  j_report -.-> j_log_gate
  j_budget -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Proposal title and release note (`pr-meta.yml`)

```mermaid
flowchart LR
  j_check["Conventional title and release note"]
```

#### Release (`release.yml`)

```mermaid
flowchart LR
  j_version["Compute version"]
  j_build[["Build -> build.yml"]]
  j_web_images["Web share images"]
  j_sign["Checksums, attestation and signature"]
  j_updater_signature["Updater signature (Ed25519)"]
  j_publish["Publish release"]
  j_google_play[["Google Play -> store-google.yml"]]
  j_snap_store[["Snap Store -> store-snap.yml"]]
  j_microsoft_store[["Microsoft Store -> store-microsoft.yml"]]
  j_flathub_prep[["Flathub preparation -> flathub-prep.yml"]]
  j_apple_stores[["Apple (TestFlight, Mac App Store) -> store-apple.yml"]]
  j_deploy_web[["Web deploy -> deploy-web.yml"]]
  j_log_gate{{"Log gate"}}
  j_version --> j_build
  j_version --> j_web_images
  j_version --> j_sign
  j_build --> j_sign
  j_web_images --> j_sign
  j_version --> j_updater_signature
  j_sign --> j_updater_signature
  j_version --> j_publish
  j_sign --> j_publish
  j_updater_signature --> j_publish
  j_version --> j_google_play
  j_publish --> j_google_play
  j_version --> j_snap_store
  j_publish --> j_snap_store
  j_version --> j_microsoft_store
  j_publish --> j_microsoft_store
  j_version --> j_flathub_prep
  j_publish --> j_flathub_prep
  j_version --> j_apple_stores
  j_publish --> j_apple_stores
  j_version --> j_deploy_web
  j_publish --> j_deploy_web
  j_version -.-> j_log_gate
  j_build -.-> j_log_gate
  j_sign -.-> j_log_gate
  j_publish -.-> j_log_gate
  j_google_play -.-> j_log_gate
  j_snap_store -.-> j_log_gate
  j_microsoft_store -.-> j_log_gate
  j_flathub_prep -.-> j_log_gate
  j_apple_stores -.-> j_log_gate
  j_deploy_web -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Reopen unfinished tickets (`reopen-unfinished-tickets.yml`)

```mermaid
flowchart LR
  j_reopen["Check for open tasks"]
  j_log_gate{{"Log gate"}}
  j_reopen -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Repository settings (`repo-settings.yml`)

```mermaid
flowchart LR
  j_drift["Compare settings with the target state"]
```

#### OpenSSF Scorecard (`scorecard.yml`)

```mermaid
flowchart LR
  j_analysis["Scorecard analysis"]
  j_summary["Scorecard summary"]
  j_log_gate{{"Log gate"}}
  j_analysis --> j_summary
  j_analysis -.-> j_log_gate
  j_summary -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Screenshots (`screenshots.yml`)

```mermaid
flowchart LR
  j_capture_web["Capture web"]
  j_capture_android["Capture Android (*)"]
  j_capture_windows["Capture Windows"]
  j_capture_linux["Capture Linux"]
  j_capture_macos["Capture macOS"]
  j_capture_ios["Capture iOS (*)"]
  j_capture_installers["Capture installer UI"]
  j_publish["Publish gallery and screenshots branch"]
  j_log_gate{{"Log gate"}}
  j_capture_web --> j_publish
  j_capture_android --> j_publish
  j_capture_windows --> j_publish
  j_capture_linux --> j_publish
  j_capture_macos --> j_publish
  j_capture_ios --> j_publish
  j_capture_installers --> j_publish
  j_capture_web -.-> j_log_gate
  j_capture_android -.-> j_log_gate
  j_capture_windows -.-> j_log_gate
  j_capture_linux -.-> j_log_gate
  j_capture_macos -.-> j_log_gate
  j_capture_ios -.-> j_log_gate
  j_capture_installers -.-> j_log_gate
  j_publish -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Security findings (`security-alerts.yml`)

```mermaid
flowchart LR
  j_sync["Sync alerts with tickets"]
  j_log_gate{{"Log gate"}}
  j_sync -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Semgrep (`semgrep.yml`)

```mermaid
flowchart LR
  j_scan["Semgrep CE"]
  j_log_gate{{"Log gate"}}
  j_scan -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Snyk (`snyk.yml`)

```mermaid
flowchart LR
  j_scan["Snyk test and code test"]
  j_log_gate{{"Log gate"}}
  j_scan -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### SonarCloud (`sonar.yml`)

```mermaid
flowchart LR
  j_scan["SonarCloud scan"]
  j_log_gate{{"Log gate"}}
  j_scan -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Stale (`stale.yml`)

```mermaid
flowchart LR
  j_stale["Mark inactive items"]
```

#### Store Apple (`store-apple.yml`)

```mermaid
flowchart LR
  j_gate["Secret gate"]
  j_ios["iOS TestFlight"]
  j_macos["Mac App Store"]
  j_log_gate{{"Log gate"}}
  j_gate --> j_ios
  j_gate --> j_macos
  j_gate -.-> j_log_gate
  j_ios -.-> j_log_gate
  j_macos -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Store Google Play (`store-google.yml`)

```mermaid
flowchart LR
  j_upload["Google Play (*)"]
  j_log_gate{{"Log gate"}}
  j_upload -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Store Microsoft (`store-microsoft.yml`)

```mermaid
flowchart LR
  j_gate["Secret gate"]
  j_submit["Submit to Microsoft Store"]
  j_log_gate{{"Log gate"}}
  j_gate --> j_submit
  j_gate -.-> j_log_gate
  j_submit -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Store policy watch (`store-policy-watch.yml`)

```mermaid
flowchart LR
  j_watch["Check policy pages"]
  j_log_gate{{"Log gate"}}
  j_watch -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Store Snap (`store-snap.yml`)

```mermaid
flowchart LR
  j_gate["Secret gate"]
  j_publish["Build snap"]
  j_log_gate{{"Log gate"}}
  j_gate --> j_publish
  j_gate -.-> j_log_gate
  j_publish -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Supply Chain (`supply-chain.yml`)

```mermaid
flowchart LR
  j_osv["OSV (pubspec.lock, a11y tool)"]
  j_osv_native["OSV (native plugin lock files)"]
  j_gitleaks["Secret scan (gitleaks)"]
  j_trivy["Trivy (filesystem, configuration, web container)"]
  j_workflows["Workflow check (zizmor, actionlint)"]
  j_dependency_review["Dependency review"]
  j_log_gate{{"Log gate"}}
  j_osv -.-> j_log_gate
  j_osv_native -.-> j_log_gate
  j_gitleaks -.-> j_log_gate
  j_trivy -.-> j_log_gate
  j_workflows -.-> j_log_gate
  j_dependency_review -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Uptime (`uptime.yml`)

```mermaid
flowchart LR
  j_probe["Check availability"]
  j_log_gate{{"Log gate"}}
  j_probe -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Verify release signatures (`verify-release.yml`)

```mermaid
flowchart LR
  j_verify["cosign matrix"]
  j_log_gate{{"Log gate"}}
  j_verify -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Widget evidence (`widget-evidence.yml`)

```mermaid
flowchart LR
  j_ios_widget["iOS widget light and dark"]
  j_macos_desktop["macOS Gatekeeper, title bar and icon"]
  j_linux_desktop["Linux title bar light and dark"]
  j_log_gate{{"Widget evidence log gate"}}
  j_ios_widget -.-> j_log_gate
  j_macos_desktop -.-> j_log_gate
  j_linux_desktop -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Wiki sync (`wiki-sync.yml`)

```mermaid
flowchart LR
  j_sync["Generate and push wiki"]
  j_log_gate{{"Log gate"}}
  j_sync -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### ZAP (`zap.yml`)

```mermaid
flowchart LR
  j_baseline["ZAP baseline (web build on localhost)"]
```

### Vom Änderungsvorschlag bis in die Stores

Das Diagramm zeigt alle Workflows, die am Vorschlag laufen. Welche davon den Merge blockieren, legt das Ruleset für main auf GitHub fest.

```mermaid
flowchart TD
  pr(["Änderungsvorschlag (pull_request)"])
  pr --> checks["Prüfungen am Vorschlag:<br/>a11y.yml<br/>branch-cleanup.yml<br/>build-scripts.yml<br/>build.yml<br/>ci.yml<br/>codeql.yml<br/>dast.yml<br/>flatpak-check.yml<br/>hosting-headers.yml<br/>itest-linux.yml<br/>itest-windows.yml<br/>labeler.yml<br/>load.yml<br/>pages.yml<br/>performance.yml<br/>pr-meta.yml<br/>repo-settings.yml<br/>screenshots.yml<br/>semgrep.yml<br/>snyk.yml<br/>sonar.yml<br/>store-snap.yml<br/>supply-chain.yml<br/>verify-release.yml<br/>widget-evidence.yml<br/>zap.yml"]
  checks --> merge{{"Merge in main"}}
  merge --> main["Läufe auf main:<br/>a11y.yml<br/>build-scripts.yml<br/>ci.yml<br/>codeql.yml<br/>dast.yml<br/>hosting-headers.yml<br/>pages.yml<br/>scorecard.yml<br/>screenshots.yml<br/>semgrep.yml<br/>snyk.yml<br/>sonar.yml<br/>supply-chain.yml<br/>wiki-sync.yml<br/>zap.yml"]
  merge --> r_start(["Release: release.yml"])
  r_version["Compute version"]
  r_build["Build (build.yml)"]
  r_version --> r_build
  r_web_images["Web share images"]
  r_version --> r_web_images
  r_sign["Checksums, attestation and signature"]
  r_build --> r_sign
  r_web_images --> r_sign
  r_sign --- r_sign_sbom[/"SBOM (SPDX, CycloneDX)"/]
  r_sign --- r_sign_prov[/"Build-Provenance attestiert"/]
  r_sign --- r_sign_cosign[/"cosign-Signatur (keyless)"/]
  r_updater_signature["Updater signature (Ed25519)"]
  r_sign --> r_updater_signature
  r_updater_signature --- r_updater_signature_prov[/"Build-Provenance attestiert"/]
  r_updater_signature --- r_updater_signature_cosign[/"cosign-Signatur (keyless)"/]
  r_publish["Publish release"]
  r_updater_signature --> r_publish
  r_publish --> gh_release[("GitHub-Release (Vorabversion oder stabil)")]
  r_google_play["Google Play (store-google.yml)<br/>nur stabile Version"]
  r_publish --> r_google_play
  r_snap_store["Snap Store (store-snap.yml)<br/>nur stabile Version"]
  r_publish --> r_snap_store
  r_microsoft_store["Microsoft Store (store-microsoft.yml)<br/>nur stabile Version"]
  r_publish --> r_microsoft_store
  r_flathub_prep["Flathub preparation (flathub-prep.yml)<br/>nur stabile Version"]
  r_publish --> r_flathub_prep
  r_apple_stores["Apple (TestFlight, Mac App Store) (store-apple.yml)<br/>nur stabile Version"]
  r_publish --> r_apple_stores
  r_deploy_web["Web deploy (deploy-web.yml)<br/>nur stabile Version"]
  r_publish --> r_deploy_web
  r_start --> r_version
  main --> pages[("GitHub Pages (pages.yml)")]
```

### Artefakte je Plattform

Der Release-Ablauf ergänzt Prüfsummen, SBOM und cosign-Signaturen für alle Pakete.

```mermaid
flowchart LR
  subgraph wf_build["Build / build.yml"]
    a_build_yml_android["Android (APK + AAB)<br/>dist-android<br/>.aab, .apk"]
    a_build_yml_web["Web<br/>dist-web<br/>.zip"]
    a_build_yml_linux["Linux (x64 tar.gz, deb, rpm, AppImage, installer)<br/>dist-linux<br/>.AppImage, .tar.gz"]
    a_build_yml_windows["Windows (ZIP, MSIX, Installer)<br/>dist-windows<br/>.exe, .msix, .zip"]
    a_build_yml_macos["macOS (DMG)<br/>dist-macos<br/>.dmg"]
  end
  subgraph wf_release["Release / release.yml"]
    a_release_yml_web_images["Web share images<br/>dist-web-images<br/>.zip"]
    a_release_yml_sign["Checksums, attestation and signature<br/>release-signed"]
  end
  wf_build --> wf_release
  wf_release --> rel_signed[("GitHub-Release (Vorabversion oder stabil), signiert")]
```
<!-- ci-diagrams:de:end -->
