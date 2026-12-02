# CI und Releases

Diese Seite wird aus `.github/workflows/` erzeugt: `python3 tool/ci_diagrams.py`. Die CI prüft mit `--check`, dass sie aktuell ist. Bitte nur außerhalb der Markierungen von Hand ändern.

## Stacks: schwere Jobs nur oben

Bei Änderungsvorschlägen aus Branches `stack/…` laufen die neun Pflichtprüfungen des Rulesets `main-schutz` immer. Schwere Jobs ohne Pflichtstatus (Plattform-Builds, macOS, iOS, Emulator, Performance, Lighthouse, Proben, DAST, Last, Flatpak, Snap, Widget-Nachweise, Release-Prüfung) laufen nur mit dem Label `full-ci`, das auf dem obersten Änderungsvorschlag des Stacks sitzt. Push auf `main`, Zeitpläne und manuelle Starts sind nicht betroffen; die Log-Gates überspringen Jobs ohne Protokoll. Details: [DEVELOPMENT.md](DEVELOPMENT.md#ci-bei-gestapelten-änderungsvorschlägen-stacks).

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
  t_pr --> wf_semgrep["Semgrep / semgrep.yml"]
  t_pr --> wf_snyk["Snyk / snyk.yml"]
  t_pr --> wf_sonar["SonarCloud / sonar.yml"]
  t_pr -.-> wf_store_snap["Store Snap / store-snap.yml"]
  t_pr --> wf_supply_chain["Supply Chain / supply-chain.yml"]
  t_pr -.-> wf_verify_release["Verify release signatures / verify-release.yml"]
  t_pr -.-> wf_widget_evidence["Widget evidence / widget-evidence.yml"]
  t_pr -.-> wf_zap["ZAP baseline / zap.yml"]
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
  t_label_full_ci --> wf_zap["ZAP baseline / zap.yml"]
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
  t_push_main --> wf_semgrep["Semgrep / semgrep.yml"]
  t_push_main --> wf_snyk["Snyk / snyk.yml"]
  t_push_main --> wf_sonar["SonarCloud / sonar.yml"]
  t_push_main --> wf_supply_chain["Supply Chain / supply-chain.yml"]
  t_push_main -.-> wf_wiki_sync["Wiki sync / wiki-sync.yml"]
  t_push_main --> wf_zap["ZAP baseline / zap.yml"]
  t_schedule(["Zeitplan (cron)"])
  t_schedule --> wf_a11y["Accessibility / a11y.yml"]
  t_schedule --> wf_ci["CI / ci.yml"]
  t_schedule --> wf_codeql["CodeQL / codeql.yml"]
  t_schedule --> wf_dast["DAST / dast.yml"]
  t_schedule --> wf_itest_linux["Linux integration test / itest-linux.yml"]
  t_schedule --> wf_itest_windows["Windows integration test / itest-windows.yml"]
  t_schedule --> wf_load["Load test / load.yml"]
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
  t_schedule --> wf_zap["ZAP baseline / zap.yml"]
  t_dispatch(["Manuell (workflow_dispatch)"])
  t_dispatch --> wf_a11y["Accessibility / a11y.yml"]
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
  t_dispatch --> wf_pages["Pages / pages.yml"]
  t_dispatch --> wf_performance["Performance / performance.yml"]
  t_dispatch --> wf_release["Release / release.yml"]
  t_dispatch --> wf_repo_settings["Repository settings / repo-settings.yml"]
  t_dispatch --> wf_scorecard["OpenSSF Scorecard / scorecard.yml"]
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
  t_dispatch --> wf_zap["ZAP baseline / zap.yml"]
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
  j_web["Web"]
  j_linux["Linux (x64 tar.gz, deb, rpm, AppImage, installer)"]
  j_windows["Windows (ZIP, MSIX, Installer)"]
  j_macos_setup_ui["macOS setup UI"]
  j_macos_app["macOS app"]
  j_macos["macOS (DMG)"]
  j_ios["iOS (compile check, no signing)"]
  j_log_gate{{"Build log gate"}}
  j_meta --> j_android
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
  j_dependency_check["OWASP dependency-check"]
  j_log_gate{{"Log gate"}}
  j_nikto -.-> j_log_gate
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
  j_prep["Fill manifest"]
  j_log_gate{{"Log gate"}}
  j_prep -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Flatpak check (`flatpak-check.yml`)

```mermaid
flowchart LR
  j_bundle["Linux bundle"]
  j_flatpak["Build Flatpak and check licenses"]
  j_log_gate{{"Log gate"}}
  j_bundle --> j_flatpak
  j_bundle -.-> j_log_gate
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
  j_publish["Build and upload snap"]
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

#### ZAP baseline (`zap.yml`)

```mermaid
flowchart LR
  j_baseline["ZAP baseline (web build on localhost)"]
```

### Vom Änderungsvorschlag bis in die Stores

Das Diagramm zeigt alle Workflows, die am Vorschlag laufen. Welche davon den Merge blockieren, legt das Ruleset für main auf GitHub fest.

```mermaid
flowchart TD
  pr(["Änderungsvorschlag (pull_request)"])
  pr --> checks["Prüfungen am Vorschlag:<br/>a11y.yml<br/>build-scripts.yml<br/>build.yml<br/>ci.yml<br/>codeql.yml<br/>dast.yml<br/>flatpak-check.yml<br/>hosting-headers.yml<br/>itest-linux.yml<br/>itest-windows.yml<br/>labeler.yml<br/>load.yml<br/>pages.yml<br/>performance.yml<br/>pr-meta.yml<br/>repo-settings.yml<br/>semgrep.yml<br/>snyk.yml<br/>sonar.yml<br/>store-snap.yml<br/>supply-chain.yml<br/>verify-release.yml<br/>widget-evidence.yml<br/>zap.yml"]
  checks --> merge{{"Merge in main"}}
  merge --> main["Läufe auf main:<br/>a11y.yml<br/>build-scripts.yml<br/>ci.yml<br/>codeql.yml<br/>dast.yml<br/>hosting-headers.yml<br/>pages.yml<br/>scorecard.yml<br/>semgrep.yml<br/>snyk.yml<br/>sonar.yml<br/>supply-chain.yml<br/>wiki-sync.yml<br/>zap.yml"]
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
  subgraph wf_flatpak_check["Flatpak check / flatpak-check.yml"]
    a_flatpak_check_yml_bundle["Linux bundle<br/>linux-bundle<br/>.tar.gz"]
  end
  subgraph wf_release["Release / release.yml"]
    a_release_yml_web_images["Web share images<br/>dist-web-images<br/>.zip"]
    a_release_yml_sign["Checksums, attestation and signature<br/>release-signed"]
  end
  wf_build --> wf_release
  wf_release --> rel_signed[("GitHub-Release (Vorabversion oder stabil), signiert")]
```
<!-- ci-diagrams:de:end -->

## English

This page is generated from `.github/workflows/` by `python3 tool/ci_diagrams.py`; CI runs it with `--check`. Edit only outside the markers.

### Stacks: heavy jobs only at the top

Change proposals from `stack/…` branches always run the nine required checks of the `main-schutz` ruleset. Heavy jobs that are not required (platform builds, macOS, iOS, emulator, performance, Lighthouse, probes, DAST, load, Flatpak, Snap, widget evidence, release verification) run only with the label `full-ci`, which sits on the top change proposal of the stack. Pushes to `main`, schedules and manual runs are unchanged; the log gates skip jobs without a log. Details: [build-and-run.md](en/build-and-run.md#ci-on-stacked-change-proposals).

### Main only

These jobs and workflows deliberately do not run on change proposals. A failure only shows after the merge, so red `main` runs are fixed in the next change proposal.

| Job or workflow | Condition | Reason |
| --- | --- | --- |
| Release (`release.yml`, job "Compute version" and everything after it) | `github.ref == 'refs/heads/main'` | Releases only come from `main`, also on a manual start. Signing and publishing need secrets and the `release` environment. |
| Pages (`pages.yml`, job "Deploy to GitHub Pages") | not a change proposal and `main` | The build runs on the proposal, publishing only from `main`, because the `github-pages` environment is restricted to that branch. |
| CodeQL (`codeql.yml`, job "CodeQL java-kotlin") | schedule and manual start only | The analysis takes up to 60 minutes and would block every proposal. |
| Store Snap (`store-snap.yml`, upload steps) | not a change proposal | The build runs on proposals as a trial; store credentials exist only outside of them. |
| Wiki sync (`wiki-sync.yml`) | push to `main` touching `docs/` | The wiki is generated from `docs/`; a proposal must not change it. |
| OpenSSF Scorecard (`scorecard.yml`) | push to `main`, schedule, protection rule changed | Scorecard rates the default branch and publishes only from there. |
| Security findings (`security-alerts.yml`) | `workflow_run` on `main`, schedule | Reconciles scanner findings with tickets after the scanners ran on `main`. |
| Reopen unfinished tickets (`reopen-unfinished-tickets.yml`) | ticket closed | Tied to the ticket, not to code. |
| Uptime, Stale, Store policy watch | schedule and manual start | They check operations and third-party policies, not code. |
| Deploy Web, Flathub preparation, Store Apple, Google, Microsoft | called from the release | Pure reuse; without a release tag they do not run. |

All heavy jobs without a required status also run on proposals from `stack/…` branches only with the label `full-ci` (see above).

<!-- ci-diagrams:en:start -->
### Triggers and workflows

Dashed arrows: the workflow only starts when matching paths change. Calls to other workflows are labelled.

```mermaid
flowchart LR
  t_pr(["Proposed change (pull_request)"])
  t_pr --> wf_a11y["Accessibility / a11y.yml"]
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
  t_pr --> wf_semgrep["Semgrep / semgrep.yml"]
  t_pr --> wf_snyk["Snyk / snyk.yml"]
  t_pr --> wf_sonar["SonarCloud / sonar.yml"]
  t_pr -.-> wf_store_snap["Store Snap / store-snap.yml"]
  t_pr --> wf_supply_chain["Supply Chain / supply-chain.yml"]
  t_pr -.-> wf_verify_release["Verify release signatures / verify-release.yml"]
  t_pr -.-> wf_widget_evidence["Widget evidence / widget-evidence.yml"]
  t_pr -.-> wf_zap["ZAP baseline / zap.yml"]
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
  t_label_full_ci --> wf_zap["ZAP baseline / zap.yml"]
  t_push_main(["Push to main"])
  t_push_main --> wf_a11y["Accessibility / a11y.yml"]
  t_push_main -.-> wf_build_scripts["Build scripts / build-scripts.yml"]
  t_push_main --> wf_ci["CI / ci.yml"]
  t_push_main --> wf_codeql["CodeQL / codeql.yml"]
  t_push_main --> wf_dast["DAST / dast.yml"]
  t_push_main -.-> wf_hosting_headers["Hosting headers / hosting-headers.yml"]
  t_push_main -.-> wf_pages["Pages / pages.yml"]
  t_push_main --> wf_release["Release / release.yml"]
  t_push_main --> wf_scorecard["OpenSSF Scorecard / scorecard.yml"]
  t_push_main --> wf_semgrep["Semgrep / semgrep.yml"]
  t_push_main --> wf_snyk["Snyk / snyk.yml"]
  t_push_main --> wf_sonar["SonarCloud / sonar.yml"]
  t_push_main --> wf_supply_chain["Supply Chain / supply-chain.yml"]
  t_push_main -.-> wf_wiki_sync["Wiki sync / wiki-sync.yml"]
  t_push_main --> wf_zap["ZAP baseline / zap.yml"]
  t_schedule(["Schedule (cron)"])
  t_schedule --> wf_a11y["Accessibility / a11y.yml"]
  t_schedule --> wf_ci["CI / ci.yml"]
  t_schedule --> wf_codeql["CodeQL / codeql.yml"]
  t_schedule --> wf_dast["DAST / dast.yml"]
  t_schedule --> wf_itest_linux["Linux integration test / itest-linux.yml"]
  t_schedule --> wf_itest_windows["Windows integration test / itest-windows.yml"]
  t_schedule --> wf_load["Load test / load.yml"]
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
  t_schedule --> wf_zap["ZAP baseline / zap.yml"]
  t_dispatch(["Manual (workflow_dispatch)"])
  t_dispatch --> wf_a11y["Accessibility / a11y.yml"]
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
  t_dispatch --> wf_pages["Pages / pages.yml"]
  t_dispatch --> wf_performance["Performance / performance.yml"]
  t_dispatch --> wf_release["Release / release.yml"]
  t_dispatch --> wf_repo_settings["Repository settings / repo-settings.yml"]
  t_dispatch --> wf_scorecard["OpenSSF Scorecard / scorecard.yml"]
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
  t_dispatch --> wf_zap["ZAP baseline / zap.yml"]
  t_call(["Called by another workflow"])
  t_call --> wf_build["Build / build.yml"]
  t_call --> wf_deploy_web["Deploy Web / deploy-web.yml"]
  t_call --> wf_flathub_prep["Flathub preparation / flathub-prep.yml"]
  t_call --> wf_store_apple["Store Apple / store-apple.yml"]
  t_call --> wf_store_google["Store Google Play / store-google.yml"]
  t_call --> wf_store_microsoft["Store Microsoft / store-microsoft.yml"]
  t_call --> wf_store_snap["Store Snap / store-snap.yml"]
  t_workflow_run(["After other workflows finish"])
  t_workflow_run --> wf_security_alerts["Security findings / security-alerts.yml"]
  t_branch_protection_rule(["Branch protection changed"])
  t_branch_protection_rule --> wf_scorecard["OpenSSF Scorecard / scorecard.yml"]
  t_issues(["Ticket closed"])
  t_issues --> wf_reopen_unfinished_tickets["Reopen unfinished tickets / reopen-unfinished-tickets.yml"]
  t_release(["Event release"])
  t_release --> wf_verify_release["Verify release signatures / verify-release.yml"]
  wf_release -->|"calls"| wf_build
  wf_release -->|"calls"| wf_store_google
  wf_release -->|"calls"| wf_store_snap
  wf_release -->|"calls"| wf_store_microsoft
  wf_release -->|"calls"| wf_flathub_prep
  wf_release -->|"calls"| wf_store_apple
  wf_release -->|"calls"| wf_deploy_web
  wf_codeql -.-> t_workflow_run
  wf_semgrep -.-> t_workflow_run
  wf_scorecard -.-> t_workflow_run
  wf_supply_chain -.-> t_workflow_run
```

### Jobs per workflow

Jobs without an arrow between them run in parallel. The yellow hexagon is the log gate: it always runs last and fails the run if any job logged warnings or errors. Double-bordered boxes call another workflow.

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
  j_web["Web"]
  j_linux["Linux (x64 tar.gz, deb, rpm, AppImage, installer)"]
  j_windows["Windows (ZIP, MSIX, Installer)"]
  j_macos_setup_ui["macOS setup UI"]
  j_macos_app["macOS app"]
  j_macos["macOS (DMG)"]
  j_ios["iOS (compile check, no signing)"]
  j_log_gate{{"Build log gate"}}
  j_meta --> j_android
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
  j_dependency_check["OWASP dependency-check"]
  j_log_gate{{"Log gate"}}
  j_nikto -.-> j_log_gate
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
  j_prep["Fill manifest"]
  j_log_gate{{"Log gate"}}
  j_prep -.-> j_log_gate
  classDef gate fill:#fde68a,stroke:#b45309,color:#1f2937
  class j_log_gate gate
```

#### Flatpak check (`flatpak-check.yml`)

```mermaid
flowchart LR
  j_bundle["Linux bundle"]
  j_flatpak["Build Flatpak and check licenses"]
  j_log_gate{{"Log gate"}}
  j_bundle --> j_flatpak
  j_bundle -.-> j_log_gate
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
  j_publish["Build and upload snap"]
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

#### ZAP baseline (`zap.yml`)

```mermaid
flowchart LR
  j_baseline["ZAP baseline (web build on localhost)"]
```

### From proposed change to the stores

The diagram shows every workflow that runs on the proposed change. The ruleset for main on GitHub decides which of them block the merge.

```mermaid
flowchart TD
  pr(["Proposed change (pull_request)"])
  pr --> checks["Checks on the proposed change:<br/>a11y.yml<br/>build-scripts.yml<br/>build.yml<br/>ci.yml<br/>codeql.yml<br/>dast.yml<br/>flatpak-check.yml<br/>hosting-headers.yml<br/>itest-linux.yml<br/>itest-windows.yml<br/>labeler.yml<br/>load.yml<br/>pages.yml<br/>performance.yml<br/>pr-meta.yml<br/>repo-settings.yml<br/>semgrep.yml<br/>snyk.yml<br/>sonar.yml<br/>store-snap.yml<br/>supply-chain.yml<br/>verify-release.yml<br/>widget-evidence.yml<br/>zap.yml"]
  checks --> merge{{"Merge into main"}}
  merge --> main["Runs on main:<br/>a11y.yml<br/>build-scripts.yml<br/>ci.yml<br/>codeql.yml<br/>dast.yml<br/>hosting-headers.yml<br/>pages.yml<br/>scorecard.yml<br/>semgrep.yml<br/>snyk.yml<br/>sonar.yml<br/>supply-chain.yml<br/>wiki-sync.yml<br/>zap.yml"]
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
  r_sign --- r_sign_prov[/"Build provenance attested"/]
  r_sign --- r_sign_cosign[/"cosign signature (keyless)"/]
  r_updater_signature["Updater signature (Ed25519)"]
  r_sign --> r_updater_signature
  r_updater_signature --- r_updater_signature_prov[/"Build provenance attested"/]
  r_updater_signature --- r_updater_signature_cosign[/"cosign signature (keyless)"/]
  r_publish["Publish release"]
  r_updater_signature --> r_publish
  r_publish --> gh_release[("GitHub release (pre-release or stable)")]
  r_google_play["Google Play (store-google.yml)<br/>stable version only"]
  r_publish --> r_google_play
  r_snap_store["Snap Store (store-snap.yml)<br/>stable version only"]
  r_publish --> r_snap_store
  r_microsoft_store["Microsoft Store (store-microsoft.yml)<br/>stable version only"]
  r_publish --> r_microsoft_store
  r_flathub_prep["Flathub preparation (flathub-prep.yml)<br/>stable version only"]
  r_publish --> r_flathub_prep
  r_apple_stores["Apple (TestFlight, Mac App Store) (store-apple.yml)<br/>stable version only"]
  r_publish --> r_apple_stores
  r_deploy_web["Web deploy (deploy-web.yml)<br/>stable version only"]
  r_publish --> r_deploy_web
  r_start --> r_version
  main --> pages[("GitHub Pages (pages.yml)")]
```

### Artifacts per platform

The release flow adds checksums, an SBOM and cosign signatures for every package.

```mermaid
flowchart LR
  subgraph wf_build["Build / build.yml"]
    a_build_yml_android["Android (APK + AAB)<br/>dist-android<br/>.aab, .apk"]
    a_build_yml_web["Web<br/>dist-web<br/>.zip"]
    a_build_yml_linux["Linux (x64 tar.gz, deb, rpm, AppImage, installer)<br/>dist-linux<br/>.AppImage, .tar.gz"]
    a_build_yml_windows["Windows (ZIP, MSIX, Installer)<br/>dist-windows<br/>.exe, .msix, .zip"]
    a_build_yml_macos["macOS (DMG)<br/>dist-macos<br/>.dmg"]
  end
  subgraph wf_flatpak_check["Flatpak check / flatpak-check.yml"]
    a_flatpak_check_yml_bundle["Linux bundle<br/>linux-bundle<br/>.tar.gz"]
  end
  subgraph wf_release["Release / release.yml"]
    a_release_yml_web_images["Web share images<br/>dist-web-images<br/>.zip"]
    a_release_yml_sign["Checksums, attestation and signature<br/>release-signed"]
  end
  wf_build --> wf_release
  wf_release --> rel_signed[("GitHub release (pre-release or stable), signed")]
```
<!-- ci-diagrams:en:end -->
