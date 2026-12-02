# Setup guide for LineFM Studios

German original: [SETUP.md](../SETUP.md).

This list covers everything you need to know, obtain and enter as the operator so that LINEFM Radio appears in the stores and on the web and runs without problems. Everything else is prepared. You need no programming knowledge. Where a developer has to do something, the step says so.

To build, download and open the app yourself without asking the developer, see [BUILD-AND-RUN.md](build-and-run.md).

In short:

- You create accounts and click through the store forms.
- You enter passwords and names, or pass them on to the developer. How depends on the route you choose: on route A, Tim Hauke looks after the technology and you give him access data only through the secure channel. On route B, you run everything yourself. Both routes are in the table "Route A or route B" below.
- You collect written consents.
- Everything that needs commands is done by the developer on route A and by you on route B. It is collected in Appendix G. The steps themselves only point there.

Start at section 1 and work through the table "Order of work" below from top to bottom. Starting today means: step 1.1 (create a GitHub account), then 1.7 (mailboxes) and 1.2 (password manager).

GitHub is the website where the code of the app lives and is built automatically. The repository (repo for short) is the project folder of the app there: <https://github.com/VectoDE/linefm-radio-app>. Unfamiliar words are listed alphabetically in Appendix F. Appendices A to D and F are reference lists for you. Appendix G is for the developer. Appendix E is at the very end of the file and only documents the sources.

## How to read this list

Every step has a number (for example 6.4) and these details:

- Who: who acts.
- What: the task.
- Why: what is missing or does not work without the step.
- Where to enter it: the exact place, with a link or menu path.
- Where to get it: where you obtain the value.
- Check: how you can tell it works.
- If it does not work: the most common causes and what to do.
- Checkmark: at the end of the step there is a line `- [ ] done`. Who ticks it is explained below under "Checkmarks".

Many steps end with a line "For follow-up questions only". It lists sources and the related store rules for the developer or the lawyer. You can skip it.

What only the developer does (commands, files, technical checks) is collected in Appendix G. The step itself keeps one sentence pointing to the section there.

We write menu paths like this: every menu item is in quotation marks, and the items are separated by " > ". `"Settings" > "Secrets and variables" > "Actions"` means: first click "Settings", then "Secrets and variables" on the left, then "Actions".

We give the English name of the interface because GitHub, Cloudflare, Microsoft and Google often show their menus in English even if you have set German, and their documentation only knows these names. Where we know it, the German name follows in brackets the first time it appears in a step. If you cannot find a menu item, switch the service's interface to English (usually in the profile menu under the language setting) and search for the English name.

Note on checks before version 1.0.0: the store processes and the rollout of the website only run by themselves from version 1.0.0. Until then, such a step counts as entered as soon as all secrets and variables the step names are set (collected in Appendix A). You can see the current version at the very top of <https://github.com/VectoDE/linefm-radio-app/releases>. If the number starts with `0.` or carries a suffix such as `-rc`, you are still before 1.0.0. Tick the checkmark only when the check has really run.

There are two states:

- "entered": all values are set. That is enough for the version to move forward.
- "checked": the process ran green. That comes afterwards.

If a step is outside your scope (for example an optional service you deliberately do not use), write "not applicable" or "skipped" next to it and tick it. For version number 1.0.0, only open tasks for you count. Apple steps, "not applicable" steps and checks that are only possible after 1.0.0 are not counted.

When do the automatic processes run? Every change on the main branch `main` (the main line of development of the code) automatically creates a new version on GitHub (the "Release" workflow). If the version starts with `0.` or carries the suffix `-rc`, it is only a preliminary version on GitHub. The stores and the rollout of the website only start automatically from version 1.0.0.

The workflow raises the version number by itself with every change:

- `0.1.1`, `0.1.2` …: every further change. Once a milestone such as `0.2` is complete, it jumps to `0.2.0`.
- `-rc`: only tasks for LineFM Studios are still open and the version is already `0.9.x`. Before that it stays at 0.x, because the milestones have to reach 0.9 first; the summary of the run gives the reason.
- `1.0.0`: nothing is open any more and the last version is an `-rc`, with the exceptions from the previous paragraph (Apple, "not applicable" and checks that are only possible after 1.0.0).

You do not trigger the version. You make it possible by finishing your open tasks. "Open" means there are still tickets in the repository that describe these tasks. You find them on the start page of the repository in the "Issues" tab (the tickets, i.e. the list of tasks and errors), the second from the left right next to "Code". The developer explains the current state to you. Apple is not part of the first scope (section 15).

![Tab bar of the repository on GitHub: Code, "Issues" (tickets), "Pull requests" (change proposals), Discussions, Actions, Projects, Wiki, Security and quality and Insights](../assets/setup/tab-bar.png)

This is how the bar looks without signing in. When you are signed in and have rights on the repository, the "Settings" tab appears on the right.

Triggering the first release: before version 1.0.0, no store workflow runs by itself. To test your entries anyway, start the respective workflow once by hand (step 1.5, point 2, "Run workflow"). A red run is normal here if the summary of the run names a missing name: either a legal placeholder (a still empty spot in the legal texts, for example `{{BETREIBER_NAME}}`, see step 3.1) or a missing secret (step 1.3).

If the summary names neither, send the run to the developer. Where you check this in each case:

- Google Play: step 6.4.
- Microsoft: step 7.7.
- Linux (Snap): step 8.2.

Important in advance:

- Passwords, keys and tokens (secret access codes) never belong in an email, a chat or a ticket. On route B they go in as a secret in the GitHub settings of your copy of the repository (step 1.3) or into your password manager. On route A you give them to Tim Hauke through the secure channel (see "Route A or route B" below).
- A secret is a secret value that GitHub stores and never shows again. A variable is a non-secret value that stays readable. You create both in the repo (step 1.3).
- CI (Continuous Integration) means here: GitHub builds, checks and uploads the app automatically. This guide calls such an automatic process a "workflow" (elsewhere also pipeline; the same thing is meant). A release is a published version.
- If an optional secret is missing, the affected step is skipped or builds unsigned (without a digital signature; Windows then warns during installation). If required values are missing (for example the legal texts from step 3.1 or the signing keys for the stores), the affected workflow stops with a clear message. The summary of the run names the missing name, never the value.
- Before every release, work through the [release checklist](release-checklist.md). It is its own phase in the order of work (phase 11a). Its parts are called "Part A" to "Part E" there. "Checklist, Part D" means the closing section at the end of the checklist, not Appendix D of this guide.
- Prices and forms of the providers change. The information comes from the providers' texts of November 2026, and individual click paths have not yet been clicked through on a real account. When in doubt, what the provider currently shows applies. If the screen differs from the description, take a photo of it and send it to the developer before you continue.
- Lawyer: everything legal in this guide is a preliminary check and replaces neither a lawyer nor a tax advisor. Collect the open legal questions and have them reviewed in one appointment. The collected list is in Appendix D, the individual topics in section 17. Where a step depends on it, it says "(lawyer)" briefly.
- You find a suitable lawyer through the bar association of your district or through a recommendation from your network. Look for experience in IT, media and data protection law. The lawyer tells you costs and duration in the first conversation; ask for a cost estimate when you book the appointment.
- Apple is not part of the first release. The code is prepared; section 15 describes what is needed later.

Checkmarks: the checkmarks in the file in the repository are binding, and the developer maintains them. Tick a checkmark only when the step is done and checked. The easiest way is to send the developer a list of what is finished ("6.4 and 7.1 done"); he then ticks them. If you want to keep track yourself, also tick them in your own copy of this file:

1. Download the raw file (<https://raw.githubusercontent.com/VectoDE/linefm-radio-app/main/docs/SETUP.md>): right-click the link, "Save link as" (named similarly in Edge, Chrome and Firefox). The file name must end in `.md`. A normal click only opens the file in the browser as text.
2. Open the saved file with the Windows Editor (right-click the file, "Open with", "Editor") and replace `[ ]` with `[x]`. When saving ("File" > "Save as"), choose "All files" as the file type, otherwise the Editor appends `.txt`. Sign of success: you see text with many lines ending in `- [ ]` or `- [x]`.
3. Send the developer the finished steps in a batch ("6.4 done"), by mail or by the channel you use for contact. He enters the checkmarks in the repository.

Every step has exactly one checkmark, `- [ ] done`. Steps that only the developer carries out have `- [ ] confirmed by the developer`.

Ongoing duties have two checkmarks on the step itself: "set up" and "done regularly". These are steps 12.3, 19.1, 19.2, 19.3, 19.6, 19.7, 19.8, 20.2, 20.4 and 20.5.

Appendix D is only your short list and has its own checkmark per entry. The checkmark in the step remains authoritative. It applies when everything is entered and checked. Checks that only work from version 1.0.0 stay open until then.

Checkmarks and tickets, an example: step 6.4 has two parts, creating the service account (you) and the test upload (pipeline). If you have done both and the draft is in the "internal" test track (see step 6.4), you tick step 6.4. Tickets (the developer's task list on GitHub) are something different from your checkmarks: a ticket only counts as done when your checkmark is set and the automatic check is green.

#### Roles at a glance

| Word in the text | Who that is |
|---|---|
| you, operator, owner, customer | You: LineFM Studios, the person who works through this guide. "Customer" means your company as the client of the app, that is, you. The accounts at Google, Microsoft and other providers are organization accounts of your company. You enter the name and legal form of the account holder in step 1.6. |
| controller | In the sense of the Interstate Media Treaty and the General Data Protection Regulation, the person or company you name in step 3.1, usually you as managing director. |
| developer, repo owner, Tim | One person: Tim Hauke (GitHub name VectoDE). "Repo owner" means the repository on GitHub belongs to him. He sets up repository settings and the `production` environment, runs the commands from Appendix G and maintains the checkmarks in the repository. |
| second person, second admin, deputy | Someone from your company whom you name (step 18.2). |
| Account Holder, Admin, Global Administrator | Role names in the providers' accounts. As the account holder you assign them yourself; the second person gets the same role. |
| reviewer, person at Google, Microsoft, Apple | Staff or automatic checks of the providers who approve or reject your submission. You talk to them only through the forms and replies in the console. |
| LINEFM Gruppe, RadioGruppe | Station partners around LineFM Studios. You collect their consent yourself (steps 2.2, 2.3). |
| laut.fm | You already have the agreement with laut.fm and keep it yourself (steps 2.1, 17.7). |

If another role appears in the text, it comes with its name.

Contact with the developer: you can reach Tim Hauke by WhatsApp, Discord, Root (root.gg), email or phone. If you lack his details, ask him by the channel you have used so far. Enter them in your copy of this file: WhatsApp: ____________________; Discord: ____________________; Root: ____________________; Email: ____________________; Phone: ____________________.

A screen share, where he watches you click and explains, runs over Discord, Root or WhatsApp, depending on what you both have installed. If you enter a secret in a step (for example in 7.7 and 8.2), pause the screen share beforehand, enter the secret value alone and resume the share afterwards.

Who does what: every step names in the "Who" line who acts. If the developer is named there, Tim does it alone or together with you. You click through everything else in the browser.

There is one exception: a few checks that you type as a command on your own computer (for example the checksum in step 16.4). The Windows notation is given right there. On route B (you run it yourself), you run all commands from Appendix G yourself. Which commands exist (for example `keytool`, `dig`, `curl`) is listed in Appendix G.

Files: the developer delivers them as a download or by mail. We pass on access data and passwords only by the channel that the table "Route A or route B" names.

Windows: where Appendix G shows a command with `grep` or `dig`, use PowerShell on Windows: `curl.exe -sI <address> | Select-String <word>` instead of `curl ... | grep -i <word>` (`curl.exe` with the extension, otherwise PowerShell starts a different command), `Resolve-DnsName <name>` instead of `dig`. In the browser, <https://www.ssllabs.com/ssltest/> works for certificates, and the browser's developer tools work for response headers (press F12, "Network" tab, click the row, "Headers" tab). This mostly concerns route B.

#### Route A or route B

You decide once which route you take. The decision is in step 1.6 (point 5) and comes before creating the secrets in step 1.3.

| | Route A: the developer looks after it | Route B: you run it yourself |
|---|---|---|
| Access data | You give it to Tim Hauke through the secure channel (see below). | It stays with you. |
| Entering secrets | Tim Hauke stores them as GitHub secrets in the repository. Where a step says "enter the secret", you hand the value to him. | You enter them yourself in your copy of the repository (step 1.3). |
| Updates and maintenance | Tim Hauke keeps the app up to date on an ongoing basis. | You take over a copy of the repository into your own GitHub account and run everything yourself, with your own files in the `config/` folder of the repository (the steps are in [CONFIGURATION.md](configuration.md)). |
| Commands | Tim Hauke runs them. | You run them; they are in Appendix G. |

For both routes: access data never goes into the public repository, an email or a chat. Secure handover channel on route A: a shared entry in the password manager (in Bitwarden the "Send" function, in the vault on the "Send" tab) or a password-protected archive whose password you give the developer separately by phone.

Appendix F explains unfamiliar words (sorted alphabetically). If you get stuck on a step, step 16.3 ("If something sticks") says how to get help. Steps with "Who: developer" and the checkmark "confirmed by the developer" (for example 6.11, 12.1, 12.6, 16.2) are only there for you to read; you do not have to do anything there.

## Order at a glance

| No. | Section | Depends on | Duration, rough |
|---|---|---|---|
| 1 | Preparation | nothing | 1 day |
| 2 | Contracts and confirmations | 1 | weeks (third parties reply) |
| 3 | Legal texts and mandatory details | 2 in part | days |
| 4 | Domain, DNS, HTTPS, CDN, mail DNS | 1.6 (hosting chosen), 5.1 (hosting target set; in the order of work 5.1 comes before 4.1) | days |
| 5 | Web hosting and automatic rollout | 1.6 | 1 day |
| 6 | Google Play | 1, 3, 4 and 5 (privacy URL must be live), 18.1 (D-U-N-S), 20.1 (support mailbox) | days plus 14 days of testing (private account) |
| 7 | Microsoft Store | 1, 3, 4 and 5, 18.1, 20.1, 7.2 (licence clarification) | days |
| 8 | Linux: Flathub and Snap | 4, 5 | days to weeks |
| 9 | Statistics and crash reports (optional) | 2 (DPA) | 1 day |
| 10 | Search Console, GA4 and GTM | 5 | 1 day |
| 11 | Trust badges | 5 | depends on the provider |
| 12 | Signed releases (GPG optional), scanner accounts (optional) | 1 | 1 to 2 hours |
| 13 | Privacy details per store | 3, 6 to 9 | 1 day |
| 14 | Images and screenshots | start early, the stores in 6 to 8 need them | days |
| 15 | Apple (later) | 1 | weeks |
| 16 | Acceptance | everything | 1 day |
| 17 | Law, data protection, youth protection, record of processing activities | 2, 3 | days, then ongoing |
| 18 | Accounts, costs and taxes | 1 | weeks (D-U-N-S up to 30 days) |
| 19 | Technology and operations | 4, 5 | 1 to 2 days, then ongoing |
| 20 | Support and maintenance, deadline calendar | 20.1 (mailbox) immediately, the rest after 16 | ongoing |

The table "Order of work" below sets the order. The contracts from section 2 and the D-U-N-S number (step 18.1) are in phase 3 ("Start the long waits"). They need decisions from phase 2 (account holder, statistics yes or no) and take the longest because third parties have to reply. So begin phase 3 directly after phase 2. After that, go through the phases in order. Where you are waiting for a reply from third parties, keep working on the next phase in the meantime.

Further dependencies:

- You already check the mailboxes and the Google account (step 1.7) in phase 1.
- If you decide against statistics and crash reports (section 9, optional), several contracts and legal texts drop out.
- Sections 6 to 8 run in parallel.
- The hosting choice (section 5) and the DNS entries (section 4) depend on each other: first choose hosting, then point DNS to its target address, then the certificate.

## Order of work

The step numbers stay stable. Work through them in this order if you do not want to skip anything:

| Phase | Steps | Why first |
|---|---|---|
| 1. Basics | 1.1, 1.7, 1.2 (for 1.7, name the second person from step 18.2 beforehand) | Access, mailboxes, password manager |
| 2. Decide, then secrets | 1.6 (first point 5: route A or route B), then 1.3 and 1.5 (1.4 comes in phase 3, at the lawyer appointment) | The route decides who enters the secrets. Hosting, telemetry, stores and account holder decide the rest |
| 3. Start the long waits | 20.5 (create the shared calendar, enter deadlines as they arise), 18.1 (D-U-N-S), 2.1 to 2.3 (confirmations), 20.1 (only the mailbox; the support page follows after the web phase) and 18.2 (account rules; the checkmarks per account only at the end of phase 8), book the lawyer appointment (Appendix D), also clarify step 1.4 there (consent to publishing the source code) | Third parties reply late, accounts need addresses, several steps need the lawyer |
| 3a. Mandatory values | 3.1 (values and placeholders), 3.2, 3.5, 3.6 (settle the telemetry decision, then finish 3.1 and 17.13; the service itself follows in 9.1 to 9.3), 17.7, 17.8, 17.10, 17.13 | The release build stops on open placeholders, store forms need these answers |
| 4. Web | 5.1, 5.2, 4.1, 4.2, 4.4, 19.1 (renewal and transfer lock of the domain, before 4.3), 4.3, 4.5 (SPF and DMARC, independent of hosting, possible at any time) | The privacy URL and the domain must be reachable. This means: the web app runs under `app.linefm.de`. Publishing the apps in the stores is something else (phases 6 to 8) |
| 5. Legal texts | 3.3, 3.4, finish 3.1 (then rebuild the web, step 1.5), 17.5a (terms-of-use page for the trader status from 17.5; the lawyer supplies the text), 2.4, 2.5, 17.3, 17.1, 17.2, 17.4, 17.6, 17.9, 17.11, 17.12, 18.3, 18.4 | The stores require the URLs and texts |
| 6. Google | 14 (images must be ready now), 6.1, 17.5, 6.2, 6.3 (back up the key immediately, step 19.3), 6.4, 6.5 to 6.13 (6.9 only after the first upload), 13.1 | |
| 7. Microsoft | 7.1 to 7.3, 7.6, 7.7, then 7.4 and 7.5 (you only enter them finally after the first pipeline run from 7.7), 7.8. Step 13.2 comes between 7.3 and 7.4 | 7.2, 13.2 and 7.6 before 7.7, images from 14 are ready |
| 8. Linux | 8.2 (secure the login data immediately, step 19.3), 13.3, then 8.1 (submission to Flathub, DNS entry only after acceptance) | |
| 9. Optional | 9 (telemetry), 10.1, 10.3, 10.2, 11, 12 | 10.3 before 10.2 |
| 10. Images | Section 14 is already placed in phase 6 because the stores require images there. Start the images early; the stores in phases 6, 7 and 8 need them | |
| 11. Acceptance | 16, 19.4, 19.5, 19.9 | |
| 11a. Release checklist | [Release checklist](release-checklist.md), Part A to E, before every release. Part D ("In conclusion") comes last | Only when the checklist is complete is anything published |
| 12. Ongoing operation | 19.2, 19.3, 19.6 to 19.8, 20.2 to 20.7 | Set up, then regularly |
| later (Apple round) | 15 | deliberately not part of the first release, roles are given in the step |

## Overview: What does it cost?

| Service | Cost | Used for |
|---|---|---|
| Google Play Console | 25 US dollars one-off (retrieved 26.11.2026) | Android |
| Microsoft Partner Center | 0 euros if you enter through <https://storedeveloper.microsoft.com> (source: <https://learn.microsoft.com/en-us/windows/apps/publish/partner-center/open-a-developer-account>, as of 27.11.2026). Use exactly this entry point. Other entry points show the old process, whose fee is not documented: do not pay anything there without asking the developer first | Windows Store |
| Flathub, Snap Store | free | Linux |
| GitHub Releases | free | Installers for Windows, Linux, macOS, Android APK |
| Apple Developer Program | 99 US dollars per membership year, price in local currency (retrieved 26.11.2026) | iOS, macOS store, CarPlay |
| D-U-N-S number | free at Dun & Bradstreet, up to 30 days (according to Google, retrieved 27.11.2026, step 18.1) | Organization accounts Google, Apple, Microsoft |
| Domain `linefm.de` | per the registrar's invoice | Web, app links, Flathub verification |
| Sentry, Firebase, Umami | depends on the plan, free tiers exist | Statistics and crash reports after consent |
| Server for Umami or Sentry (GlitchTip), only if telemetry is chosen | The Plesk server of linefm.de exists. Whether it can run Docker (a program that runs services in isolated containers, see Appendix F) is not yet settled. An additional server costs according to the provider's plan; the price is open. Telemetry is optional (step 1.6, section 9) and costs nothing without it | self-hosted statistics and crash reports (section 9) |
| Cloudflare Pages | free | Web, alternative to the main route Plesk |
| Windows signing certificate | not applicable for now, the installer ships unsigned, and Windows then shows a warning during installation (step 7.8) | Signature of the Windows installer |
| Microsoft Entra directory (tenant) for the pipeline | An Entra directory is the company sign-in at Microsoft through which the pipeline reaches Partner Center. If your company already has one (for example through Microsoft 365), it costs nothing. According to Microsoft, only paying customers may create another one (as of 21.08.2026: <https://learn.microsoft.com/en-us/entra/fundamentals/create-new-tenant>). A free Azure account needs a credit or debit card and gives 200 US dollars of credit for 30 days (<https://azure.microsoft.com/en-us/free/>, retrieved 27.11.2026). Microsoft does not document whether a directory can be created at no cost. What you want to store, you enter in Appendix D, details in step 7.6 | Pipeline access to Partner Center |
| Google Cloud project | free according to the provider for this use (step 6.4) | Pipeline access to Google Play |
| Trustpilot | free account, only the free widget, no paid plan (step 11.2) | Rating display |
| SonarCloud, Snyk | one free plan each (step 12.6) | Code quality and dependencies; the repo owner creates the accounts, the workflows are ready |
| Trademark application | The lawyer names the fees (step 17.6) | if desired |
| Lawyer, tax advisor | by effort | Legal and tax questions |
| Total, first round | at least 25 US dollars one-off (Google Play), plus the lawyer by effort and the running domain invoice. Apple (99 US dollars per year) comes later | |
| Sigstore, GitHub attestation | free | Signature of the releases (section 12) |
| Google Analytics 4, Tag Manager, Search Console | free | Reach measurement web (section 10) |

---

## 1. Preparation

### 1.1 Access to the repository

- Who: operator (create the account, email the username to the developer), repo owner (sends the invitation).
- What: you need a GitHub account and the invitation to the repository. Three sub-steps:
  1. Create an account (free, <https://github.com/signup>). Then switch on two-factor sign-in (when you log in, GitHub also asks for a code from an app on your phone): click your profile picture at the top right, then "Settings" > "Password and authentication".
  2. Send Tim Hauke your GitHub username (or the email address of the account) beforehand, otherwise he cannot invite you. The invitation goes to the email address of this account.
  3. Accept the invitation to the repository `VectoDE/linefm-radio-app`: open the email, click the link, then "Accept invitation". Your role is called Collaborator. It is enough for you to create secrets and variables: according to the GitHub docs, you have to be a collaborator for that on a personal repository. It also lets you start workflows by hand.
- Why: without write access you cannot enter secrets or start a workflow by hand (steps 1.3 and 1.5).
- Where to enter it: nothing. The invitation arrives by email from GitHub.
- Where to get it: Tim Hauke (VectoDE) sends it.
- Check: you can tell you have write access because the "Run workflow" button appears on a workflow in the "Actions" tab (step 1.5). Tim Hauke sees your name with write access under "Settings" > "Collaborators". Whether you may create secrets, you show yourself in step 1.3.
- If it does not work: no email: check the spam folder, then open <https://github.com/VectoDE/linefm-radio-app/invitations>, where the invitation also sits. If you cannot find it, ask Tim Hauke to resend it. He creates it under "Settings" > "Collaborators" > "Add people".
- For follow-up questions only: source <https://docs.github.com/en/account-and-profile/how-tos/setting-up-and-managing-your-personal-account-on-github/managing-access-to-your-personal-repositories/inviting-collaborators-to-a-personal-repository> (retrieved 26.11.2026).
- [ ] done

### 1.2 Password manager and names

- Who: operator.
- What: three sub-steps.
  1. Have a password manager ready, that is, a program that stores passwords and keys encrypted. Free options are Bitwarden Free (<https://bitwarden.com/pricing/>) and KeePassXC (<https://keepassxc.org/>). Bitwarden Free is an account for individuals with unlimited passwords and devices, always free according to the provider. Recommendation: Bitwarden Free, because on route A it lets you pass secret values to the developer securely with the "Send" function. KeePassXC is open source under GPLv3, and the database is an encrypted file on your computer (both retrieved 27.11.2026).
  2. Create an offline copy: export the vault encrypted (in Bitwarden "Tools" > "Export vault", format "Encrypted") and put the file on a USB stick. Also print the emergency codes (backup codes you use to sign in when your phone is missing). In Bitwarden, first set up the second sign-in step, then you find the code in the web vault under "Settings" > "Security" > "Two-step login" > "View recovery code" (enter the master password, "Continue"; source: <https://bitwarden.com/help/two-step-recovery-code/>). Keep both in a second place, for example in a safe or a lockable drawer.
  3. Agree to the app name "LINEFM Radio" and the package ID `de.linefm.app`. The package ID is the app's technical identifier, like a house number: users never see it, but it can no longer be changed. You agree towards the developer: tick Part A2 in the release checklist and enter the date; he sees it there.
- Why: the package ID cannot be changed later in the Play Store. Keys and passwords need a safe place.
- Where to enter it: consent in writing in the [release checklist](release-checklist.md), Part A2.
- Where to get it: your own decision.
- Check: Part A2 of the release checklist is ticked with a date.
- If it does not work: unsure about the name: enter nothing and ask first. The package ID is final after the first Play upload.
- [ ] done

### 1.3 How to create secrets and variables

- Who: on route B the operator enters secrets and variables himself. On route A he hands the values to the developer through the secure channel, and the developer enters them. The developer delivers long lines of text only through the secure channel, never by open email. The repo owner creates the `production` environment. An environment is a protected space in GitHub in which a workflow only runs after approval. Because only the owner may create it, Tim does this.
- What: here you learn how a secret or ordinary value is entered in GitHub. You need this in almost all later steps. The developer enters the command for Base64 (a file as one long line of text); details are in Appendix G, section 1.3. If you receive a long line of text, copy it unchanged into the "Secret" field (no spaces before or after).
- Why: the automatic workflows (build, sign, upload) read their access data only from there.
- Where to enter it:
  1. Open <https://github.com/VectoDE/linefm-radio-app> (signed in). Then click the "Settings" tab at the top, "Secrets and variables" on the left, then "Actions". If you do not see "Settings", it sits in the "..." or "More" menu next to the tabs.
  2. "Secrets" tab > "New repository secret" for secret values. "Variables" tab > "New repository variable" for non-secret ones.
  3. Copy the name exactly (mind upper and lower case), paste the value, click "Add secret" or "Add variable".
  4. Who may do what: on a personal account, a collaborator may create repository secrets and variables (according to the GitHub docs, retrieved 27.11.2026). Environments (for example `production`) and their secrets may only be created by the owner in a repo of a personal account, which is Tim Hauke.
- Where to get it:
  1. The source of each value is given in the respective step and collected in Appendix A. Appendix G, section 1.3 explains the environments the workflows use (a matter for the developer).
  2. Files (keys, certificates) go into a secret as Base64 text. On route A the developer converts them. On route B (you run it yourself) the commands are in Appendix G, section 1.3.
- Check: the name appears in the list. The value of a secret is not shown afterwards; you can only overwrite it.
- Details and the "Who" column (LineFM Studios or developer) are in [secrets.md](secrets.md). [stores-pipelines.md](stores-pipelines.md) explains how the workflows fit together.
- If it does not work:
  1. You do not see "Secrets and variables" under "Settings": you lack the role on the repository (step 1.1 not accepted or not sufficient). Ask Tim Hauke to give you access or to enter the value for you.
  2. Message saying the name is invalid: it contains a space or a hyphen or starts with a digit.
  3. Misspelled name: a workflow does not read it. Delete it (trash can icon) and create it again.
  4. The value is longer than 48 KB (that is very long, usually a whole file): report it to the developer.
- For follow-up questions only: sources <https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets>, <https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments> (retrieved 26.11.2026).
- [ ] done

### 1.4 Written consent to publishing the source code

- Who: operator confirms, repo owner is the recipient. The confirmation stays outside the repository.
- What: the repository has been public since 19.11.2026. The licence stays proprietary (all rights reserved, so the code is readable but not freely usable). You confirm in writing that the source code may be publicly visible.
- Why: anyone can read the code but not use it freely. This has to be settled with the rights holders of the brand and the app. The lawyer clarifies who they are (Appendix D, questions 1 and 13).
- Where to enter it: in writing: send Tim Hauke a short email with the confirmation. Then tick Part A7 of the [release checklist](release-checklist.md).
- Where to get it: your decision. Have the wording, and the question of what "visible but not freely usable" means for sharing and further development, reviewed by a lawyer.
- Check: the consent is on record in writing and the legal review is noted.
- If it does not work: unclear what the release means: clarify first, then consent. Until then the item stays open.
- [ ] done

### 1.5 Starting a workflow and reading the result

- Who: operator (start the workflow and read the result). On errors he sends the red step to the developer.
- What: this is how you check whether your entries take effect.
- Why: every step with a secret or a variable ends with "run turns green". Here is where you see that.
- Where to enter it: nothing. You look at <https://github.com/VectoDE/linefm-radio-app/actions> (open the repository, click the "Actions" tab at the top).
  1. On the left is the list of workflows, for example "Release", "Store Google Play", "Deploy Web". Which workflow reads which secret is in Appendix C. How to trigger the first release is described above under "Triggering the first release".
  2. Starting by hand (only if you have write access): click the workflow on the left, open "Run workflow" above the run list, leave the branch `main`, enter a tag (version marker) only if the workflow asks for one (take the latest number from <https://github.com/VectoDE/linefm-radio-app/releases>), then press the green "Run workflow" button. If the button is missing, this workflow only starts automatically.
  3. Result: a green tick means success, a red X means failed, a grey circle with a line means skipped. Click the run and the "Summary" is at the bottom. If a secret is missing, the summary names it there, never the value. Clicking a job shows the log, and failed steps are expanded. Sources: <https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow>, <https://docs.github.com/en/actions/how-tos/monitor-workflows/use-workflow-run-logs> (retrieved 26.11.2026).
  4. Rebuilding and rolling out the web: many error notes in this guide say "rebuild and roll out the web version". That means: with every change on `main`, the "Release" workflow also builds the web version. The "Deploy Web" workflow rolls it out.
     - Do not confuse "Deploy Web" and "Pages": "Pages" measures the quality of the web version and publishes the developer page on GitHub Pages. "Deploy Web" rolls out the real web app.
     - Before version 1.0.0 you start "Deploy Web" by hand (point 2); after that it runs automatically. It waits for approval in the `production` environment. Only someone entered there as a reviewer may approve; ask Tim Hauke whether that is you (see "If it does not work").
     - If you changed a value in the secrets or variables that affects the web version (for example `LEGAL_VALUES_JSON`), tell the developer through the contact channel from above. He triggers the rebuild, and you see a new "Deploy Web" run in the "Actions" tab.
  This is what the overview looks like (as of 27.11.2026, recorded without signing in, so without the "Run workflow" button; with write access it appears above the run list):

  ![Page "Actions" in the repository: on the left the list of all workflows, on the right the latest runs with a green tick or red cross](../assets/setup/actions-overview.png)

  A single workflow, here "Release". Each row is a run, tick or cross on the left, duration and time on the right:

  ![Workflow "Release" in the list: 46 runs, the newest on top, green ticks and red crosses on the left, branch main in the middle](../assets/setup/actions-release-flow.png)

  The finished versions are under Releases. The top one is the newest; "Pre-release" means preliminary version (for testing only):

  ![Page "Releases": newest version 0.1.0-alpha.31 marked Pre-release, change list and on the left the list of older versions](../assets/setup/releases-overview.png)

  The developer page on GitHub Pages (<https://vectode.github.io/linefm-radio-app/>) looks like this. It is published by the "Pages" workflow:

  ![Developer page on GitHub Pages with the title LINEFM Radio](../assets/setup/pages-developer-page.png)

  Not shown: the pages "Settings" > "Secrets and variables" and "Settings" > "Environments" and the approval "Review deployments" are only visible when signed in with rights on the repository. A picture could show secret names or accounts, so they are described in text only (step 1.3). The same goes for the consoles of Google, Microsoft, Apple, Cloudflare, Flathub and Snap.
- Where to get it: not applicable.
- Check: you find the last "Release" run and can open its summary.
- If it does not work: red X without a hint at a secret: click the red job, copy the red-marked line and send it to the developer with the link to the run. Do not send any secret values. A run waits with "Waiting for review": open the run > "Review deployments" > tick the environment > "Approve and deploy" (or "Reject"). If the "Run workflow" button is missing: the workflow only starts automatically or you lack write access; ask Tim Hauke.
- [ ] done

### 1.6 Five decisions in advance

- Who: operator decides, developer advises.
- What: decide these five things before you work through sections 2 to 5 and 9. They determine which contracts, legal texts and accounts you need.
  1. Hosting of the web app (step 5.1). This is the place on the internet where the web version of the app lives. The host later appears in the legal notice and the privacy policy. Main route and expectation: Plesk (the management interface of your web host, where you create websites, subdomains and mailboxes). Alternative: Cloudflare Pages.
     - Finding of 27.11.2026: `linefm.de`, `www.linefm.de`, `cdn.linefm.de` and `webmail.linefm.de` all sit on the same Plesk server in Frankfurt am Main. The host is synlinq.de or aarisno.de. The measurements are in Appendix G, section 1.6.
     - Reason: the server exists. You create `app.linefm.de` there as a subdomain (step 5.1, [hosting-plesk.md](../hosting-plesk.md), `deploy/plesk/`). You need no second provider and no DNS move.
     - Alternative: Cloudflare Pages is free and stays fully described. It would only need one additional entry at the host (step 4.1).
     - Only you can answer three questions (enter the answers in Appendix D): where did you buy `linefm.de` (it is on the invoice)? Do you have access to the Plesk account, yes or no? Who looks after the domain's mail technically?
     - Plesk is the main route. Confirm that with the developer before step 5.1 starts. Cloudflare Pages stays as the alternative.
  2. Statistics and crash reports (section 9, together called "telemetry": anonymous usage numbers and reports on crashes of the app), optional. Recommendation: no. The app works fully without, and the decision can be changed later.
     - Without telemetry (the case "without", case A in [STORE-PRIVACY-DISCLOSURES.md](../STORE-PRIVACY-DISCLOSURES.md)), the data processing for telemetry (step 2.4), several placeholders and many entries in the store forms drop out.
     - If you want it after all, you choose a provider. Hosted services (Sentry, Firebase) need no server of their own. Self-hosted services (Umami, Sentry in the GlitchTip variant) need a server of their own with Docker, which Cloudflare Pages does not offer. Whether the Plesk server of `linefm.de` can do that is not yet settled.
  3. Which stores first: Google Play, Microsoft, Flathub and Snap are the first scope, Apple later (section 15). Every additional store means: one account, one set of forms, one review.
  4. Registrar and DNS provider of `linefm.de`. The registrar is the company where you bought the domain. The DNS provider manages the domain's address records. Both can be the same company but do not have to be. The address records are currently answered by the host's server, not by Cloudflare. Where you bought the domain is on the invoice or in the registrar account. You need it for 4.1, 8.1 and 19.1. If you do not know it, ask the developer.
  5. Route for access data and operation: route A (the developer stores everything as GitHub secrets and looks after updates and maintenance) or route B (you take over a copy of the repository and run everything yourself), see the table "Route A or route B" at the start of this guide. Decide this point first; it determines step 1.3.
- Why: without these decisions steps run in circles: the contract in 2.4 needs the telemetry provider from 9.1, the DNS entries in 4.1 need the hosting from 5.1.
- Where to enter it:
  1. Send the answers to the developer by email and keep them in your records.
  2. Account holder (you enter): name of the company according to the commercial register or business registration: ____________________; legal form: ____________________. These details later appear unchanged in Google Play, Microsoft, D-U-N-S and the legal notice.
  3. Who looks after your website technically (you enter)? This means the company or person who manages the address records (DNS) of `linefm.de` and the delivery network (CDN) for `cdn.linefm.de`. According to the measurement, both run at the host of the Plesk server; confirm or correct that. Name of the company or person: ____________________; account email there: ____________________.
  4. Second person with admin rights (you enter, see step 18.2). Choose someone from your company whom you trust and who is permanently reachable. They get the same role as you in the accounts. Name: ____________________; email: ____________________.
- Where to get it: your own decision, for costs see the overview above.
- Check: all five are recorded in writing.
- If it does not work: you cannot decide: take Plesk (the server exists), no telemetry, four stores (Google, Microsoft, Flathub, Snap). That is the smallest variant and can be extended later.
- [ ] done

### 1.7 Google account and mailboxes for the project

- Who: operator, the developer watches by screen share if needed.
- What: your company's Google account and the mailboxes `support@linefm.de`, `apps@linefm.de` and `betrieb@linefm.de` already exist, so you do not create them anew. If an address is missing, you create it in Plesk (procedure under "Where to get it"). You only assign the addresses to the project.
  1. Decide which Google account applies to Google Play, Search Console, Analytics and Tag Manager. Take an account that belongs to the company permanently, not a private one. It can be an ordinary free Google account that serves only the company (for example created with an address at `linefm.de`). You do not need Google Workspace for this. Steps 6.1, 10.1, 10.3 and 12.4 assume exactly this.
  2. Decide what each address is for. `apps@linefm.de` is the address of all store accounts (Google, Microsoft, Snap, later Apple). `support@linefm.de` belongs to support only (step 20.1). `betrieb@linefm.de` receives alerts and automatic mails (step 19.6).
  3. Send one test mail to each of the three addresses and check that you and the second person with admin rights (step 18.2) can read them. If you do not have anyone for the second person yet, settle that first in step 18.2.
  4. Switch on 2-step verification for the Google account (two-factor sign-in) and store the emergency codes in the password manager. Menu path: "Manage your Google Account" (Google-Konto verwalten) > "Security" (Sicherheit) > "2-Step Verification" (Bestätigung in zwei Schritten). Sign of success: it says "On" (Ein) there.
- Why: every store account hangs on these addresses. A private or missing address can later only be changed at Google and Apple by transferring the account.
- Where to enter it: password manager (account, address, second admin). The assignment of the addresses is also shown by the accounts overview in step 18.2.
- Where to get it: you have the Google account. Your mail provider is the Plesk server of `linefm.de`, so it is neither Google Workspace nor Microsoft 365 (measurements in Appendix G, section 1.6). This is how you manage mailboxes there:
  1. Sign in to Plesk. Your host (according to the measurement synlinq.de or aarisno.de, see step 1.6) or the developer gives you the login address and the access data. Enter them in your copy: Plesk address: ____________________; contact at the host: ____________________.
  2. "Mail" > "Create Email Address".
  3. Enter the part before the @ (choose the domain if there are several) and give an external email address for resetting the password.
  4. Leave the "Mailbox" tick on (switch it off only for a pure forward), choose a mailbox size and set a password (at least five Latin characters), then OK.
  5. You open webmail through `webmail.<domain>` with the full address; the default is Roundcube.
- Check: each of the three addresses has received its test mail, and signing in to the Google account asks for a second factor.
- If it does not work:
  1. A test mail does not arrive: check the spam folder, then look in Plesk under "Mail" whether the mailbox or forward is active.
  2. Mails land in the recipient's spam: `linefm.de` lacks a sender check against forged mails (the records are called SPF, DMARC and DKIM, see Appendix F). The developer or the host creates them (step 4.5).
  3. You cannot reach the Google account: recover it through Google account help, otherwise ask the developer.
- Timing: this step belongs directly after step 1.1, even though its number comes later.
- For follow-up questions only: source <https://docs.plesk.com/en-US/obsidian/customer-guide/quick-start-with-plesk/set-up-mail-accounts/1-create-mail-account.69277/> (retrieved 27.11.2026).
- [ ] done

---

## 2. Contracts and confirmations

Everything here is a preliminary check, not legal advice. Have the wording and consequences reviewed by a lawyer. The answers belong in writing in the [release checklist](release-checklist.md), Part A.

### 2.1 laut.fm, GEMA and GVL

- Who: operator (has the agreement and keeps it himself).
- What: clarify in writing whether the music rights for playback through an app of your own are covered, and whether a licence exists for the stations through laut.fm. GEMA and GVL are the collecting societies that manage music rights. You send the sample email below to laut.fm and file the reply.
- Why: the app uses the public laut.fm interface (titles, listener count, streams). Without confirmation a legal risk remains.
- Where to enter it: reply in Part A4 and A5 of the release checklist. The legal notice deliberately contains no statement such as "own licence".
- Sample email (to the address under "Where to get it", sender: LineFM Studios; subject: "Anfrage zur Wiedergabe der laut.fm-Streams in einer eigenen App"). The email goes to a German-speaking recipient, so the German text is given first, followed by an English translation for reference:

  > Guten Tag, wir sind LineFM Studios und betreiben die App "LINEFM Radio" (Android, Windows, Linux, Web). Die App spielt die öffentlichen laut.fm-Streams unserer Sender ab und zeigt Titel, Hörerzahl und Sendeplan aus der öffentlichen laut.fm-Schnittstelle. Bitte bestätigen Sie uns schriftlich, ob die Wiedergabe der Streams in einer eigenen App eines Dritten durch Ihre Lizenzverträge mit GEMA und GVL abgedeckt ist, und ob Sie der Nutzung der Schnittstelle in dieser Form zustimmen. Falls Bedingungen gelten (Namensnennung, Logos), nennen Sie uns diese bitte. Vielen Dank und freundliche Grüße, [Name, Funktion, Telefon]

  > English translation: Hello, we are LineFM Studios and run the app "LINEFM Radio" (Android, Windows, Linux, web). The app plays the public laut.fm streams of our stations and shows titles, listener count and schedule from the public laut.fm interface. Please confirm to us in writing whether playing the streams in an app of a third party is covered by your licence agreements with GEMA and GVL, and whether you agree to the use of the interface in this form. If conditions apply (naming, logos), please tell us. Thank you and kind regards, [name, function, phone]

  The email is a suggestion and does not replace legal advice. Check it before sending and file the reply with the date.
- Where to get it: you obtain the written confirmation on GEMA and GVL from laut.fm, because the agreement is with you (address according to the release checklist: `team@laut.fm`. Check it before sending against the legal notice on <https://laut.fm>. If it differs, take the address from the legal notice and tell the developer). The question is whether playing the streams in an app of a third party falls under laut.fm's licence agreements with GEMA and GVL.
- Check: a written reply is on file and matches the statement in the legal notice.
- If it does not work: no reply after two weeks: follow up politely and note the date. Without a reply the release block stays in place (a rule in the release checklist: as long as a prerequisite is missing, nothing is published): telemetry and store submission stay blocked. If you have no reply even after following up, tell the developer and bring the question to the lawyer appointment (Appendix D).
- [ ] done

### 2.2 Radio3FM and FobFM

- Who: operator collects the confirmations and files the documents himself (step 17.8).
- What: have it confirmed that names, logos and streams of these two stations may run in the app. The texts call them "partner stations".
- Why: according to our research they are not LINEFM stations at laut.fm. Using them needs an explicit release.
- Where to enter it: Part A1 and A5 of the release checklist.
- Sample email (one per station; subject: "Freigabe zur Nutzung von Name, Logo und Stream in der LINEFM-App"). German text first, English translation for reference after it:

  > Guten Tag, LineFM Studios betreibt die App "LINEFM Radio". Wir möchten Ihren Sender [Name] als Partnersender in der App zeigen: Sendername, Logo und Stream-Adresse, Wiedergabe über die App und die Web-App `app.linefm.de`. Bitte bestätigen Sie uns schriftlich, dass wir Name, Logo und Stream in dieser Form in der App und in den Store-Einträgen (Google Play, Microsoft Store, Flathub, Snap Store) nutzen dürfen, und ob dafür Bedingungen gelten. Eine Antwort per E-Mail genügt. Freundliche Grüße, [Name, Funktion]

  > English translation: Hello, LineFM Studios runs the app "LINEFM Radio". We would like to show your station [name] as a partner station in the app: station name, logo and stream address, playback through the app and the web app `app.linefm.de`. Please confirm to us in writing that we may use name, logo and stream in this form in the app and in the store listings (Google Play, Microsoft Store, Flathub, Snap Store), and whether conditions apply. A reply by email is enough. Kind regards, [name, function]

  You file the reply with the date (step 17.8).
- Where to get it: contact persons at the two stations (station operators). The developer has no address. You find it in the legal notice on the station's website; if you find none there, ask the developer.
- Check: a written release per station is on file. Without it we take the stations out of the app.
- If it does not work: a station declines or does not reply: tell the developer, who takes the station out of the app.
- [ ] done

### 2.3 radiogruppe.de

- Who: operator.
- What: confirm use of the RadioGruppe logo. It is bundled unchanged in the app (no retrieval from radiogruppe.de). The note "LINEFM ist ein Angebot der RadioGruppe Deutschland im Auftrag der LINEFM Gruppe" ("LINEFM is an offering of RadioGruppe Deutschland on behalf of LINEFM Gruppe") stays; the wording "official app of the RadioGruppe" does not, as long as you do not confirm it.
- Why: trademark law and truthful statements in the stores.
- Where to enter it: Part A1 and C of the release checklist.
- Sample email (to the RadioGruppe; subject: "Nutzung des RadioGruppe-Logos in der LINEFM-App"). German text first, English translation for reference after it:

  > Guten Tag, in der App "LINEFM Radio" von LineFM Studios wird das Logo der RadioGruppe Deutschland unverändert als gebündelte Datei verwendet und mit dem Hinweis "LINEFM ist ein Angebot der RadioGruppe Deutschland im Auftrag der LINEFM Gruppe" angezeigt. Bitte bestätigen Sie uns schriftlich, dass wir das Logo in dieser Form nutzen dürfen. Freundliche Grüße, [Name, Funktion]

  > English translation: Hello, in the app "LINEFM Radio" by LineFM Studios, the logo of RadioGruppe Deutschland is used unchanged as a bundled file and shown with the note "LINEFM ist ein Angebot der RadioGruppe Deutschland im Auftrag der LINEFM Gruppe". Please confirm to us in writing that we may use the logo in this form. Kind regards, [name, function]
- Where to get it: the RadioGruppe sends you the confirmation. The email goes to the contact person from the legal notice of <https://radiogruppe.de>. If you find none there, ask the developer.
- Check: the confirmation is on file. The privacy section on the logos (step 3.4) has been read and approved by the lawyer or by you.
- If it does not work: no confirmation: the reference to the RadioGruppe stays neutrally worded, and the developer removes the logo.
- [ ] done

### 2.4 Data processing agreement (DPA) for telemetry

- Who: operator concludes the contract, developer names the providers.
- What: decide beforehand in step 1.6 whether telemetry is used. Telemetry is optional. If it does not apply, write "skipped" next to it and tick the step. Otherwise you conclude the data processing agreement (DPA, German: AVV) with the server provider of the statistics or crash-report instance. What a DPA is, which services need one and where you find it is in step 17.3. This step is the early part before telemetry is released, 17.3 is the full check.
- Why: telemetry stays off as long as no signed contract is on file (release block, details in 17.3).
- Where to enter it: in the section "Hard release blocks" ("Harte Freigabesperren") of the [release checklist](release-checklist.md), you enter with a date that the contract is on file. Only then do you set the telemetry variables (section 9). Step 17.3 describes how the contracts are filed.
- Where to get it: providers and where to find the contracts are given in full in step 17.3.
- Check: a signed contract is on file, and the status in the Data Privacy Framework (DPF, the regime for data transfer to the USA) is noted with a date (step 17.3).
- If it does not work: if the provider offers no DPA, you do not use that provider and leave telemetry off. The app runs without it.
- [ ] done

### 2.5 Usage rights contract

- Who: operator and repo owner conclude the contract, a lawyer reviews it.
- What: a contract that regulates in writing who holds the rights to the code and what LineFM Studios may do with it (further development by third parties, passing it on, handing over the repo). It has four parts:
  1. Rights: Tim Hauke (VectoDE) developed the app free of charge for LineFM Studios. The copyright in the code stays with the developer; the usage rights are transferable. The lawyer confirms who exactly is the rights holder.
  2. Trademark: according to our understanding, brand, logos and app icon belong to LineFM Studios. This is an assumption until the trademark search in step 17.6 is available.
  3. Maintenance: the same agreement regulates maintenance after launch, that is, who responds to errors, store queries and dependency proposals (step 19.8) and within what time.
  4. Lawyer: there is no template; the lawyer drafts the contract. He names costs and duration in the first conversation; the search route is described by the item "Lawyer" at the start of this guide.
- Why: the code is under "All rights reserved". Without a contract it remains unclear who may use it. Flathub and other stores also require explicit permission to redistribute (step 8.1).
- Where to enter it: Part A6 of the release checklist.
- Where to get it: contract between LineFM Studios and Tim Hauke, reviewed by a lawyer.
- Check: a signed contract is on file. Maintenance after launch (who responds to errors and store queries) is named.
- If it does not work: disagreement about the content: no store submission that requires a permission to redistribute (Flathub) until you agree.
- [ ] done

---

## 3. Legal texts and mandatory details

The legal texts exist as a draft in the app and as web pages. The operator data is taken from `https://linefm.de/impressum`. You confirm and complete it. After rollout the pages are at `https://app.linefm.de/legal-notice/` and `https://app.linefm.de/privacy/`. You need the address of the privacy policy (`https://app.linefm.de/privacy/`) in all stores. It only becomes reachable when the web app runs (phase 4), and then applies to Google Play, Microsoft Store, Flathub and Snap.

### 3.1 Filling in the mandatory placeholders

- Who: operator supplies the values. On route A the developer creates the file `legal_values.json` and enters it. You give him the values through the secure channel (point 1 under "Where to enter it"). On route B you create the file yourself or enter the content directly into the variable `LEGAL_VALUES_JSON`; then the developer is not involved.
- What: placeholders are spots in the legal texts such as `{{BETREIBER_NAME}}` that are replaced with your real details. The full table with location and purpose is in Appendix B. The step has two parts; the checkmark only applies when both are done:
  1. Part a, now in phase 3a: operator, host, contact and telemetry details (name, address, email, phone, register, host, CDN provider, telemetry values from step 3.6).
  2. Part b, after the lawyer appointment in phase 5: media authority (the state authority that supervises broadcasting), controller under the Interstate Media Treaty, data protection officer and the competent data protection authority.
- Why: legal notice and privacy policy are mandatory (§ 5 DDG, GDPR). As long as something is open, the website stays invisible to Google (technically `noindex`), and the release run stops with a message.
- Where to enter it:
  1. On route A, handover to the developer: send the file encrypted (for example as a password-protected archive, with the password sent by a second route).
  2. On route B you enter the content yourself in the variable `LEGAL_VALUES_JSON` (step 1.3: "Settings" > "Secrets and variables" > "Actions" > "Variables" tab > "New repository variable", name `LEGAL_VALUES_JSON`; the value field accepts multi-line text). For the automatic workflows, the content belongs in this variable.
  3. Format: a file `legal_values.json`, key = placeholder without brackets, value = text. If a detail does not apply to you (for example no register number because you are not in the commercial register), you enter `"Nicht zutreffend."` (German for "Not applicable."; the legal texts are in German, so the values stay German). Leave no field empty. You do not upload the file to the repository.
  4. All mandatory values from Appendix B must appear. The lawyer clarifies media authority and controller; whoever manages them tells you the host and CDN operator.
  5. The file is plain text in JSON format (a fixed notation for names and values). Create it with the Windows Editor or VS Code, save it as UTF-8 with the extension `.json`, and give it to the developer only through the secure channel, never by normal email to third parties. Example with invented values (the register values apply to a registered company; without registration, put "Nicht zutreffend." there):

```json
{
  "BETREIBER_NAME": "Beispiel Medien GmbH",
  "BETREIBER_RECHTSFORM": "GmbH",
  "BETREIBER_STRASSE": "Musterstraße 1",
  "BETREIBER_PLZ_ORT": "12345 Musterstadt",
  "BETREIBER_VERTRETER": "Erika Beispiel, Geschäftsführerin",
  "BETREIBER_EMAIL": "kontakt@beispiel.example",
  "BETREIBER_TELEFON": "+49 123 4567890",
  "REGISTERGERICHT": "Amtsgericht Musterstadt",
  "REGISTERNUMMER": "HRB 12345",
  "USTID": "DE123456789",
  "AUFSICHTSBEHOERDE_MEDIEN": "Name der zuständigen Landesmedienanstalt",
  "VERANTWORTLICHER_MSTV": "Erika Beispiel",
  "DATENSCHUTZBEAUFTRAGTER": "Nicht benannt, nach Prüfung nicht erforderlich.",
  "AUFSICHTSBEHOERDE_DATENSCHUTZ": "Landesdatenschutzbehörde des Bundeslandes, in dem der Sitz liegt",
  "HOSTING_ANBIETER": "Name deines Hosters",
  "CDN_ANBIETER": "Name des Betreibers von cdn.linefm.de",
  "LOG_AUFBEWAHRUNG": "7 Tage"
}
```

  Every line except the last ends with a comma, and texts are in straight quotation marks. The values in the example are invented; use your real ones. `LOG_AUFBEWAHRUNG` is the time your host keeps server logs. The host tells you the real value; the 7 days in the example are invented.
- Where to get it: from your records. Whoever manages hosting and CDN tells you the hosting provider and CDN operator. According to the DNS finding (Appendix G, section 1.6), `linefm.de` and `cdn.linefm.de` sit on the Plesk server, and the host is synlinq.de or aarisno.de. The name in the contract may differ; take the contract partner from your records. The competent data protection authority depends on the operator's registered seat.
- Check: the developer runs the generator (a program that creates the legal texts from your values and reports gaps, command in Appendix G, section 3.1) and tells you that no mandatory placeholder is open any more. You can see it yourself because the "Release" run (step 1.5) names no missing placeholder in its summary.
- If it does not work:
  1. The generator reports an open placeholder: the name in the message is missing in your file or is empty. Add it.
  2. You do not know the media authority or controller yet: enter nothing, not even a help text, because it would appear in the legal notice. The field stays open, the generator reports it, and you only publish once the lawyer has clarified both.
  3. Message about invalid JSON: usually a comma or a quotation mark is missing. Check the file on <https://jsonlint.com>, preferably with sample values instead of real data.
- [ ] done

### 3.2 Placeholders outside the legal texts

- Who: operator supplies the values by email, developer enters them in `docs/ACCESSIBILITY.md`.
- What: three details are not in `legal_values.json` but directly in `docs/ACCESSIBILITY.md`: `{{BARRIEREFREIHEIT_KONTAKT}}` (an email address for feedback on accessibility, for example `support@linefm.de`), `{{BARRIEREFREIHEIT_ANTWORTFRIST}}` (within how many working days you reply; you set the deadline) and `{{SCHLICHTUNGS_BZW_MARKTUEBERWACHUNGSSTELLE}}` (the authority users can complain to).
- Why: the accessibility statement needs a contact, a reply deadline and the competent complaints body. The generator (the developer's program that creates the legal texts) checks the file for open placeholders in strict mode `--strict`.
- Where to enter it: directly in `docs/ACCESSIBILITY.md`, section "Feedback und Kontakt" (feedback and contact). The developer enters it; you send him the values by email.
- Where to get it: you supply contact and deadline. Which body to enter as the complaints body, and whether the statement is mandatory for your offering (BFSG), is clarified by the lawyer (Appendix D, question 4).
- Check: the file no longer contains `{{`.
- If it does not work: you do not know the complaints body: do not fill the placeholder with a guessed value; ask the lawyer.
- [ ] done

### 3.3 Security contact (done)

- Who: developer (already done).
- What: `{{SECURITY_KONTAKT}}` in `SECURITY.md`, `CODE_OF_CONDUCT.md` and `web/.well-known/security.txt` has been replaced by the GitHub report form <https://github.com/VectoDE/linefm-radio-app/security/advisories/new>. No email is needed.
- Why: security vulnerabilities can be reported confidentially.
- Where to enter it: nothing to do.
- Where to get it: not applicable.
- Check: in strict mode the generator reports no open placeholder for these files any more. The item counts as done.
- If it does not work: the generator still reports an open placeholder: `{{SECURITY_KONTAKT}}` is still in the three files; ask the developer. The report form does not open: be signed in to GitHub and ask the developer whether "Private vulnerability reporting" is active in the repository.
- [x] confirmed by the developer

### 3.4 Reading and agreeing the texts

- Who: operator with a lawyer.
- What: read the legal notice and privacy policy and agree them with a lawyer.
- Why: the texts are a draft as of November 2026. Open points are broadcasting law (in the Interstate Media Treaty, MStV, the question is whether an offering like yours counts as broadcasting or falls under the de minimis threshold), the storage notice in the installed apps (a notice window instead of a banner as on websites) and the wording of the consent dialog (Part A4 of the release checklist).
- Where to enter it: Part A4 and C of the release checklist.
- Where to get it: lawyer.
- Check: `https://app.linefm.de/legal-notice/` and `https://app.linefm.de/privacy/` are reachable in the browser, show no placeholder in double curly brackets any more and carry no `noindex` (the developer confirms the latter before you tick the checkmark).
- If it does not work: the page still shows `{{`: step 3.1 is not complete, or the web version was not rebuilt afterwards.
- [ ] done

### 3.5 Consent text in the app

- Who: operator checks, developer changes the text in the app.
- What: the dialog for statistics and crash reports names the recipient, that is, the server provider of the Umami or Sentry instance (GlitchTip). An instance is the running service on a server. The dialog also says that the IP address is technically transmitted. Check whether this fits your configuration.
- Why: consent has to be informed (GDPR, TDDDG).
- Where to enter it: the text is in the app's language files (`lib/l10n/`), not in `assets/legal/`. The developer makes changes.
- Where to get it: agreement with the privacy policy.
- Check: without telemetry (case A) there is no dialog, so the check does not apply. With telemetry, you have the developer show it to you on screen at the first start of the app (screen share) and read it.
- If it does not work: the text does not fit: send the developer the wording you want. You do not change the text in the language files yourself.
- [ ] done

### 3.6 Carrying the telemetry decision into the mandatory values

- Who: operator decides (step 1.6), developer enters the values.
- What: if you chose telemetry in step 1.6, three places need the same answers: step 3.1 (provider list and operator placeholders such as `{{UMAMI_BETREIBER}}`), step 17.13 (retention period `{{TELEMETRIE_AUFBEWAHRUNG}}`) and section 9 (set up the service). Settle here once:
  1. Provider (Umami, Sentry or Firebase).
  2. Server provider.
  3. Retention period (suggestion: 90 days).

  Only then does the developer finish 3.1 and 17.13. If you ruled out telemetry or skipped section 9, write "skipped" next to this step and tick it. Then you leave out the telemetry placeholders (`{{TELEMETRIE_AUFBEWAHRUNG}}`, `{{UMAMI_BETREIBER}}`, `{{SENTRY_BETREIBER}}`) in 3.1, since they are not mandatory, and skip 17.13 for this line.
- Why: the release build stops on open telemetry placeholders, but the service itself only comes into being in section 9. Without this decision the legal texts and the service contradict each other. The decision can be made now. You only tick the checkmark once the service in section 9 runs with the same retention period (step 9.3).
- Where to enter it: in the file from step 3.1 (`legal_values.json`) and later in the service (step 9.3).
- Where to get it: your decision from step 1.6, the contract from step 2.4.
- Check: provider, server provider and retention period are in the file from 3.1 and are the same in 17.13 and 9.3. You check this by reading the three places side by side.
- If it does not work: you do not know the server provider yet: leave telemetry ruled out for now and catch up later.
- [ ] done

---

## 4. Domain, DNS, HTTPS, CDN, mail DNS

### 4.1 DNS for app.linefm.de

- Who: operator (access to Plesk or to the DNS at the host), developer tells you the records.
- What: the prerequisite is the hosting decision from step 1.6. Point the name `app.linefm.de` to the chosen hosting location. As of 27.11.2026: `app.linefm.de` does not yet exist in the public DNS; the record has to be created. The domain `linefm.de` is not at Cloudflare.
- Why: the web app runs at this address. The links `https://app.linefm.de/?station=...` and the verification files for Android and iOS depend on it too.
- Where to enter it: the obvious route is Plesk, because `linefm.de` already sits on a Plesk server (37.114.59.23). The alternatives follow.
  1. Plesk (main route):
     - Create the subdomain: "Websites & Domains" > "Add Subdomain" > enter `app` under "Subdomain name", accept Plesk's suggestion under "Document root" and tell the developer the path shown (he enters it in step 5.2 as `PLESK_DOCROOT`) > OK (source: <https://docs.plesk.com/en-US/obsidian/customer-guide/websites-and-domains/domains-and-dns/adding-subdomains.65180/>, retrieved 27.11.2026).
     - DNS record: "Websites & Domains" > "DNS Settings" > "Add Record". Subdomain records are in the DNS zone of the main domain by default.
     - If the DNS zone of `linefm.de` is in this Plesk, you create an A record (an address record that makes a name point to a numeric address): name `app`, type `A`, value 37.114.59.23. The DNS zone is the collection of all records of a domain. If it is at the host's name servers, you ask the host to do it. The host can tell you which case applies. Ask: "Who manages the DNS records of linefm.de?"
  2. Cloudflare Pages (alternative, free):
     - First, in the Pages project under "Workers & Pages" > project > "Custom domains" > "Set up a domain", enter `app.linefm.de` and confirm.
     - Then, at the host where the DNS of `linefm.de` is, create a CNAME for `app` pointing to `<project>.pages.dev`. A CNAME is a forward in the domain system: `app.linefm.de` points to another address. Do not create the CNAME before the entry in the Pages dashboard, otherwise you get error 522. A name server switch to Cloudflare is not needed for a subdomain (source: <https://developers.cloudflare.com/pages/configuration/custom-domains/>, retrieved 27.11.2026).
     - If `linefm.de` later sits at Cloudflare, go via the dashboard <https://dash.cloudflare.com> > domain `linefm.de` > "DNS" > "Records" > "Add record" > choose the type > "Save". Cloudflare then creates the CNAME itself after the entry under "Custom domains".
  3. Own server: A and AAAA record pointing to the server's IP.
- Where to get it: the chosen hosting gives the target address (section 5). With Plesk it is the server address 37.114.59.23 according to the DNS query.
- Check: open <https://app.linefm.de> in the browser: the app loads and shows the radio interface. Before the first rollout you see a default Plesk page instead; that also shows the record works. If nothing loads at all, the record may be missing or not yet distributed. The developer checks the record himself with `nslookup` (Appendix G, section 4.1).
- If it does not work:
  1. The page does not load because the record is missing or not yet distributed: wait up to 24 hours, then check the record at the DNS provider.
  2. Error 522 at Cloudflare: the CNAME was created before the domain was entered in the Pages project under "Custom domains". Enter it there; it works after a short time.
  3. No certificate at Cloudflare: report it to the developer, who checks the domain's certificate authority records (Appendix G, section 4.1).
- For follow-up questions only: Plesk source <https://docs.plesk.com/en-US/obsidian/customer-guide/websites-and-domains/domains-and-dns/adding-subdomains.65180/> (retrieved 27.11.2026). The menu item "DNS Settings" > "Add Record" may be named differently in your Plesk.
- [ ] done

### 4.2 HTTPS certificate

- Who: operator and developer together, depending on hosting.
- What: set up a valid certificate for `app.linefm.de` (Let's Encrypt or Cloudflare). The certificate is the website's digital ID card; it is what makes the padlock appear in the browser. With Cloudflare Pages this happens by itself, and you do not have to do anything.
- Why: without HTTPS the web app cannot be installed as an app, and browsers warn.
- Where to enter it: at the host. Do step 4.1 first; the domain has to point to the server.
  1. Plesk (main route): "Websites & Domains" > domain or subdomain `app.linefm.de` > "SSL/TLS Certificates" > under "More options" "Install" > choose the scope > "Get it free". For `app.linefm.de` the option that only secures the domain itself is enough (in English roughly "Secure the domain name"; the label may differ by Plesk version). You do not need the other options (wildcard, www, webmail, mail). This is a suggestion; agree it with the developer. Issuing and installation run automatically. Plesk renews the certificate by itself 30 days before expiry (source: <https://docs.plesk.com/en-US/obsidian/customer-guide/websites-and-domains/securing-connections-with-ssltls-certificates/securing-connections-with-the-ssl-it%21-extension.65160/>, retrieved 27.11.2026).
  2. In Plesk the extensions for Let's Encrypt and DigiCert must be installed and current. Check this under "Extensions" > "My Extensions". If they are missing, ask the host or the developer.
  3. Cloudflare: automatic.
  4. Own server: with Certbot per <https://certbot.eff.org/instructions>.
  5. Let's Encrypt certificates are valid for 90 days, and renewal must run automatically (<https://letsencrypt.org/docs/faq/>, retrieved 26.11.2026).
- Where to get it: free through Let's Encrypt or Cloudflare.
- Check: the padlock appears in the browser's address bar without a warning page. Enter the address `app.linefm.de` on <https://www.ssllabs.com/ssltest/>: the result shows a grade (goal: A or better) and no red warning about the certificate.
- If it does not work:
  1. The browser warns about the certificate: it belongs to another name or has expired. Ask the host to create it again.
  2. Let's Encrypt reports an error: it needs the DNS record from step 4.1 and a port 80 that is reachable from outside.
  3. Issuing fails repeatedly: report it to the developer. He practises with the Let's Encrypt staging environment, because the real one has limits (<https://letsencrypt.org/docs/rate-limits/>).
- [ ] done

### 4.3 HSTS

- Who: developer implements, operator decides on preload.
- What: the HSTS header is an extra piece of information the server sends with every page and that forces browsers to use HTTPS. It comes from the supplied server configurations, and you do not have to set it yourself (Appendix G, section 4.3). Your only decision: should the domain also be submitted to <https://hstspreload.org> (`preload`)? Recommendation: no; hstspreload.org itself advises against it without a special reason. The submission is a separate, voluntary step.
- Why: HSTS forces browsers to use HTTPS. `preload` enters the domain in the browsers' list. It then applies to `linefm.de` and all its subdomains and can only be withdrawn slowly.
- Where to enter it: header: in the hosting configuration (`deploy/`), nothing by hand. Preload: on hstspreload.org, only if all subdomains permanently use HTTPS. You decide that as the operator of `linefm.de`, together with the developer. The submission applies to the base domain `linefm.de`, and the header has to come from there (not only on `app`). The conditions are in Appendix G, section 4.3.
- Where to get it: [hosting-overview.md](hosting-overview.md), section "Security headers".
- Check: the developer checks the header (command in Appendix G, section 4.3). You can see it in the browser: open <https://app.linefm.de/>, press F12, "Network" tab, reload the page, click the first row, then the "Headers" tab. Under the response headers (Response Headers) you find `strict-transport-security`.
- If it does not work: header missing: the supplied server configuration is not active. Read the section "Security headers" in hosting-overview.md or ask the developer. Never request preload while a subdomain of `linefm.de` still runs without HTTPS. If hstspreload.org reports an error: check the header on `linefm.de`, the redirect and all subdomains. Inclusion takes months, and so does removal.
- [ ] done

### 4.4 CORS for cdn.linefm.de

- Who: developer, operator via the CDN provider if access is missing.
- What: CORS is a browser rule that allows a web page to load images from another address. The server behind `cdn.linefm.de` has to send a particular extra header for `/images/icons/` (wording in Appendix G, section 4.4). `cdn.linefm.de` sits on the same Plesk server as `linefm.de` (Appendix G, section 4.4).
- Why: without it the web version cannot show the station logo as cover art in the browser's playback window (the small window that Chrome and Edge offer while music is playing; in Chrome via the music note icon next to the address bar). The app runs anyway.
- Where to enter it: in the server or CDN configuration of `cdn.linefm.de`.
- Where to get it: whoever runs the CDN, that is, the operator of the Plesk server (the same name appears as `{{CDN_ANBIETER}}` in the privacy policy).
- Check: the developer checks the header (command in Appendix G, section 4.4). You see the result when the web app shows the station logo as cover art in the browser's playback window (see "Why").
- If it does not work: header missing: you (operator) write to the CDN provider of `cdn.linefm.de` (the address is in your contract or the hosting account): "Please set the response header `Access-Control-Allow-Origin: *` (or `https://app.linefm.de`) for `https://cdn.linefm.de/images/icons/` and confirm the change to me." Afterwards the developer checks the header. The app works until then, just without cover art in the browser.
- [ ] done

### 4.5 SPF and DMARC for mail from linefm.de

- Who: developer creates the records if he has access to the DNS. Otherwise the operator asks the host to do it (Plesk access and contact are in step 1.7).
- What: create two records in the DNS of `linefm.de`. They tell recipients which server may send mail for `@linefm.de` and what to do with fake mail. As of 27.11.2026: there is neither a TXT record for the main domain nor `_dmarc.linefm.de`. DKIM is open (Plesk mail settings, see below).
  1. SPF: type TXT, name `@` (the domain itself, `linefm.de`), value: `v=spf1 mx a ip4:37.114.59.23 ~all`. This means: the mail servers from the MX record (the record that says which server accepts the domain's mail, here `webmail.linefm.de`), the address of `linefm.de` and the IP 37.114.59.23 are allowed. Everything else counts as suspicious but is not rejected (`~all`).
  2. DMARC: type TXT, name `_dmarc`, value: `v=DMARC1; p=none; rua=mailto:betrieb@linefm.de`. This means: no action yet against fake mail, but reports go to `betrieb@linefm.de`.
  3. There may only be one SPF record per domain. If the developer later finds one already, he merges the two; otherwise SPF is invalid.
  4. Tightening comes later and only after evaluating the reports: first `p=quarantine`, then `p=reject`, and for SPF `-all` instead of `~all`. Evaluating is a separate appointment, not part of this step.
- Why: without SPF and DMARC, mail from `support@linefm.de`, `apps@linefm.de` and `betrieb@linefm.de` lands in spam more easily, and third parties can forge mail in your name more easily. Store accounts and support hang on these addresses.
- Where to enter it: Plesk, "Websites & Domains" > `linefm.de` > "DNS Settings" > "Add Record". If the zone is at the host's name servers (ns14.net), the host enters the records (check the menu path on site). Plesk's own template is stricter (`-all`, `p=quarantine`). We deliberately start softer so that no real mail gets lost.
- Where to get it: the syntax comes from RFC 7208 (<https://www.rfc-editor.org/rfc/rfc7208>) and the SPF description on open-spf.org (<http://www.open-spf.org/SPF_Record_Syntax/>, not reachable on 27.11.2026, so the syntax was checked against the RFC). Plesk templates and menus: <https://docs.plesk.com/en-US/obsidian/administrator-guide/mail/antispam-tools/dkim-spf-and-dmarc-protection.59433/>. All retrieved on 27.11.2026. The IP 37.114.59.23 comes from the DNS query of the same day.
- Check: the developer queries both records (commands in Appendix G, section 4.5) and sees the values given above. For you as the operator: you send a test mail to a private address, and in the mail details SPF shows "pass". The reports to `betrieb@linefm.de` only arrive after one to two days.
- If it does not work: record not visible: wait up to 24 hours, then check whether it is in the right zone (at the host). The value was saved with quotation marks or a line break: create it again. Mails still arrive in spam: DKIM is probably missing. Whether DKIM (a digital signature of the mail) is active for `linefm.de` is not yet settled. The developer or the host checks that in Plesk under "Tools & Settings" > "Mail Server Settings" and per domain (check the menu path on site).
- [ ] done

---

## 5. Web hosting and automatic rollout

The web app consists only of files. The main route is Plesk (step 1.6). Every guide contains ready-made configurations, and an overview is in [hosting-overview.md](hosting-overview.md).

### 5.1 Choosing and setting up hosting

- Who: developer sets up, operator creates the accounts at the host.
- What: confirm the route from step 1.6 and set it up. The main route is Plesk; Cloudflare Pages and the two server routes are alternatives.
  1. [Plesk](../hosting-plesk.md) (`deploy/plesk/`): main route. `linefm.de` sits on a Plesk server, and `app.linefm.de` is created there as a subdomain (step 4.1, finding in Appendix G, section 1.6).
  2. [Cloudflare Pages](../hosting-cloudflare.md) (`deploy/cloudflare/`): alternative, free and without a server of your own, account: <https://dash.cloudflare.com/sign-up>. The domain is not at Cloudflare; it only needs a CNAME at the host.
  3. [nginx on your own server](../hosting-nginx.md) (`deploy/nginx/`).
  4. [Docker with Traefik](../hosting-traefik.md) (`deploy/traefik/`).
- Why: this is where the web version runs. The host appears as `{{HOSTING_ANBIETER}}` in the legal notice and the privacy policy.
- Where to enter it: depending on the route, in the respective guide.
- Where to get it: your Plesk server (your host gives you the access data, see step 1.7), your Cloudflare account or your own server.
- Check: the rollout needs the secrets from step 5.2, so the check comes after 5.2. After the first rollout, the developer runs the commands at the end of `hosting-overview.md` (technical checks, Appendix G, section 5.1). You see: the page loads at `https://app.linefm.de/` without errors.
- If it does not work: the page does not load or shows an error: go through the section "Troubleshooting" of the chosen hosting guide. With Plesk or your own server, you contact the developer, who reads the web server's logs.
- [ ] done

### 5.2 Secrets for the rollout

- Who: operator enters them (on route A he hands over the values), developer names the names.
- What: enter access data for the chosen target.
- Why: the "Deploy Web" workflow uses them to roll out with every release (final versions only) or manual start.
- Where to enter it: you enter each value as in step 1.3 (repository > "Settings" > "Secrets and variables" > "Actions").
  1. Tim Hauke, as repository owner, creates the `production` environment with approvers; a collaborator may not (click path in Appendix G, section 5.2).
  2. You are entered as the reviewer, and "Prevent self-review" stays off. You start the rollout and approve it yourself; a second person is not needed for that.
  3. Then every rollout waits for your approval, one per chosen target (Cloudflare, SSH, Plesk).
- Where to get it: per target. With the main route Plesk you only need points 5 to 7; points 1 to 4 only apply to the alternatives Cloudflare Pages and own server:
  1. Cloudflare Pages, secret `CLOUDFLARE_API_TOKEN`:
     - Dashboard > "My Profile" > "API Tokens" creates a user token (<https://dash.cloudflare.com/profile/api-tokens>); "Manage Account" > "API Tokens" creates an account token that is not tied to a person. For automation the account token is better.
     - "Create Token" > give a name > start without a template > permission "Account" > "Cloudflare Pages" > "Edit" > optionally an expiry date and IP filter > "Continue to summary" > "Create Token".
     - Cloudflare shows the secret only once; copy it immediately. The page on Direct Upload with CI confirms the permission "Account" > "Cloudflare Pages" > "Edit". Sources: <https://developers.cloudflare.com/fundamentals/api/get-started/create-token/>, <https://developers.cloudflare.com/pages/how-to/use-direct-upload-with-continuous-integration/> (retrieved 27.11.2026).
  2. Cloudflare Pages, secret `CLOUDFLARE_ACCOUNT_ID`: the Cloudflare docs name three ways; take the first one that works for you (<https://developers.cloudflare.com/fundamentals/account/find-account-and-zone-ids/>, retrieved 27.11.2026):
     - Dashboard > search (or Ctrl+K or Cmd+K) > type and select "Copy account ID".
     - "Workers & Pages" > area "Account Details" > copy button next to "Account ID".
     - Domains > choose a domain > Overview > down to the "API" area > copy button next to "Account ID". This only works if a domain is in the Cloudflare account; `linefm.de` is not there.
  3. Cloudflare Pages, variable `CLOUDFLARE_PAGES_PROJECT` (`linefm-app`): the Pages project has to exist beforehand; the developer creates it with you.
     - Dashboard: "Workers & Pages" > "Create application" > "Get started" > "Drag and drop your files" > enter the project name, drag the web app's files in (you get the folder with the finished web files from the developer) > "Deploy site" (<https://developers.cloudflare.com/pages/get-started/direct-upload/>, retrieved 27.11.2026).
     - A project with Direct Upload cannot be switched to a Git connection later. The command-line route is in Appendix G, section 5.2.
  4. Own server (SSH): `DEPLOY_HOST`, `DEPLOY_USER`, `DEPLOY_SSH_KEY`, `DEPLOY_KNOWN_HOSTS`, variables `DEPLOY_PATH`, `DEPLOY_PORT`, `DEPLOY_RELOAD_COMMAND`. The developer or your host supplies the values; you only copy them. Commands for key and host fingerprint are in [secrets.md](secrets.md).
  5. Plesk (SSH): `PLESK_SSH_HOST`, `PLESK_SSH_USER`, `PLESK_SSH_KEY`, `PLESK_SSH_KNOWN_HOSTS`, variables `PLESK_DOCROOT`, `PLESK_SSH_PORT`. The prerequisite is that your host offers SSH access for the subscription; ask them. The host sets up the access and gives the values to you or the developer. The host is the Plesk server of `linefm.de`; the host tells you the subscription's system user (in Plesk a hosting package is called a "subscription").
  6. All targets: variable `WEB_DEPLOY_TARGETS` set to `cloudflare`, `ssh` or `plesk` (comma-separated, several allowed). For the main route Plesk you enter `plesk`. Without this variable nothing is rolled out.
  7. Variable `WEB_BASE_URL` set to `https://app.linefm.de`.
- Check: "Actions" > "Deploy Web" runs through green, and the summary names no missing secret. Then open <https://app.linefm.de>: the app loads. Before version 1.0.0 you start the workflow by hand for this (see "Triggering the first release" above and step 1.5).
- If it does not work:
  - Cloudflare reports "Authentication error": token copied wrongly, without the permission "Cloudflare Pages" > "Edit", or wrong account ID. Create a new token and overwrite the secret.
  - Run hangs at "Waiting for review": it is waiting for your approval for `production`. Open the run > "Review deployments" > tick `production` > "Approve and deploy". If the button is missing, you are not entered as a reviewer; ask Tim Hauke. If "Prevent self-review" is on and you started the run yourself, you cannot approve it.
  - The `production` environment cannot be created: only the owner may do that.
  - SSH errors ("Permission denied (publickey)", "Host key verification failed"): the developer sorts that out, Appendix G, section 5.2.
- [ ] done

### 5.3 Web variables for Google services, telemetry and trust

- Who: operator enters the values later, developer names the names.
- What: you do not have to do anything here. Which values you have to enter is in sections 9, 10 and 11, where you enter them. They are built into the finished web app and are readable for every visitor, so you create them only as a variable, never as a secret.
- Why: this is how the web app knows its measurement and trust services.
- Where to enter it: step 1.3, per value in sections 9, 10 and 11.
- Where to get it: sections 9, 10 and 11.
- Exception: `FIREBASE_CONFIG_JSON`. The workflows under `.github/workflows/` read it only as a secret (`secrets.FIREBASE_CONFIG_JSON`); nobody reads a variable there. The content is not a secret, but it still has to be created as a secret so the workflow finds it.
- Check: you have nothing to enter as long as you do not use sections 9, 10 and 11. Otherwise the check of the respective section applies.
- If it does not work: a value is missing in the build: look up the name in Appendix A and create it in step 1.3.
- [ ] done

---

## 6. Google Play (Android)

Sources: [Play Console](https://play.google.com/console), signing in [packaging/android/SIGNING.md](../../packaging/android/SIGNING.md).

### 6.1 Developer account

- Who: Operator (account). The repo owner is invited as a user.
- What: Clarify first: who owns the account and what legal form does the owner have (step 1.6)? New accounts must declare their trader status under the Digital Services Act (DSA, an EU law) right away: Google asks whether you act as a trader (step 17.5).
  1. Create an organization account (an account in the company's name, not your private one) for LineFM Studios.
  2. Pay the one-time fee of 25 US dollars.
  3. Verify the organization: D-U-N-S number from step 18.1, website, official phone number and email address of the organization.
  4. Invite Tim Hauke as a user ("Users and permissions" > "Invite new users", with app permissions for publishing).
- Why: Without an account you cannot publish. From 2027, Google also requires the developer's identity for APK files that are installed directly, for example from GitHub (developer verification).
- Where to enter it:
  1. Open <https://play.google.com/console/signup> and sign in with the company's Google account.
  2. Follow the sign-up pages: choose the account type "Organization", enter the company details and the D-U-N-S number (step 18.1), pay the 25 US dollars, confirm your identity (for the one-time codes see "Where to get it"). Source: <https://support.google.com/googleplay/android-developer/answer/6112435> (retrieved 26.11.2026).
- Where to get it:
  1. Payment: credit card (Mastercard, Visa or American Express, no prepaid card) and D-U-N-S number. Name and address must match the Dun & Bradstreet entry exactly. Source: <https://support.google.com/googleplay/android-developer/answer/13628312> (retrieved 26.11.2026).
  2. One-time codes: Google verifies four channels: contact email, contact phone, developer email and developer phone. They must stay reachable for the lifetime of the account. Use `apps@linefm.de` as the email address (step 1.7) and the public business phone number of LineFM Studios as the phone number (the same as `BETREIBER_TELEFON` in step 3.1).
  3. Invite Tim Hauke:
     - "Users and permissions" > "Invite new users", enter his email address.
     - Permissions per app: "Release apps to testing tracks" and "Release to production, exclude devices, and use Play App Signing", then "Invite user".
     - He must sign in with exactly the address the invitation was sent to. It expires after 30 days (<https://support.google.com/googleplay/android-developer/answer/2528691>, retrieved 26.11.2026).
     - According to Google, the account-level roles are Account owner, Admin and User (<https://support.google.com/googleplay/android-developer/answer/9844686>, retrieved 27.11.2026).
  4. You need a website to verify the organization (see What, item 3). Policy violations can lead to the removal of the app or the account.
  5. For comparison: a personal account needs a closed test with at least 12 testers over at least 14 days for the first release (step 6.8). An organization account with a D-U-N-S number does not. Google changes this rule from time to time, so check before you start.
- Check: The Console no longer shows a verification notice, and the organization details are correct under "Manage account" > "Account details". The invited user shows as "Active".
- If it doesn't work:
  1. Payment declined: Google does not accept prepaid cards. Use a regular Mastercard, Visa or American Express card. If the details are invalid, Google does not refund the fee.
  2. Payment method shows "Verifications pending": click "Verify" and complete the deposit check or upload bank documents. This can take up to five days.
  3. Banner "Your organization name or address is no longer verified": name and address must match the Dun & Bradstreet entry exactly (step 18.1). In the banner click "View details" > "How to fix" > "Review details" (account owner only), then in the payments center "Review updates" > "Confirm".
  4. Invitation does not arrive, or 403 on an app: the account owner must give the user permissions for the app.
- Only for follow-up questions: store rules [G-10](../STORE-POLICIES.de.md#g-10), [G-25](../STORE-POLICIES.de.md#g-25), [G-27](../STORE-POLICIES.de.md#g-27), [G-53](../STORE-POLICIES.de.md#g-53), [D-02](../STORE-POLICIES.de.md#d-02)
- [ ] done

### 6.2 Create the app

- Who: Operator.
- What: In the Play Console choose "Create app" and fill in the form field by field:
  1. Name `LINEFM Radio`, package name `de.linefm.app` (permanent, cannot be deleted or reused), default language German.
  2. Type "App", free, contact email for users.
  3. Under "Declarations" confirm the declarations on the policies and on US export laws, and accept the terms for Play App Signing.
  4. Click "Create app" again (<https://support.google.com/googleplay/android-developer/answer/9859152>, retrieved 26.11.2026).
- Why: Creates the entry with the package ID.
- Where to enter it: Play Console (<https://play.google.com/console>) > "Create app" at the top right (German: "App erstellen"). The package name is the technical identifier of the app. It stays the same forever.
- Where to get it: Contact email: a role address of LineFM Studios (for example `support@linefm.de`, step 20.1).
- Check: The app appears in the Console. Success sign: the app is in the Console's app list, you can click it and see its dashboard. If the package name is already taken, the Console asks for a different one.
- If it doesn't work: Package name already taken: then an app with `de.linefm.app` already exists, probably in another account. Clarify this with the developer.
- [ ] done

### 6.3 Upload key and secrets

- Who: The developer creates the key. The operator secures the file and passwords and enters the secrets.
- What: The upload key is a file the pipeline uses to prove that an upload comes from you. Without it, nobody can upload anything to the Play Store.
  1. The developer creates the key file once (details in Appendix G, section 6.3). You secure the file and passwords (step 19.3).
  2. Keep Play App Signing enabled (the default). Google then manages the actual app key (page "Protected with Play" > "Play Store protection" > "Manage Play app signing", <https://support.google.com/googleplay/android-developer/answer/9842756>, retrieved 26.11.2026).
- Why: The pipeline signs every upload with the upload key. If you lose it, you reset it (see "If it doesn't work").
- Where to enter it: File `upload-keystore.jks` and passwords go into the password manager. Enter these as secrets (step 1.3): `ANDROID_KEYSTORE_BASE64` (the file as Base64, the developer gives you the line of text), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` (for example `upload`), `ANDROID_KEY_PASSWORD`.
- Where to get it: The developer hands you the key file for safekeeping.
- Check: The release run builds a signed AAB (the Android file for the Play Store). If the key is missing, `store-google.yml` stops with a clear message.
- If it doesn't work:
  1. Run fails with "Keystore was tampered with, or password was incorrect": the password in `ANDROID_KEYSTORE_PASSWORD` does not match the file.
  2. Message about a missing alias: check `ANDROID_KEY_ALIAS`. The developer reads the alias from the file (Appendix G, section 6.3).
  3. Upload key lost:
     - The developer creates a new key and exports its certificate as a PEM file `upload_certificate.pem` (Appendix G, section 6.3).
     - In the Play Console you open "Manage Play app signing", click "Request upload key reset" in the "Upload key certificate" section, give a reason and upload the PEM file.
- [ ] done

### 6.4 Service account for the automatic upload

- Who: Operator (cloud project, service account with JSON key, and the first upload, using the organization account from step 6.1). The developer assists.
- What: A service account is a technical account for a program, not a person. A cloud project is a workspace in Google Cloud in which it is created. The sequence in short:
  1. Create a cloud project.
  2. Make the first upload by hand in the Play Console.
  3. Enable the "Google Play Android Developer API".
  4. Create a service account with a JSON key.
  5. Invite the service account in the Play Console (Users and permissions, permission to publish on testing and production tracks).
  6. Enter the JSON content as a secret.
  The click paths are under "Where to get it". Download the AAB file for the first upload from the release on GitHub (the file ending in `.aab` under Assets, the developer shows you which one). The developer runs the authenticity check from step 16.4 for you beforehand.
- Why: The pipeline uses it to upload every release as a draft to the "internal" track.
- Where to enter it: The entire content of the JSON file as the secret `PLAY_SERVICE_ACCOUNT_JSON` (open the file with Windows Notepad, select all, copy, paste into the secret field, step 1.3). Optionally the variable `BUILD_NUMBER_OFFSET` (counter for the version number, default 100), only if Play demands a higher version number (Appendix G, section 6.4).
- Where to get it:
  1. Cloud project: if you do not have one yet, open <https://console.cloud.google.com/projectcreate>, enter a name (for example "LINEFM Store") and click "Create". The project is free and needs no payment details for this use.
  2. First upload: the first app upload to the Play Console must be done by hand. Open the app, then on the left "Testing" > "Internal testing" > "Create new release", upload the AAB file from the release and save (menu names can differ in your Console). "internal" is the test track for internal testers, a channel in the Play Console. The pipeline only uploads after that. The developer assists.
  3. Enable the API: in the cloud project enable the "Google Play Android Developer API" ("Enable", <https://developers.google.com/android-publisher/getting_started>).
  4. Create the service account: Google Cloud Console > "IAM & Admin" > "Service accounts" (<https://console.cloud.google.com/iam-admin/serviceaccounts>), select the project > "Create service account" > enter a name > "Done".
  5. Create the JSON key: click the service account's email address > tab "Keys" > "Add key" > "Create new key" > type "JSON" > "Create". The JSON file downloads once and cannot be downloaded again. Store it safely (password manager), do not upload it to the repository. Sources: <https://docs.cloud.google.com/iam/docs/service-accounts-create>, <https://docs.cloud.google.com/iam/docs/keys-create-delete> (retrieved 26.11.2026).
  6. Invite it in the Play Console: "Users and permissions" > "Invite new users", enter the service account's email address (ends in `iam.gserviceaccount.com`), permissions "Release apps to testing tracks" and "Release to production, exclude devices, and use Play App Signing", "Invite user". The account then shows as "Active" in the list.
  7. Permissions: the two permissions above are the state of this guide. It can take a while until the permissions take effect (see "If it doesn't work", item 1).
- Check: First start the "Store Google Play" workflow by hand (see "Trigger the first release" above, step 1.5). A draft then appears in the "internal" track. The service account shows as "Active" in the user list.
- If it doesn't work:
  1. Run fails with "The caller does not have permission": the service account is not invited in the Play Console, or it has no publishing permissions for this app. Check the permissions and wait up to 24 hours after changes.
  2. "Create new key" is blocked: an organization policy (`iam.disableServiceAccountKeyCreation`) forbids keys. An administrator of the Google organization (that is you with the account from step 6.1, otherwise ask the developer) must exempt the project: in the Google Cloud Console under "IAM & Admin" > "Organization Policies" turn off the policy "Disable service account key creation" for the project (the menu name can differ). Involve the developer.
  3. Message "Package not found": the app is not yet created in the Console, or no build was ever uploaded by hand. You upload the first app package (AAB, the Android file for the Play Store) once by hand. The developer assists.
  4. Message about the version number: set `BUILD_NUMBER_OFFSET` higher, for example 200 (Appendix G, section 6.4).
- [ ] done

### 6.5 Privacy and app content

- Who: Operator enters the data. The developer checks the advertising ID (Appendix G, section 6.5).
- What: In the Play Console first click the app `LINEFM Radio`, then in the menu on the left "Monitor and improve" > "Policy and programs" > "App content". The page has two tabs: "Needs attention" for open declarations and "Actioned" for completed ones. You submit these declarations:
  1. Privacy policy: the address `https://app.linefm.de/privacy/` is at the top of section 3 and applies to all stores.
  2. Ads: "no". The app itself includes no ads. Ad spots in the programme come from the stations. According to Google, ads include advertisements from third-party SDKs, and false statements can lead to a suspension (<https://support.google.com/googleplay/android-developer/answer/9859455>, retrieved 27.11.2026).
  3. Target audience: "13 and older" (no children).
  4. Age rating through the IARC questionnaire (questions on violence, language and similar, from which Google calculates the age rating). The suggested answers are below. You do not choose a fixed target such as 13+ in the questionnaire, the rating results from your answers. Recommendation: 13+ is intended, and the answer to "Crude language" stays truthfully "Yes, occasionally" (table below). You confirm this with the lawyer (step 17.10). Without an age rating, Google can remove the app.
  5. App access: "no sign-in required" (no test account). For "Sign-in details", Google allows up to five instructions.
  6. Advertising ID declaration: "no". This is only true if the developer has checked it. Ask them to confirm before you answer.
  7. News app "no" (according to Google, media streaming apps do not count, <https://support.google.com/googleplay/android-developer/answer/10523915>), government app "no", financial features "no", health "no".
  8. You open each declaration via "Start declaration" (or "Manage"). Completed ones move from the "Needs attention" tab to "Actioned". A "Permissions declaration form" exists only for sensitive permissions. Google evaluates it when you add the bundle. The Console itself shows which further declarations it asks for. According to the Google documentation, Privacy policy, Ads, Sign-in details, Target audience and content, and Content ratings are mandatory.
  9. Suggested answers for the age questionnaire (IARC), derived from [STORE-POLICIES.de.md](../STORE-POLICIES.de.md) and [STORE-PRIVACY-DISCLOSURES.md](../STORE-PRIVACY-DISCLOSURES.md). The topic areas are the usual ones:

     | Topic | Answer | Reason |
     |---|---|---|
     | App type | Music and audio app, not a game | Radio streams |
     | Violence, blood | No | not in the app |
     | Sexual content, nudity | No | not in the app |
     | Crude language | Yes, occasionally | The streams played can contain profanity in songs, above all +RAP (see Where to get it, item 1). Target rating 13+, operator and lawyer decide (step 17.10) |
     | Drugs, alcohol, tobacco | No | not in the app |
     | Gambling | No | not in the app |
     | Users can interact or share content | No | no chat, no comments |
     | Location is shared | No | no location request |
     | Digital purchases, advertising | No | neither exists |
     | Target audience | 13 and older, not aimed at children | open, owner's decision, see step 17.10 |

     Answer according to actual behavior. If a higher rating results, you decide with the lawyer (step 17.10).
- Why: Everything must be filled in, otherwise Google blocks publication.
- Where to enter it: Play Console, App content.
- Where to get it: Notes for your answers:
  1. +RAP is one of the four LineFM stations (alongside +MAIN, +GAMING and +LOFI) and can broadcast profanity in songs. State this truthfully in the questionnaire.
  2. The advertising ID is not used. The developer confirms this after the release build (Appendix G, section 6.5). Otherwise it would have to say "Advertising ID: yes".
  3. The answers on data safety are in section 13.
- Check:
  1. You see: all declarations are in the "Actioned" tab and the "Needs attention" tab is empty, except for data safety, which you fill in at step 13.1.
  2. Review status after "Send for review": the "Publishing overview" page of the app shows three states:
     - "Changes not yet sent for review": nothing is reviewed until you click "Send for review". "Save for later" is possible.
     - "Changes in review": Google is reviewing ("We're reviewing your update.").
     - "Changes ready to publish": approved by Google. With Managed publishing, approved changes only go live when you click "Publish changes" yourself.
     Sources: <https://support.google.com/googleplay/android-developer/answer/9859654>, <https://support.google.com/googleplay/android-developer/answer/9859751> (retrieved 27.11.2026).
  3. Duration: according to Google, review takes up to seven days for certain developer accounts, or longer in exceptional cases.
  4. With Managed publishing active, the page shows a green check mark with "Managed publishing is turned on". Some changes, such as a resubmission after a rejection, do not go out automatically. Click "Send for review" there.
  5. Tracks: internal tests are reachable only through a URL for internal testers and cannot be found in Google Play. Closed tests can be found in Google Play, but only selected testers may install. Production is available in the countries you choose.
  6. New rating: if content or features change in a way that affects the IARC questionnaire (for example new stations), you submit it again.
- If it doesn't work: An item stays in the "Needs attention" tab: open it, Google names the missing field. Privacy URL rejected: see step 13.2. A declaration was rejected: correct it under "Manage", "Save", then in "Publishing overview" click "Send for review" under "Changes ready to send for review". For the advertising ID question, ask the developer before you answer "yes".
- Only for follow-up questions: store rules [G-05](../STORE-POLICIES.de.md#g-05), [G-12](../STORE-POLICIES.de.md#g-12), [G-13](../STORE-POLICIES.de.md#g-13), [G-19](../STORE-POLICIES.de.md#g-19), [G-20](../STORE-POLICIES.de.md#g-20), [G-24](../STORE-POLICIES.de.md#g-24), [G-30](../STORE-POLICIES.de.md#g-30), [G-35](../STORE-POLICIES.de.md#g-35), [G-36](../STORE-POLICIES.de.md#g-36), [G-37](../STORE-POLICIES.de.md#g-37), [G-38](../STORE-POLICIES.de.md#g-38), [G-39](../STORE-POLICIES.de.md#g-39), [G-40](../STORE-POLICIES.de.md#g-40), [G-49](../STORE-POLICIES.de.md#g-49)
- [ ] done

### 6.6 Declarations: foreground service and full-screen notification

- Who: Operator. The developer supplies the answer texts.
- What: Google asks why the app may play audio in the background (radio) and why the alarm may turn on the screen. You submit two declarations in the Play Console for this:
  1. Foreground service type "Media playback" (`mediaPlayback`).
  2. Full-screen notification for the radio alarm.
  The names of the Android permissions behind them and the alarm setting of the alarm clock are in Appendix G, section 6.6.
- Why: Google does not let apps built for Android 14 or newer through without this declaration. The full-screen permission (the alarm turns on the screen) is granted by default only to calling and alarm apps. Risk: for a radio app, Google can reject the declaration. The developer then removes the permission, and the alarm sounds without the full-screen display. According to Google, an alternative is to ask the user for permission and continue sensibly without it. You agree on this with the developer (<https://support.google.com/googleplay/android-developer/answer/13392821>, retrieved 27.11.2026).
- Where to enter it: Play Console > "Monitor and improve" > "Policy and programs" > "App content", there the declarations on foreground services and full-screen notifications. According to Google, the foreground service declaration applies to apps targeting Android 14 and higher.
- Where to get it: Ready-made texts in German and English, the Console fields and the script for the demo video are in [STORE-LISTINGS.md](../STORE-LISTINGS.md), section "Play-Console-Deklarationen" (Play Console declarations). You record the video yourself, for example with the screen recording of your Android phone (notes there). Upload it to YouTube (<https://studio.youtube.com> > "Create" > "Upload videos"), set the visibility to "Unlisted" and copy the link.
- Content of the foreground service declaration: for each type, the use case, what the user notices when the system stops the service, and a video. For the full-screen notification, the app asks the user for permission, because since 22.01.2025 only calling and alarm apps get the permission by default.
- Video for the declaration: this is a different video from the promo video in the store listing (step 6.7).
  1. A link to a video is required, not a file upload ("Include a link to a video demonstrating each foreground service feature", <https://support.google.com/googleplay/android-developer/answer/13392821>, retrieved 27.11.2026).
  2. The video shows the steps the user takes in the app to trigger the feature. For media playback, the user must start it themselves. Automatic playback when the app starts does not count.
  3. Google does not state length, format or subtitles in the articles. Recommendation: a short video as a YouTube link with the visibility "Unlisted". If the form states other requirements, those apply.
  4. The link must be reachable by reviewers without signing in. "Unlisted" works without a login technically. If the form shows an error, choose "public" and tell the developer.
  5. For comparison, not transferable without confirmation: for the declaration on background location, Google prefers a YouTube link (<https://support.google.com/googleplay/android-developer/answer/9799150>, retrieved 27.11.2026).
- Check: You see both declarations under "App content" in the "Actioned" tab. After you submit, "Publishing overview" shows the review (step 6.5, review status). The decision on how to handle a rejection is recorded (release checklist, part C).
- If it doesn't work: Google rejects the foreground service: the video must show how the user starts playback themselves. Automatically starting playback does not count. Record it again. Google rejects the full-screen declaration: pass it to the developer. They remove the permission or build the user prompt with a fallback, then resubmit. Video is rejected: it must show the alarm in the real app, notes in STORE-LISTINGS.md. Plan B: if Google finally rejects the full-screen declaration, the full-screen alarm is dropped (see Why), and the alarm sounds as a normal notification.
- Only for follow-up questions: store rules [G-14](../STORE-POLICIES.de.md#g-14), [G-15](../STORE-POLICIES.de.md#g-15), [G-16](../STORE-POLICIES.de.md#g-16), [G-17](../STORE-POLICIES.de.md#g-17), [G-43](../STORE-POLICIES.de.md#g-43), [G-44](../STORE-POLICIES.de.md#g-44)
- [ ] done

### 6.7 Store listing

- Who: Operator enters the data. The developer supplies texts and images.
- What: Short description (80 characters) and long description in German and English, graphics, category "Music & Audio".
- Why: Everyone sees this in the store.
- Where to enter it: Play Console > "Grow users" > "Store presence" > "Main store listing" (<https://support.google.com/googleplay/android-developer/answer/9859152>, <https://support.google.com/googleplay/android-developer/answer/9866151>, retrieved 27.11.2026; category and tags under "Store settings"). Texts from [STORE-LISTINGS.md](../STORE-LISTINGS.md). Required for publishing:
  1. At least two screenshots across all device types. Phone: 2 to 8 screenshots, PNG or JPEG (24-bit, no alpha), each at most 8 MB, edge length 320 to 3840 px, the long side at most 2.3 times as long as the short side. The developer supplies the finished images according to section 14 (aspect ratio 16:9 to 9:16). You only upload them, so the dimensions are right.
  2. A feature graphic 1024 x 500 (the large image at the top of the store page; JPEG or 24-bit PNG without alpha, that is, without transparency, with alt text).
  3. Icon 512 x 512 (32-bit PNG with alpha, at most 1024 KB), located at `assets/branding/play_store_512.png`. More in section 14.
- Promo video (optional), field "preview video" (not to be confused with the declaration video in step 6.6):
  1. You enter the YouTube URL of a single video, not a playlist and not a channel, without additions such as timestamps.
  2. Visibility: public or "unlisted", not private. No age restriction. Ads must be disabled (in YouTube Studio on the video under "Monetization" set to "Off"). The video must be embeddable on Google Play. Landscape and portrait are possible. For portrait, without black side bars.
  3. Google does not state a maximum length. Only the first 30 seconds play automatically and muted, depending on device and connection. Recommendation, not a requirement: a real in-app experience in the first 10 seconds, at least 80 percent user experience, localize the video and add subtitles.
- Where to get it: STORE-LISTINGS.md, section "Google Play".
- Check: The preview of the store page (in the Play Console on the "Main store listing" page) shows all fields without errors.
- If it doesn't work: A graphic is rejected: check dimensions, file format and alpha channel (icon with alpha, feature graphic without alpha). Short description too long: at most 80 characters, no emojis or symbols. Changes to category and tags can take up to 24 hours. A preview video must be a single public or unlisted YouTube URL.
- Only for follow-up questions: store rules [G-06](../STORE-POLICIES.de.md#g-06), [G-29](../STORE-POLICIES.de.md#g-29)
- [ ] done

### 6.8 Closed test (required only for personal accounts)

- Who: Operator.
- What: With the company account you need this only if the Play Console requires it. Otherwise write "not applicable" next to it (rule from the introduction). If the Console requires it:
  1. Create the test track "Closed testing" and upload a release.
  2. Add at least 12 testers through an email list or Google group.
  3. Let it run for 14 days.
  4. On the dashboard click "Apply for production" (German "Zugriff auf Produktion beantragen") and fill in the three sections "About your closed test", "About your app/game" and "About your production readiness". Do not leave without "Next" or "Apply", otherwise your entries are lost.
  For Android Auto you need a test track anyway (step 6.10).
- Why: Google requires this for personal accounts before the first release. The requirement applies to personal developer accounts created after 13.11.2023: at least 12 testers, each opted in for 14 days continuously (<https://support.google.com/googleplay/android-developer/answer/14151465>, retrieved 27.11.2026). LineFM Studios uses an organization account, for which the page names no such requirement. If the Console shows the notice anyway, the Console decides.
- Where to enter it: Play Console > "Test and release" > "Testing" > "Closed testing". Invitation text and tester list template in [STORE-LISTINGS.md](../STORE-LISTINGS.md). Store tester email addresses only as long as the test runs. You find tester feedback under "Monitor and improve" > "Ratings and reviews" > "Testing feedback".
- Where to get it: Your contacts.
- Check:
  1. You recognize the requirement because "Production" ("Test and release" > "Production") and "Pre-registration" ("Test and release" > "Testing" > "Pre-registration") stay disabled until the test requirements are met. The open test is under "Test and release" > "Testing" > "Open testing".
  2. After day 14 with at least 12 continuous testers, "Production" is no longer disabled and "Apply for production" appears on the dashboard. The Console may not show a counter for testers and days. In that case count the days yourself on a calendar and send the developer a photo of the dashboard.
  3. According to Google, reviewing the application usually takes at most seven days, occasionally longer. With too little engagement or opt-outs, Google can require further testing.
- If it doesn't work: Counter stands still: a tester has opted out or has not installed the app. The 14 days count only with at least 12 testers opted in continuously. Invite replacements and keep it running. The official article is authoritative: 14 continuous days.
- [ ] done

### 6.9 App Links for Android (assetlinks.json)

- Who: Operator enters the variable. The developer checks the link and activates it in the manifest (Appendix G, section 6.9).
- What: Possible only after the first upload (step 6.4). Enter the SHA-256 fingerprints (checksums by which Android recognizes the real app) as the variable `ANDROID_CERT_SHA256`. Which ones they are is under "Where to get it". In the file `web/.well-known/assetlinks.json` the placeholder `{{ANDROID_CERT_SHA256}}` stands for them. The web postbuild fills it from the variable during the build.
- Why: Links `https://app.linefm.de/?station=...` then open directly in the app instead of the browser.
- Where to enter it: Repository variable `ANDROID_CERT_SHA256`, comma-separated (`AA:BB:…,CC:DD:…`, 32 bytes each). Do not write the file by hand.
- Where to get it:
  1. App signing key (applies to installs from Google Play): Play Console > "Protected with Play" > "Play Store protection" > "Manage Play app signing" > section "App signing key". Copy the fingerprints there. The page shows MD5, SHA-1 and SHA-256. You need SHA-256. For App Links, the fingerprint of the app signing key held by Google is what counts according to Google, not that of the local upload key (<https://support.google.com/googleplay/android-developer/answer/9842756>, <https://developer.android.com/training/app-links/troubleshoot>, retrieved 27.11.2026). Rule according to Google (<https://developer.android.com/training/app-links/configure-assetlinks>, retrieved 27.11.2026): with Play App Signing, the fingerprint that `keytool` shows locally usually does not match the one on users' devices. The fingerprint of the app signing key is what counts. The Play Console shows the finished snippet for `assetlinks.json` on the same "App signing" page. In `ANDROID_CERT_SHA256` enter exactly the SHA-256 fingerprints from this snippet. Open: whether the page names more than one fingerprint for your account, you see on site. In that case enter all that the snippet names, and tell the developer.
  2. Upload key (optional only): the APK from the GitHub releases is signed with the upload key. If links should open the app there too, its fingerprint goes into the variable as well, because the documentation allows several fingerprints per app. You find it in the "Upload key certificate" section on the same page, or the developer reads it from the key file (Appendix G, section 6.9). Ask the developer whether this is wanted.
  3. SHA-256 is always 32 bytes, so 64 hex characters. The colon form is the usual form from keytool. Older paths ("Test and release" > "App integrity") can differ.
- Check: After the next web deploy, the file must be at `https://app.linefm.de/.well-known/assetlinks.json`.
  1. You open the address in the browser: plain text with the fingerprints appears, and the address bar stays the same (no redirect).
  2. The file contains all the fingerprints you entered.
  3. The developer checks status and file type (Appendix G, section 6.9).
  4. Then you ask the developer to set `autoVerify` to `true` in the manifest and publish again.
- If it doesn't work:
  1. File still shows `{{ANDROID_CERT_SHA256}}` or is missing: the variable is misspelled, or the web version was not rebuilt and rolled out afterwards.
  2. Links keep opening in the browser: Android reads the file on installation or app update. From Android 15 the system also rechecks periodically. Changes take up to seven days. To test, uninstall the app and install it again.
  3. Per device, only one app can be assigned per domain. The tool <https://developers.google.com/digital-asset-links/tools/generator> also tests the assignment.
- [ ] done

### 6.10 Android Auto

- Who: Operator clicks through the Play Console. The developer runs the tests with the DHU (Desktop Head Unit, a car-display simulator on the computer).
- What:
  1. Play Console > "Advanced settings" > area "Form factors" > "Add form factor" > "Android Auto".
  2. First publish an app bundle with Auto support in a test track (for example "internal").
  3. Plan for the Auto review: for open tests and production it blocks publication, for closed tests it is only a notice. The result arrives by email.
  4. If a bundle is rejected: remove the rejected bundle from the track before you upload a new version.
  5. Check beforehand with the Desktop Head Unit (DHU) (release checklist B2).
- Why: Without the form factor, the app does not appear in the car. Google reviews Auto apps separately against the quality list for media apps.
- Where to enter it: Play Console. A test account for the review is not needed, the app has no sign-in.
- Where to get it: The developer explains the DHU.
- Check: The Auto review reports "approved" by email, usually to the address of the developer account (`apps@linefm.de`). The review takes longer than for phone apps.
- If it doesn't work: A bundle is rejected: the rejection email names the defects, remove the bundle from the track (item 4 above). Internal tests are not reviewed, closed ones only with a notice, open ones and production block. The review takes longer than for phone apps.
- Only for follow-up questions: source <https://developer.android.com/training/cars/distribute> (retrieved 26.11.2026), store rules [G-21](../STORE-POLICIES.de.md#g-21)
- [ ] done

### 6.11 16 KB memory pages

- Who: Developer.
- What: Before every release, check that the native libraries are aligned to 16 KB pages. The developer or the CI does this. Details in Appendix G, section 6.11.
- Why: According to Google, apps targeting Android 15 and higher must support 16 KB pages on 64-bit devices. From 1 February 2027, updates without this support can no longer be published (<https://developer.android.com/guide/practices/page-sizes>, retrieved 26.11.2026).
- Where to enter it: nothing, you do not need to do anything here. The Play Console shows a compatibility warning.
- Where to get it: Developer.
- Check: The developer reports the result to you, and the Console shows no warning.
- If it doesn't work: This is the developer's job (Appendix G, section 6.11).
- Only for follow-up questions: store rules [G-22](../STORE-POLICIES.de.md#g-22)
- [ ] confirmed by the developer

### 6.12 Developer verification for the APK outside Google Play

- Who: Operator registers the app with Google. The developer supplies the package name and key fingerprint.
- What: In short: Google wants to know who is behind an app. For the version from the Play Store this mostly happens automatically. This step is about the APK file from GitHub. The APK on GitHub Releases stays. For that, LineFM Studios registers the app with Google's Android developer verification. Anyone who also distributes through Play does this in the Play Console. According to Google, Play registers 99 percent of apps automatically. You register the remaining apps and those outside Play by hand, in the Play Console on the page "Android developer verification" (see Where to enter it).
- Why: From 30.09.2026, certified Android devices in Brazil, Indonesia, Singapore and Thailand protect against apps from unverified developers. The worldwide rollout follows in 2027. For you this means: register the app before the requirement reaches you. According to the FAQ, Google does not enforce it for directly installed APKs in this first phase. Unregistered apps can later be installed only with difficulty. FAQ: <https://developer.android.com/developer-verification/guides/faq.md.txt> (retrieved 26.11.2026). Source: <https://developer.android.com/developer-verification> (retrieved 26.11.2026).
- Where to enter it: Play Console, page "Android developer verification". The status per app is shown there (<https://developer.android.com/developer-verification/guides/google-play-console.md.txt>). The package name is registered, which can include proof of the private signing keys. With Play App Signing the assignment happens automatically. The developer clarifies which key is registered for the GitHub APK and supplies the key fingerprint (see Who).
- Where to get it: Organization account, upload key. Do you pay another 25 US dollars? No, as long as you register the app through your existing Play account: the Play page names no extra fee for this. Yes, only if you create an account in the separate Android Developer Console for distribution entirely outside Play (according to the FAQ).
- Check: The Console shows the app as registered, including for distribution outside Play.
- If it doesn't work: The package name is already registered to another developer: the package ID stays fixed (step 6.2). Then you apply to Google for registration as an additional review. The Console shows you the form, and the developer assists. A signing key is lost: then the package cannot be registered. Keep keys safe (step 19.3).
- Only for follow-up questions: store rules [G-41](../STORE-POLICIES.de.md#g-41), [G-52](../STORE-POLICIES.de.md#g-52)
- [ ] done

### 6.13 Notes for the review

- Who: Operator enters the data. The developer supplies the text.
- What: In the field for review notes write: no sign-in needed; where the alarm is set; how Chromecast and Android Auto are tested; origin of the content (laut.fm agreement, step 17.7).
- Why: Reviewers who cannot find a feature reject the app.
- Where to enter it: Play Console > "Monitor and improve" > "Policy and programs" > "App content" > "Sign-in details" (field "Any other instructions" for notes). Microsoft: Partner Center > the app > submission > "Submission options" > "Notes for certification" (step 7.5).
- Where to get it: Suggested texts in [STORE-LISTINGS.md](../STORE-LISTINGS.md).
- Check: The Google field is filled in. The Microsoft field follows in step 7.5.
- If it doesn't work: The details are rejected: correct them under "Manage", "Save", then in "Publishing overview" click "Send for review" under "Changes ready to send for review" (review status: step 6.5). The content of the review notes is our recommendation, not a Google requirement. The Microsoft notes are in step 7.5.
- Only for follow-up questions: store rules [G-30](../STORE-POLICIES.de.md#g-30), [M-03](../STORE-POLICIES.de.md#m-03), [M-22](../STORE-POLICIES.de.md#m-22)
- [ ] done

---

## 7. Microsoft Partner Center (Windows Store)

Source: [packaging/windows/README.md](../../packaging/windows/README.md).

### 7.1 Account and app name

- Who: Operator.
- What: Create a company account and reserve the app name.
  1. Open <https://storedeveloper.microsoft.com>, click "Get started" and then "Company account (free)". Only this entry point leads into the free flow. Other routes show the old one. The account is free (retrieved 26.11.2026). Do not use the old link `partner.microsoft.com/dashboard/registration`.
  2. Enter the company and the "Email for verification". Use `apps@linefm.de` (step 1.7). The address must match the company's domain (a work address). Gmail and Yahoo do not work. If the domain does not match the company, Microsoft requires proof of the domain.
  3. Verify the company by D-U-N-S number (9 digits, faster, step 18.1) or with official company documents (commercial register extract, business registration, manual review, 2 to 5 business days).
  4. After the review choose "Publish to Store". "Apps & Games overview" opens (direct link <https://aka.ms/submitwindowsapp>).
  5. Reserve the name "LINEFM Radio" there (guide: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/reserve-your-apps-name>).
  An individual account cannot be converted into a company account later. Source: <https://learn.microsoft.com/en-us/windows/apps/publish/partner-center/open-a-developer-account> (retrieved 26.11.2026).
- Why: Without an account there is no store listing.
- Where to enter it: In the sign-up form (see What).
- Where to get it: ID, contact details, D-U-N-S number from step 18.1 or company documents.
- Check:
  1. You see: the "Verification summary" shows the checks (mandatory due diligence, business verification, and employment verification, the check that you act for the company) as completed.
  2. After the name reservation, the app appears in the Partner Center under "Apps & Games". It can take up to 5 minutes (tile) and up to 30 minutes (review status).
- If it doesn't work:
  - The review does not pass automatically: it goes to manual review (2 to 5 business days, an email arrives). If Microsoft requires documents, the task is on the "Verification summary". At most three appeals are possible per type of check, so upload only current, correct documents.
  - Wrong company details: you can change them. The review then starts over.
  - You do not see "Apps & Games": a colleague may have already set up the Microsoft directory (the tenant). Then an Owner or Manager must give you a role under "Account settings" > "User management".
  - Accidentally registered as an individual: you need a new company account. There is no conversion.
  - Name "LINEFM Radio" already taken: clarify with the developer.
- Only for follow-up questions: store rules [M-12](../STORE-POLICIES.de.md#m-12), [M-20](../STORE-POLICIES.de.md#m-20), [D-02](../STORE-POLICIES.de.md#d-02)
- [ ] done

### 7.2 License of the Windows playback library

- Who: Operator with the lawyer. The developer supplies the technical details.
- What: The Windows version plays audio through the prebuilt library libmpv (a third-party component that plays audio). Its license (an open-source license with obligations, GPL or LGPL depending on how it is built, see Appendix F) must be settled before the Microsoft Store. The technical part is done: the Windows file we ship is built as LGPL. The evidence is in [THIRD-PARTY-LICENSES.md](../THIRD-PARTY-LICENSES.md), section "Windows: Prüfung der libmpv" (Windows: libmpv review). Only the legal assessment by the lawyer remains open.
- Why: Depending on the license, obligations apply, for example shipping source code or the license text. That can conflict with the proprietary app.
- Where to enter it: Enter the result in the [release checklist](release-checklist.md), part C.
- Where to get it: Lawyer, with the license list from [THIRD-PARTY-LICENSES.md](../THIRD-PARTY-LICENSES.md).
- Check: The technical review is complete (see above). The written assessment by the lawyer is still missing before you can tick this off.
- If it doesn't work: If the license is not compatible, the developer looks for another approach. Until then, no submission to the Microsoft Store.
- [ ] done

### 7.3 Product identity

- Who: Operator copies the values and enters them as variables. The developer names the fields.
- What: Copy and enter four values (name, publisher, publisher display name, Store ID).
  1. In the Partner Center open the app, expand "Product management" on the left and choose "Product identity" (<https://learn.microsoft.com/en-us/windows/apps/publish/view-app-identity-details>, retrieved 26.11.2026).
  2. Copy the four values (see Where to enter it).
  3. Enter each value as a variable (step 1.3, tab "Variables" > "New repository variable").
- Why: The build writes them into the package, otherwise the Store rejects it.
- Where to enter it: One variable per value:
  1. `MS_STORE_IDENTITY_NAME` (field `Package/Identity/Name`).
  2. `MS_STORE_PUBLISHER` (field `Package/Identity/Publisher`, form `CN=…`).
  3. `MS_STORE_PUBLISHER_DISPLAY_NAME` (field `Package/Properties/PublisherDisplayName`).
  4. `MS_STORE_PRODUCT_ID` (the Store ID on the same page, 12 characters of digits and letters, example from Microsoft: `9NBLGGH69M0B`).
- Where to get it: Partner Center > "Product management" > "Product identity". Package Family Name and Package SID are also there. They are not needed here.
- Check: You see all four variables in the list. The "Release" run (step 1.5) names no missing value in its summary. The developer's check of the manifest is in Appendix G, section 7.3.
- If it doesn't work: The package is rejected: name, publisher or PublisherDisplayName in the package differ from "Product identity". Copy them again exactly from there, with no trailing spaces.
- [ ] done

### 7.4 Store listing

- Who: Operator enters the data. The developer supplies texts and images.
- What: In the Partner Center (<https://aka.ms/submitwindowsapp>) click `LINEFM Radio` and open the submission. Fill in these items there:
  1. Description and 300 x 300 logo, at least one screenshot. Texts from [STORE-LISTINGS.md](../STORE-LISTINGS.md), section "Microsoft Store". Screenshots must be real PNG files and show the current version. Also check visible song titles in screenshots, they must fit the rating of 13 and older.
  2. Age rating: page "Age ratings", answer the IARC questionnaire (the same set of questions as at Google, take the answers from step 6.5), then "Save and generate". The rating results from the answers, you do not choose a fixed 13+. The wanted rating is 13 and older, as in all stores. Whether it comes out that way, you check afterwards and decide with the lawyer (step 17.10, open).
  3. Privacy URL: page "Properties", section "Privacy policy". For desktop apps it is always required, according to Microsoft. The address `https://app.linefm.de/privacy/` is at the top of section 3.
  4. Support contact: Properties, "Support info", address from step 20.1.
  5. "Notes for certification": step 7.5.
  6. Advertising: in the product properties "no" (no ad SDK, ad spots come from the stations).
  7. Also confirm your email at <https://partner.microsoft.com/dashboard/actioncenter/mypreferences> so that emails from Microsoft arrive.
  Sources: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/age-ratings>, <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/enter-app-properties>, <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/manage-submission-options> (retrieved 26.11.2026).
- Why: This is visible in the Store. Without the required fields there is no certification.
- Where to enter it: Partner Center, submission (see What).
- Where to get it: [STORE-LISTINGS.md](../STORE-LISTINGS.md) and step 6.5 (questionnaire).
- Check: You see no open required fields and no red fields in the submission.
- Check availability: before submitting, open <https://laut.fm> and <https://app.linefm.de> in the browser. Both must load. Do not submit while an outage is known.
- If it doesn't work:
  1. Certification fails: common reasons are a missing privacy URL, missing test instructions in the certification notes, or a service (laut.fm) that is offline during the review.
  2. Screenshots rejected: they must be real PNG files and show the current version.
  3. Age rating excluded in a country: the email from IARC contains an appeal link.
  4. Red fields in the submission: click each one, Microsoft names the missing value.
  5. Before submitting, the developer runs the Windows App Certification Kit (a testing tool from Microsoft).
- Only for follow-up questions: store rules [M-05](../STORE-POLICIES.de.md#m-05), [M-07](../STORE-POLICIES.de.md#m-07), [M-18](../STORE-POLICIES.de.md#m-18), [M-22](../STORE-POLICIES.de.md#m-22), [M-26](../STORE-POLICIES.de.md#m-26), [M-27](../STORE-POLICIES.de.md#m-27), [M-29](../STORE-POLICIES.de.md#m-29)
- [ ] done

### 7.5 Notes for certification (Microsoft)

- Who: Operator enters the data. The developer supplies the text.
- What: When submitting in the Partner Center, explain how reviewers test the app: no sign-in needed; where the alarm is set; that the streams come from laut.fm and where the rights come from (step 17.7); that the app needs an internet connection.
- Why: Reviewers who cannot find a feature or do not know the source of the content reject the app.
- Where to enter it: Partner Center > the app > submission > "Submission options" > "Notes for certification". Source: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/manage-submission-options> (retrieved 26.11.2026).
- Where to get it: Suggested texts in [STORE-LISTINGS.md](../STORE-LISTINGS.md).
- Check: You see: the "Notes for certification" field is filled in, and the submission shows no red fields there. After "Submit for certification", the submission status shows "In Certification". According to Microsoft, certification takes up to three business days, after which the app needs about 15 minutes to become visible in the Store. The statuses are "In Certification", "Publishing" and "In the Store" (source: <https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/app-certification-process>, retrieved 27.11.2026).
- If it doesn't work: Certification fails with a question about features: read the wording of the feedback, add the missing note and submit again. The field can be edited only in an open submission.
- [ ] done

### 7.6 Create the Entra directory and an application for the pipeline

- Who: Operator clicks. The developer watches by screen share and explains.
- What: For step 7.7 you need a Microsoft Entra directory (tenant, the company's sign-in at Microsoft) and a registered application in it. Directory, tenant and "Mandant" (German for tenant) mean the same in this guide. Connecting the directory to the Partner Center and the "Manager" role follow in step 7.7. First the cost question, with the documented facts:
  - If your company already has a directory (for example through Microsoft 365), it costs nothing. Use that one.
  - According to Microsoft, only paying customers can create another directory, not a free or trial account (as of 21.08.2026, <https://learn.microsoft.com/en-us/entra/fundamentals/create-new-tenant>).
  - A free Azure account requires a credit or debit card and gives 200 US dollars of credit for 30 days (<https://azure.microsoft.com/en-us/free/>, retrieved 27.11.2026). Microsoft does not document whether this yields a directory without ongoing costs.
  - This is a value you must supply: does your company already have a directory, and would you otherwise put a card on file? Enter the answer in Appendix D ("Which Microsoft Entra directory the pipeline uses"). Do not guess, and do not put a card on file without talking to the developer first.

  The steps:
  1. Check whether the Partner Center account already has a tenant: Partner Center > gear icon at the top right > "Account settings" > "Tenants".
  2. If your company already has a Microsoft 365 or Azure directory, use it and skip creating one.
  3. If there is none and you have decided after the cost question above, create one: <https://portal.azure.com> > "Microsoft Entra ID" > "Overview" > "Manage tenants" > "Create" > type "Microsoft Entra ID" > "Organization name", "Initial domain name", country > "Review + Create" > "Create" (source: <https://learn.microsoft.com/en-us/entra/fundamentals/create-new-tenant>, retrieved 26.11.2026).
  4. If you have no directory and do not pay, you can sign up with Microsoft for an Azure account that comes with a directory. This needs a card (see the cost question). The costs stay open until clarified on the real account, so do not decide alone, decide with the developer.
  5. Then create the application: <https://entra.microsoft.com> > "Entra ID" > "App registrations" > "New registration", name for example "LINEFM Store Pipeline", this directory tenant only, "Register". Source for the menu path: <https://learn.microsoft.com/en-us/windows/apps/publish/msstore-dev-cli/github-actions>.
- Why: The pipeline signs in to the Partner Center with this application. Without it there is no automatic upload.
- Where to enter it: The four values end up as secrets (step 7.7).
- Where to get it: Entra admin center and Partner Center. The developer does this with you by screen share.
- Check: You see the application under "App registrations". The entry in the Partner Center with the "Manager" role follows only in step 7.7 and is checked there.
- If it doesn't work: "Create" is greyed out or "Microsoft Entra ID" cannot be chosen: your account is not paying or lacks the "Tenant Creator" role (Microsoft note). Then take the route through the Azure account (item 4) or ask the developer.
- [ ] done

### 7.7 Register the application in the Partner Center and set the secrets

- Who: Operator clicks in the Partner Center and in Entra. The developer watches by screen share and names the fields. On route A you give the four values to the developer through the secured channel. On route B you enter them yourself, but not during the screen share: pause it beforehand and resume it afterwards.
- What: So that GitHub may later submit updates in the Microsoft Store on its own, it gets its own access (an "application" in your Microsoft directory). Sequence:
  1. Publish the app once by hand in the Partner Center: you download the package from a release, the developer shows you how. Then reserve the name, send the first submission including the age questionnaire, and wait for publication. The pipeline uses the Store CLI `msstore`, and according to Microsoft it cannot create an app and cannot do the first publication. Updates through the CLI currently work only for free products (<https://learn.microsoft.com/en-us/windows/apps/publish/msstore-dev-cli/overview>, retrieved 26.11.2026).
  2. Connect an Entra tenant to the Partner Center account: "Account settings" > "Tenants" > "Associate Microsoft Entra ID with your Partner Center account", sign in with Entra credentials, "Confirm" (<https://learn.microsoft.com/en-us/windows/apps/publish/partner-center/associate-existing-azure-ad-tenant-with-partner-center-account>). A personal Microsoft account is not enough for the CLI. It needs Entra credentials.
  3. Add the application: Partner Center > gear icon at the top right > "Account settings" > "User management" > tab "Microsoft Entra applications" > add application, role "Manager". "Microsoft Entra ID" was formerly called Azure AD. Directory, tenant and "Mandant" mean the same in this guide.
  4. Enter the four values as secrets (see Where to enter it).
  The developer does this step with you by screen share. Details on the Store CLI in Appendix G, section 7.7.
- Why: The "Store Microsoft" workflow uses it to submit the draft. The submission stays a draft, you send it off in the Partner Center. The order:
  1. First the manual publication (item 1 above).
  2. Then run the pipeline once.
  3. Afterwards check and complete the description, images, age rating (step 7.4) and certification notes (step 7.5) in the draft.
  Complete these only after the run: running `publish` in the pipeline again discards an existing draft. The entries from the manual publication are kept for the first submission.
- Where to enter it: Four secrets (step 1.3). Where to find the values is noted with each one:
  1. `MS_STORE_TENANT_ID`: Entra admin center (<https://entra.microsoft.com/>) > "Identity" > "Overview" > "Tenant ID".
  2. `MS_STORE_CLIENT_ID`: Entra admin center > "Identity" > "Applications" > "App registrations" > the application > "Application (client) ID".
  3. `MS_STORE_CLIENT_SECRET`: "App registrations" > the application > "Certificates & secrets" > "Client secrets" > "New client secret", choose description and expiry, "Add", copy the value immediately. It is shown only once.
  4. `MS_STORE_SELLER_ID`: first open "Settings" > "Account settings" > "Organization profile" > "Identifiers" > "Publisher" and copy the Seller ID there. If nothing is there, open "Legal info" > "Developer".
  Source: <https://learn.microsoft.com/en-us/windows/apps/publish/msstore-dev-cli/github-actions> (retrieved 27.11.2026).
- Where to get it: Partner Center and Entra admin center. The client secret has an expiry date: at most 24 months, Microsoft recommends under 12. Note it in the deadline calendar (step 20.5, which you already set up in phase 3). To create the application in Entra, a Global Administrator of the directory may be needed.
- Check: First start the "Store Microsoft" workflow by hand (see "Trigger the first release" above, step 1.5). Afterwards you see a new draft submission for the app "LINEFM Radio" in the Partner Center. Description and images from the manual publication are still there.
- If it doesn't work: Run fails with "AADSTS7000215" or "invalid client secret": the client secret is wrong or expired. Create a new one under "Certificates & secrets" and overwrite `MS_STORE_CLIENT_SECRET`. Message "Unauthorized": the application does not have the "Manager" role in the Partner Center, or the tenant is not connected to the account. The submission aborts because the app was never published: do the first publication by hand (see above).
- [ ] done

### 7.8 Certificate for the installer (optional)

- Who: not applicable for now. Later the operator buys the certificate and the developer sets up the signature.
- What: The Windows installer ships unsigned for now. You do not buy a certificate now.
  1. You do not need to do anything here: write "not applicable" next to it and tick the step off (rule from the introduction). The step stays for later, in case you want a code-signing certificate (a digital signature for programs) for the installer on GitHub.
  2. Without a certificate, Windows SmartScreen shows the message "Windows protected your PC" (German UI: "Der Computer wurde durch Windows geschützt") when the installer first starts. Users click "More info" and then "Run anyway". You and the developer put this note on the release page (<https://github.com/VectoDE/linefm-radio-app/releases>) and in the release description.
  3. The Store route (steps 7.1 to 7.7) is not affected. Microsoft signs there itself.
- Why: The Store needs none, Microsoft signs itself (<https://learn.microsoft.com/en-us/windows/apps/publish/store-readiness-checklist>, retrieved 26.11.2026). Signing options: <https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/code-signing-options>.
- Where to enter it: Secrets `WINDOWS_CERT_PFX_BASE64` and `WINDOWS_CERT_PASSWORD`. The certificate should be issued to the publisher "LineFM Studios", as it also appears in the file properties and under "Installed apps". Which files are signed and how the CI checks the signature is in Appendix G, section 7.8. Using the installer: [build-and-run.md](build-and-run.md), section "Windows: Installer benutzen" (Windows: using the installer).
- Where to get it: A certificate provider (paid, check free routes).
- Check: Without a certificate the check does not apply. With a certificate you see the tab "Digital Signatures" in the installer's file properties.
- If it doesn't work: Windows warns despite the certificate: new certificates take a while until SmartScreen trusts them. Run fails at signing: check the password in `WINDOWS_CERT_PASSWORD` and enter the file again as Base64 (step 1.3).
- Only for follow-up questions: store rules [D-09](../STORE-POLICIES.de.md#d-09)
- [ ] done

---

## 8. Linux: Flathub and Snap Store

### 8.1 Flathub

Source: [packaging/flathub/README.md](../../packaging/flathub/README.md).

- Who: The developer submits to Flathub. The operator agrees beforehand. Later, whoever has the DNS access for `linefm.de` sets a TXT record (the developer supplies the value once Flathub names the token).
- What: Flathub is the large app store for Linux. The developer does the submission. Your tasks are to agree by email beforehand and, later, to have a DNS TXT record set for `linefm.de`. Order:
  1. First step 13.3 (age rating in the metainfo, the description file of the app).
  2. Then the developer submits (Appendix G, section 8.1).
  3. Only after acceptance do you set the DNS record (item 1 under "Where to enter it").
- Why: Flathub checks that you own `de.linefm.app` and needs permission to redistribute. LINEFM Radio is proprietary (not freely usable, all rights reserved). Flathub allows this if you explicitly permit redistribution. Confirm in writing (usage rights agreement, step 2.5).
- Where to enter it:
  1. Create the TXT record `_flathub.linefm.de` in the DNS zone of `linefm.de`, after the app has been accepted at Flathub. Verification works only once you have access to the app's Flathub repository. The invitation comes with acceptance. The sequence: submit first, open the portal after acceptance, then set the record (source: <https://docs.flathub.org/docs/for-app-authors/verification>, retrieved 29.11.2026). Detailed steps: [FLATHUB-DOMAIN-VERIFICATION.md](../FLATHUB-DOMAIN-VERIFICATION.md).
  2. The value (the token) is shown in the Flathub Developer Portal: sign in at <https://flathub.org>, look for "Developer Portal", choose the app, "Verification". If you cannot find the portal, the developer shows it to you. Existing TXT records of the domain stay untouched.
  3. Enter it at the DNS provider (registrar or DNS host) of `linefm.de`: name `_flathub` (or `_flathub.linefm.de`), type TXT, value the token without quotation marks. Who has the DNS access is not in the repository. You clarify that before the submission. DNS changes take some time.
  4. The developer handles the age rating, screenshots and the submission itself (Appendix G, section 8.1). You agree beforehand by email. After acceptance, Flathub invites the maintainer (the person who looks after it) to a new repo. That concerns Tim Hauke, not you: he enables two-factor authentication on GitHub and accepts the invitation within a week.
- Where to get it: Token from the Flathub Developer Portal.
- Check: The developer checks with `dig +short TXT _flathub.linefm.de` or `nslookup -type=TXT _flathub.linefm.de` whether the token appears (Appendix G, section 8.1). Before the record is set, the answer is empty. That is the starting state. Afterwards the developer triggers the check in the Developer Portal, and Flathub confirms the verification.
- Note on the binary:
  1. Our Flathub package contains a prebuilt file instead of the source code. For open programs, Flathub requires a build from source, and for third-party content that may not be redistributed it allows only special routes. Exceptions exist only case by case for known vendors (<https://docs.flathub.org/docs/for-app-authors/requirements>, retrieved 27.11.2026).
  2. The official documentation does not say whether Flathub accepts our variant. Flathub can reject it or demand an exception. The developer clarifies this by asking the Flathub maintainers. You do not need to decide anything.
  3. If the submission is rejected, you did nothing wrong: contact Tim Hauke. The Snap Store and the tarball on GitHub remain.
- Who does what at Flathub: You agree beforehand by email and have the DNS record set. Tim Hauke submits and, after acceptance, maintains the Flathub repo for the manifest. Flathub requires a human for this (LineFM Studios or, on your behalf, Tim Hauke) and prohibits AI-generated content in manifests as well as submissions and replies by AI. The developer discloses the share of AI in the app to Flathub, and only there. You do not need to decide anything about this.
- Keep maintenance visible: Flathub looks for a traceable history, real usage and visible maintenance. Put dated releases in the metainfo and answer maintainers' questions promptly.
- Verification route: Verification runs through a DNS TXT record `_flathub.linefm.de` (owner's decision), not through the file under `/.well-known/`. The file would require the main domain instead of `app.linefm.de`, which our web deploy does not serve.
- If it doesn't work:
  1. Flathub reports "verification failed": the TXT record `_flathub.linefm.de` is missing, is in the wrong zone, or the token contains quotation marks or spaces. Check with `dig +short TXT _flathub.linefm.de`, wait a little after a change and have the check run again in the Developer Portal. The file `/.well-known/org.flathub.VerifiedApps.txt` is not the chosen route.
  2. The app does not show up in the portal: press "Refresh" there.
  3. The linter (Flathub's automatic format check) reports errors: send the message to the developer, who corrects the metainfo (typical messages in Appendix G, section 8.1).
  4. The maintainers require a build from source: see "Note on the binary" above, then decide with the developer.
  5. The submission can be closed if it contains too much AI-generated content.
- Only for follow-up questions: store rules [F-04](../STORE-POLICIES.de.md#f-04), [F-12](../STORE-POLICIES.de.md#f-12), [F-15](../STORE-POLICIES.de.md#f-15), [F-16](../STORE-POLICIES.de.md#f-16), [F-20](../STORE-POLICIES.de.md#f-20)
- [ ] done

### 8.2 Snap Store

- Who: The developer runs the commands. The operator creates the Snap account and signs in by themselves. On route B you enter the secret yourself. On route A you give the value to the developer. Pause the screen share before every password or secret entry.
- What: The Snap Store is the app store for Linux from Canonical (Ubuntu). Your tasks:
  1. Create an account for LineFM Studios.
  2. Register the snap name `linefm-radio` with this account (not with a developer account). The developer runs the commands (details in Appendix G, section 8.2).
  3. Have credentials for the pipeline generated (the developer runs the command).
  4. In the Snap dashboard (<https://dashboard.snapcraft.io>) under "Website and contact links" enter the contact `support@linefm.de` and the website (<https://forum.snapcraft.io/t/store-listing-and-branding/16397>). If there is also a field for the privacy URL, enter it. The documentation names none, check the dashboard.
  The developer promotes from "edge" (test channel, every new version) to "candidate" and "stable" (for end users) after your approval.
- Why: `store-snap.yml` uploads every release to the "edge" channel.
- Where to enter it: Secret `SNAPCRAFT_STORE_CREDENTIALS`.
- Where to get it: Account at <https://snapcraft.io/> (through Ubuntu One, Canonical's sign-in system: sign in or register at the top right there). The name `linefm-radio` cannot be changed after registration. At most 40 characters of lowercase letters, digits and hyphens are allowed (<https://ubuntu.com/docs/snapcraft/stable/how-to/publishing/register-a-snap/>, retrieved 26.11.2026). The developer generates the credentials (commands in Appendix G, section 8.2). The content of the file goes into the secret. Source: <https://ubuntu.com/docs/snapcraft/stable/how-to/publishing/authenticate/>.
- Check: First start the "Store Snap" workflow by hand (see "Trigger the first release" above, step 1.5). The version then appears in the "edge" channel. The developer promotes to "candidate" and "stable" after your approval. The developer also tests whether the tray feature (the icon in the notification area) works under strict snap confinement.
- If it doesn't work: Run fails with "credentials expired" or "invalid macaroon": have the developer generate the credentials again (Appendix G, section 8.2), then you overwrite the secret. Name already taken: report the name dispute in the Snap forum. The file from `export-login` already exists: the command aborts, choose a different file name. Credentials generated with Snapcraft 7 work only with Snapcraft 7 or newer. The name in `snapcraft.yaml` must match the registered one (developer).
- Only for follow-up questions: store rules [S-03](../STORE-POLICIES.de.md#s-03), [S-06](../STORE-POLICIES.de.md#s-06), [S-07](../STORE-POLICIES.de.md#s-07), [S-08](../STORE-POLICIES.de.md#s-08), [S-09](../STORE-POLICIES.de.md#s-09)
- [ ] done

## 9. Statistics and crash reports (optional)

Without configuration, the app sends nothing and does not ask for consent. Technical details: [telemetry.md](telemetry.md). Telemetry here means what it meant in step 1.6: anonymous usage numbers (statistics) and crash reports.

This section is optional. The app works fully without telemetry, and you can skip the whole section. You decide in step 1.6 whether you want it. If you skip section 9, write "skipped" next to each of steps 9.1 to 9.3 and tick them off, the same way as for "not applicable" above. Step 9.4 is not part of telemetry and still applies.

### 9.1 Choose and run a provider

- Who: The developer sets it up. The operator decides, pays for the server and signs the data processing agreement (DPA) (step 2.4, in full in 17.3).
- What: Put software for usage statistics and crash reports into operation. The developer sets it up, you pay for the server. The options are: Umami (usage statistics), GlitchTip or Sentry (crash reports) and Firebase (both, a Google service). "Self-hosting" means the software runs on a server that you rent. Whether the existing Plesk server for `linefm.de` can run Docker (see appendix F) is not yet settled. The provider and the server costs are your decision. The technical setup is in appendix G, section 9.1.
- Why: You see how the app is used and where it crashes. Nothing is recorded until the user has agreed in the app.
- Where to enter it: On the server, not in GitHub. The developer does this. Your part:
  1. Password first: Before Umami can be reached from the internet, ask the developer to lock the site until the password has been changed. From Umami 3.5.0, Umami forces the change itself (<https://docs.umami.is/docs/install>, retrieved 26 Nov 2026).
  2. Once the developer gives you the address of the Umami site, open it in the browser and log in with the initial login that the developer gives you through the secure channel (table "Route A or route B", for example as a Bitwarden Send; Umami creates it itself on first start, details in [telemetry.md](telemetry.md)).
  3. Change the password immediately in the profile or account settings. The new password goes into the password manager (step 1.2).
  4. GlitchTip has registration turned off. The developer creates the first account on the command line (procedure in telemetry.md).
- Where from: Your own installation on a rented server, or a cloud account with the provider. The DPA (a contract that allows the provider to process data on your behalf, step 17.3) comes first.
- Check: You log in with the new password, and the initial password is rejected.
- If it does not work: The developer sorts out most of it. You only tell them and send them the error message.
  1. Umami does not start: The file `deploy/telemetry/.env` with `UMAMI_APP_SECRET=` is missing or empty (the developer's job).
  2. Login with the initial password still works: Change the password immediately and have Umami disconnected from the internet until you have.
  3. Another service does not start: The developer checks the log.
  4. GlitchTip: The developer creates the first account (appendix G, section 9.1).
- [ ] done

### 9.2 Enter the values

- Who: The operator enters them, the developer provides the values.
- What: Store the identifiers of the services (addresses and IDs) in GitHub so that the next build knows the services. The developer gives you the values.
- Why: Without these values, telemetry stays off. They are not secrets, and they end up in the finished program later. The exception is `FIREBASE_CONFIG_JSON`, which you create as a secret for technical reasons (see step 5.3).
- Where to enter it: In GitHub: repository > "Settings" > "Secrets and variables" > "Actions" (in detail in step 1.3).
  1. Tab "Variables" > "New repository variable", enter name and value, "Add variable". These variables exist:
     - `UMAMI_URL`: address of your Umami site.
     - `UMAMI_WEBSITE_ID`: ID of the website in Umami.
     - `SENTRY_DSN`: the address the app sends crash reports to, called "DSN". It also applies to GlitchTip.
     - `SENTRY_ENVIRONMENT`: name of the environment, which the developer specifies.
  2. For Firebase: tab "Secrets" > "New repository secret", name `FIREBASE_CONFIG_JSON`. The content is a JSON text with the Firebase keys, which the developer assembles from [telemetry.md](telemetry.md) and the Firebase console (key names in appendix G, section 9.2).
- Where from: From the services' interfaces, or the developer gives you the values. For each service:
  1. Umami: The website ID is in the Umami settings for the website (edit website, section "Tracking code").
  2. Sentry: Project > Settings > "Client Keys (DSN)" (<https://docs.sentry.io/concepts/key-terms/dsn-explainer/>).
  3. GlitchTip: The DSN is on the page with the error list right after you create the project, and later in the project settings.
  4. Firebase: Project overview > web icon > "Register app", and enter the displayed `firebaseConfig` object as JSON. If an app already exists, click "Add app" first (<https://firebase.google.com/docs/web/setup>).
- Check: Open the web version and agree to statistics or crash reports when the app asks. Shortly afterwards an event appears in Umami (on the left under "Realtime"). The developer triggers a test crash in Sentry (GlitchTip). Without consent nothing is sent. After every change to the values, tell the developer: they rebuild the web version and roll it out together with the server settings. Otherwise the site blocks the new addresses.
- If it does not work: No event arrives: First check whether you agreed in the app. Then check whether the web version has been rebuilt and the headers rolled out again. If the browser console reports "Content Security Policy" (open the browser with F12, tab "Console"), the headers are out of date: tell the developer.
- [ ] done

### 9.3 Add the privacy information

- Who: The operator supplies the details, the developer enters them in the files.
- What: Have the name of the operator of the services and the retention period entered in the privacy policy.
- Why: With telemetry active, the privacy policy must say who processes the data and how long it is kept. Empty values count as open and stop the release build.
- Where to enter it: You send the details to the developer. They enter them in the file `legal_values.json` or the variable `LEGAL_VALUES_JSON` (step 3.1), at the placeholders `{{TELEMETRIE_AUFBEWAHRUNG}}` (how long data is kept), `{{UMAMI_BETREIBER}}` (who runs Umami) and `{{SENTRY_BETREIBER}}` (who runs Sentry or GlitchTip).
- Where from: Operator of the instance: name and address of your server provider, or your company if you run it yourself. Retention period: your decision, for example "90 days". Agree it with the developer so that the software keeps to the same period, and have your lawyer confirm it.
- Check: The developer runs the generator (the program that produces the legal texts from the templates) in strict mode (command in appendix G, section 3.1). It runs through without errors.
- If it does not work: The developer sorts this out. The generator keeps reporting the placeholder as open: `--providers` does not match the services that are set, or the value is empty.
- [ ] done

### 9.4 Feature flags (optional)

- Who: Developer.
- What: Variable `FEATURES_JSON` for features that are off by default. There is currently one flag: the app shows how many people are listening right now at each station (listener count).
- Why: Without the variable everything stays off, and the app still works completely.
- Where to enter it: Create the GitHub variable `FEATURES_JSON` (route: step 1.3, tab "Variables"). The developer pastes exactly this text as the value: `{"showListenerCount": true}`.
- Where from: your decision. Details in [Configuration](configuration.md).
- Check: Start the next build (the "Pages" workflow for the web version, or "Release", step 1.5) and open the app afterwards. It shows the listener count.
- If it does not work: Build is red with a JSON error: The quotation marks must be straight (`"`), not typographic. It is best to copy the value from here.
- [ ] confirmed by the developer

---

## 10. Search Console, GA4 and GTM

This applies to the web version only. Everything is off as long as you enter no values.

### 10.1 Search Console

- Who: Operator (Google account and DNS), developer for the meta tag route.
- What: Google Search Console is Google's free tool that shows how the site performs in Google Search. You prove to Google that the domain belongs to you (verification) and submit the sitemap (a list of all pages so that Google finds them). This only works once the web app is reachable (phase 4).
- Why: You see search queries, indexing and errors.
- Where to enter it: <https://search.google.com/search-console>, signed in with the Google account that should manage the site. A domain property is recommended (one entry for `linefm.de` including all subdomains). For that you need access to DNS. Use the URL prefix route further down only if you have no DNS access. You create the TXT record (a text record in DNS that shows Google the domain belongs to you) in Plesk ("Websites & Domains" > `linefm.de` > "DNS Settings" > "Add Record"), or at the host if the zone is kept there (step 4.1).
  1. In the property menu at the top left, choose "Add property", then "Website property" > "Domain property (example.com)".
  2. Enter only the root domain, without protocol, path and www: `linefm.de`, then continue.
  3. Method "Domain name provider", type "TXT": Search Console shows a text. Copy it.
  4. Create a new TXT record at the DNS provider: name empty or `@` (depending on the provider), value = the copied text, exactly as shown. Save.
  5. Go back to Search Console and click "Verify". If it does not work immediately, see below.
  6. Do not delete the TXT record afterwards, or the verification is lost. You can see it later in the property settings under "Details" next to "DNS TXT record".
  Alternative for the web version only: a URL prefix property `https://app.linefm.de/` with a meta tag (an invisible code in the page head):
  1. "Add property" > "URL prefix", enter `https://app.linefm.de/`, method "HTML tag".
  2. From the displayed tag, copy only the code in the `content` field (the long value between the quotation marks).
  3. Create the code as the GitHub variable `GSC_VERIFICATION` (route: step 1.3).
  4. The developer rebuilds the web app and rolls it out (step 1.5, point 4). The web build then inserts the meta tag `google-site-verification`, and removes it if there is no value.
  5. Only then click "Verify" in Search Console, otherwise Google does not find the tag.
  Submit the sitemap (for both routes):
  1. Open "Sitemaps" in the left menu.
  2. In the field "Add a new sitemap", enter the address `https://app.linefm.de/sitemap.xml` and click "Submit". The address must match the property. You need owner rights on the property.
- Where from: Search Console shows the TXT value or the tag code. The TXT value has the format `google-site-verification=<string>`. The string is unique per account, so always copy exactly the value shown. Sources: <https://support.google.com/webmasters/answer/9008080> and <https://support.google.com/webmasters/answer/7451001> (retrieved 27 Nov 2026).
- Check: You see that Search Console reports ownership as verified. The sitemap shows the status "Success" (in a German interface "Erfolgreich"). With a manual DNS record, verification can take up to three days.
- If it does not work:
  - "TXT record not found" (verification DNS TXT record was not found): wait up to three days, then click "Verify" again.
  - "Record does not match" (did not match): The name field must be empty or `@`. The text goes in the value field, exactly as shown.
  - Meta tag not found: Open the live start page in the browser, right-click > "View page source", and search for `google-site-verification` with Ctrl+F. The tag must be in the `<head>` and the code must be exactly the one displayed.
  - Sitemap "Could not fetch": Check whether `https://app.linefm.de/sitemap.xml` loads in the browser, whether `robots.txt` (a file that tells search engines what is off limits) blocks it, and whether the site still sets `noindex` (an instruction that asks Google not to include the page, step 3.1).
- [ ] done

### 10.2 GA4 and Tag Manager

- Who: Operator. The developer rebuilds the web app.
- What: Optional: audience measurement with Google Analytics 4 (GA4, Google's visitor statistics), either directly or through Google Tag Manager (GTM, a container in which tracking codes are managed). You enter the IDs as variables and configure GA4 in a privacy-friendly way. Recommendation: GA4 directly, without Tag Manager. If you do not have a GA4 account yet, create it first with step 10.3.
- Why: You see how many people use the web version and which areas they open. The app asks separately for "audience measurement with Google". The default is declined, and the app loads Google only after consent. The technology behind it (Consent Mode, security policy, transfer to the USA) is in appendix G, section 10.2. Your lawyer clarifies the legal assessment (appendix D, question 9).
- Where to enter it: GitHub variables (route: step 1.3) `GTM_ID` (form `GTM-XXXXXXX`) and/or `GA4_MEASUREMENT_ID` (form `G-XXXXXXXXXX`). One of the two is enough. Afterwards the developer must rebuild and roll out.
- Where from:
  1. GTM ID: <https://tagmanager.google.com> > open the container, tab "Workspace". The ID is shown there as a link of the form `GTM-XXXXX` (source: <https://support.google.com/tagmanager/answer/14842866>, retrieved 27 Nov 2026). Alternatively, "Install Tag Manager" in the card "Finish connecting your website" opens the dialog "Install Google Tag Manager", which shows the same ID (<https://support.google.com/tagmanager/answer/14847097>).
  2. Measurement ID: <https://analytics.google.com> > "Admin" (gear icon at the bottom left) > "Data collection and modification" > "Data streams" > tab "Web" > click the web data stream. The measurement ID (starts with `G-`) is in the first line of the stream details (source: <https://support.google.com/analytics/answer/12270356>, retrieved 27 Nov 2026).
  3. For this you need at least the Editor role at property level. If you created the account yourself, you have it. Otherwise an administrator grants it under Admin > "Account access management" (source: <https://support.google.com/analytics/answer/9539598>, retrieved 27 Nov 2026).
  4. If you cannot find the container ID, send the developer a screenshot of the container.
- Settings in GA4 (privacy defaults, all under the gear icon "Admin" at the bottom left):
  1. Set data retention to 2 months: "Admin" > "Data collection and modification" > "Data retention", choose 2 months there (the choices are 2 or 14 months) and save. According to Google it only affects explorations and funnels, not standard reports.
  2. Google signals off: "Data collection and modification" > "Data Collection", switch off "Enable Google signals data collection".
  3. Data sharing off: "Account details", and clear the four sharing checkboxes "Google products & services", "Modeling contributions & business insights", "Technical support" and "Recommendations for your business". This applies to the whole account.
  4. Accept the data processing terms (step 17.3): "Account details" > section "Data Processing Amendment" > "Review Amendment" > "Done", then "Done" again. According to Google, they are accepted automatically for new accounts. Then add contact details.
  5. Sources: <https://support.google.com/analytics/answer/7667196>, <https://support.google.com/analytics/answer/9445345>, <https://support.google.com/analytics/answer/1011397> (retrieved 26 Nov 2026).
- Privacy: The "Google Analytics" section in the privacy policy appears automatically when the values are set. The placeholder `{{GA4_AUFBEWAHRUNG}}` is then mandatory: Tell the developer the retention period you set in GA4 (for example "2 months"). They enter it in `legal_values.json` or `LEGAL_VALUES_JSON` (step 3.1). Agree this with your lawyer.
- Check:
  1. Open the web version in the browser, press F12 (developer tools), tab "Network", reload the page.
  2. Type `google` in the filter field of the Network tab: Before consent the list stays empty. After consent, `gtm.js` is loaded.
  3. In GA4, "Reports" > "Realtime" shows the visit.
- If it does not work:
  1. Settings not found or cannot be changed: You need the "Editor" role or higher on the account or property.
  2. Realtime shows nothing: Agree to audience measurement in the app, then reload and switch off ad blockers.
  3. `google` already appears in the Network tab before consent: Report it to the developer immediately. That would be a privacy defect.
  4. Data retention seems to have no effect: It only applies to explorations and funnels.
  5. For the developer: The consent default `denied` must be set before the Google tag (<https://developers.google.com/tag-platform/security/guides/consent>).
- [ ] done

### 10.3 Create a GA4 account, data stream and Tag Manager container

- Who: Operator.
- What: If you do not have them yet: create a GA4 account with a data stream and a Tag Manager container. You need a Google account for this (recommended: a company account, not a private one, with a second person as administrator). Terms: An account contains properties (measurement areas, here one for the web app). A property contains data streams (the individual data source, here the website).
  1. Set up GA4 (sources: <https://support.google.com/analytics/answer/9304153>, <https://support.google.com/analytics/answer/12270356>, retrieved 27 Nov 2026):
     - <https://analytics.google.com> > "Start Measuring" (or "Admin" > "Create" > "Account").
     - Enter the account name. Under the sharing options ("Data sharing settings"), clear the four checkboxes "Google products & services", "Modeling contributions & business insights", "Technical support" and "Recommendations for your business" (details in step 10.2, section "Settings in GA4").
     - "Next" > property name, time zone, currency > "Create".
     - Accept the terms and the data processing terms (step 17.3).
     - "Admin" > "Data streams" > "Add stream" > "Web" > address `https://app.linefm.de` and a name > "Create stream".
     - The measurement ID (`G-…`) is then in the first line of the stream details.
  2. Tag Manager (optional, only if you use the container instead of GA4 directly; sources: <https://support.google.com/tagmanager/answer/6103696>, retrieved 26 Nov 2026, and <https://support.google.com/tagmanager/answer/14842866>, retrieved 27 Nov 2026):
     - <https://tagmanager.google.com> > "Accounts" > "Create Account" > account name, country.
     - Container name `app.linefm.de`, type "Web" > "Create" > accept the terms.
     - The container ID is in the "Workspace" tab as a link of the form `GTM-XXXXX`.
     - The developer sets up which tags run in the container (GA4 configuration tag with the measurement ID, trigger only after consent).
     - In GTM you do not create tags of the type "Custom HTML" (your own program code in the container). The security policy blocks inline scripts.
- Why: Without an account and stream there is no measurement ID for step 10.2. You can choose between GA4 directly and Tag Manager. Direct is enough for audience measurement. The container is only needed if you plan further tags. Recommendation: GA4 directly (see step 10.2).
- Where to enter it: GitHub variables `GA4_MEASUREMENT_ID` or `GTM_ID` (step 10.2, route to create them: step 1.3).
- Where from: Google Analytics, Google Tag Manager.
- Check: Under "Data streams" in the "Web" tab you see the web stream, and its stream details show the measurement ID with `G-`. In Tag Manager, the ID with `GTM-` is shown at the top in the "Workspace" tab.
- If it does not work: You do not see "Create": You do not have an administrator role on the account. The account belongs to someone else: Use their account or create a new one. Realtime shows nothing: Step 10.2.
- [ ] done

---

## 11. Trust badges: Gridinsoft and Trustpilot

### 11.1 Gridinsoft

- Who: Operator.
- What: Optional, you only check: Gridinsoft is a provider that checks websites for security and reputation (gridinsoft.com). You look up how the domain is rated. We only embed a badge (a small seal for embedding on the page) if Gridinsoft offers one. If there is none, the step is done once you have checked.
- Why: Trust signal in the footer or trust area of the web app.
- Where to enter it: GitHub variable `TRUST_GRIDINSOFT_URL` (route: step 1.3), only if there really is an official badge. Otherwise do not create it, or leave it empty, and nothing appears.
- Where from: Checking tool without sign-in: <https://gridinsoft.com/website-reputation-checker>. Enter `app.linefm.de` and `linefm.de` one after the other, start the check and save each result as a screenshot (in your records for the release approval, with the confirmations from the release checklist). If the result looks wrong, you can request a free review through <https://portal.gridinsoft.com/register> (account required). After our review, the site does not offer a badge for website owners (<https://gridinsoft.com>, retrieved 26 Nov 2026). You can ask through "For Business" > "Integration & Licensing" (<https://gridinsoft.com/our-partners#contact-us>). Show only a result that is genuine and good.
- Check: The checking page shows a clean rating for the domain. If `TRUST_GRIDINSOFT_URL` is set, the link in the web app opens exactly this page.
- If it does not work:
  1. You find no badge to embed: Leave the variable empty, and the web app shows nothing.
  2. The site is rated wrongly: free review request through <https://portal.gridinsoft.com/register>.
  3. No badge visible although the variable is set: The web version has not been rebuilt, and the developer must rebuild.
  4. You do not show a bad result.
- [ ] done

### 11.2 Trustpilot

- Who: The operator creates the account, the developer embeds the badge.
- What: Create a free business account with Trustpilot (a review portal), claim the profile for the domain, and embed only the free widget (a small review box, called "TrustBox" at Trustpilot) or a link to the profile. No paid plan.
- Why: Public reviews as a trust signal.
- Where to enter it: File `config/trustpilot.yaml` in the repository (template `config/trustpilot.example.yaml`, description in [Configuration](configuration.md#trustpilot)). `profileUrl` is the address of the profile page, usually `https://de.trustpilot.com/review/<domain>`. Open your profile in the browser and copy the address from the address bar. For the widget, `businessUnitId` and `templateId` come from the generated TrustBox code. The README badges are set by `python3 tool/trustpilot_readme.py --write`.
- Where from: Procedure:
  1. Create a business account with a company email address: <https://business.trustpilot.com/signup>. It is a different account from a normal reviewer profile.
  2. Enter the domain `linefm.de` and claim the profile. Trustpilot requires proof that the domain belongs to you. Follow the on-screen instructions.
  3. Copy the profile address.
  4. If you want a widget, send the generated code to the developer, who embeds it. Widgets (TrustBox): <https://business.trustpilot.com/features/trustbox-widgets>. Choose the type there, configure it and generate the code.
  5. Rules for logo and badge: <https://corporate.trustpilot.com/legal/for-businesses/legal-brand-guidelines> (retrieved 26 Nov 2026). Without a suitable plan, the TrustScore (the star rating) may not be shown on your own site, and some widgets exist only in paid plans. So choose only a widget that is freely available in the free account. Otherwise show only a link to the profile.
  6. Trustpilot shows you the steps for claiming and domain verification on screen. You see which widgets are free in the free plan when you choose. Show only things that are genuine.
- Check: The profile is visible in the business area. The link or widget in the web app opens the profile.
- If it does not work: Trustpilot offers no suitable widget for the free account or refuses the stars: That is a plan matter, and we do not book a paid plan. Set only a text link to the profile. If no profile with reviews exists yet, you show nothing (file `config/trustpilot.yaml` is missing or `profileUrl` is empty).
- [ ] done

---

## 12. Signed releases and security scanners

### 12.1 Automatic signature (nothing to do)

- Who: Developer (nothing for you to do).
- What: Every release (published version) automatically gets a GitHub attestation (build provenance, proof of origin: the file comes from this repository) and a digital signature with cosign through Sigstore, without a key of your own ("keyless"). The signature sits next to each file as `*.sigstore.json`.
- Why: Users can check that a file is unchanged and comes from this repository.
- Where to enter it: nothing. It runs on its own.
- Where from: not applicable.
- Check: In the repository, open "Releases" on the right, then a release and inside it "Assets" (the file list). `*.sigstore.json` files are attached there. The verification commands are in [release-verification.md](release-verification.md).
- If it does not work: No `.sigstore.json` on the release: In the "Release" run, open the job "Pruefsummen, Attestierung und Signatur" (checksums, attestation and signature) and send the red line to the developer.
- [ ] confirmed by the developer

### 12.2 GPG signature (optional)

- Who: Developer. The repository owner creates the secret.
- What: An additional GPG signature of the checksums. GPG is a widely used signing method with two keys: a private one (secret, signs) and a public one (everyone uses it to verify the signature).
- Why: Anyone who uses GPG checks `SHA256SUMS.txt` against a public key.
- Where to enter it: GitHub secrets (route: step 1.3), which only the repository owner can create: `GPG_PRIVATE_KEY` (the private key as text, the first line says "PGP PRIVATE KEY BLOCK") and `GPG_PASSPHRASE` (the key's password).
- Where from: The developer generates the key with you (commands in appendix G, section 12.2). You set the passphrase together, and it goes into the password manager. You publish the public key, for example on keys.openpgp.org, and link it in the documentation. You back up the private key.
- Check: The summary of the release run says "GPG-Signatur (SHA256SUMS.txt.asc): aktiv" (GPG signature, active) and gives the fingerprint, and the file `SHA256SUMS.txt.asc` is attached to the release.
- If it does not work: The summary reports "GPG: übersprungen" (skipped): One of the two secrets is missing. Message "bad passphrase": `GPG_PASSPHRASE` does not match the key.
- [ ] done

### 12.3 Scorecard token and code scanning (optional)

- Who: Repository owner.
- What: Two optional settings. `SCORECARD_TOKEN` is an access code (fine-grained token) that may only read. The workflow `scorecard.yml` (OpenSSF Scorecard, an automatic security check of the repository with a badge in the README) uses it. Setting the variable `CODE_SCANNING_ENABLED` to `true` uploads the results of CodeQL (an automatic code security check) in a private repository as well. The repository is public, where code scanning runs anyway, so the variable is not needed today.
- Why: Without the token, individual Scorecard checks (for example branch protection) score lower. In a public repository, code scanning runs anyway.
- Where to enter it: Secret `SCORECARD_TOKEN` and variable `CODE_SCANNING_ENABLED` (route to create them: step 1.3). You create the variable `CODE_SCANNING_ENABLED` only if the repository becomes private again (value `true`, with GitHub Code Security). Today it does not apply.
- Where from: Tim Hauke creates the token as repository owner (a collaborator probably cannot). The click path for him is in appendix G, section 12.3.
- Check: The Scorecard run is green and the badge in the README shows a value. After the first run, note the number in appendix D under "Values to record".
- If it does not work: Run is red with "Bad credentials": The token has expired. Tokens expire after one year at the latest, and GitHub warns you beforehand by email. Create a new token (route in appendix G) and overwrite the secret. If the repository does not appear under "Repository access", you are not the owner: Tim Hauke must create the token.
- Token for security findings: There is no `SECURITY_ALERTS_TOKEN`, and you set nothing up. So `security-alerts.yml` normally reconciles only code scanning. The operator checks Dependabot and secret scanning alerts in the repository's "Security" tab (see SECURITY.md). Dependabot alerts are warnings about libraries with known vulnerabilities. Secret scanning alerts report a secret that has ended up in the code.
- [ ] set up
- [ ] done regularly (renew the Scorecard token after one year at the latest, list in step 20.7)

### 12.4 PageSpeed key (optional)

- Who: The operator enters it themselves, the developer only gives the name.
- What: A Google API key for the PageSpeed measurement of the web version.
- Why: With a key, Google measures the load time from outside. Without a key, the "Pages" workflow measures on the GitHub runner, which is enough for operation.
- Where to enter it: Secret `PAGESPEED_API_KEY` (route: step 1.3).
- Where from: You need a Google account (company account, step 10.3). Instructions from Google: <https://developers.google.com/speed/docs/insights/v5/get-started>, "Get a Key" there.
  1. In the Google Cloud project, enable the "PageSpeed Insights API": <https://console.cloud.google.com/apis/library> ("APIs & Services" > "Library"), search for the API, "Enable". If there is no project yet, create a new one through the project selector at the top.
  2. <https://console.cloud.google.com/apis/credentials> > "Create credentials" > "API key".
  3. The console asks for a restriction: click the key name > section "API restrictions" > "Restrict key" > choose "PageSpeed Insights API" > "Save".
  4. The key appears in the dialog "API key created". Copy it into the password manager immediately.
  5. Create it in GitHub as the secret `PAGESPEED_API_KEY`.
  Source: <https://docs.cloud.google.com/docs/authentication/api-keys> (retrieved 26 Nov 2026).
- Check: The next "Pages" run is green and its summary names PageSpeed as the measurement source.
- If it does not work: The PageSpeed Insights API is missing from the list under "API restrictions": It is not yet enabled in the project, so enable it first. Message "API key not valid": Copy the key from the console again, without spaces. Message "API not enabled": Enable the API in the project.
- [ ] done

### 12.5 NVD key (optional)

- Who: The operator enters it themselves, the developer only gives the name.
- What: A free key for the US vulnerability database NVD.
- Why: The "DAST" workflow (a weekly automatic security test) uses it to check the libraries in use for known vulnerabilities (OWASP dependency-check). Without a key, this part is skipped.
- Where to enter it: Secret `NVD_API_KEY` (route: step 1.3).
- Where from:
  1. Open <https://nvd.nist.gov/developers/request-an-api-key>.
  2. Enter organisation, email address and type of organisation, accept the terms of use, submit.
  3. NVD sends you an email with a link. The link is valid for 7 days and can be used only once. Open it in the browser.
  4. Put the displayed key into the password manager immediately.
  5. Create it in GitHub as the secret `NVD_API_KEY`.
  The steps may change. If in doubt, follow the instructions on the NVD site.
- Check: In the repository, tab "Actions" > "DAST" on the left > "Run workflow" on the right > green button "Run workflow". The dependency-check job runs through instead of being skipped.
- If it does not work: The link in the email is valid for seven days and works only once. If it has expired or you did not save the key, request a new one (a lost key cannot be retrieved). If you request again with the same email address, the old key becomes invalid as soon as you open the new link. Run is red with HTTP 403: The key was pasted wrongly.
- [ ] done

### 12.6 SonarCloud, Snyk and best practices badge

- Who: The repository owner creates the accounts for SonarCloud and Snyk. The workflows are in the repository. There is nothing for you to do here as operator.
- SonarCloud and Snyk (two online services that automatically check the code for bugs and security vulnerabilities): Both are included, each on the free plan. The workflows are in the repository (`.github/workflows/sonar.yml` and `snyk.yml`, plus `sonar-project.properties`).
  - They run on every change proposal, on every change to `main` and once a week.
  - As long as the relevant secret is missing, the workflow skips the check and only writes "skipped" in the summary. That is not an error.
  - Change proposals from forks never get secrets and are therefore always skipped.
  - The accounts do not exist yet, so the workflows have not yet run against the real services.
  - The repository owner sets up both accounts (token, organisation, project key) once. Details in appendix G, section 12.6.
  - A finding in either workflow turns it red.
  - Semgrep, CodeQL, Trivy, OSV, gitleaks and zizmor keep running without an account.
- OpenSSF Best Practices (bestpractices.dev): The badge on bestpractices.dev is a seal for good development practice. Even the lowest level requires a free licence (FLOSS, free and open-source software): The criterion `floss_license` reads "The software produced by the project MUST be released as FLOSS" (<https://www.bestpractices.dev/en/criteria/0>, retrieved 27 Nov 2026). LINEFM Radio is proprietary (not freely licensed), so the badge cannot be reached. No account needed.
- Check: In the repository, in the "Actions" tab (the list of workflows on the left), "Semgrep", "CodeQL" and "Supply Chain" are green. Once the secrets `SONAR_TOKEN` and `SNYK_TOKEN` are set, "SonarCloud" and "Snyk" really run and are green. Before that they also show green, with the note "skipped" in the run summary.
- If it does not work: One of the three is red: The developer takes care of it.
- [ ] confirmed by the developer

---

## 13. Privacy information per store

The information must match the privacy policy. If in doubt, have a lawyer check it.

### 13.1 Google Play: Data safety

- Who: The operator enters the answers, the developer supplies them.
- What: Answer the "Data safety" form in the Play Console: What data does the app collect, and what does it share? "Telemetry" here means the statistics and crash reports from section 9.
- Why: Google shows the answers on the store page. Wrong information can lead to rejection.
- Where to enter it: Play Console (<https://play.google.com/console>).
  1. Open your app > "Monitor and improve" > "Policy and programs" > "App content" > "Data safety" > "Start". Menu names change. If in doubt, type "App content" in the search.
  2. Open the section "Data collection and security".
  3. Select the data types from the answer table (see Check), and for each type state the purpose and how it is handled.
  4. Check the preview and click "Submit" (source: <https://support.google.com/googleplay/android-developer/answer/10787469>, retrieved 26 Nov 2026).
  5. Changes appear in the store up to 7 days later.
- Where from: The answers depend on your configuration:
  1. No telemetry used: The app itself collects no data (for Cast see point 2, which always applies). Favourites, history and settings stay on the device.
  2. Always take Cast into account. Cast is the transmission of the app to Chromecast devices (TVs, speakers).
     - According to Google, the Cast SDK (Google's program library for it) in Google Play services sends usage data. The app starts it only when you tap the Cast button, but on Android the plugin can already initialise it when the app is closed (see [development.md](development.md), section Google Cast).
     - The Google documentation does not say whether Google counts transfers to the Cast SDK as "shared" (according to Google, transfers to service providers do not count as sharing). The developer gives you the final value with the link to the Google documentation of the Cast SDK.
     - What you enter for now: "App activity" and "Device or other IDs" with the purpose "App functionality", as collected and not shared, even without your own telemetry.
     - Until then, save the form only as a draft (do not submit). It is submitted only when the developer has supplied the value and the lawyer has confirmed it.
  3. Umami, Sentry (also in the GlitchTip variant) or Firebase active: State usage data (app activity) and crash data, encryption in transit "yes", deletion on request according to your actual procedure.
  4. Google Analytics (web only): concerns the web version, not the app.
- Check:
  1. The answers match sections 7 and 11 of the privacy policy. Deletion and retention period as in step 17.13.
  2. Suggested answers (details in [STORE-PRIVACY-DISCLOSURES.md](../STORE-PRIVACY-DISCLOSURES.md), section 3, derived from [RECORDS-OF-PROCESSING.md](../RECORDS-OF-PROCESSING.md)): Without telemetry (case A from step 1.6), the answer is "No data collected or shared". With telemetry (case B):

     | Question | Answer | Open |
     |---|---|---|
     | Data collected or shared? | Yes | |
     | Encrypted in transit? | Yes (everything runs over HTTPS) | The developer checks the Cast device on the local network |
     | Deletion can be requested? | Suggested: No (no account, no identifier) | Lawyer |
     | App activity, app interactions | collected, not shared, optional, purpose analytics | |
     | App info, crash logs | collected, not shared, optional, purpose analytics | |
     | App info, diagnostics | No | |
     | Device or other IDs | No in the standard build, yes with Firebase active | |
     | Sharing | No (service providers acting on your behalf) | Lawyer |
     | Advertising ID, advertising | No | |
     | Google Cast (Android) | provisional: "App activity" and "Device or other IDs", purpose "App functionality" | The developer supplies the final value, the lawyer confirms. Until then save only as a draft, do not submit |

  3. The "Open" column names who still has to clarify the answer. The form is submitted only when nothing is open there.
  4. Mark optional collection (after consent) as optional, but only if all users can decline without losing the core function.
  5. Answer "yes" for encryption in transit only if all transmitted data really is encrypted.
  6. Answer "yes" for deletion, including automatic deletion within 90 days. This applies only if you really set up automatic deletion in step 17.13. Otherwise the answer stays "No" in the answer table.
  7. If in doubt, do not state data that stays only on the device. You are responsible for what Sentry, Firebase and the Cast SDK collect as you are for your own code.
- If it does not work:
  1. Google rejects it because of contradictory information: Compare the answers with the privacy policy and ask the developer which data the services really send.
  2. The form cannot be submitted: Answer all mandatory questions.
  3. Changes do not appear: wait up to 7 days. If Managed Publishing is active (you approve changes yourself first), check whether a change is still waiting for approval (review status: step 6.5).
- For follow-up questions only: store rules [G-12](../STORE-POLICIES.de.md#g-12), [G-13](../STORE-POLICIES.de.md#g-13), [G-45](../STORE-POLICIES.de.md#g-45), [G-46](../STORE-POLICIES.de.md#g-46)
- [ ] done

### 13.2 Microsoft Store

- Who: The operator enters it, the developer supplies the answers.
- What: In the Microsoft Store submission form (Partner Center), state the privacy URL (address of the privacy policy) and the age rating.
- Why: Mandatory fields in Partner Center.
- Where to enter it: Partner Center (<https://partner.microsoft.com/dashboard>), your app > Submission > Properties and age rating. In the "Privacy policy" section, you first state whether the app accesses, collects or transmits personal data (answer truthfully, taking telemetry and Cast into account). The Microsoft documentation names no separate data questionnaire like Google's (as of 26 Nov 2026). If the form does have one, answer it as in step 13.1.
- Where from: As the privacy URL you enter `https://app.linefm.de/privacy/`. The same address applies to all stores and is given in full at the top of section 3 (Google Play: step 6.5, Microsoft: step 7.4, Linux: step 13.3).
- Check: You open the privacy URL in the browser and the privacy policy loads. The submission has no open mandatory fields.
- If it does not work: A mandatory field is unclear: Read the help links next to the field. If in doubt, ask the developer.
- [ ] done

### 13.3 Flathub and Snap Store

- Who: Developer (metainfo). The operator clicks in the Snap dashboard (the Snap Store's management page, step 8.2).
- What: Flathub and Snap Store are the app stores for Linux. Flathub needs the age rating (OARS, a questionnaire format for age ratings) in the metainfo (the app's description file). For the Snap Store, check whether a privacy link is required in the listing.
- Why: Mandatory information for the Linux stores.
- Where to enter it: Metainfo `linux/de.linefm.app.metainfo.xml`, Snap listing in the dashboard.
- Where from: As in step 8.1. The instructions there name no data questionnaire like Google's (as of 26 Nov 2026). You can see in the dashboard whether the Snap Store has a privacy field (step 8.2).
- Check: The metainfo passes the Flathub build check. This build runs only at submission (step 8.1). Beforehand the developer checks the file locally (appendix G, section 13.3). You enter the result of the submission in step 8.1.
- If it does not work: The Flathub build fails on the metainfo: Send the error message to the developer, who corrects the file.
- For follow-up questions only: store rules [D-04](../STORE-POLICIES.de.md#d-04), [F-10](../STORE-POLICIES.de.md#f-10), [S-08](../STORE-POLICIES.de.md#s-08)
- [ ] done

### 13.4 Apple App Privacy (later)

- Who: The operator in the later Apple round, the developer supplies the answers.
- What: "App Privacy" (privacy nutrition label) in App Store Connect (Apple's management page for apps): a privacy overview that is shown in the store.
- Why: Apple requires it before submission.
- Where to enter it: App Store Connect > "App Privacy". Only with step 15.
- Where from: The same facts as for Google. You do not state advertising data in the privacy labels. If in doubt, read Apple's questionnaire on site.
- Check: The status is "Published".
- If it does not work: Clarify later with step 15.
- For follow-up questions only: store rules [A-12](../STORE-POLICIES.de.md#a-12), [A-13](../STORE-POLICIES.de.md#a-13), [A-14](../STORE-POLICIES.de.md#a-14), [A-15](../STORE-POLICIES.de.md#a-15)
- [ ] done

---

## 14. Images and screenshots

### 14.1 Screenshots for the stores

- Who: The developer supplies the images as files (download link or email). The operator uploads them in the consoles.
- What: Screenshots for phone, tablet and desktop. Recommended: stations, player, history, favourites, alarm, dark and light.
- Why: Mandatory in the stores.
- Where to enter it: In the stores' consoles. Dimensions (you upload the images in the respective console at the store listing, sections 6 to 8):
  - Google Play: 2 to 8 phone screenshots, 16:9 to 9:16 (the long side at most 1.78 times the short side, which also meets the 2.3 figure from step 6.7), edges 320 to 3840 px. Feature graphic 1024 x 500. For tablets, 7-inch and 10-inch are each recommended.
  - Microsoft Store: at least 1, 4 or more recommended, 1366 x 768 or larger.
  - Flathub: at least 1, reachable by URL.
  - All images and who supplies them:

    | Asset | Store | Dimensions and format | Who |
    |---|---|---|---|
    | App icon | Google Play | 512 x 512, 32-bit PNG with alpha (transparency), at most 1024 KB | Developer from the logo, you approve |
    | Feature graphic (cover image of the store page) | Google Play | 1024 x 500, JPEG or 24-bit PNG without alpha (transparency), with alt text (image description, step 14.2) | Developer, you approve |
    | Phone screenshots | Google Play | 2 to 8, 320 to 3840 px | Developer |
    | Store logo | Microsoft | 300 x 300 (dimension from step 7.4) | Developer from the logo |
    | Screenshots | Microsoft | at least 1, from 1366 x 768 | Developer |
    | Screenshots, icon | Flathub | reachable by URL, icon in the metainfo | Developer |
    | Icon, screenshots | Snap Store | The dashboard shows the dimensions | Developer |
    | Preview image for social networks | Web | Step 14.3 | Developer, you approve |

    Your contribution: give the developer the original LineFM Studios logo as a vector file (SVG) or a PNG of at least 1024 x 1024, and approve all drafts.
- Where from: The developer produces them on real devices or emulators (programs that simulate a phone on the computer). You approve them: Reply to the developer by email, per image or all at once, with "approved" and the date, or say what should change. They show the real app without invented data and without third-party covers in large view.
- Check: All mandatory sizes are uploaded.
- If it does not work: The store rejects an image: Compare dimensions and file format (PNG or JPEG) with the list above.
- For follow-up questions only: store rules [G-06](../STORE-POLICIES.de.md#g-06), [A-03](../STORE-POLICIES.de.md#a-03), [F-10](../STORE-POLICIES.de.md#f-10)
- [ ] done

### 14.2 Alt texts

- Who: The operator writes the texts and emails them to the developer, who enters them on the web page. In the consoles the operator enters them themselves.
- What: Alt texts: short image descriptions that screen readers (reading programs for blind people) read aloud instead of the image. For all images.
- Why: Accessibility.
- Where to enter it: With the images in the consoles (where the form offers a field for description or alternative text) and on the web page. One text per image.
- Where from: You write them briefly and factually, one sentence per image. Email them to the developer with the image name if they are meant for the web page. For bilingual store listings, you write them in German and English.
- Check: No image without a description.
- If it does not work: Unsure what belongs in it: One sentence that describes what you see, for example "Player with the station LINEFM and a track playing" or "Station list with logos and search field". No "picture of" and no promotional language.
- [ ] done

### 14.3 Preview image for social networks

- Who: The operator approves, the developer supplies the image.
- What: Approve the image that appears when someone shares a link to `app.linefm.de` (Open Graph image: the preview image that messengers and social networks show next to the link).
- Why: It is the first thing many people see of the web app.
- Where to enter it: Approval in writing to the developer, for example by email "preview image approved" with the date. The images are in the repository under `web/social/` (per page and language, overview in [Web page preview images](../de/web-images.md)), and the start page image is online at `https://app.linefm.de/social/og-start-de.png`.
- Where from: The developer shows you the image.
- Check: Paste a link to `https://app.linefm.de/` into a messenger: The preview shows the approved image.
- If it does not work: An old preview appears: Messengers cache previews. Wait a few hours or test with another service.
- [ ] done

---

## 15. Apple (later, Apple round)

Later (Apple round): This whole section is deliberately not part of the first release. You do not have to work through it now, and the checkboxes stay open. The roles are given in each step under "Who".

iOS, macOS, CarPlay (the app on Apple's in-car display) and AirPlay (transmission to Apple speakers and TVs) are prepared in the code. Apple (iOS and Mac App Store) comes later in a joint round for iOS and Mac. For this round, all steps of this section apply, plus the Apple parts of 13.4 (App Privacy), 17.5 (DSA trader status), 18.2 and 18.3 (account, agreements, taxes), 19.3 (certificates), 20.1 (support URL) and the deadline calendar 20.5. Rules: [STORE-POLICIES.de.md, Apple](../STORE-POLICIES.de.md#apple-app-store).

### 15.0 Preconditions for the Apple round (later)

- Who: Operator.
- What: Before the Apple round starts, these points must be in place:
  1. The D-U-N-S number (a free company ID number that Apple requires) is available (step 18.1).
  2. A website and email on your own domain exist (Apple requires both for organisations).
  3. `support@linefm.de` and `/support/` are reachable (step 20.1).
  4. The 13+ age questionnaire is answered.
  5. Screenshots for iPhone, iPad and Mac are available (section 14).
  6. Review notes referring to the laut.fm agreement (step 17.7) are available.
  7. The developer takes care of two technical points: the Mac sandbox export through the Save dialog, and the alarm with AlarmKit from iOS 26 including a note on the notification fallback in the app and store text. Details in appendix G, section 15.0.
- Why: Without these points, Apple rejects the app or the registration stalls.
- Where to enter it: App Store Connect, developer portal.
- Where from: the steps named.
- Check: All sub-points are ticked off. Only then is `APPLE_PUBLISHING_ENABLED` set (step 15.6).
- If it does not work: A point on the list is missing: The Apple round stays off and `APPLE_PUBLISHING_ENABLED` is not set. The pipeline `store-apple.yml` then does not run. That is intended and not an error. The reference in the list shows which point is missing, so read it there.
- For follow-up questions only: store rules [A-01](../STORE-POLICIES.de.md#a-01), [A-17](../STORE-POLICIES.de.md#a-17), [A-20](../STORE-POLICIES.de.md#a-20), [A-22](../STORE-POLICIES.de.md#a-22), [A-23](../STORE-POLICIES.de.md#a-23), [A-34](../STORE-POLICIES.de.md#a-34)
- [ ] done

### 15.1 Account and team ID

- Who: Operator.
- What: Join the Apple Developer Program (99 US dollars per year, a D-U-N-S number is required for a company). Note the team ID (a 10-character identifier of your Apple team).
- Why: Basis for everything else.
- Where to enter it: Secret `APPLE_TEAM_ID`. The name also appears as `{{APPLE_TEAM_ID}}` in `packaging/ios/ExportOptions-*.plist.template` and in `web/.well-known/apple-app-site-association`. The script and the web postbuild insert it from the secret.
- Where from: <https://developer.apple.com/programs/enroll/>. After you sign in, the team ID is under <https://developer.apple.com/account> > "Membership details", 10 characters. Source: <https://developer.apple.com/help/glossary/team-id> (retrieved 26 Nov 2026). Delays come from missing two-factor authentication, aliases instead of a real name, a company email outside your own domain, a website that is not public or does not fit, and trade names instead of the exact legal entity name. Apple does not state how long approval takes.
- Check: The ID is 10 characters long and stored in the secret.
- If it does not work:
  1. Apple asks for a D-U-N-S number: It is free (step 18.1).
  2. Empty under "Membership details": Contact Apple Developer Support.
  3. Approval does not come: Check two-factor authentication, real name, company email on your own domain, public website and exact company name.
- For follow-up questions only: store rules [A-24](../STORE-POLICIES.de.md#a-24), [A-26](../STORE-POLICIES.de.md#a-26)
- [ ] done

### 15.2 App ID and App Store Connect

- Who: Operator, the developer assists.
- What: Register the bundle ID `de.linefm.app` (the app's unique name at Apple) under Certificates, Identifiers & Profiles (the Background Modes capability Audio allows music in the background, later CarPlay). Create the app in App Store Connect (name "LINEFM Radio", language German).
- Why: Without an app record there is no upload.
- Where to enter it: <https://developer.apple.com/account/resources> > "Identifiers" > Plus > "App IDs" > Continue > type "App" > description, "Explicit" App ID, bundle ID `de.linefm.app`, choose capabilities > Continue > Register (<https://developer.apple.com/help/account/identifiers/register-an-app-id/>, retrieved 26 Nov 2026). Only the Account Holder or an Admin can do this. A capability that you tick in the portal is used only once the developer adds it in the Xcode target (Background Modes Audio). Create the app in App Store Connect ("New App", look at the mandatory fields on site).
- Where from: your own input.
- Check: The app appears in App Store Connect.
- If it does not work:
  1. Bundle ID already taken: Clarify with the developer. It then belongs to a different team.
  2. The capability checkbox is grey or missing: Check whether you are the Account Holder or an Admin and whether the feature is available for the platform.
  3. An upload needs an app with an explicit App ID.
- [ ] done

### 15.3 API key

- Who: The operator (Account Holder) creates the key and enters the secrets themselves, the developer gives the names.
- What: Create an API key for App Store Connect. First the Account Holder must click "Request Access" under "Users and Access" > "Integrations" and agree to the terms, and Apple reviews the request. Then "Users and Access" > "Integrations" > "App Store Connect API" > "Team Keys" > "Generate API Key" (or Plus), give it a name, choose a role under "Access", "Generate". Choose a team key, not an individual key. Source: <https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api/> (retrieved 26 Nov 2026). The developer clarifies beforehand which role the upload needs.
- Why: With this access key, the pipeline may upload apps without knowing your Apple password.
- Where to enter it: Secrets `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_API_KEY_ISSUER_ID`, `APP_STORE_CONNECT_API_KEY_P8` (content of the `.p8` file, a text file with the secret key, as text, not Base64). Route to create them: step 1.3.
- Where from: App Store Connect. The key ID is in the key table, the issuer ID at the top of the Integrations page. Name and role cannot be changed after creation: revoke the key and create a new one. Team keys apply to all apps.
- Check: All three are in the secret list.
- If it does not work: No "Generate API Key" button: The Account Holder has not yet requested API access, or you are not an Admin. The `.p8` file can be downloaded only once. If it is lost: revoke the key and create a new one.
- [ ] done

### 15.4 Certificates and profiles

- Who: Developer with a Mac. The operator grants access.
- What: Requirement: a Mac (for Keychain and the certificate request). If you do not have one, the developer does this step on their machine. Export "Apple Distribution" (iOS and Mac) and "Mac Installer Distribution" (Mac App Store only) as `.p12`. One App Store profile each for `de.linefm.app` and `de.linefm.app.widget` (iOS) and for `de.linefm.app` (macOS). For the signed DMG outside the store, also a "Developer ID Application" certificate.
- Why: Apple signs and checks every app. A certificate is a digital ID with which Apple recognises that the app comes from you. A profile (provisioning profile) links app, certificate and account. A `.p12` file bundles the certificate and the private key.
- Where to enter it: Secrets `APPLE_DISTRIBUTION_CERT_P12_BASE64`, `APPLE_DISTRIBUTION_CERT_PASSWORD`, `APPLE_MAC_INSTALLER_CERT_P12_BASE64`, `APPLE_MAC_INSTALLER_CERT_PASSWORD`, `APPLE_IOS_PROVISIONING_PROFILES_BASE64` (one line of Base64 per profile), `APPLE_MACOS_PROVISIONING_PROFILE_BASE64`, `APPLE_DEVELOPER_ID_CERT_P12_BASE64`, `APPLE_DEVELOPER_ID_CERT_PASSWORD`.
- Where from: Apple developer portal and Keychain (macOS). Only the Account Holder or an Admin.
  1. Create a certificate signing request (CSR): In Keychain Access, "Certificate Assistant" > "Request a Certificate From a Certificate Authority".
  2. In the portal, under "Certificates, Identifiers & Profiles", choose Plus, choose the type, upload the CSR, download and install the certificate (<https://developer.apple.com/help/account/certificates/certificates-overview/>).
  3. Create profiles: "Profiles" > Plus > under Distribution "App Store Connect" (iOS) or "Mac App Store Connect" (macOS) > Continue > App ID > certificate > name > Generate > Download (<https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/>, retrieved 26 Nov 2026).
  4. Only one distribution certificate per type is allowed per team.
  5. The developer clarifies beforehand the `.p12` export from Keychain, the validity period, the App ID `de.linefm.app.widget` and whether a "Developer ID Installer" is needed for a DMG. The pipeline `store-apple.yml` does not use fastlane. Details in [secrets.md](secrets.md).
- Check: All secrets are in the list.
- If it does not work:
  1. Run is red with "No signing certificate": The wrong certificate was exported or the password is wrong. Repeat the export from Keychain.
  2. The portal reports that a certificate of this type already exists: Export the existing one, including its private key, on the machine where it was created. Without the private key, the certificate must be revoked and created again.
  3. If a distribution certificate expires or is revoked, no new builds can be uploaded.
- For follow-up questions only: store rules [D-10](../STORE-POLICIES.de.md#d-10)
- [ ] done

### 15.5 Provisioning profile names for the export

- Who: Developer.
- What: The placeholders `{{PROVISIONING_PROFILE_APPSTORE_NAME}}` and `{{PROVISIONING_PROFILE_ADHOC_NAME}}` in `packaging/ios/ExportOptions-appstore.plist.template` and `ExportOptions-adhoc.plist.template`.
- Why: Xcode needs the profile name for the export.
- Where to enter it: The developer fills them in at the start of the Apple round, see appendix G, section 15.5. You only supply the profile name.
- Where from: Developer portal (the pipeline does not use fastlane, the profiles come from step 15.4).
- Check: The export runs without the error "No profile found".
- If it does not work: "No profile found": The profile name is misspelled. Copy it exactly from the developer portal.
- [ ] confirmed by the developer

### 15.6 Switch, CarPlay, links, review

- Who: The operator approves, the developer switches over.
- What: Three things:
  1. Set the variable `APPLE_PUBLISHING_ENABLED` to `true` only when everything is in place.
  2. Request the CarPlay audio entitlement: form in the developer portal, "CarPlay App Entitlement Request", category Audio.
  3. Check the AASA file. It tells Apple that links to `app.linefm.de` may open directly in the iOS app (Universal Links).
- Why: As long as the switch is not `true`, `store-apple.yml` and the signing steps in `build.yml` do not run. Apple reviews CarPlay by hand, which takes weeks. Without approval, the app shows no CarPlay.
- Where to enter it: Variable `APPLE_PUBLISHING_ENABLED`. The AASA template is in `web/.well-known/apple-app-site-association`, and the "Associated Domains" capability (`applinks:app.linefm.de`) is in `Runner.entitlements`.
- Where from: Apple developer portal.
- Check: You open `https://app.linefm.de/.well-known/apple-app-site-association` in the browser: Plain text appears and the address stays the same (no file extension, no redirect). The developer checks the file type `application/json` (appendix G, section 19.9).
- macOS without an Apple account (how it is currently shipped):
  1. The DMG (the installation file for the Mac) on GitHub Releases is neither signed nor notarised by Apple. Notarisation is Apple's stamp of approval for programs outside the store.
  2. On first start, Gatekeeper (the macOS protection against unknown software) blocks the app. Users open it like this: drag the app into "Applications", start it once and close the warning, then "System Settings" > "Privacy & Security" > under "Security" click "Open Anyway" and confirm with password or Touch ID. From macOS 15, right-click > "Open" no longer works.
  3. The detailed instructions come with the DMG ([packaging/macos/README.txt](../../packaging/macos/README.txt)). Also put them next to the downloads on the release page (<https://github.com/VectoDE/linefm-radio-app/releases>).
  4. Signing and notarisation come with the Apple round.
- Review risk: Apple rejects pure website wrappers (guidelines 4.2 and 4.3). The app brings favourites, history, sleep timer, alarm, lock screen controls and CarPlay as added value.
- If it does not work: The file is served with a redirect or the wrong type: Check the hosting configuration (hosting-overview.md).
- For follow-up questions only: store rules [A-07](../STORE-POLICIES.de.md#a-07), [A-21](../STORE-POLICIES.de.md#a-21), [A-29](../STORE-POLICIES.de.md#a-29), [A-33](../STORE-POLICIES.de.md#a-33)
- [ ] done

---

## 16. Acceptance

### 16.1 Check of everything

- Who: Operator. The developer helps with red points.
- What: Work through the whole [release checklist](release-checklist.md). The release build with `--strict` (strict mode: the build aborts as soon as a mandatory placeholder is open) must run through. The developer starts the build, and you see the result in the "Actions" tab of the repository (step 1.5).
- Why: With no open placeholders and with confirmed contracts, you may publish.
- Where to enter it: In the release checklist, part D (not appendix D of this guide), you enter the date and name. Then you write Tim Hauke "release approved" with the date. Only this message counts as approval.
- Where from: not applicable.
- Check: All points above are ticked off or deliberately justified as "open".
- If it does not work: The release build aborts with `--strict`: The message names the open placeholder, go back to step 3.1.
- [ ] done

### 16.2 Automatic cross-check of this list

- Who: Developer (runs automatically).
- What: This is an automatic test, and you do not have to do anything. The test `test/tool/setup_complete_test.dart` checks on every run that every placeholder, secret and variable from the repository is named in this file in backticks. If a name is missing, the test fails. Whoever creates a new placeholder or secret adds appendices A and B in the same change.
- Why: The list stays complete.
- Where to enter it: nothing.
- Where from: not applicable.
- Check: The test runs green, and the developer reports the result.
- If it does not work: The developer sorts this out.
- [ ] confirmed by the developer

### 16.3 When something is stuck

- Who: Operator.
- What: Ask in the repository.
  1. On the repository's start page, open the "Issues" tab (the tickets, second from the left, right next to "Code") and click the green "New issue" button (new ticket), or go to "Discussions" (<https://github.com/VectoDE/linefm-radio-app/discussions>, button "New discussion").
  2. The repository is public, so do not write any confidential information there.
  3. Describe which step you are on and what you see.
  4. For error messages from stores: copy the message, attach a screenshot, no passwords.
- Why: The developer can only help if they know the step and the message.
- Where to enter it: Tickets or discussions in the repository.
- Where from: not applicable.
- Check: You have sent the message and get an answer.
- If it does not work: You cannot reach the repository: Email the developer. Allow time for the reviews: Google Play a few days, CarPlay request weeks, Flathub depending on the maintainers.
- [ ] done

### 16.4 Check a trial release

- Who: The developer runs the commands, the operator downloads the file (instructions: `RELEASE-VERIFICATION.md`).
- What: Download a finished pre-release version and check that it is genuine and complete.
- Why: This shows you before the launch that signatures and checksums work.
- Where to enter it: nothing. Open <https://github.com/VectoDE/linefm-radio-app/releases>. Take the top version marked "Pre-release" and click its title.
- Where from: not applicable.
- Check:
  1. You see: Further down, expand "Assets". Files for Android (`.apk`), Windows (`.exe`), Linux and macOS are there, plus `SHA256SUMS.txt` and one `.sigstore.json` per file.
  2. Download a file and compare the checksum (a checksum is a digital fingerprint of the file, and it changes with every modification). Windows: open the Start menu, type "PowerShell", press Enter. Run `Get-FileHash "$HOME\Downloads\dateiname"` there (replace "dateiname" with the real name including the extension). Compare the long value under "Hash" with the line for this file in `SHA256SUMS.txt`. Upper and lower case do not matter.
  3. The developer does the provenance check (appendix G, section 16.4). All commands are in [release-verification.md](release-verification.md).
  4. Install and start the app as described in [build-and-run.md](build-and-run.md).
- If it does not work: The checksum differs: Do not open the file, download it again and compare again. If it still differs, inform the developer immediately. A platform is missing under "Assets": Open the "Release" run of this version and send the summary to the developer.
- [ ] done

### 16.5 Check the language switch

- Who: Operator.
- What: The app is available in German and English. Check that the switch works.
- Why: Some listeners use the app in English. The store texts also exist in both languages.
- Where to enter it: nothing. In the app: open "Einstellungen" (Settings), section "Sprache" (Language). The choices are "Systemsprache" (system language), "Deutsch" and "English".
- Where from: not applicable.
- Check: Choose "English": All texts switch to English immediately, without a restart. "Systemsprache" follows the device language. If the device is set to neither German nor English, English appears.
- If it does not work: A text stays in the wrong language: Take a screenshot, note where the text is, and send it to the developer.
- [ ] done

### 16.6 Device tests before store approval

- Who: The developer runs the tests, the operator provides devices and confirms the reports (an email "report read, fine" is enough).
- What: These checks only work with real devices. You do not have to do them yourself, but a result must exist for each one before approval. You provide the devices together (your Android phone, Chromecast, car). Briefly explained:
  1. NVDA, TalkBack and VoiceOver are screen readers (reading programs for blind people) for Windows, Android and iPhone respectively.
  2. Android Auto shows apps on the car display.
  3. Chromecast sends sound to a TV or speaker.
  4. Autoplay means playback starts by itself.
  5. The tray is the icon in the notification area of the taskbar.
  6. You set "system font 200 %" in the device settings under display or font size.
- Why: Only real devices show whether the app runs as it should before store approval.
- Where to enter it: nothing, the reports are with the developer.
- Where from: Reports from the developer.

| Check | Device | How you see that it works |
|---|---|---|
| Operation with the keyboard only and with the NVDA screen reader | Windows PC, Chrome, Firefox; Safari on Mac | Every button can be reached and is read aloud |
| TalkBack | Android phone | Stations, play and pause are read aloud |
| VoiceOver | iPhone (only with Apple) | like TalkBack |
| System font 200 % | Phone | Nothing is cut off or overlaps |
| Swipe gestures | Phone | Switching stations by swiping works |
| Alarm with Android permission | Android phone | The alarm starts the radio at the set time, also in idle mode |
| Autoplay | real browsers | Start works after a click, without an error message |
| Android Auto | Car or Desktop Head Unit | Station list and playback in the car |
| Chromecast | Android phone and Chromecast | Start, track change, station change, volume |
| Widget | Android phone | Widget shows the station and reacts to taps |
| Linux keyboard shortcuts, tray and mini window | Linux and Windows PC | Media keys control the app, tray menu and mini window open |

- Check: For every row there is a short report from the developer (device, date, result).
- If it does not work: Send every deviation to the developer with the device, system version and a screenshot.
- [ ] done

---

## 17. Legal and data protection in operation

This is a preliminary check, not legal advice. Have a lawyer confirm every point.

### 17.1 Legal notice under § 5 DDG

- Who: The operator supplies the values, the developer enters them.
- What: Complete the legal notice (the mandatory page with your company details) on the web app at `/legal-notice/` (German and English) and in the app. It contains: name, legal form (for example GmbH), an address where documents can be served (a street address where you can receive mail, not a PO box), the authorised representative, email, a second fast way to reach you (phone), commercial register and VAT ID if you have them, and the person responsible for content under § 18 MStV (Medienstaatsvertrag, the German state media treaty).
- Why: Mandatory for every website and app run as a business (the law calls this a "geschäftsmäßiges Telemedium", a telemedia service offered on a commercial basis). Google, Apple and Microsoft require the same details again in their management interface, the store console (step 17.5).
- Where to enter it: You supply the values as described in step 3.1 (list in Appendix B), and the developer enters them. Use the same address in all store consoles, letter for letter.
- Source: Commercial register or business registration, your own records.
- Check: The page `/legal-notice/` shows no spots with double curly braces such as `{{BETREIBER_NAME}}` (these are placeholders that have not been filled in yet). The address in the legal notice matches the D-U-N-S entry (your company identification number, step 18.1). You check that the address is identical in Play Console, App Store Connect and Partner Center later, in step 16.1 (acceptance), once the accounts exist.
- If it fails: You do not know a detail (for example the VAT ID): What does not exist for LineFM Studios you enter as "Nicht zutreffend." ("Not applicable."), as described in step 3.1. Never leave it empty. You find everything else in the commercial register extract, or you ask the tax advisor. The legal notice still shows placeholders in double braces: A detail is missing from the values file `legal_values.json` (step 3.1). Tell the developer. The lawyer confirms whether everything is legally sound.
- [ ] done

### 17.2 Privacy policy and consent (GDPR, TDDDG)

- Who: The operator with the lawyer. The developer maintains the texts.
- What: The privacy policy names every recipient: laut.fm, Apple iTunes search (covers), `cdn.linefm.de`, Google Cast, the host, plus Sentry, Firebase and Umami. The host is the Plesk server of `linefm.de`. If you use telemetry (step 1.6), the services run in the store builds only after consent, and all store forms list them as optional. On the web, GA4/GTM is added (step 10.2).
- Why: Without the user's consent, the app may not read or store anything on the device that is not strictly necessary (§ 25 TDDDG, the German law on data protection on end devices). The store forms must match the policy, or you risk rejection or suspension.
- Where to enter it: You tell the developer which services are active. The developer enters them in the values file `legal_values.json` or the variable `LEGAL_VALUES_JSON` and runs the generator (their program for the legal texts) with the services in use, for example `--providers=umami,sentry`, plus Firebase if it is active. You fill in the store forms following section 13.
- Source: Your decision on which services run (step 9.1), and the data processing agreements (DPAs, German "AVV") from step 17.3.
- Check: You do this together with the developer. Without consent, the network capture (browser developer tools, key F12, "Network" tab) shows no request to Sentry, Firebase, Umami or Google. Withdrawing consent in the settings stops transmission immediately.
- External links: The app loads content from, and links to, third parties: `music.youtube.com` and `open.spotify.com` (search for a song), `radiogruppe.de` (link only), `cdn.linefm.de`, `api.laut.fm`, the streams and the iTunes search. Check with the lawyer that the privacy policy names each of them and, for links, says that the target provider's rules apply once the link is opened. The developer supplies the full list from the code.
- If it fails: The network capture shows requests before consent: Report it to the developer at once. This would be a privacy defect. A line of the privacy policy does not match what the app does: The developer reruns the generator, then you agree the result with the lawyer.
- Only if you need more detail: store rules [D-04](../STORE-POLICIES.de.md#d-04), [G-04](../STORE-POLICIES.de.md#g-04), [G-12](../STORE-POLICIES.de.md#g-12), [G-13](../STORE-POLICIES.de.md#g-13), [A-09](../STORE-POLICIES.de.md#a-09), [A-15](../STORE-POLICIES.de.md#a-15), [M-05](../STORE-POLICIES.de.md#m-05), [W-03](../STORE-POLICIES.de.md#w-03)
- [ ] done

### 17.3 DPA for each processor

- Who: The operator.
- What: For every service that processes personal data on your behalf (anything that can be tied to a person, for example IP addresses), sign and file a data processing agreement (DPA, German "AVV") under Art. 28 GDPR. In it, the provider commits to use the data only on your instructions. Most providers offer it as a form in the customer account. This step is the full check. Steps 2.4 and 10.2 point here.
- Why: Hard release block: A service may not be switched on without a signed agreement. The release checklist blocks telemetry (statistics and crash reports) until then. When telemetry is active, the privacy policy states that these agreements exist.
- Where to enter it: File it in the password manager or the contracts folder. The block is listed in the section "Hard release blocks" of the release checklist. Only after that do you set the telemetry variables (section 9). The column "Check DPF" shows which providers you need to look up in the EU-US data privacy agreement (Data Privacy Framework, DPF for short). List:

| Service | Role | Where to find the agreement | Check DPF |
|---|---|---|---|
| Sentry (Functional Software) | Crash reports | in the Sentry account under the legal settings | yes, US provider |
| GlitchTip, self-hosted | Crash reports | not needed if on your own server; otherwise with the host | no |
| Firebase (Google) | Statistics, crash reports | Firebase console, project settings, privacy (Data Processing Terms) | yes |
| Umami, self-hosted | Statistics | DPA with the server host | depends on the host |
| Umami Cloud | Statistics | ask the provider | depends on the provider |
| Google Analytics 4 | Web statistics | GA4 > "Admin" > "Account settings", data processing terms | yes |
| Cloudflare (only if Cloudflare Pages is used as an alternative to the main route, Plesk) | Hosting, CDN, DNS | Cloudflare DPA, part of the terms of service | yes |
| Plesk host of `linefm.de` (the same server for the website, `cdn.linefm.de` and mailboxes) | Hosting, CDN delivery, server logs, email | with the host | depends on the host; location per DNS lookup: Frankfurt am Main |

- Source: The providers. You see the exact menu paths in each account.
  1. List of DPF participants: <https://www.dataprivacyframework.gov/list>.
  2. For your own server, you sign the agreement with the server provider of the statistics or error-report instance. The same applies to hosting and CDN providers.
  3. For Cloudflare, Google and Apple, the providers' standard agreements apply.
  4. Certifications expire: Check the DPF status before launch and regularly afterwards.
- Check: For every row with an active service, a signed and dated agreement is on file, and the DPF status is noted with the date you looked it up.
- If it fails: A provider offers no click-through agreement: Ask the provider for the "Data Processing Addendum" (the English term for the AVV). If the provider offers no DPA, you do not use that provider and keep telemetry off. The app runs without it. If a US provider is missing from the DPF list, that is not automatically forbidden. Clarify it with the lawyer. As long as an agreement is missing, the service stays switched off.
- [ ] done

### 17.4 Accessibility (BFSG)

- Who: The operator decides, the developer implements.
- What: A voluntary accessibility statement exists as the page `/accessibility/` (de and en) in the web app, with content from [ACCESSIBILITY.md](accessibility.md) (step 3.2). Separately, you clarify with the lawyer whether the BFSG (Barrierefreiheitsstärkungsgesetz, the German Accessibility Strengthening Act) creates obligations. Micro-enterprises offering services are exempt (under the law: fewer than 10 employees and at most 2 million euros annual turnover or balance sheet total). The lawyer decides whether this applies to LineFM Studios.
- Why: The requirements for certain e-commerce services have applied since 28.06.2025. Whether a free radio app falls under them is a legal question.
- Where to enter it: You supply the contact and the response time for barrier reports (Appendix B). The developer enters them in `docs/ACCESSIBILITY.md`. The developer builds the page `/accessibility/` and links it in the footer of the web app and in the app under "About".
- Source: Lawyer. Text of the law: <https://www.gesetze-im-internet.de/bfsg/>.
- Check: `https://app.linefm.de/accessibility/` and `/accessibility/en/` answer with 200 (the status code for "page found"; the developer checks this) and show no placeholders in double braces. The lawyer's BFSG assessment is on file in writing and confirms the voluntary statement.
- If it fails: The lawyer sees obligations under the BFSG: The voluntary statement is then not enough. Agree a plan and a deadline with the developer. The page `/accessibility/` does not answer with 200: The web version has not been rebuilt yet. Ask the developer to do it.
- Only if you need more detail: store rules [W-06](../STORE-POLICIES.de.md#w-06)
- [ ] done

### 17.5 Trader status under the DSA at Apple and Google

- Who: The operator (account). The lawyer supplies the text of the terms of use. The developer builds the page (step 17.5a).
- What: In App Store Connect (Apple) and in the Play Console (Google), state whether LineFM Studios acts as a trader in the sense of the Digital Services Act (DSA, the EU law on digital services), and confirm the contact details. Roughly speaking, a trader is someone who acts commercially, not just for private fun.
- Why: Apple requires the statement for every account, even without EU distribution, and asks for it at the latest on the next submission. If you are a trader, Apple shows your address, phone number and email on the product page in the EU. If you are not a trader, Apple tells EU customers that consumer rights do not apply. Google asks the same in the Play Console.
- Where to enter it:
  1. Apple, account: App Store Connect > "Business" > tab "Agreements" > section "Compliance" > "Digital Services Act" > "Complete Compliance Requirements" (role Account Holder or Admin).
  2. Apple, per app: Apps > choose the app > "App Compliance" > "Digital Services Act" > "Edit". This belongs in the Apple round (section 15), which comes later.
  3. Google, account: Play Console > "Manage account" > "Account details" > "About you", declare the status Trader or Non-trader.
  4. Google, per app: confirm under "Monitor and improve" > "Policy and programs" > "App content".
  5. As a trader, every app needs a link to terms of use (step 17.5a).
  6. Microsoft: If Partner Center asks for the trader status, give the same details as for Google and Apple.
- Source:
  1. For companies, Apple takes the address from the D-U-N-S entry (step 18.1), plus phone and email (confirmed by code) and proof of name and address. Apple source: <https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/> (retrieved 26.11.2026). For Google: <https://support.google.com/googleplay/android-developer/answer/17594752> (retrieved 26.11.2026).
  2. Deadlines at Google: Existing accounts must make the declaration by 1 February 2027, new accounts immediately. From 1 March 2027, Google shows the contact details, the D-U-N-S number and the link to the terms of use publicly. In the EEA and the United Kingdom it also shows the trader name ("Offered by").
  3. False statements can lead to account suspension and removal of the app worldwide. The declaration does not replace identity verification. As a trader, Apple also requires payment account details (bank account) if none are on file yet.
  4. You decide with the lawyer whether you are a trader. Google names profit motive (including through advertising), scale, business structure and legal form as indicators. There are no terms of use for the app yet. Step 17.5a describes the page.
- Check: At Apple, you see the last step "Review and Confirm" completed. At Google, the declaration appears under "App content". The data shown matches the legal notice.
- If it fails:
  1. The confirmation code does not arrive: Request manual verification in the input form.
  2. The address is wrong: Check the D-U-N-S entry. Apple changes the address only through support. If a PO box is the address, also upload proof (for example an invoice).
  3. Apple cannot set the trader status for you.
- Only if you need more detail: store rules [G-26](../STORE-POLICIES.de.md#g-26), [A-25](../STORE-POLICIES.de.md#a-25), [A-43](../STORE-POLICIES.de.md#a-43), [M-25](../STORE-POLICIES.de.md#m-25)
- [ ] done

### 17.5a Terms of use page

- Who: The lawyer supplies the text, the developer builds the page, the operator confirms text and address.
- What: A page with the app's terms of use in the web app, in German and English. It is required if you act as a trader in step 17.5. The lawyer writes the text. This guide invents no clauses and cannot replace the legal text.
- Why: As a trader, every app needs a link to terms of use (Apple and Google, step 17.5). From 1 March 2027, Google shows the link publicly.
- Where to enter it:
  1. The lawyer supplies the text and you approve it.
  2. The developer creates the page. The address follows the pattern of the other legal pages (`/legal-notice/`, `/accessibility/`, `/license/`). The developer tells you the address as soon as the page is reachable.
  3. You enter the address in App Store Connect and in the Play Console under terms of use (step 17.5).
- Source: Lawyer. The repository has no ready-made template.
- Check: You open the address in the browser and see the approved text, with no placeholders in double braces, in German and in English. The same address is entered in the store consoles.
- If it fails: The text is not available yet: The trader declaration stays open in the consoles. Do not guess the address. Put the question on the agenda of the lawyer meeting (Appendix D). The page does not answer: The web version has not been rebuilt yet. Ask the developer to do it.
- [ ] done

### 17.6 LINEFM trademark rights

- Who: The operator.
- What: Check whether the LINEFM trademark is registered and who owns it. If not, consider filing with the DPMA (Deutsches Patent- und Markenamt, the German Patent and Trade Mark Office) or the EUIPO (the EU Intellectual Property Office).
- Why: Stores react to trademark complaints. With a registered trademark you can report imitators and back up your own submissions.
- Where to enter it: Record the result in part A1 of the [release checklist](release-checklist.md).
- Source: Search in the DPMAregister (<https://register.dpma.de>, the German trademark register) and in TMview (search across many trademark registers), lawyer.
- Check: The registration number, or a conscious decision against filing, is noted.
- If it fails: The search finds a similar trademark held by someone else: Do not assess it yourself. Clarify it with the lawyer. The lawyer names the fees for a filing.
- [ ] done

### 17.7 laut.fm agreement

- Who: The operator.
- What: You already have the agreement with laut.fm. You keep it yourself, and it does not go into the repository. Obtain the confirmation from step 2.1. If a store asks about the rights to the content when you submit, you name it.
- Why: For streaming apps, Google and Apple ask about the right to distribute the content. Without proof, you risk rejection for intellectual property reasons.
- Where to enter it:
  1. Play Console: Note in the reviewer field (step 6.13). For an intellectual property complaint, you upload the proof through the "Policy status" page.
  2. Partner Center: Notes for certification (step 7.5).
  3. App Store Connect (later Apple round): Answer the "Content Rights" question in the app information, add a note in the review notes, attach the proof if needed.
  4. Snap and Flathub: on request.
- Source: Your records.
- Check: Part A5 of the release checklist is ticked, and the agreement is at hand.
- If it fails: A store asks about rights: Send it the confirmation from laut.fm from step 2.1, and do not write your own statement on it. The platform rejects the app for intellectual property reasons: Upload the proof through the store's appeal route (step 20.6).
- Only if you need more detail: store rules [D-03](../STORE-POLICIES.de.md#d-03), [G-03](../STORE-POLICIES.de.md#g-03), [G-32](../STORE-POLICIES.de.md#g-32), [A-10](../STORE-POLICIES.de.md#a-10), [M-14](../STORE-POLICIES.de.md#m-14), [S-04](../STORE-POLICIES.de.md#s-04)
- [ ] done

### 17.8 Radio3FM and FobFM

- Who: The operator files the approvals themselves (not in the repository).
- What: File the written approval of both stations (step 2.2) as a file, so you can show it to reviewers.
- Why: Same reason as 17.7.
- Where to enter it: Part A1 of the release checklist. Keep the files with you (the operator).
- Source: Contacts at the stations (station operators).
- Check: Two dated approvals are on file. Without them, the developer removes the stations from the app. Without written permission for names, logos and streams, no connection may be implied.
- If it fails: An approval is missing: Have the developer remove the station from the app, and do not ship on a hunch. You file the approvals as a dated file with you.
- Only if you need more detail: store rules [D-03](../STORE-POLICIES.de.md#d-03), [G-02](../STORE-POLICIES.de.md#g-02), [M-28](../STORE-POLICIES.de.md#m-28)
- [ ] done

### 17.9 Licences and the /license/ page

- Who: The developer.
- What: The page `/license/` (de and en) in the web app names the app's licence and all third-party licences (libmpv and FFmpeg, two playback components in the app, and the packages from [THIRD-PARTY-LICENSES.md](../THIRD-PARTY-LICENSES.md)). Its URL is in the Flathub metainfo and can appear in the store listings.
- Why: The LGPL and GPL require the licence text and a pointer to the source code of the libraries. Flathub checks the licence URL.
- Where to enter it: Nothing by hand. The page ships with the web build. You approve the wording of the app licence (step 2.5).
- Source: Repo.
- Check: `https://app.linefm.de/license/` and `/license/en/` answer with 200. In the app, "Licences" opens the list.
- If it fails: The page `/license/` does not answer with 200: The web version has not been rebuilt yet. Ask the developer to do it. A licence is missing from the list: Ask the developer. The developer adds it to [THIRD-PARTY-LICENSES.md](../THIRD-PARTY-LICENSES.md).
- Only if you need more detail: store rules [F-07](../STORE-POLICIES.de.md#f-07), [W-04](../STORE-POLICIES.de.md#w-04)
- [ ] confirmed by the developer

### 17.10 Youth protection (JMStV)

- Who: The operator decides, the developer implements.
- What: The app is aimed at users aged 13 and over, with the 13+ age rating in all stores that have one. Reason: occasional coarse language in the streams. The answers in the Google Play questionnaire (step 6.5) must match. The lawyer decides whether a youth protection officer must be appointed under the Jugendmedienschutz-Staatsvertrag (JMStV, the German interstate treaty on the protection of minors in the media) (§ 7 JMStV; a named person who advises on youth protection), or whether LineFM Studios joins a self-regulation body such as the FSM instead.
- Why: For telemedia offered on a commercial basis that may contain content harmful to development, a youth protection officer can be mandatory.
- Where to enter it: Record the result in part A4 of the release checklist. If an officer is needed, name and contact go into the legal notice (the developer creates a placeholder for that).
- Source: Lawyer.
- Check: A written assessment is on file.
- If it fails:
  1. The lawyer recommends a youth protection officer: Add name and contact to the legal notice. The developer creates a placeholder.
  2. A store rates the app higher than 13+: Check the answers in the questionnaire. If they are correct, you accept the higher rating or have the content changed (for example, remove stations with coarse streams). The rating is never changed against the answers.
  3. The operator decides with the lawyer.
- Only if you need more detail: store rules [D-06](../STORE-POLICIES.de.md#d-06), [D-07](../STORE-POLICIES.de.md#d-07), [G-19](../STORE-POLICIES.de.md#g-19), [G-20](../STORE-POLICIES.de.md#g-20), [A-17](../STORE-POLICIES.de.md#a-17), [M-18](../STORE-POLICIES.de.md#m-18), [F-10](../STORE-POLICIES.de.md#f-10)
- [ ] done

### 17.11 Records of processing activities (Art. 30 GDPR)

- Who: The operator. The developer supplies the template.
- What: Take over the completed template [RECORDS-OF-PROCESSING.md](../RECORDS-OF-PROCESSING.md), review it and keep it as your own record. It lists every data flow: what the data is used for (purpose), on what legal basis, who receives it, whether it goes to countries outside the EU (third-country transfer) and how long it is stored.
- Why: The record is mandatory. The exemption for small businesses (Art. 30(5) GDPR) does not apply when you use telemetry, because you then process data more than occasionally. Without telemetry, the lawyer checks whether the exemption applies. The data protection supervisory authority can request the record. It is the basis for the privacy policy and the store forms.
- Where to enter it: In your records. The template in the repo stays a template. The maintained version is kept with you.
- Source: Template in the repo, your configuration, the DPAs from step 17.3.
- Check: Every active row is reviewed and dated, and the retention periods match the privacy policy.
- If it fails: A row does not match reality: Reconcile it with the developer before you approve it. The supervisory authority requests the record: Hand over the maintained version, not the template.
- Only if you need more detail: store rules [D-05](../STORE-POLICIES.de.md#d-05), [D-08](../STORE-POLICIES.de.md#d-08)
- [ ] done

### 17.12 Data breach: reporting route (Art. 33 and 34 GDPR)

- Who: The operator supplies the reporting routes. The developer enters them in `operations/INCIDENT.md`.
- What: Decide who decides and reports in the event of a data breach. A data breach occurs when unauthorised people get at data or data is lost. Examples: an open Umami or Sentry account (also GlitchTip), a leaked Firebase credential, a compromised server, a report from a processor.
- Why: Report to the data protection supervisory authority (the state data protection authority) within 72 hours of becoming aware, if there is a risk to the people affected (Art. 33). If the risk is high, you also notify the people affected (Art. 34). Every breach is documented, even without a report.
- Where to enter it: Reporting routes in [operations/INCIDENT.md](incident.md) (step 19.7). Report through the online form of the competent state data protection authority (the same as `{{AUFSICHTSBEHOERDE_DATENSCHUTZ}}`).
- Source: The procedure:
  1. Contain the incident (block access, rotate keys).
  2. The person responsible at LineFM Studios decides with the lawyer whether a report is required.
  3. Report within 72 hours.
  4. Document it in the incident report.
  The DPAs oblige the providers to report breaches to you without delay.
- Check: Names, deputy and the authority's form are entered in INCIDENT.md.
- If it fails: You do not know whether it is a reportable breach: The 72-hour deadline starts at the moment you learn of it. Call the lawyer at once and decide with them. You must document it in any case.
- [ ] done

### 17.13 Retention periods

- Who: The operator sets the periods. The developer configures the host or nginx/Traefik. The operator configures the services (Umami, Sentry, GA4) in each account.
- What: Set a retention period for each data flow, configure it in the service, and state the same period in the privacy policy, the records of processing and the store forms.

| Data | Suggestion | Where to set it | Placeholder |
|---|---|---|---|
| Server logs of the web app (access logs) | 7 days, IP shortened (the last part of the IP address is cut off) | Host or nginx/Traefik | `{{LOG_AUFBEWAHRUNG}}` |
| Umami, Sentry/GlitchTip, Firebase | 90 days | Settings of each service | `{{TELEMETRIE_AUFBEWAHRUNG}}` |
| GA4 (web only) | 2 months | GA4 > "Admin" > "Data collection and modification" > "Data retention" | `{{GA4_AUFBEWAHRUNG}}` |
| Support emails | Until resolved, then statutory retention if it applies | Mailbox | check in the privacy policy |
| Lists of test users at Google | Until the end of testing | Play Console | not applicable |

- Why: In the "Data safety" form, Google asks whether and how data is deleted. Inconsistent answers are a reason for rejection.
- Where to enter it: See the table. Values go in `legal_values.json` or `LEGAL_VALUES_JSON`.
- Source: The suggestions are values from experience, not legal advice. Agree them with the lawyer.
- Check: The service setting, the privacy policy and the store form all state the same period.
- If it fails: The service does not allow the period you want: Adjust the period in the policy and the form to what the service actually lets you set, never the other way round.
- Only if you need more detail: store rules [G-12](../STORE-POLICIES.de.md#g-12), [G-31](../STORE-POLICIES.de.md#g-31), [A-31](../STORE-POLICIES.de.md#a-31)
- [ ] done

---

## 18. Accounts, costs and taxes

All accounts run under LineFM Studios as an organisation. The fees come from the official pages named (as of 26.11.2026). Tax points are only a preliminary check. Clarify with your tax advisor what applies to you.

### 18.1 D-U-N-S number

- Who: The operator.
- What: Look up a D-U-N-S number for LineFM Studios, and apply for one only if none exists. It is a nine-digit company identification number from the credit agency Dun & Bradstreet (D&B). Have these ready beforehand: the company name exactly as in the commercial register, including the legal form suffix (no brand or trade name, no branch), the headquarters address, the mailing address, a business contact, the business type, the number of employees, and the commercial register extract or the formation documents for follow-up questions from D&B.
- Why: Mandatory for the Google organisation account and the Apple organisation account. At Microsoft it is the faster route. All three compare name and address with the D&B profile. Set up the D&B entry correctly first. The legal notice and the commercial register should match it.
- Where to enter it: The steps in this order.
  1. Look it up: Open the search (<https://developer.apple.com/enroll/duns-lookup/>; the D&B page for small businesses also has a link to the search) and search for LineFM Studios under the exact name. An existing number can be retrieved free of charge. If there are several hits, choose the number that matches name and address. If there is a hit: note the number and continue with step 5.
  2. Start the application, only if the company is not listed: Open <https://www.dnb.com/de-de/duns-request.html>, choose the country and use the section "D-U-N-S-Nummer für ein deutsches Unternehmen beantragen oder Änderungen vornehmen" (apply for a D-U-N-S number for a German company or make changes). The same route is also available in the Apple flow (same search as above).
  3. Fill in the form: State the reason for your visit and enter the details you prepared. You see which fields the form requires only there. Before you submit, compare against the original page.
  4. Wait: D&B processes for up to 5 working days (Apple). Google states up to 30 days. After that, Apple and Google need up to 2 working days to see the data. According to Apple, paying a fee for expedited processing does not shorten it.
  5. Enter the number when you create the account: in Google Play (payments profile), in the Apple enrolment form and in Partner Center.
- Source: Cost: 0 euros. You do not have to pay anything. Google explicitly warns against paid third-party providers. Duration: up to 30 days. D&B gives no more precise figure (see Appendix D). For questions, you can reach D&B on +49 (0) 69 2044 600 901.
- Only if you need more detail: Lookup and Apple route <https://developer.apple.com/enroll/duns-lookup/> and <https://developer.apple.com/help/account/membership/D-U-N-S/> (retrieved 27.11.2026). Application, free of charge, small-business page and phone <https://www.dnb.com/de-de/duns-request.html> and <https://www.dnb.com/de-de/kleinunternehmen/duns.html> (retrieved 27.11.2026). Google, 30 days, multiple numbers and warning about third-party providers <https://support.google.com/googleplay/android-developer/answer/13634885> (retrieved 27.11.2026). Details for Apple <https://developer.apple.com/programs/enroll/> (retrieved 27.11.2026). Microsoft <https://learn.microsoft.com/en-us/windows/apps/publish/partner-center/open-a-developer-account> (retrieved 27.11.2026). Open, because the pages do not document them: form fields and processing time at dnb.com, how changes are handled at dnb.com.
- Check: The search finds LineFM Studios, the number has nine digits, name and address in the entry match the commercial register, and the number is in the password manager.
- If it fails: Name or address differ: At Apple, ask D&B by email via <https://support.dnb.com/?CUST=APPLEDEV> for a change, with the register documents. It reaches Apple up to 2 working days later. At Google, the banner "Your organization name or address is no longer verified" appears. In the banner, go to "View details" > "How to fix" > "Review details" (account owner only). In the payments center, go to "Review updates" > "Confirm". Mind the deadline, or the app may be restricted. Apple reports "Your organization is not listed as a legal entity": Use the exact name of the legal entity. For a sole proprietorship, enrol with Apple as an individual. For a legal entity, write to D&B with the full formation and register documents. If it takes longer than two weeks: Contact D&B by email. Profile shows "out of business": Contact D&B. A new number was issued: Ask Google Play support to switch the account over. How Microsoft Partner Center handles a mismatch is open.
- [ ] done

### 18.2 Accounts overview

- Who: The operator. You tick this step only at the end of phase 8, once all accounts in this table exist.
- Accounts (overview):

| Account | Fee | Verification | Owner | Source |
|---|---|---|---|---|
| Google Play Console (organisation) | 25 US dollars, one-time | D-U-N-S, website, phone and email of the organisation, each confirmed by code | LineFM Studios | <https://support.google.com/googleplay/android-developer/answer/6112435>, retrieved 26.11.2026 |
| Apple Developer Program (organisation) | 99 US dollars per membership year, in local currency | D-U-N-S, legal entity (not just a trade name), website on your own domain, email on the domain, Apple account with two-factor sign-in | LineFM Studios, Account Holder with power of representation | <https://developer.apple.com/programs/enroll/>, retrieved 26.11.2026 |
| Microsoft Partner Center (Company) | no registration fee in the new flow (see the cost overview) | D-U-N-S or company documents, email on the company domain | LineFM Studios | <https://learn.microsoft.com/en-us/windows/apps/publish/partner-center/open-a-developer-account>, retrieved 26.11.2026 |
| Snapcraft (Ubuntu One) | free | Email | LineFM Studios | <https://snapcraft.io/> |
| Flathub | free | GitHub account, domain verification (step 19.9) | LineFM Studios | <https://docs.flathub.org/> |
| GitHub | free for public repos | Two-factor sign-in | Tim Hauke (repo owner), LineFM Studios as collaborator with write access (step 1.1) | <https://github.com/pricing> |
| Cloudflare (only if Cloudflare Pages is used as an alternative; the domain is not hosted there) | free tier is enough for Pages | Email | LineFM Studios | <https://www.cloudflare.com/plans/> |
| Sentry | free tier available | Email | LineFM Studios | <https://sentry.io/pricing/> |
| Firebase | Spark plan free | Google account | LineFM Studios | <https://firebase.google.com/pricing> |
| Umami | free if self-hosted, cloud by plan | Own server | LineFM Studios | <https://umami.is/pricing> |
| Domain registrar for `linefm.de` | per invoice | Holder data at DENIC | LineFM Studios | Own contract. The registrar cannot be read from DNS. The name servers belong to the host (step 1.6, point 4) |
| Plesk server of `linefm.de` (host, web hosting and email) | per contract, in place | Access to Plesk (step 1.7) | LineFM Studios | Own contract. The server is located in Frankfurt am Main per DNS lookup |

- Mailboxes: `support@linefm.de`, `apps@linefm.de` and `betrieb@linefm.de` already exist (the mail provider is the Plesk server of `linefm.de`). Step 1.7 explains what each address is for and how you check it. Microsoft needs an address on the company domain. Use `apps@linefm.de` for that.
- What: Create every account you need, with a role address (for example `apps@linefm.de` for accounts, `support@linefm.de` for support only, never the private address). Switch on two-factor sign-in (sign-in with a password plus a code from your phone) and store the emergency codes (backup codes in case the phone is missing) in the password manager. At least two people need admin rights on each account.
- Why: If a person leaves the team, the account stays reachable. If an account is lost, you cannot simply move the app to another account at Google and Apple. You have to request a transfer.
- Where to enter it: Password manager, column "Account, owner, second admin, emergency codes, renewal". You enter the three roles once here and refer to them in the accounts (the fields also appear in step 1.6):
  1. Account owner (company): ____________________
  2. Operator of DNS and CDN: ____________________
  3. Second person with admin rights: ____________________
- Source: see the table.
- Check: For every row, owner, second admin and the membership expiry date (Apple, domain) are noted.
- If it fails: An account has only one admin: Invite a second person with admin rights before the first one drops out. Emergency codes lost: Generate new ones with the provider at once. An account was created with a private address: Switch it to the role address with the provider, as far as the provider allows it (Google and Apple often do not, in which case request a transfer).
- Only if you need more detail: store rules [D-02](../STORE-POLICIES.de.md#d-02), [G-25](../STORE-POLICIES.de.md#g-25), [A-24](../STORE-POLICIES.de.md#a-24), [M-20](../STORE-POLICIES.de.md#m-20), [S-07](../STORE-POLICIES.de.md#s-07), [F-12](../STORE-POLICIES.de.md#f-12)
- [ ] done

### 18.3 Agreements, payment and tax details in the consoles

- Who: The operator.
- What: Accept the agreements in every console. According to the stores, a payments profile (the bank account the stores use to pay out or debit money) and tax forms are not needed for a free app without purchases. Exception: As a DSA trader, Apple requires payment account details (step 17.5, later Apple round).
- Why: Uploads stop without an accepted agreement. Apple publishes new versions regularly.
- Where to enter it: Payments profile in the Play Console: "Manage account" > "Play apps settings" > "Monetization settings" > "Payments profile" (account owner only). The Developer Distribution Agreement is accepted at registration. App Store Connect > "Business", agreement for free apps. Partner Center > "Account settings".
- Source: Sources are in the store steps. If a console still asks for tax details when you create the account (for example the US tax form W-8BEN-E for foreign companies), fill it in with the tax advisor.
- Check: No console shows a red notice about agreements.
- If it fails: The payment method shows "Verifications pending": Click "Verify" and complete the deposit check, or upload official bank documents (up to five days). The pages read do not state explicitly whether Google requires a payments profile and tax details for a free app without purchases. If the console asks for it, you add it then.
- Only if you need more detail: store rules [G-28](../STORE-POLICIES.de.md#g-28), [A-27](../STORE-POLICIES.de.md#a-27), [M-21](../STORE-POLICIES.de.md#m-21), [S-07](../STORE-POLICIES.de.md#s-07)
- [ ] done

### 18.4 Preliminary tax check

- Who: The operator with the tax advisor.
- What: Record the costs of the accounts (Google, Apple, domain, server) as business expenses. Invoices from Google (Ireland), Apple (Ireland or Luxembourg) and Cloudflare (USA) can fall under the reverse-charge procedure (you then owe the VAT, not the invoice issuer).
- Why: Clean bookkeeping. The app generates no revenue as long as it is free and shows no ads.
- Where to enter it: Bookkeeping.
- Source: Invoices from the consoles. This is not tax advice. Clarify it with the tax advisor.
- Check: The tax advisor has confirmed the classification.
- If it fails: An invoice is unclear to classify: Show it to the tax advisor and do not decide yourself. This is not tax advice.
- [ ] done

---

## 19. Technology and operations

The operations manual with deploy, rollback and recovery is [operations/RUNBOOK.md](runbook.md). The incident procedure is [operations/INCIDENT.md](incident.md), and the threats are in [operations/THREAT-MODEL.md](threat-model.md).

### 19.1 Domains and DNS

- Who: The operator.
- What: Secure the domain `linefm.de` with its subdomains `app.linefm.de` (web app) and `cdn.linefm.de` (logos) for the long term:
  1. Switch on automatic renewal at the registrar.
  2. Switch on the registrar lock (transfer lock). This is a registrar feature. DENIC also describes the .de Registry Lock as stronger protection (<https://www.denic.de/en/products/de-registry-lock/>, price via the provider).
  3. Switch on DNSSEC if the DNS provider supports it.
  Current state: `app.linefm.de` does not exist in DNS yet. The SPF and `_dmarc` records are also missing. Step 4.5 covers the setup. The readings from the DNS lookup of 27.11.2026 are in Appendix G, section 1.6.
- Why: If the domain expires, the web app, app links (web addresses that open the app directly, secured by the files `assetlinks.json` and `apple-app-site-association`), the Flathub verification and the privacy URL in all stores fail at the same time. The stores can then block the app. SPF and DMARC are missing: Mail from `@linefm.de` can therefore land in spam at the recipient (step 4.5).
- Where to enter it: At the registrar and at the DNS provider.
  1. You switch DNSSEC on at the registrar, not at DENIC. If you use external DNS, the registrar enters the DS data that the DNS provider displays (<https://www.denic.de/en/faq/faqs-about-dnssec/>, retrieved 26.11.2026). The menus depend on the registrar.
  2. The registrar cannot be read from DNS. It is on the invoice (step 1.6, point 4). The name servers belong to the host of the Plesk server. The developer or the host creates SPF and DMARC following step 4.5. DKIM is open. In Plesk this is under "Websites & Domains" > `linefm.de` > "DNS Settings" > "Add Record" (check the menu path on site).
- Source: Registrar account (step 18.2).
- Check: The domain's expiry date is in the deadline calendar (section 20.5). The developer checks whether DNSSEC is active (Appendix G, section 19.1), or you check it in the browser with the Verisign DNSSEC Analyzer. At the registrar it says "Automatic renewal: on" (the wording differs by registrar).
- If it fails: Your registrar does not offer DNSSEC or the lock: Ask support whether it supports DNSSEC for .de. Switch on DNSSEC only if the DNS provider and the registrar both carry the data correctly. Wrong data makes the domain unreachable for users whose resolvers validate DNSSEC. When the domain moves to another provider, DENIC briefly puts it in a transitional state (TRANSIT) and deletes the DNSSEC entry (DS record) in the process. The domain is then temporarily unsigned. DNSSEC does not protect against phishing or domain hijacking.
- [ ] set up
- [ ] done regularly (domain expiry and renewal, list in step 20.7)

### 19.2 Web hosting and TLS

- Who: The developer checks. The operator gets the feedback.
- What: Hosting from section 5, certificate from step 4.2. Check the renewal: The certificate (the digital ID of the web address, the basis of the padlock in the browser) is renewed automatically. Let's Encrypt renews after 60 days, and so does Cloudflare. With Plesk (main route, step 4.2), Plesk renews the certificate itself 30 days before expiry (<https://docs.plesk.com/en-US/obsidian/customer-guide/websites-and-domains/securing-connections-with-ssltls-certificates/securing-connections-with-the-ssl-it%21-extension.65160/>, retrieved 27.11.2026).
- Why: An expired certificate means the web app is unreachable and app links are invalid.
- Where to enter it: Nothing extra.
- Source: [operations/RUNBOOK.md](runbook.md), section "Zertifikate und Domain" (certificates and domain).
- Check: Every quarter, the developer checks the expiry date with the command from the operations manual (runbook, Appendix G, section 19.2) and reports it to you. The developer's email shows you an expiry date more than 14 days in the future. The uptime monitor (step 19.6) reports outages.
- If it fails: The certificate expires in less than 14 days although renewal should run automatically: Check with the host whether the renewal job is running. Otherwise renew it by hand (step 4.2).
- [ ] set up
- [ ] done regularly (quarterly, list in step 20.7)

### 19.3 Signing keys and their backup

- Who: The operator secures them. The developer helps.
- What: A signing key works like a seal: Only with it can you release updates of the app. If it is lost, updates get stuck. So make an encrypted backup of every key in two separate places (password manager plus an offline copy, for example an encrypted USB stick in a safe).

| Key | Used for | What happens if it is lost | Expiry |
|---|---|---|---|
| Android upload key (`upload-keystore.jks`) | every upload to Google Play, APK on GitHub | Reset through the Play Console is possible and takes days. APK users must reinstall | `keytool` validity, default 10,000 days in the command |
| Apple certificates (Distribution, Mac Installer, Developer ID) | iOS, Mac App Store, DMG | Create new ones, revoke the old ones | one year (Distribution) or five years (Developer ID), read it in the developer portal |
| Apple provisioning profiles | export of the apps | Generate new ones | one year, or with the certificate |
| App Store Connect API key (`.p8`) | upload from the pipeline | Revoke and generate a new one. The file can be downloaded only once | no expiry |
| Windows code-signing certificate (PFX) | installer on GitHub | Buy a new one. The SmartScreen reputation starts again | per certificate |
| MSIX for the store | Microsoft signs it itself | not applicable | not applicable |
| Entra client secret (`MS_STORE_CLIENT_SECRET`) | submission to the Microsoft Store | Generate a new one | 24 months at most, note the date |
| Snap credentials (`SNAPCRAFT_STORE_CREDENTIALS`) | upload to the Snap Store | Export again | per `snapcraft export-login` |
| Updater key (Ed25519; secret `UPDATER_ED25519_PRIVATE_KEY` in the environment `release`) | signs the `SHA256SUMS.txt` of the releases (file `SHA256SUMS.txt.sig`), which the updater of the direct downloads checks (installers you download directly from the GitHub Releases page instead of from a store: Windows setup, macOS DMG, setup AppImage) | Users of the direct downloads no longer get updates, or must reinstall | no expiry |
| GPG key (optional) | `SHA256SUMS.txt.asc` | Publish a new key | per key |
| SSH key for the rollout | web deploy | Generate a new one, swap it on the server | no expiry |

- Why: A lost key can block updates for weeks.
- Where to enter it: Password manager and offline copy. In GitHub only as a secret (Appendix A).
  - Updater key: The job "Updater signature (Ed25519)" in `release.yml` reads the secret `UPDATER_ED25519_PRIVATE_KEY` from the environment `release`. Format: Base64 of the raw 32-byte seed. Commands to create, check and rotate it: [desktop-updater.md](desktop-updater.md).
  - Where it lives: as a secret in the protected environment `release` ("Settings" > "Environments" > `release` > "Environment secrets", with "Required reviewers"). For the job to run, the environment must allow runs from the branch `main` ("Deployment branches and tags"). Every release run then waits for an approver's approval.
  - Who does what: Generating the key is a developer step (command, backup, building the public key into the app). You only keep the backup. LineFM Studios owns the private key and keeps it (password manager plus offline copy).
  - Where it applies: The updater is active only in the direct downloads. A build switch removes it from all store builds, and an automatic check enforces that.
  - Rotation: Only if you suspect misuse. The developer then generates a new key, ships an app version that accepts both public keys for a transition period, and deletes the old one afterwards. Without suspicion, no regular rotation is planned.
- Source: The relevant steps (6.3, 7.7, 7.8, 8.2, 12.2, 15.3, 15.4, 5.2).
- Check: Once a year, you restore a backup as a test with the developer. The developer compares the key's fingerprint (a checksum, commands in Appendix G, section 19.3) with the original.
- If it fails: The backup cannot be restored: Create a new one at once and check it. A key is lost: Step 6.3 (reset the upload key) or [operations/INCIDENT.md](incident.md).
- Only if you need more detail: store rules [D-01](../STORE-POLICIES.de.md#d-01), [A-04](../STORE-POLICIES.de.md#a-04), [M-02](../STORE-POLICIES.de.md#m-02), [S-05](../STORE-POLICIES.de.md#s-05), [F-11](../STORE-POLICIES.de.md#f-11)
- [ ] set up
- [ ] done regularly (once a year, list in step 20.7)

### 19.4 Secrets reconciliation

- Who: The operator. The developer reconciles.
- What: Enter all secrets and variables from Appendix A, as far as you use the channel concerned. Appendix A is complete: Every name that a workflow under `.github/workflows/` reads is listed there. The test from step 16.2 checks this. Details for each value: [secrets.md](secrets.md).
- Why: Missing values make steps fail silently.
- Where to enter it: Step 1.3. The values for `deploy-web.yml` are ordinary repo secrets (steps 1.3, 5.2). The environment `production` serves only for approval before the rollout.
- Source: Appendix A, column "Bezugsquelle" (source).
- Check: A release run ("Actions" > "Release") names no missing name in its summary.
- If it fails: A release run names a missing name: Look up the name in Appendix A, read the source, and create the secret in step 1.3. The test from step 16.2 reports an unknown name: That is a defect in the repo. Ask the developer.
- [ ] done

### 19.5 Release procedure

- Who: The developer starts and checks. The operator approves in the consoles.
- What: A release (a finished version of the app) is created automatically on every change to `main` (workflow "Release", version number as described in the introduction).
  - `release.yml` builds all platforms, signs (Sigstore, attestation, optionally GPG) and attaches the files to the GitHub release.
  - From version 1.0.0, `store-google.yml` (track "internal"), `store-microsoft.yml` (draft), `store-snap.yml` (channel "edge") and `store-apple.yml` (if `APPLE_PUBLISHING_ENABLED` is set) upload the app to the stores.
  - `deploy-web.yml` rolls out the web after your approval.
  - Flathub gets an update through a change proposal that `flathub-prep.yml` prepares.
- Why: The automatic procedures only upload. You approve publication in the stores yourself:
  1. Play Console: "Test and release" > "Production" > promote the new version from the track "internal", staged rollout.
  2. Partner Center: Check the submission in draft and send it.
  3. Snap: Promote the channel "edge" to "candidate" and "stable", through the developer (Appendix G, section 8.2).
  4. App Store Connect: Submit for review.
  5. You see the exact buttons only in each console. Walk through the route there once in a test run before it counts.
- Where to enter it: Nothing. Procedure: [stores-pipelines.md](stores-pipelines.md). Verification: [RELEASE-VERIFICATION.md](release-verification.md).
- Source: not applicable.
- Check: Before every release, go through the release checklist, part E (see phase 11a). Start the staged rollout at Google with 10 to 20 percent and watch the crash rate.
- If it fails: A run aborts: Open the red step in Actions and send it to the developer. After the release a platform is missing: Check whether the related secret is set (Appendix C). Publication depends only on you: Nothing goes live without your approval.
- Only if you need more detail: store rules [D-01](../STORE-POLICIES.de.md#d-01), [G-23](../STORE-POLICIES.de.md#g-23), [G-34](../STORE-POLICIES.de.md#g-34), [A-32](../STORE-POLICIES.de.md#a-32)
- [ ] done

### 19.6 Monitoring

- Who: The operator (alert mailbox, notifications). The developer supplies guidance.
- What: The workflow `uptime.yml` (an uptime monitor: it regularly checks whether the sites are reachable) tests the web app and the laut.fm interface every 30 minutes. If one is down, it opens a ticket with the label `uptime`. Switch on the notification: At the top of the repository, "Watch" > "Custom" > tick the box for "Issues" (the interface labels it in English). Then, at <https://github.com/settings/notifications> under "Watching", switch on both "Email" and "On GitHub". Otherwise you see nothing in your inbox, or you get no email (<https://docs.github.com/en/account-and-profile/managing-subscriptions-and-notifications-on-github/setting-up-notifications/configuring-notifications>, retrieved 26.11.2026).
- Why: Without notification, nobody notices the ticket. GitHub does not start scheduled runs to the minute. That is a hint, not a guarantee.
- Where to enter it: The variable `WEB_BASE_URL` (step 5.2) activates the monitor. You also need an external monitor, because `uptime.yml` can fail together with GitHub.
  - Recommendation: UptimeRobot Free. 50 monitors, check every 5 minutes, and according to the provider also for commercial projects (<https://uptimerobot.com/pricing/>, retrieved 26.11.2026). LineFM Studios creates the account, with the shared alert mailbox. Better Stack Free (10 monitors, email alert) does not fit, because its pricing page says it applies only to private projects (<https://betterstack.com/pricing>, retrieved 26.11.2026).
  - Important: According to the UptimeRobot help, the free plan has only one email channel per account (<https://help.uptimerobot.com/en/articles/11360953-personal-notification-channels>, retrieved 26.11.2026). So use a jointly read mailbox or a distribution list (an address that forwards to several people) as the account address, for example `betrieb@linefm.de`. At least two people should receive it. Your mail provider is the Plesk server of `linefm.de` (step 1.7). You create a pure forwarding address there by switching off the "Mailbox" checkbox when you create the address under "Mail" > "Create Email Address" (<https://docs.plesk.com/en-US/obsidian/customer-guide/quick-start-with-plesk/set-up-mail-accounts/1-create-mail-account.69277/>, retrieved 27.11.2026). You see in the Plesk form where to enter the forwarding targets. A second individual address would need a paid "Notify-only" seat.
  - Monitors: `https://app.linefm.de/`, `https://app.linefm.de/privacy/`, `https://cdn.linefm.de/images/icons/main.png`, `https://api.laut.fm/`. Alert by email to the shared distribution list (according to the help article, the channel goes to the registration address). SMS or phone calls cost credit. The page does not show whether and which of the five integrations (for example Slack) are free on the free plan.
  - After you create it, check with a test alert.
- Source: not applicable.
- Check: You see the workflow "Uptime" green under Actions. In the external monitor, pause a monitor briefly or point it at a wrong URL: The alert email arrives. Look at the crash reports in Sentry, Firebase Crashlytics and Play Console (Android Vitals) once a week.
- If it fails: The test alert does not arrive: Check the spam folder and check whether the monitor is assigned to the alert contact. The click paths in the UptimeRobot dashboard are in the help section <https://help.uptimerobot.com/en/>. No email from GitHub for an uptime ticket: Switch on "Email" and "On GitHub" under Notifications and check the Watch tick for "Issues".
- [ ] set up
- [ ] done regularly (weekly, list in step 20.7)

### 19.7 Emergency plan

- Who: The operator supplies the reporting routes. The developer enters them in the file.
- What: Read [operations/INCIDENT.md](incident.md) and enter the reporting routes: who gets notified in an outage, who decides on a rollback, who talks to stores and users. Cases that must be prepared: web app unreachable, stream at laut.fm down, key in the wrong hands (revoke at once, swap the secret, new release), store blocks the app (read the reasons, appeal through the console), account access lost.
- Why: In an emergency there is otherwise no time to think.
- Where to enter it: `docs/operations/INCIDENT.md`, section "Meldewege" (reporting routes). The developer enters names when you supply them.
- Source: Your organisation.
- Check: Once a year, run a drill following the section "Übungen" (drills).
- If it fails: A name is missing in an emergency: First look at the order in the section "Meldewege" (reporting routes), then call the first person you can reach. Add the name afterwards.
- [ ] set up
- [ ] done regularly (a drill once a year, list in step 20.7)

### 19.8 Keeping dependencies current

- Who: The developer. The operator gets the summary.
- What: Dependabot (a GitHub tool that reports outdated components) opens change proposals every Monday for the GitHub workflows and the app's Dart packages (`.github/dependabot.yml`, 7-day wait after a release). Security alerts appear in the "Security" tab.
- Why: Outdated packages mean security holes and, at some point, rejection in the stores (target API, Xcode version, 16 KB page size on Android).
- Where to enter it: Nothing. Your agreement with the developer (step 2.5) governs who reviews and merges the proposals.
- Source: not applicable.
- Check: Monthly: no open Dependabot proposals older than 30 days, no open critical security alert.
- If it fails: A Dependabot proposal breaks the checks: Ask the developer. Do not merge it yourself. A critical security alert is open: Inform the developer the same day.
- [ ] set up
- [ ] done regularly (monthly, list in step 20.7)

### 19.9 Tasks after the web app goes live

- Who: The developer and the operator together.
- What: Four points that work only once the web app is reachable:
  1. Flathub domain verification: The token that Flathub shows in the developer portal after acceptance is set as a TXT record `_flathub.linefm.de` in the DNS zone of `linefm.de` (step 8.1). Existing TXT records stay untouched.
  2. Brotli on the server: For nginx, enable the module `ngx_brotli`. For Plesk and Traefik, switch on compression as described in [hosting-overview.md](hosting-overview.md). Cloudflare does it itself.
  3. Telemetry addresses in the security policy: After you set `UMAMI_URL`, `SENTRY_DSN` or Firebase, rebuild the web app and roll out the server headers again. Otherwise the CSP blocks the requests (step 9.2). If Umami or GlitchTip runs on your own server, limit the server logs there to the period stated in the privacy policy, and shorten IP addresses or do not store them.
  4. Search Console and sitemap (step 10.1) and trust badges (section 11) are already done in phase 9. Here, just check that the sitemap is still being read.
- Why: These points need a reachable web app.
- Where to enter it: see each point.
- Source: Flathub portal, host.
- Check: The developer runs the commands (Appendix G, section 19.9). For the Flathub file you see status 200 instead of today's 404 (as of 27.11.2026). For Brotli you see the compression `br`. After consent, an event appears in Umami.
- If it fails: One of the three checks fails: Ask the host (Brotli), check the Flathub file (step 8.1), test consent (step 10.2). Report only once the web app is really reachable.
- Only if you need more detail: store rules [F-04](../STORE-POLICIES.de.md#f-04), [W-01](../STORE-POLICIES.de.md#w-01), [W-03](../STORE-POLICIES.de.md#w-03)
- [ ] done

---

## 20. Support and maintenance

### 20.1 Support contact and support URL

- Who: The operator checks the mailbox. The developer provides the support page.
- What: The address `support@linefm.de` already exists (step 1.7). Use it, and the page `/support/` of the web app (de: `https://app.linefm.de/support/`, en: `https://app.linefm.de/support/en/`) as the support URL. You enter both in every support field of every store.
- Why: Google requires a contact email, Apple a support URL, Microsoft support contact details. Missing or dead contacts are a common reason for rejection.
- Where to enter it:
  1. Play Console > "Grow users" > "Store presence" > "Store settings" (contact details).
  2. App Store Connect > "App Information" > "Support URL".
  3. Partner Center > store listing.
  4. Flathub metainfo: `<url type="contact">` and `<url type="support">`. The developer enters them.
  5. Snap: dashboard and snap metadata (contact, website).
- Source: You set the response time (recommendation: two working days). You enter the Apple fields only in the later Apple round.
- Check: First (phase 3): A test email to the address arrives. Then, as soon as the web app is up (phase 4): The URL opens the support page in the browser (the developer checks status 200).
- If it fails: The test email does not arrive: Check the mailbox and spam, and check the forwarding in Plesk under Mail (step 1.7). The URL `/support/` does not answer with 200: The web version was not rebuilt. A store rejects the support address: It must be reachable and point to a real person or a team.
- Only if you need more detail: store rules [G-29](../STORE-POLICIES.de.md#g-29), [A-28](../STORE-POLICIES.de.md#a-28), [M-22](../STORE-POLICIES.de.md#m-22), [S-08](../STORE-POLICIES.de.md#s-08), [F-13](../STORE-POLICIES.de.md#f-13), [W-05](../STORE-POLICIES.de.md#w-05)
- [ ] done

### 20.2 Answering reviews

- Who: The operator.
- What: Read the reviews in Google Play, the App Store and the Microsoft Store every week, and answer them factually. Create a ticket in the repo for any bug reports in them.
- Why: Replies improve the rating and show the stores that the app is maintained.
- Where to enter it: Play Console > "Monitor and improve" > "Ratings and reviews", App Store Connect > "Ratings and Reviews", Partner Center > Reviews.
- Source: not applicable. Do not buy reviews or trade them for benefits. All stores forbid it.
- Check: No review that describes a bug stays unanswered for more than a week.
- If it fails: You do not know how to answer a harsh review: Stay factual, offer a solution, make no accusations. A review breaks the store's rules: Report it there. Do not try to have it deleted yourself.
- [ ] set up
- [ ] done regularly (weekly, list in step 20.7)

### 20.3 Reporting security vulnerabilities

- Who: The operator switches on the notifications in their GitHub account (click path below). The developer renews `security.txt` in good time before the expiry date and checks it.
- What: Reports arrive through the GitHub form from `SECURITY.md` and `web/.well-known/security.txt` (step 3.3). Switch on the notification for "Security alerts".
- Why: Anyone who finds a vulnerability needs a confidential route. The file `security.txt` tells security researchers how to reach you. It has an expiry date (`Expires: 2027-05-19`) and must be renewed before then.
- Where to enter it:
  1. At the top of the repository, tick "Watch" > "Custom" > "Security alerts".
  2. In the notification settings (inbox icon > "Manage notifications" > "Notification settings"), choose at least "Email" or "On GitHub" for Dependabot alerts (<https://docs.github.com/en/code-security/dependabot/dependabot-alerts/configuring-notifications-for-dependabot-alerts>, retrieved 26.11.2026).
  3. The developer renews `security.txt`. You are told once it is done.
- Source: not applicable.
- Check: `https://app.linefm.de/.well-known/security.txt` shows an `Expires` in the future (open it in the browser and read the line `Expires:`). You get an email from GitHub for a test alert or the next report.
- If it fails: You get no report: At the repository, under "Watch" > "Custom", switch on "Security alerts", and in the settings activate "Email" or "On GitHub" for Dependabot alerts. GitHub reports only newly appearing vulnerabilities, not retroactively. Who gets notifications about secret-scanning and code-scanning findings is open. Ask the developer.
- [ ] done

### 20.4 Monthly check of the store policies

- Who: The developer. The operator when action is needed.
- What: A scheduled workflow checks every month, for availability and changes, all policy pages linked in [STORE-POLICIES.de.md](../STORE-POLICIES.de.md). If something changed, it opens a ticket. The ticket carries the label `store-policy`. The developer is responsible: They read it within five working days, summarise the change, and assign it to you if you need to act in a console. If the store names a shorter deadline, that one applies.
- Why: Stores change their rules without warning, often with short deadlines.
- Where to enter it: The notification for tickets (step 19.6) is enough.
- Source: not applicable.
- Check: Every month, a green run or a ticket that has been handled.
- If it fails: The ticket names a deadline that expires soon: Inform the developer the same day and enter the deadline in the deadline calendar (step 20.5). The run is red because a page is unreachable: That is usually a page that moved. The developer maintains the address.
- [ ] set up
- [ ] done regularly (monthly, list in step 20.7)

### 20.5 Deadline calendar

- Who: The operator keeps the calendar. The developer supplies the technical dates.
- What: Enter these dates in a shared calendar, with a reminder four weeks ahead. Rows marked "Developer" are handled by the developer. You only keep an eye on the date. Recommendation: Create the calendar in Google Calendar in the company account from step 1.7 and invite Tim Hauke as a reader (Google Calendar > calendar settings > "Share with specific people"). The dates:

| When | What | Who | Source |
|---|---|---|---|
| 01.02.2027 | Google Play: trader status (DSA) and 16 KB pages must be met, otherwise no updates | LineFM Studios and developer | Steps 17.5, 6.11 |
| yearly, deadline so far 31 August | Google Play: new apps and updates must target the current API level. Since 31.08.2026 Android 16 (API 36). An extension on request was possible until 01.11.2026 | Developer | <https://developer.android.com/google/play/requirements/target-sdk>, retrieved 26.11.2026 |
| yearly, usually spring (from the Apple round) | Apple: Uploads only with the current Xcode. Since 28.04.2026 Xcode 26 with the iOS 26 SDK | Developer | <https://developer.apple.com/news/upcoming-requirements/>, retrieved 26.11.2026 |
| yearly on the enrolment date (from the Apple round) | Renew the Apple membership (99 US dollars), otherwise the apps disappear from the store | LineFM Studios | <https://developer.apple.com/programs/enroll/> |
| yearly (from the Apple round) | Renew the Apple distribution certificate and profiles | Developer | Developer portal |
| per date | Renew the Developer ID certificate, Windows certificate, Azure client secret, Snap credentials | LineFM Studios and developer | Step 19.3 |
| yearly per registrar | Renew the domain `linefm.de` | LineFM Studios | Registrar |
| yearly and on request | Confirm the Play declarations again: data safety, foreground service, full-screen intent, target audience | LineFM Studios | Steps 6.5, 6.6, 13.1 |
| on request (from the Apple round) | Accept new Apple agreements, otherwise uploads stop | LineFM Studios | Step 18.3 |
| by 19.05.2027 at the latest, then every six months | Renew `security.txt` | Developer | Step 20.3 |
| monthly | Store policy check, Dependabot, security alerts | Developer | Steps 19.8, 20.4 |
| quarterly | TLS expiry, laut.fm interface, recovery drill | Developer (you get the feedback) | [operations/RUNBOOK.md](runbook.md) |
| yearly | DPF status of the US providers, DPAs still valid, reconcile privacy policy and store forms, age questionnaires (Apple asks again for new systems) | LineFM Studios | Steps 17.2, 17.3 |
| yearly | Test restoring a key backup, emergency drill | both | Steps 19.3, 19.7 |

- Why: Stores and providers set deadlines. Missed deadlines lead to blocked updates or accounts.
- Where to enter it: Google Calendar in the company account (recommendation above).
- Source: The sources are in the table.
- Check: In the calendar you see an entry with a reminder four weeks ahead for every row, and Tim Hauke sees it too.
- If it fails: A deadline has already passed: Open the relevant console at once, check the consequences according to the store, and inform the developer.
- Only if you need more detail: store rules [G-11](../STORE-POLICIES.de.md#g-11), [G-34](../STORE-POLICIES.de.md#g-34), [A-18](../STORE-POLICIES.de.md#a-18), [A-32](../STORE-POLICIES.de.md#a-32), [A-26](../STORE-POLICIES.de.md#a-26), [A-27](../STORE-POLICIES.de.md#a-27)
- [ ] set up
- [ ] done regularly (dates maintained, list in step 20.7)

### 20.6 Rejections and suspensions

- Who: The operator. The developer helps.
- What: If a store rejects the app or blocks it: Read the reasons, fix the cause, resubmit. If you think the rejection is wrong, file an appeal: in the Play Console through "Policy status", at Apple through the App Review Board, Apple's appeals body (later Apple round), at Microsoft through the certification appeal route, and at Snap and Flathub in the relevant forum or in the submission.
- Why: Repeated violations can lead to an account suspension at Google. Quick, factual replies shorten the review.
- Where to enter it: in the console concerned. Create a ticket in the repo with the message and a screenshot, without passwords.
- Source: The developer helps with the cause.
- Check: Every rejection has a ticket with an outcome.
- If it fails: You do not understand the reasons: Send the wording to the developer. The store does not change its mind even after an appeal: Fix the cause and resubmit before further violations count. If the account is suspended, bring in the lawyer and the developer at once.
- Only if you need more detail: store rules [G-33](../STORE-POLICIES.de.md#g-33), [A-30](../STORE-POLICIES.de.md#a-30), [M-23](../STORE-POLICIES.de.md#m-23)
- [ ] done

### 20.7 Recurring tasks at a glance

- Who: The operator.
- What: This overview collects the recurring tasks. You tick the one-time setup and the regular completion at the steps concerned (column "Step"), not here.
- Why: You see at a glance what comes up and how often.
- Where to enter it: Deadline calendar (step 20.5).

  | Task | Interval | Step | Who |
  |---|---|---|---|
  | Check the certificate, check the domain expiry | quarterly | 19.2, 19.1 | Developer checks, you get the feedback |
  | Restore the signing key backups as a test | once a year | 19.3 | you with the developer |
  | Look at uptime alerts and crash reports | weekly | 19.6 | you |
  | Look at open dependency proposals | monthly | 19.8 | Developer, you get the summary |
  | Answer reviews in the stores | weekly | 20.2 | you |
  | Read the store policy ticket | monthly | 20.4 | Developer, you if action is needed |
  | Deadlines and expiry dates (Apple membership, domain, certificates, trader status) | ongoing | 20.5 | you |
  | Renew the Scorecard token | after one year at the latest | 12.3 | Repo owner |
  | Security alerts and `security.txt` | ongoing, `security.txt` by 19.05.2027 at the latest | 20.3 | you, developer renews |
  | Emergency drill | once a year | 19.7 | you with the developer |

- Source: not applicable.
- Check: Every row has an entry in the calendar.
- If it fails: A date was missed: Catch up at once, note the date, and adjust the interval in the calendar.
- [ ] done (You have read the table and entered every row in the calendar. The ongoing ticks are at the steps in the "Step" column.)

## Appendix A: All secrets and variables

This is a reference list. You do not fill it in all at once. The steps above tell you when you need which value. Values are entered in GitHub (step 1.3). Type: S = secret (confidential value), V = variable (non-confidential value). Without the value, the function named in the "Target" column is missing. Enter only the values for the channels you use. For the full origin of each value, see [secrets.md](secrets.md).

| Name | Type | Target | Source | Step |
|---|---|---|---|---|
| `ANDROID_KEYSTORE_BASE64` | S | Google Play | `upload-keystore.jks` created by the developer, as Base64 | 6.3 |
| `ANDROID_KEYSTORE_PASSWORD` | S | Google Play | set when the keystore is created | 6.3 |
| `ANDROID_KEY_ALIAS` | S | Google Play | set when the keystore is created | 6.3 |
| `ANDROID_KEY_PASSWORD` | S | Google Play | set when the keystore is created | 6.3 |
| `PLAY_SERVICE_ACCOUNT_JSON` | S | Google Play | Google Cloud Console, service account | 6.4 |
| `BUILD_NUMBER_OFFSET` | V | Google Play | number, only if needed, default 100 | 6.4 |
| `ANDROID_CERT_SHA256` | V | App Links Android | Play Console "Protected with Play" > "Manage Play app signing", plus the upload key | 6.9 |
| `MS_STORE_TENANT_ID` | S | Microsoft Store | Entra, directory ID (tenant ID) | 7.7 |
| `MS_STORE_SELLER_ID` | S | Microsoft Store | Partner Center, organization profile | 7.7 |
| `MS_STORE_CLIENT_ID` | S | Microsoft Store | Entra application | 7.7 |
| `MS_STORE_CLIENT_SECRET` | S | Microsoft Store | Entra application | 7.7 |
| `MS_STORE_PRODUCT_ID` | V | Microsoft Store | Partner Center, product identity | 7.3 |
| `MS_STORE_IDENTITY_NAME` | V | Microsoft Store | Partner Center, product identity | 7.3 |
| `MS_STORE_PUBLISHER` | V | Microsoft Store | Partner Center, product identity | 7.3 |
| `MS_STORE_PUBLISHER_DISPLAY_NAME` | V | Microsoft Store | Partner Center, product identity | 7.3 |
| `WINDOWS_CERT_PFX_BASE64` | S | Windows installer (optional) | certificate provider | 7.8 |
| `WINDOWS_CERT_PASSWORD` | S | Windows installer (optional) | certificate provider | 7.8 |
| `SNAPCRAFT_STORE_CREDENTIALS` | S | Snap Store | `snapcraft export-login` | 8.2 |
| `SONAR_TOKEN` | S | SonarCloud (repo owner, workflow `sonar.yml`) | SonarCloud account | 12.6 |
| `SNYK_TOKEN` | S | Snyk (repo owner, workflow `snyk.yml`) | Snyk account | 12.6 |
| `APPLE_PUBLISHING_ENABLED` | V | Apple | `true`, only once everything is in place | 15.6 |
| `APPLE_TEAM_ID` | S | Apple, AASA file | Apple Developer, membership | 15.1 |
| `APP_STORE_CONNECT_API_KEY_ID` | S | Apple | App Store Connect | 15.3 |
| `APP_STORE_CONNECT_API_KEY_ISSUER_ID` | S | Apple | App Store Connect | 15.3 |
| `APP_STORE_CONNECT_API_KEY_P8` | S | Apple | App Store Connect | 15.3 |
| `APPLE_DISTRIBUTION_CERT_P12_BASE64` | S | Apple | developer portal, keychain | 15.4 |
| `APPLE_DISTRIBUTION_CERT_PASSWORD` | S | Apple | set on export | 15.4 |
| `APPLE_MAC_INSTALLER_CERT_P12_BASE64` | S | Apple (Mac store) | developer portal, keychain | 15.4 |
| `APPLE_MAC_INSTALLER_CERT_PASSWORD` | S | Apple (Mac store) | set on export | 15.4 |
| `APPLE_IOS_PROVISIONING_PROFILES_BASE64` | S | Apple | developer portal | 15.4 |
| `APPLE_MACOS_PROVISIONING_PROFILE_BASE64` | S | Apple | developer portal | 15.4 |
| `APPLE_DEVELOPER_ID_CERT_P12_BASE64` | S | Apple (DMG) | developer portal, keychain | 15.4 |
| `APPLE_DEVELOPER_ID_CERT_PASSWORD` | S | Apple (DMG) | set on export | 15.4 |
| `CLOUDFLARE_API_TOKEN` | S | Web: Cloudflare Pages (alternative) | Cloudflare, My Profile, API Tokens | 5.2 |
| `CLOUDFLARE_ACCOUNT_ID` | S | Web: Cloudflare Pages (alternative) | Cloudflare, dashboard | 5.2 |
| `CLOUDFLARE_PAGES_PROJECT` | V | Web: Cloudflare Pages (alternative) | `linefm-app` | 5.2 |
| `DEPLOY_HOST` | S | Web: own server | server | 5.2 |
| `DEPLOY_USER` | S | Web: own server | server | 5.2 |
| `DEPLOY_SSH_KEY` | S | Web: own server | `ssh-keygen -t ed25519` | 5.2 |
| `DEPLOY_KNOWN_HOSTS` | S | Web: own server | `ssh-keyscan -t ed25519 <host>` | 5.2 |
| `DEPLOY_PATH` | V | Web: own server | target folder, for example `/var/www/linefm-app` | 5.2 |
| `DEPLOY_PORT` | V | Web: own server | SSH port, default 22 | 5.2 |
| `DEPLOY_RELOAD_COMMAND` | V | Web: own server | command to run after switching over | 5.2 |
| `PLESK_SSH_HOST` | S | Web: Plesk (main route) | Plesk server | 5.2 |
| `PLESK_SSH_USER` | S | Web: Plesk (main route) | system user of the subscription | 5.2 |
| `PLESK_SSH_KEY` | S | Web: Plesk (main route) | `ssh-keygen -t ed25519` | 5.2 |
| `PLESK_SSH_KNOWN_HOSTS` | S | Web: Plesk (main route) | `ssh-keyscan -t ed25519 <host>` | 5.2 |
| `PLESK_DOCROOT` | V | Web: Plesk (main route) | for example `httpdocs` | 5.2 |
| `PLESK_SSH_PORT` | V | Web: Plesk (main route) | SSH port, default 22 | 5.2 |
| `WEB_DEPLOY_TARGETS` | V | Web (all targets) | `cloudflare`, `ssh`, `plesk` | 5.2 |
| `WEB_BASE_URL` | V | Web | `https://app.linefm.de` | 5.2 |
| `LEGAL_VALUES_JSON` | V | Legal texts | JSON with the placeholders (Appendix B) | 3.1 |
| `UMAMI_URL` | V | Telemetry | Umami instance | 9.2 |
| `UMAMI_WEBSITE_ID` | V | Telemetry | Umami, website settings | 9.2 |
| `SENTRY_DSN` | V | Telemetry | Sentry (or GlitchTip), project | 9.2 |
| `SENTRY_ENVIRONMENT` | V | Telemetry | for example `production` | 9.2 |
| `FIREBASE_CONFIG_JSON` | S | Telemetry (optional) | Firebase, web app configuration | 9.2 |
| `GSC_VERIFICATION` | V | Search Console | Search Console, "HTML tag" | 10.1 |
| `GTM_ID` | V | GTM (web) | tagmanager.google.com, container | 10.2 |
| `PAGESPEED_API_KEY` | S | Quality check of the web page (pages.yml), optional. Without the key, Lighthouse runs on the runner. | console.cloud.google.com, API key restricted to PageSpeed Insights API | 12.4 |
| `FEATURES_JSON` | V | Feature switches (`showListenerCount`), everything off by default, see [Configuration](configuration.md) | e.g. `{"showListenerCount": true}` | 9.4 |
| `GA4_MEASUREMENT_ID` | V | GA4 (web) | analytics.google.com, data streams | 10.2 |
| `TRUST_GRIDINSOFT_URL` | V | Trust badge | profile at Gridinsoft | 11.1 |
| `GPG_PRIVATE_KEY` | S | Signed releases (optional) | `gpg --armor --export-secret-keys <ID>` | 12.2 |
| `NVD_API_KEY` | S | OWASP dependency-check in the workflow `dast.yml` (optional, the job is skipped without a key) | free key from nvd.nist.gov/developers/request-an-api-key | 12.5 |
| `UPDATER_ED25519_PRIVATE_KEY` (step 19.3) | S (environment `release`) | signs SHA256SUMS.txt for the updater of the direct downloads (Windows setup, macOS DMG, setup AppImage), never used in store builds | Base64 of the 32-byte Ed25519 seed, command in docs/de/desktop-updater.md | 19.3 |
| `GPG_PASSPHRASE` | S | Signed releases (optional) | set when the key is created | 12.2 |
| `SCORECARD_TOKEN` | S | OpenSSF Scorecard (optional) | GitHub, fine-grained token | 12.3 |
| `CODE_SCANNING_ENABLED` | V | CodeQL (optional, only for a private repository, not needed today) | `true` | 12.3 |

## Appendix B: All placeholders

A placeholder is a spot in the legal texts that is replaced by your value. You supply the values. The developer writes them into `legal_values.json` or the variable `LEGAL_VALUES_JSON` (step 3.1), unless the "Location in repo" column says otherwise. "Required" follows `assets/legal/placeholders.json`. Enter details that do not apply as `"Nicht zutreffend."` (this is the literal German text that appears in the legal pages). Leave out placeholders marked "only with ..." in the "Required" column as long as you do not use the service.

| Placeholder | Required | Location in repo | Purpose |
|---|---|---|---|
| `{{BETREIBER_NAME}}` | yes | Imprint, privacy policy | Name of the operator (§ 5 DDG) |
| `{{BETREIBER_RECHTSFORM}}` | yes | Imprint, privacy policy | Legal form |
| `{{BETREIBER_STRASSE}}` | yes | Imprint, privacy policy | Address for service of process, no PO box |
| `{{BETREIBER_PLZ_ORT}}` | yes | Imprint, privacy policy | Postcode and town |
| `{{BETREIBER_VERTRETER}}` | yes | Imprint | Authorized representative |
| `{{BETREIBER_EMAIL}}` | yes | Imprint, privacy policy | Contact and data protection requests |
| `{{BETREIBER_TELEFON}}` | yes | Imprint | Second quick way to reach the operator |
| `{{REGISTERGERICHT}}` | no | Imprint | If registered |
| `{{REGISTERNUMMER}}` | no | Imprint | If registered |
| `{{USTID}}` | no | Imprint | VAT ID or business ID, if you have one |
| `{{AUFSICHTSBEHOERDE_MEDIEN}}` | yes | Imprint | Responsible media authority, if a licence is required (have the minor-broadcasting exemption checked) |
| `{{VERANTWORTLICHER_MSTV}}` | yes | Imprint | Person responsible under § 18 (2) MStV |
| `{{DATENSCHUTZBEAUFTRAGTER}}` | yes | Privacy policy | Name and contact, or a note that none has to be appointed |
| `{{AUFSICHTSBEHOERDE_DATENSCHUTZ}}` | yes | Privacy policy | State data protection authority for your seat |
| `{{HOSTING_ANBIETER}}` | yes | Privacy policy | Host of the web version |
| `{{CDN_ANBIETER}}` | yes | Privacy policy | CDN provider of `cdn.linefm.de` |
| `{{LOG_AUFBEWAHRUNG}}` | yes | Privacy policy | Retention period of the server logs, for example 7 days |
| `{{TELEMETRIE_AUFBEWAHRUNG}}` | only with telemetry | Privacy policy | Retention period of the statistics and crash data |
| `{{UMAMI_BETREIBER}}` | only with Umami | Privacy policy | Server provider of the Umami instance |
| `{{SENTRY_BETREIBER}}` | only with Sentry or GlitchTip | Privacy policy | Operator of the instance |
| `{{GA4_AUFBEWAHRUNG}}` | only with `GTM_ID` or `GA4_MEASUREMENT_ID` | Privacy policy | Retention period of the GA4 data, as set in GA4 under "Admin" > "Data collection and modification" > "Data retention", for example 2 months |
| `{{BARRIEREFREIHEIT_KONTAKT}}` | yes | `docs/ACCESSIBILITY.md` | Contact for accessibility barriers, enter directly in the file |
| `{{BARRIEREFREIHEIT_ANTWORTFRIST}}` | yes | `docs/ACCESSIBILITY.md` | Response deadline, enter directly in the file |
| `{{SCHLICHTUNGS_BZW_MARKTUEBERWACHUNGSSTELLE}}` | yes | `docs/ACCESSIBILITY.md` | Responsible complaints body, have a lawyer check it |
| `{{SECURITY_KONTAKT}}` | done | `SECURITY.md`, `CODE_OF_CONDUCT.md`, `web/.well-known/security.txt` | replaced by the GitHub reporting form (step 3.3) |
| `{{ANDROID_CERT_SHA256}}` | via variable | `web/.well-known/assetlinks.json` | filled from `ANDROID_CERT_SHA256` during the web build (step 6.9) |
| `{{APPLE_TEAM_ID}}` | via secret | `web/.well-known/apple-app-site-association`, `packaging/ios/ExportOptions-*.plist.template` | filled from `APPLE_TEAM_ID` (step 15.1) |
| `{{PROVISIONING_PROFILE_APPSTORE_NAME}}` | Apple start | `packaging/ios/ExportOptions-appstore.plist.template` | Profile name for the export, filled in by the developer (step 15.5) |
| `{{PROVISIONING_PROFILE_ADHOC_NAME}}` | Apple start | `packaging/ios/ExportOptions-adhoc.plist.template` | Profile name for the ad hoc export, filled in by the developer (step 15.5) |

## Appendix C: Which workflow reads what

For reference. To check an entry, open the workflow at <https://github.com/VectoDE/linefm-radio-app/actions> (step 1.5). If it runs green and the summary does not name the value as missing, the value has arrived.

| Workflow (name under Actions) | Starts | Reads |
|---|---|---|
| Release | on every change to `main` | Android, Windows and Apple signing keys, `GPG_PRIVATE_KEY`, `GPG_PASSPHRASE` |
| Build | as part of "Release" | `LEGAL_VALUES_JSON`, `FEATURES_JSON`, `WEB_BASE_URL`, telemetry, Google and badge variables, `ANDROID_CERT_SHA256`, `BUILD_NUMBER_OFFSET`, signing keys |
| Pages | on changes to the app on `main` | `LEGAL_VALUES_JSON`, `FEATURES_JSON`, `GTM_ID`, `GA4_MEASUREMENT_ID`, `GSC_VERIFICATION`, `UMAMI_URL`, `UMAMI_WEBSITE_ID`, `TRUST_GRIDINSOFT_URL`, `PAGESPEED_API_KEY` |
| Store Google Play | automatically from 1.0.0, otherwise "Run workflow" | `PLAY_SERVICE_ACCOUNT_JSON` |
| Store Microsoft | automatically from 1.0.0, otherwise "Run workflow" | `MS_STORE_TENANT_ID`, `MS_STORE_SELLER_ID`, `MS_STORE_CLIENT_ID`, `MS_STORE_CLIENT_SECRET`, `MS_STORE_PRODUCT_ID`, `MS_STORE_IDENTITY_NAME`, `MS_STORE_PUBLISHER`, `MS_STORE_PUBLISHER_DISPLAY_NAME` |
| Store Snap | automatically from 1.0.0, otherwise "Run workflow" | `SNAPCRAFT_STORE_CREDENTIALS` |
| Store Apple | from 1.0.0 and only with `APPLE_PUBLISHING_ENABLED` = `true` | all `APPLE_*` and `APP_STORE_CONNECT_*` secrets |
| Deploy Web | automatically from 1.0.0, otherwise "Run workflow" | `WEB_DEPLOY_TARGETS`, Cloudflare, `DEPLOY_*` and `PLESK_*` values |
| DAST | weekly, otherwise "Run workflow" | `NVD_API_KEY` |
| OpenSSF Scorecard | weekly and on changes to `main` | `SCORECARD_TOKEN` |
| CodeQL | on changes | `CODE_SCANNING_ENABLED` |
| Uptime | regularly | `WEB_BASE_URL` |

## Appendix D: What only you can decide or supply

The following items wait for you alone (LineFM Studios). They appear in the steps above and are only collected here. Each item has its own checkbox. When all are ticked, everything up to publication is settled. You tick them in your own copy. The developer maintains the ticks in the file in the repository.

| Done | Item | Step |
|---|---|---|
| [ ] | Supply the mandatory details for the imprint and privacy policy (14 required values) | 3.1 |
| [ ] | Name the responsible person under the Interstate Media Treaty and have a lawyer check it | 3.1, Appendix B |
| [ ] | Sign the data processing agreement with the telemetry operator (only if you use telemetry, otherwise "skipped") | 2.4, 17.3 |
| [ ] | Usage rights agreement for the code (agreement with the developer) | 2.5 |
| [ ] | Lawyer appointment, questions in the list below | see list |
| [ ] | Have the lawyer supply the text of the terms of use page and approve it (needed if you are a trader) | 17.5a |
| [ ] | Licence of the prebuilt Windows playback library: technically settled (LGPL, evidence in THIRD-PARTY-LICENSES.md), legal assessment by the lawyer before the Microsoft Store still open | 7.2 |
| [ ] | Accept the GA4 data processing terms | 10.2 |
| [ ] | DNS for `app.linefm.de` (does not exist yet) | 4.1 |
| [ ] | CORS for `cdn.linefm.de` | 4.4 |
| [ ] | Approve SPF and DMARC records for mail from `linefm.de` (access to the DNS at the host) | 4.5 |
| [ ] | Play declarations on foreground service and full-screen intent | 6.6 |
| [ ] | HSTS preload, only if all subdomains have HTTPS | 4.3 |
| [ ] | Search Console | 10.1 |
| [ ] | Approve the preview image for social networks | 14.3 |
| [ ] | Gridinsoft: only check, badge only if offered. Trustpilot: free account, free widget only | 11.1, 11.2 |
| [ ] | Device tests on real devices | 16.6 |
| [ ] | Create accounts: Google Play (6.1), Microsoft (7.1), Snap and Flathub (8) | 6.1, 7.1, 8.1, 8.2, 18.2 |
| [ ] | Apply for a D-U-N-S number (takes up to 30 days) | 18.1 |
| [ ] | Confirm the hosting route: main route is the Plesk server of `linefm.de`, alternative is Cloudflare Pages | 1.6, 5.1 |
| [ ] | Statistics and crash reports (optional): choose a provider only if you want them, otherwise "skipped" | 9.1 |
| [ ] | Assign mailboxes (`support@linefm.de`, `apps@linefm.de` and `betrieb@linefm.de` already exist, on the Plesk server) | 1.7, 18.2, 19.6, 20.1 |
| [ ] | Submit store declarations (age rating, data safety, target audience, trader status) | 6.5, 13, 17.5 |
| [ ] | Name a second person with admin rights per account | 18.2 |
| [ ] | Deadlines for trader status at Google (1 February 2027) and 16 KB pages (1 February 2027) | 17.5, 6.11 |
| [ ] | Decide the age rating: 13+ versus the answer "Crude language: Yes" in the Google Play questionnaire | 6.5, 17.10 |
| [ ] | Telemetry (optional): decide on server and costs only if you want it, otherwise "skipped" | 9.1 |
| [ ] | Plesk: certificate for the main domain only or also for subdomains, agree with the developer | 4.2 |

### Questions for the lawyer appointment

1. Release of the source code: The repository is public, the licence stays proprietary. The lawyer confirms that the source code may be publicly visible (step 1.4).
2. Contracts: You have the lawyer review the contracts from section 2 (section 2).
3. Broadcasting law and responsible person: The imprint names the person responsible for content under § 18 MStV. The lawyer clarifies which media authority is responsible (step 3.1, 3.4).
4. Accessibility: Whether the BFSG creates obligations and whether LineFM Studios falls under the exemption for micro-enterprises (step 3.2, 17.4).
5. Consent, Cast and storage notice: Whether the texts on consent and on the Cast SDK match what the app does (step 3.4, 13.1).
6. Storing the chosen app language: Whether the app may store the language choice without consent (step 16.5).
7. Google Cast script on the web: Whether it may be loaded before consent (step 13.1, 17.2).
8. Google as recipient with Firebase: How Google is to be listed as a recipient in the privacy policy and store forms (step 13.1, 17.3).
9. GA4: Classification of reach measurement with Google, retention period and data processing (step 10.2).
10. Windows playback library: The legal assessment of the licence of the prebuilt libmpv before the Microsoft Store (step 7.2).
11. Terms of use and trader status: Whether you are a trader within the meaning of the DSA, and the text of the page (step 17.5, 17.5a).
12. Youth protection: Whether a youth protection officer under the JMStV is needed (step 17.10).
13. Trademark rights: Result of the research on the LINEFM trademark and the question of filing an application (step 17.6).

The items handled by the repository owner (environment `production`, Project fields, Discussions) are in Appendix G.

### Values to record

Nobody knows this value today. Record it on the first run so you can check it afterwards.

| Value | Step | Recorded value |
|---|---|---|
| Number in the OpenSSF Scorecard badge after the first run | 12.3 | |

### Values you must supply

These values cannot be read from public sources. We do not guess them. Enter them in your copy.

| Value | Your entry | Where needed (step) | Status |
|---|---|---|---|
| Registrar of `linefm.de` (where the domain was bought) | | 1.6 item 4, 8.1, 19.1 | open |
| Owner of the LINEFM trademark (person or company) | | 17.6 | open |
| Who applies for the D-U-N-S number (company and person) | | 18.1 | open |
| Which Microsoft Entra directory the pipeline uses, and whether you are willing to put a credit or debit card on file for it (a free Azure account requires one) | | 7.6, 7.7 | open |
| Plesk access and contact person at the host | | 1.7, 4.1, 4.5, 5.2 | open |
| Scope of the Plesk certificate (subdomain only or more) | | 4.2 | open |
| Age rating, decided with the lawyer | | 6.5, 17.10 | open |

### Decided on purpose

- Language choice in the app: The language is chosen and stored in the settings (checked in step 16.5). Whether this is allowed without consent is a question for the lawyer appointment (see the table above).
- SonarCloud and Snyk are included: free plans, the repo owner creates the accounts, see step 12.6.
- Testing the pre-release: Step 16.4 describes how you check an automatically created pre-release for authenticity and completeness.
- OpenSSF Best Practices badge: structurally not reachable (proprietary licence), see step 12.6.

## Appendix F: Glossary

Sorted alphabetically. If you do not find a term, ask the developer.

| Term | Meaning |
|---|---|
| AAB, APK | Package formats of the Android app (AAB for Google Play, APK for direct installation) |
| AASA | The file `apple-app-site-association`, which approves Apple links for the domain |
| Account Holder, Bundle ID, Provisioning Profile, Xcode | Apple terms (later round): the main person responsible for the Apple account, the app's identifier, a file with installation rights, the development program on the Mac |
| ADB, NDK | Android development tools (connection to the device and toolkit for machine code, respectively) |
| AI | Artificial intelligence |
| Alpha channel, transparency | The part of an image that is see-through. Some stores forbid it in icons |
| Alt text | Short image description for screen readers and for when the image does not load |
| Android Vitals | Report on crashes and stutter in the Play Console |
| API, SDK | Interface and toolkit through which programs talk to each other or to a service |
| App bundle | Another word for the AAB file |
| Asset | A file that belongs to a release, for example the installer on the release page |
| `authorized_keys` | File on the server that lists which keys may sign in |
| Autoplay | Sound or video starts by itself. Stores and cars set fixed rules for radio apps |
| AVV | Data processing agreement under Art. 28 GDPR, in English a data processing addendum |
| Badge | Small seal image with a status, for example in the README or in the footer of the website |
| Base64 | A file converted into one long line of text so that it fits into a text field |
| Branch, tag (version marker) | A working line of the code, and a marker for a version in the code (for example `v1.0.0`). `main` is the main branch |
| Brotli, header | Brotli is a compression that speeds up loading, headers are extra information in web traffic |
| CAA | DNS record that defines which bodies may create certificates for the domain |
| Capability | A function you enable for the app in the developer portal, for example background audio (later Apple round) |
| Cast, Chromecast | Sending the radio sound from the phone to a speaker or TV on the network |
| CDN | Server that delivers files (here the station logos) quickly |
| Certificate (TLS) | Digital ID of a web address. It shows as a padlock in the browser and must be renewed before it expires |
| Channels edge, candidate, stable | Stages in the Snap Store from testing (edge) to public (stable) |
| Checksum file (`SHA256SUMS.txt`) | List of checksums of the release files so that you can tell whether a file is unchanged |
| CI | Automatic checking and building on GitHub with every change |
| Cloudflare Pages | Cloudflare hosting service for the web app, an alternative to the main route Plesk in section 5 |
| Cloud project | Collection point at Google Cloud where the service account for the automatic upload is created |
| CNAME, A, AAAA, TXT | Types of DNS records that you enter at the domain provider |
| Code signing certificate | Digital ID used to sign a Windows installer so that Windows warns about it less often |
| Collaborator | A person with limited access to a repository, invited by email |
| Collecting society | Organization that collects the rights of authors and distributes fees (here GEMA and GVL) |
| Consent | Approval from users, for example for statistics and crash reports. These services must not run without it |
| Consent Mode v2 | Google mechanism in which tags send data only after your consent prompt |
| Console | Management interface of a store in the browser: Play Console (Google), App Store Connect (Apple), Partner Center (Microsoft) |
| Container (GTM), data stream (GA4) | Collection folder for measurement codes in Tag Manager, and the measurement source of a website in Google Analytics |
| CORS, CSP | Browser rules that define which websites may load data |
| DAST | Security test that attacks the running web app from outside (only against your own systems) |
| Data breach | Unauthorized people get at data, or data is lost. Notification deadline to the supervisory authority: 72 hours from becoming aware (step 17.12) |
| Data processor | Service provider that processes data on your behalf (for example host, Sentry, Umami). You conclude an AVV with each one |
| DDG, TDDDG, BFSG | Laws: imprint duty (DDG), data protection for cookies and end devices (TDDDG), accessibility (BFSG) |
| DENIC | Registry for `.de` domains |
| Dependabot, Scorecard, CodeQL | GitHub tools: they report outdated components, rate project security and look for errors in the code |
| Deploy (rolling out), rollback | Putting the web version on the server, and going back to the previous version |
| DHU | Desktop Head Unit, test program for Android Auto on a computer |
| DNS | The phone book of the internet: assigns `app.linefm.de` to a server |
| DNSSEC | Signature for DNS records, protects against forged answers |
| Docker Compose | File that describes which Docker programs start together on the server |
| Docker, nginx, Traefik, Plesk | Software on the server: Docker packages programs, nginx and Traefik forward web requests, Plesk is a management interface used by many hosts |
| DPF | EU-US data privacy framework, the basis for transferring data to US providers |
| DPMA, EUIPO | Trademark offices (Germany and the EU, respectively) |
| Draft, track | Publishing stage in Google Play (internal, closed, production), and a submission that has not been sent yet |
| DSA, trader status | EU law on digital services. In the store you must declare whether you act as a trader |
| DS data, registry lock | Signature data for DNSSEC at the domain provider, and an additional lock against changes to the domain |
| DSN | Address to which the app sends crash reports |
| Dun & Bradstreet, D-U-N-S number | Credit agency, and the nine-digit company identifier that Google, Apple and Microsoft require for organization accounts (step 18.1) |
| Ed25519 | Type of signing key for the updater of the direct downloads. Creating it is the developer's job |
| Emergency codes | Replacement codes for sign-in when your phone is not available for two-factor sign-in. They belong in the password manager |
| Emulator | Program that imitates a phone on the computer so that you can test the app without a device |
| Entra application (app registration) | Entry in the Microsoft directory through which the automatic submission to the Microsoft Store gets access. It has a client secret as its password |
| Entra, Entra ID | Microsoft sign-in service for companies, formerly Azure AD. The directory inside it is called a tenant |
| Environment | A protected area in the repository for secrets, which only the owner may create |
| ETag | Identifier of a file with which the browser avoids unnecessary downloads |
| EXE, DMG | Installation files for Windows (EXE) and macOS (DMG) |
| Feature graphic | Wide image (1024 x 500 pixels) at the top of the app's Google Play listing |
| Fingerprint (of a key) | Short checksum used to tell whether two keys are identical without showing the key itself |
| Flathub, Snap Store | Two Linux app stores. The Linux version of the app is published there |
| Form factor | Device type for which screenshots are made, for example phone, tablet or desktop |
| FSM, JMStV | Voluntary self-regulation for media, and the interstate treaty on the protection of minors in the media |
| Full-screen notification (full-screen intent) | A notification that turns the screen on and opens the app, as with an alarm clock. Google allows this by default only for alarm and calling apps (step 6.6) |
| Functional address, distribution list | Email address for a task instead of a person (for example `support@linefm.de`), and an address that forwards to several people |
| GA4, GTM | Google Analytics 4 (visitor statistics) and Google Tag Manager (management of measurement codes) |
| Gatekeeper | macOS protection feature that blocks unchecked programs |
| GEMA, GVL | Collecting societies that manage music rights (GEMA) and neighbouring rights (GVL) |
| GitHub | The website where the app's code lives and is built automatically |
| GitHub Pages | Free web presence from GitHub, used here only for the developer page, not for the web app itself |
| GPG, cosign, attestation | Methods for signing files cryptographically and proving their origin |
| GPL, LGPL | Open source licences with obligations when you pass software on |
| Handelsregister, legal form, legal entity | The official company register; the form of the business (for example GmbH); the company as a legal person with its exact name, not the brand name |
| Host (hoster) | Company that runs the server on which the web app lives |
| Hybrid signing, Play App Signing | Google manages the app key, you hold only the upload key |
| IARC, OARS | Questionnaires from which the stores calculate the age rating |
| Imprint, address for service of process | Mandatory page with details about the operator; a street address where you can be served with documents (no PO box) |
| Instance | A running installation of a service, for example your own Umami or Sentry server |
| IP address (shortened) | Identifier of a device on the network. Shortened means the last part is cut off so that it is harder to link to a person |
| JSON | Text format for settings and data, the file ends in `.json` |
| KB | Kilobyte, here the page size (16 KB pages) on Android |
| Keystore | File with the signing key of the Android app |
| Label, Lighthouse, runner | A marker on a ticket (for example `uptime`); a quality measurement of a web page; the GitHub machine on which a workflow runs |
| Let's Encrypt, Certbot | Free certificate authority, and the program that renews its certificates automatically |
| libmpv | Playback component that the Windows and Linux apps use to play streams. It has its own licence |
| Linter | A checking program that examines files automatically for formatting errors |
| `main` | The valid version of the code in the repository |
| Maintainer, linter, tarball, `extra-data` | Developer terms from the Flathub submission: the person who looks after the app at Flathub (the developer), the automatic format check, a packed archive, a method for third-party download files |
| Media authority | State authority that supervises broadcasting and broadcast-like services and checks whether a licence is needed |
| Merge, commit | Merge: a reviewed change is taken into the main line `main`. Commit: a saved state of changes in the repository |
| Metainfo | Description file of the Linux app for Flathub |
| Micro-enterprise | Business with fewer than 10 employees and annual turnover of at most 2 million euros or an annual balance sheet total of at most 2 million euros (§ 2 No. 17 BFSG, <https://www.gesetze-im-internet.de/bfsg/__2.html>, retrieved 27 November 2026). Exemptions under the BFSG apply to them |
| MSIX | Package format of the Windows app |
| msstore, client secret, global administrator | Command line for the Microsoft Store, the password of a registered application, a role with all rights in the Microsoft directory |
| MStV, minor broadcasting | The states' Interstate Media Treaty, and the exemption for small services that need no broadcasting licence |
| MX record, nameserver | MX record: DNS record that says which server accepts a domain's mail. Nameserver: the servers that answer all DNS records of a domain |
| Network capture | Browser developer tools (key F12) > "Network" tab: shows which servers the page requests |
| noindex | Instruction to search engines not to include the page yet |
| Notarization | Check by Apple; without it, macOS programs outside the App Store start only with a warning (later round) |
| NVD, OSV | Public databases of known security vulnerabilities |
| Offline copy | Backup on a medium that is not connected to the internet, for example an encrypted USB stick in a safe |
| Open Graph image | Preview image that appears when someone shares a link to the website |
| Open source (FLOSS) | Software whose source code anyone may use and pass on. LINEFM Radio is not open source |
| OpenSSF | Foundation for open source security, awards the Scorecard rating and the Best Practices badge |
| OWASP | Organization that publishes common security rules for web apps |
| `.p12`, `.p8` | File formats for Apple keys and certificates, to be kept secret (later round) |
| Package ID (`de.linefm.app`) | Unique name of the app in the stores. After the first upload to Google it can no longer be changed |
| Part D of the checklist | The closing part at the end of the release checklist ([RELEASE-CHECKLIST.md](release-checklist.md)). Not to be confused with Appendix D of this guide |
| Partner Center | Microsoft management interface where you submit and manage the Windows app |
| Password manager | Program that stores passwords and keys in encrypted form. Contracts and emergency codes are kept here too |
| Payment profile | Bank details and tax data at a store. According to the stores, not needed for a free app without purchases |
| PEM, CSR, RSA | File format for keys, certificate request, and an encryption method |
| Personal data | All data that can be linked to a person, including IP addresses and device identifiers |
| Placeholder, generator | Placeholders are spots like `{{BETREIBER_NAME}}` that are replaced by your value. The generator is the developer's program that builds the web pages and texts from them |
| Play Console | Google management interface where you submit and manage the Android app |
| PNG, JPEG, SVG | Image formats (SVG is a vector graphic that scales to any size) |
| Port 80 | The entrance for unencrypted web requests, needed only for redirecting to HTTPS |
| Preload (HSTS) | Entry in a list kept by browsers so that they open the domain only over an encrypted connection. Useful only if all subdomains have HTTPS |
| Prerelease | A version meant only for testing (recognizable by a leading `0.` or by `-rc`, and in old versions by `-alpha`). It does not appear in the stores |
| Property | An entry in Google Search Console or Google Analytics for a website |
| Change proposal, fork, clone, commit | Developer words: a proposal to change code, a copy of someone else's repository, downloading a repository, saving changes. The developer does this |
| Registrar, transfer lock | Company with which the domain is registered, and the lock against unwanted moves of the domain |
| Release | A finished version with a number, for example `v0.1.0-alpha.15` |
| Release lock | Rule in the release checklist: as long as a prerequisite is missing (for example a signed contract), nothing is released |
| Repository (repo) | The app's project folder on GitHub: <https://github.com/VectoDE/linefm-radio-app> |
| Reverse charge | The tax liability lies with the recipient, shown on invoices from Google and Apple in Ireland |
| Route A, Route B | The two ways of operating that you choose between in step 1.6. Route A: the developer looks after it, credentials go to them through the secure channel, and they enter the secrets and run the commands. Route B: you operate it yourself, enter the secrets in your copy of the repository and run the commands from Appendix G. The comparison is in the introduction under "Route A or Route B" |
| Run | A single pass of an automatic workflow, with a green tick or a red cross |
| Runbook | The file [runbook.md](runbook.md) with the procedures for operation, rollout and recovery. It is for the developer, you get the results |
| "Run workflow" | The green button on GitHub with which you start an automatic workflow by hand |
| Secret | Confidential value (password, key) that GitHub no longer displays after saving |
| security.txt | Small text file on the web app that tells security researchers how to reach you. It has an expiry date (step 20.3) |
| Semgrep, Trivy, zizmor, code scanning, branch protection, fine-grained token | Security tools and GitHub features that the developer operates: code checkers, vulnerability scanners, protection rules for the main branch, a token with narrowly limited rights |
| Sentry, GlitchTip, Firebase, Umami | Telemetry services: Sentry and GlitchTip collect crash reports, Firebase Crashlytics does too (from Google), Umami counts usage without cookies. In this guide the crash report solution is called "Sentry" (GlitchTip is the compatible replacement) |
| Service account, IAM | Technical account at Google Cloud for programs (service account) and its rights management (IAM) |
| Service worker | Script in the browser that makes the web app usable offline and caches files |
| SHA-256 fingerprint | Checksum of the signing certificate with which Android recognizes who signed an app |
| Sigstore | Service that signs releases cryptographically |
| Sitemap, robots.txt, meta tag, `<head>` | Page directory for search engines, file with access rules for search engines, invisible hint in the head of a web page, the head section of the web page |
| SmartScreen, PFX | Windows protection that warns about unknown installers, and a file containing a certificate and key |
| SonarCloud, Snyk | Two checking services for code quality and insecure libraries, workflows are ready (step 12.6) |
| SPF, DKIM, DMARC | Three sender checks for email: SPF defines which servers may send mail for a domain, DKIM is a digital signature on the mail, DMARC tells recipients what to do with forged mail |
| SSH | Encrypted remote access to a server, which the developer uses to work there |
| Staged rollout, managed publishing | Publishing first to part of the users, and release only on your click |
| Staging | A test environment before live operation |
| Status code 200 | A server response meaning "page found". The developer checks it with a command |
| Subdomain | A sub-address of a domain, for example `app.linefm.de` |
| Supervisory authority (data protection) | State authority that monitors compliance with data protection and to which data breaches are reported. The state where LineFM Studios has its seat is responsible |
| TalkBack, VoiceOver, NVDA, tray | Screen readers (Android, Apple, Windows), and the app's icon in the notification area of the taskbar |
| Target version (target API), foreground service, full-screen intent, advertising ID | Android terms: the Android version the app is built for; a service that plays sound in the background; a full-screen notification (alarm clock); a device identifier for advertising. You submit declarations on these in the Play Console |
| Telemetry | Statistics and crash reports of the app, only after consent (section 9) |
| Tenant (directory) | The company directory at Microsoft (Entra ID, formerly Azure AD) in which applications and users live. In this guide, "tenant", "directory" and the German word "Mandant" mean the same thing |
| Terminal | A window in which you type commands (PowerShell on Windows). You do not need it for this list, it is for the developer |
| Third country | A country outside the EU and the EEA. Transferring data there needs its own legal basis, for the USA for example the DPF |
| Tickets | Entries in the repository's list of bugs and tasks on GitHub, reached via the second tab from the left |
| TLS, HSTS | Encryption of the connection (the padlock in the browser), and the instruction to connect only over encrypted connections |
| Token | A long password meant for programs rather than people |
| TRANSIT | Transitional state of a .de domain while it moves to another provider (step 19.1) |
| TrustBox | Trustpilot rating component that you build into a web page |
| Two-factor sign-in (2FA) | A second safeguard when you sign in, for example a code from an app on your phone, in addition to the password |
| TXT record | DNS record containing text, with which you prove to Google or others that you own the domain. At Google it looks like `google-site-verification=...` |
| Ubuntu One | Canonical sign-in service that the Snap Store uses for its account |
| Universal Links | Apple method in which links of the domain open the app directly (see AASA) |
| Upload key, signing key | Secret key used to sign uploads or an app, like a seal. With Google Play, Google manages the actual app key itself. Without the key there are no updates (step 19.3) |
| Uptime monitor | Service that regularly checks whether a page is reachable and sends an email if it is down (step 19.6) |
| Values file (`legal_values.json`) | File that holds your company details for the legal texts. You supply the values, the developer enters them |
| Variable | Non-confidential value that stays readable |
| VAT ID | Value added tax identification number. If you have one, it belongs in the imprint |
| Verification (`.well-known` or DNS TXT) | Small proof in a fixed folder of the domain or as a DNS record, with which you show Flathub, Google or Apple that the domain belongs to you. We use the DNS record for Flathub |
| versionCode, manifest, postbuild | Running number of each Android version, the app's profile file, a work step after building the web app. Developer topics |
| W-8BEN-E | US tax form for foreign companies that some stores ask for. Fill it in with your tax adviser |
| Workflow | An automatic process on GitHub, for example "build the app" or "upload to the Play Store" |
| Youth protection officer | Person appointed in the company who advises on youth protection. Whether you need one is for the lawyer to clarify (step 17.10) |

---

## Appendix G: For the developer

This appendix is for the developer. On Route A you do not have to read it as the operator. On Route B (you operate it yourself) the commands are yours. The steps above point here by section number when a part can be done only with commands, files or developer tools.

#### 1.3 How to create secrets and variables

Commands for Base64 (a file as one long line of text, for secrets):

- Linux and macOS: `base64 -w0 file`
- PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("file"))`

Environments in GitHub: the workflows under `.github/workflows/` use exactly three. `production` belongs to `deploy-web.yml` (approval before rollout) and is created by the repo owner (details in section 5.2). `github-pages` is created by GitHub itself for the developer page. There are no other environments today, for example for the stores. Store secrets are normal repo secrets. `release` belongs to the job "Updater signature (Ed25519)" in `release.yml` (secret `UPDATER_ED25519_PRIVATE_KEY`, step 19.3). Status: 30 November 2026, checked by searching for `environment:` in the workflows.

#### 1.6 Five decisions up front

Measured values from the queries (nslookup and curl on 27 November 2026): `linefm.de`, `www.linefm.de`, `cdn.linefm.de` and `webmail.linefm.de` all point to the same address 37.114.59.23. A Plesk server with nginx in Frankfurt am Main runs there.

According to reverse DNS, the host is synlinq.de or aarisno.de. The nameservers are a to d.ns14.net. The MX record of `linefm.de` points to `webmail.linefm.de`, so it is neither Google Workspace nor Microsoft 365. `linefm.de` has neither an SPF nor a DMARC record, and DKIM is open (selector unknown). `app.linefm.de` does not exist in public DNS. The file `assetlinks.json` returned status 404 on `linefm.de`.

#### 3.1 Fill in the mandatory placeholders

Checking the placeholders. The developer enters this command:

```bash
dart run tool/gen_legal_html.dart --values=legal_values.json --fill-assets --strict --providers=umami,sentry
```

`--providers` names the enabled telemetry services (leave it out for case A from step 1.6). `--strict` aborts as long as mandatory fields are open.

#### 4.1 DNS for app.linefm.de

Check after the record is entered: `nslookup app.linefm.de` shows `app.linefm.de` under "Name" and at least one address. Target for Plesk: 37.114.59.23. Target for Cloudflare Pages: a name of the form `<project>.pages.dev`. Status 27 November 2026: "Non-existent domain", which is the starting state. On Windows, press the Windows key, type `cmd`, press Enter, then enter the command. CAA records of `linefm.de` are open (nslookup cannot query that type).

#### 4.3 HSTS

The header in the supplied server configurations is `Strict-Transport-Security: max-age=63072000; includeSubDomains; preload`. For preload, hstspreload.org requires the header on the base domain `linefm.de` with `max-age` of at least 31536000, `includeSubDomains` and `preload`, and HTTP must redirect to HTTPS (<https://hstspreload.org>, retrieved 26 November 2026).

Checking the header: `curl -sI https://app.linefm.de/ | grep -i strict-transport` shows it. On Windows PowerShell: `curl.exe -sI https://app.linefm.de/ | Select-String strict-transport`.

#### 4.4 CORS for cdn.linefm.de

Checking the header: `curl -sI -H "Origin: https://app.linefm.de" https://cdn.linefm.de/images/icons/main.png | grep -i access-control` shows `Access-Control-Allow-Origin`. As of 27 November 2026, `cdn.linefm.de` is on the same Plesk server as `linefm.de` (37.114.59.23) and answers with status 200.

#### 4.5 SPF and DMARC for mail from linefm.de

Check after the record is entered: `nslookup -type=TXT linefm.de` shows `v=spf1 mx a ip4:37.114.59.23 ~all`, and `nslookup -type=TXT _dmarc.linefm.de` shows `v=DMARC1; p=none; rua=mailto:betrieb@linefm.de`. With `dig`: `dig +short TXT linefm.de` and `dig +short TXT _dmarc.linefm.de`. On Windows PowerShell: `Resolve-DnsName -Type TXT linefm.de` and `Resolve-DnsName -Type TXT _dmarc.linefm.de`. Status 27 November 2026: both queries return no TXT record, which is the starting state. If the server may also use other senders (for example a newsletter service), the SPF record must be extended with `include:`. That does not apply today.

#### 5.1 Choose and set up hosting

Check after the first rollout (the developer runs it, it needs the secrets from step 5.2): the commands at the end of `hosting-overview.md` for headers, ETag and the 304 response.

#### 5.2 Secrets for the rollout

Create the environment `production` (repository owner only): "Settings" > "Environments" > "New environment" > name `production` > "Configure environment" > tick "Required reviewers" > add the operator as reviewer (up to 6 reviewers possible) > do not tick "Prevent self-review" > "Save protection rules".

Pages project from the command line (source: <https://developers.cloudflare.com/pages/get-started/direct-upload/>, retrieved 27 November 2026): `wrangler login`, then `npx wrangler pages project create` (asks for the project name and production branch) and `npx wrangler pages deploy <BUILD_OUTPUT_DIRECTORY>`. `wrangler pages deploy` on its own creates the project and the deployment in one step.

Test of the Cloudflare token: `curl "https://api.cloudflare.com/client/v4/user/tokens/verify" --header "Authorization: Bearer <API_TOKEN>"`.

Troubleshooting the SSH rollout:

- "Permission denied (publickey)": the public key is not in `~/.ssh/authorized_keys` of the user on the server, or user or host are wrong.
- "Host key verification failed": generate `DEPLOY_KNOWN_HOSTS` or `PLESK_SSH_KNOWN_HOSTS` again with `ssh-keyscan`.

#### 6.3 Upload key and secrets

Creating the upload key: Java keystore, RSA with at least 2048 bits. The command with `keytool` is in `packaging/android/SIGNING.md`. The alias is shown by `keytool -list -keystore upload-keystore.jks`.

For resetting the upload key: create a new key and export its certificate with `keytool -export -rfc` as `upload_certificate.pem`.

#### 6.4 Service account for the automatic upload

The variable `BUILD_NUMBER_OFFSET` (default 100) raises the `versionCode`. It is only needed if Play demands a higher `versionCode`. If you get the message about the `versionCode`, set the offset higher, for example 200.

#### 6.5 Privacy and app content

Checking the advertising ID: the manifest removes `com.google.android.gms.permission.AD_ID` with `tools:node="remove"`. After the release build, check with `aapt dump permissions app-release.apk` that the permission is missing. If it is not missing, the answer would have to be "Advertising ID: yes". The developer confirms this before the operator submits the declaration.

#### 6.6 Declarations: foreground service and full-screen notification

Permissions and settings behind the declarations:

- Foreground service type `mediaPlayback` (`FOREGROUND_SERVICE_MEDIA_PLAYBACK`).
- `USE_FULL_SCREEN_INTENT` for the radio alarm.
- Exact alarms (`SCHEDULE_EXACT_ALARM`): the app asks the user for this itself when setting the alarm. The app does not use `USE_EXACT_ALARM`.

#### 6.9 App Links for Android (assetlinks.json)

Checking and activating App Links:

- Fingerprint of the upload key file locally: `keytool -list -v -keystore upload-keystore.jks`.
- Check the status and file type of the file `assetlinks.json` with `curl -I`.
- In the manifest, set `autoVerify` to `true` and publish again.
- Test on the device: `adb shell pm get-app-links de.linefm.app`. `verified` means success (<https://developer.android.com/training/app-links/verify-android-applinks>, retrieved 26 November 2026).

#### 6.11 16 KB memory pages

Checking the page alignment before every release: `zipalign -c -P 16 -v 4 app-release.apk`. The last line must read "Verification successful".

For `zipalign` errors or libraries marked `UNALIGNED`: use Android Gradle Plugin 8.5.1 or later and NDK r28 or later, and get prebuilt third-party libraries in a 16 KB-compatible version. The check is needed for native code from SDKs.

#### 7.3 Product identity

The package manifest takes name, publisher and PublisherDisplayName from the variables. If they differ from "Product identity", the store rejects the package. After the build, the developer checks that the three fields in the manifest match the copied values exactly.

#### 7.7 Entra application for the pipeline

Store CLI `msstore` (source: <https://learn.microsoft.com/en-us/windows/apps/publish/msstore-dev-cli/github-actions>, retrieved 27 November 2026). The sign-in parameters are `-t` (tenant ID), `-s` (seller ID), `-c` (client ID) and `-cs` (client secret). The pipeline submits with `--noCommit`, so the submission stays a draft. Running `publish` again discards an existing draft. The CLI does not create an app and does not do the first publication.

#### 7.8 Certificate for the installer (optional)

What gets signed: the app EXE, the setup stub (it is also `uninstall.exe`), the setup window `linefm_setup.exe` and the finished `setup.exe`. CI checks the signature of `setup.exe` with `signtool verify`.

#### 8.1 Flathub

Checking the Flathub entry: `dig +short TXT _flathub.linefm.de` or `nslookup -type=TXT _flathub.linefm.de` shows the token from the Developer Portal.

The developer's tasks for the submission:

- Confirm the age rating (OARS, the age rating system for Linux stores) in the metainfo, because of strong language on the LineFM station +RAP.
- Make screenshots available online and enter the URLs in the metainfo (there are placeholders there).
- Submit as a change proposal against the branch `new-pr` (not `master`) of `flathub/flathub`: fork (do not tick the option "Copy the master branch only"), clone `new-pr`, commit the files, open the change proposal titled "Add de.linefm.app" (<https://docs.flathub.org/docs/for-app-authors/submission>, retrieved 26 November 2026). The developer submits with their GitHub account.
- Typical linter messages: `content-rating-missing` (OARS missing), `appstream-missing-screenshots`, `releases-info-missing` (version with date missing, the date must not be in the future).

#### 8.2 Snap Store

Commands for the Snap Store:

- Register the name: `snapcraft register linefm-radio`.
- Credentials for the pipeline: `snapcraft export-login <file>`, the full command is in [secrets.md](secrets.md). The content of the file goes into the secret `SNAPCRAFT_STORE_CREDENTIALS`.
- Check the account and expiry: `snapcraft whoami`. An expiry applies only if `--expires` was set.
- Promoting from "edge" to "candidate" and "stable" after the operator's approval.

#### 9.1 Choose and run a provider

Starting the telemetry server. Before the start, the developer creates the value `UMAMI_APP_SECRET` in `deploy/telemetry/.env`, generated with `openssl rand -hex 32`, otherwise Umami does not start. Then `docker compose up -d`. If there are errors, look at `docker compose logs`. The first GlitchTip account: `docker compose exec glitchtip ./manage.py createsuperuser` (see telemetry.md).

#### 9.2 Enter the values

Keys in the JSON text of `FIREBASE_CONFIG_JSON`: `FIREBASE_ENABLED` (set to `true`), `FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_MESSAGING_SENDER_ID` and per platform `FIREBASE_APP_ID_ANDROID`, `FIREBASE_APP_ID_IOS`, `FIREBASE_APP_ID_MACOS` or `FIREBASE_APP_ID_WEB` (source: [telemetry.md](telemetry.md)). For work on their own computer, the developer uses `config/app.yaml` based on the template `config/app.example.yaml` (do not commit it, see [Configuration](configuration.md)).

#### 10.2 GA4 and Tag Manager

The technology behind reach measurement: the app asks separately for "Reichweitenmessung mit Google" (reach measurement with Google; Google, transfer to the USA, EU-US Data Privacy Framework, purpose). Only after consent does it load Google (Consent Mode v2: Google services follow the user's decision, the `ad_*` signals for advertising stay denied). The security policy (CSP, a browser rule that defines which servers the page may contact) is extended by `googletagmanager.com` and `google-analytics.com` in the web build only if the values `GTM_ID` or `GA4_MEASUREMENT_ID` are set. Both end up in `config/app.json`.

#### 12.2 GPG signature (optional)

Creating a GPG key: `gpg --full-generate-key` (ed25519 or RSA 4096). Export of the private key for the secret `GPG_PRIVATE_KEY`: `gpg --armor --export-secret-keys <ID>`. Publish the public key, for example on keys.openpgp.org.

#### 12.3 Scorecard token and code scanning (optional)

Click path for the Scorecard token (repository owner):

1. GitHub: profile picture at the top right > "Settings" > "Developer settings" at the bottom left > "Personal access tokens" > "Fine-grained tokens" > "Generate new token".
2. Name, for example "OpenSSF Scorecard Action - VectoDE/linefm-radio-app".
3. Expiration at most one year, and add a calendar entry for renewal.
4. "Repository access": choose only this repository.
5. Set the permission "Administration" to "Read-only". "Metadata: Read-only" is added automatically.
6. "Generate token", copy the value immediately (it is shown only once) and create it as the secret `SCORECARD_TOKEN`.

Sources: <https://github.com/ossf/scorecard-action/blob/main/docs/authentication/fine-grained-auth-token.md>, <https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens> (retrieved 26 November 2026). For repository rulesets (rule sets for protected branches), Scorecard needs no token according to its documentation. Whether this repository uses rulesets is open. Code scanning in private repos needs GitHub Code Security.

#### 12.6 SonarCloud, Snyk and Best Practices badge

One-time setup by the repo owner:

- SonarCloud: create an account at <https://sonarcloud.io> with the GitHub account, import the repository, switch off "Automatic Analysis" in the project settings (otherwise the workflow reports a conflict), create a token under "My Account" > "Security" and store it as the secret `SONAR_TOKEN`. The organization (`vectode`) and project key (`VectoDE_linefm-radio-app`) in `sonar-project.properties` are assumptions based on the SonarCloud default scheme. If they do not match the project that was created, the run fails, and you correct them there. According to the provider, the free plan applies to public repositories, which is still open. SonarCloud does not support Dart, so `flutter analyze` continues to cover it.
- Snyk: create an account at <https://snyk.io> with the GitHub account, copy the auth token (API token) under "Account settings" and store it as the secret `SNYK_TOKEN`. "Snyk Code" must be switched on once in the settings of the Snyk organization, otherwise `snyk code test` fails. The limits of the free plan (number of tests per month, private repositories) are open. Whether Snyk reads the dependencies of this Dart project cleanly through `pubspec.lock` is open.

#### 13.3 Flathub and Snap Store

Local pre-check of the metainfo: `appstreamcli validate linux/de.linefm.app.metainfo.xml`.

#### 15.0 Prerequisites of the Apple round (later)

Two technical points for the developer in the Apple round:

- Mac sandbox export: the app exports files through the save dialog (Apple sandbox rule).
- Alarm with AlarmKit from iOS 26. The app and store text note the fallback to notifications where AlarmKit is not available.

#### 15.5 Names of the provisioning profiles for the export

The developer fills the placeholders in `packaging/ios/ExportOptions-appstore.plist.template` and `ExportOptions-adhoc.plist.template` with `sed` at the Apple start, see [packaging/ios/README.md](../../packaging/ios/README.md).

#### 16.4 Check the trial release

Origin check of a release file: `gh attestation verify filename --repo VectoDE/linefm-radio-app`, if the GitHub command line `gh` is set up. All commands: [release-verification.md](release-verification.md).

#### 19.1 Domains and DNS

Checking DNSSEC: `dig +dnssec linefm.de` shows the flag `ad` in the header if the answer has been validated.

#### 19.2 Web hosting and TLS

Check the certificate expiry date every quarter: the `openssl` command is in the runbook ([runbook.md](runbook.md)).

#### 19.3 Signing keys and their backup

Compare the fingerprint of a key (a checksum) with the original: for Java keystores `keytool -list -v`, for `.p12` files `openssl pkcs12 -info`.

#### 19.9 Tasks after the web app goes live

Check commands after the web app goes live:

- Flathub entry: `dig +short TXT _flathub.linefm.de` shows the token. Before acceptance the answer is empty.
- Brotli: `curl -sI -H "Accept-Encoding: br" https://app.linefm.de/main.dart.js | grep -i content-encoding` shows `br`.
- App Links Android: the file belongs on `app.linefm.de` (step 6.9). On `linefm.de`, `/.well-known/assetlinks.json` also returned 404 on 27 November 2026, and `app.linefm.de` did not yet exist in DNS. After the deploy, the developer expects status 200 and `application/json` (target value open).
- Apple file `apple-app-site-association`: no file extension, `application/json`, no redirect (step 15.6).

#### Repository owner only (Tim Hauke)

A collaborator cannot do these items, because GitHub reserves them for the owner of a personal repository:

| Done | Item | Step |
|---|---|---|
| [ ] | Create the environment `production` with approvers ("Prevent self-review" off), set the environment secrets | 1.3, 5.2 |
| [ ] | Project fields (priority, severity, size, iteration, target release), status "In Review" and "Blocked", views | in the repository, not part of this guide |
| [ ] | Create the Discussions categories | in the repository, not part of this guide |

---

## Appendix E: Status of the source check (27 November 2026)

This is background for the developer and for follow-up questions. You do not have to do anything here. The table shows which items were checked against the official documentation and which are open. The steps above name open items briefly as "open" and point here.

| Item | Source | Result |
|---|---|---|
| Best Practices badge requires a free licence | <https://www.bestpractices.dev/en/criteria/0> | confirmed (criterion `floss_license`, MUST) |
| Flathub: binaries and redistribution | <https://docs.flathub.org/docs/for-app-authors/requirements> | confirmed, see step 8.1; the special case of a custom binary stays open |
| Cloudflare Pages: token permission, account ID, custom domains | <https://developers.cloudflare.com/pages/how-to/use-direct-upload-with-continuous-integration/>, <https://developers.cloudflare.com/fundamentals/account/find-account-and-zone-ids/>, <https://developers.cloudflare.com/pages/configuration/custom-domains/> | confirmed (27 November 2026): permission "Account" > "Cloudflare Pages" > "Edit", account ID in three ways, CNAME only after the entry under "Custom domains" (steps 4.1, 5.2) |
| Snap: promoting between channels | <https://snapcraft.io/docs/channels> (redirects to a sign-in page) | cannot be checked, stays open (step 8.2) |
| Play Console, Partner Center, Apple | Menus visible only with an account | not checked, the notes "check the menu name on site" stay in place |
| Flathub Developer Portal and Snap dashboard | <https://docs.flathub.org/>, <https://snapcraft.io/> | addresses open (steps 8.1, 8.2). Privacy field in the Snap dashboard open |
| Google Play: age rating | Questionnaire in the Play Console | open, the owner's decision (13+ versus "Crude language: Yes", step 6.5) |
| Cast SDK privacy disclosure for Google Play | Privacy report of the Cast library | open, the developer supplies it (step 13.1) |
| Menus and deadlines without an account | Apple (App Store Connect, certificates), fees of the trademark offices, NVD page (blocks retrieval) | not checked, look on site (steps 12.5, 15.2 to 15.4, 17.6) |
| Plesk | <https://docs.plesk.com/en-US/obsidian/customer-guide/> (subdomain, file manager, SSL It!, mail accounts) | open: the menu path "DNS Settings" > "Add Record" and the document root for `linefm.de` have not been checked on a real access (steps 4.1, 8.1) |
| DNS and HTTP findings `linefm.de` | nslookup and curl on 27 November 2026 | Plesk server 37.114.59.23 with nginx in Frankfurt, nameservers a to d.ns14.net, MX `webmail.linefm.de`, no SPF at the apex, no `_dmarc`, `app.linefm.de` does not exist, Flathub file and `assetlinks.json` on `linefm.de` return 404. Cannot be answered through DNS: registrar, Plesk access, DKIM, CAA |
| Google Play: videos, SHA-256, production application, review status | Help articles <https://support.google.com/googleplay/android-developer/answer/13392821>, <9842756>, <14151465>, <9859654>, <9859751> | read (27 November 2026). Length and format of the declaration video are open, steps 6.6 and 6.9 say what you do instead |
| Microsoft: seller ID, tenant, client secret, product identity, certification time | <https://learn.microsoft.com/en-us/windows/apps/publish/msstore-dev-cli/github-actions>, <https://learn.microsoft.com/en-us/partner-center/account-settings/create-account>, <https://learn.microsoft.com/en-us/windows/apps/publish/view-app-identity-details> | read (27 November 2026), see steps 7.3 and 7.7. Certification takes up to three working days |
| Microsoft Entra: additional tenant, costs | <https://learn.microsoft.com/en-us/entra/fundamentals/create-new-tenant>, <https://azure.microsoft.com/en-us/free/> | An additional tenant only for paying customers (as of 21 August 2026). Free Azure account: card required, 200 US dollars for 30 days. Whether a free account may create a tenant at no cost is open and is listed as a value in Appendix D (step 7.6) |
| GTM ID, GA4 measurement ID, Search Console | <https://support.google.com/tagmanager/answer/14842866>, <https://support.google.com/analytics/answer/12270356>, <https://support.google.com/webmasters/answer/9008080> | read (27 November 2026), see steps 10.1 and 10.2 |
| Search Console TXT format | <https://support.google.com/webmasters/answer/9008080> | confirmed: `google-site-verification=<string>` (step 10.1) |
| BFSG micro-enterprises | <https://www.gesetze-im-internet.de/bfsg/__2.html> | confirmed: § 2 No. 17, fewer than 10 people and turnover or balance sheet total of at most 2 million euros |
| SonarCloud, Snyk | Folder `.github` of the repository | workflows `sonar.yml` and `snyk.yml` created, not yet run against the services, see step 12.6 |
