# Hosting: GitHub Pages

Überblick und Cache-Regeln: [hosting-uebersicht.md](hosting-uebersicht.md).

GitHub Pages ist das öffentliche Messziel, solange `app.linefm.de` nicht live ist. Es ist kein Ersatz für den Produktivbetrieb: Pages erlaubt keine eigenen HTTP-Header.

## Einrichten (einmalig)

1. Im Repository: Settings > Pages > Source: **GitHub Actions**.
2. Der Workflow `.github/workflows/pages.yml` baut bei jedem Push auf `main`, der die App berührt, und veröffentlicht unter `https://vectode.github.io/linefm-radio-app/`. Solange Pages nicht aktiv ist, überspringt er den Deploy-Schritt mit Hinweis.
3. Nach jedem Deploy prüft der Job „Web quality gate“ die Live-URL (Schwellen und Berichte: [PERFORMANCE.md](PERFORMANCE.md), Abschnitt „Public web quality checks“).

Der Build läuft mit `--base-href /linefm-radio-app/`, weil die Seite unter einem Unterpfad liegt. Unbekannte Pfade liefert Pages als `404.html`; der Workflow kopiert dafür `index.html` dorthin, damit Deep Links in der App landen.

## Was Pages nicht kann

Pages liest weder `_headers` noch `.htaccess` noch `netlify.toml` noch eine Server-Konfiguration. Der Workflow entfernt diese Dateien deshalb aus dem Upload (Punktdateien außer `.well-known`).

| Thema | Folge auf Pages |
|---|---|
| CSP, COOP, CORP, Permissions-Policy, Referrer-Policy, X-Frame-Options | Werden nicht gesendet. Der Schutz der anderen Ziele fehlt hier. |
| HSTS | Pages sendet für `github.io` einen eigenen Header. Wert und Preload-Status steuern wir nicht. |
| Cache-Control | Nicht einstellbar. Es gilt der Standard von Pages. Die `immutable`-Regeln der anderen Ziele greifen nicht. |
| Komprimierung, ETag | Setzt Pages selbst. |
| Unbekannte Pfade | Liefern `404.html` mit der App, auch Pfade mit Dateiendung, die es nicht gibt. |

Eine CSP über ein `<meta>`-Tag ist möglich, würde aber `frame-ancestors` und weitere Direktiven nicht erzwingen und ist hier nicht eingebaut. Sicherheitsbewertungen (Mozilla Observatory und ähnliche) fallen auf Pages darum schlechter aus als auf nginx, Traefik, Cloudflare oder Plesk. Das ist eine Grenze der Plattform, kein Fehler der App.

Pages schreibt `index.html` nicht um, die Regel „HTML nicht umschreiben“ (CSP-Hash, siehe [hosting-uebersicht.md](hosting-uebersicht.md)) ist hier also erfüllt. Ohne Header-CSP hat sie auf Pages aber keine Wirkung.

## Wofür Pages taugt

Vorschau und Messung (Lighthouse, PageSpeed, Seobility, WebsiteScorer). Für den Betrieb unter `app.linefm.de` ein Ziel mit Headern wählen: [hosting-uebersicht.md](hosting-uebersicht.md).

---

## English

GitHub Pages is the public measurement target while `app.linefm.de` is not live. It is not a replacement for production, because Pages does not allow custom HTTP headers. Overview and cache rules: [hosting-uebersicht.md](hosting-uebersicht.md) (German).

### Set up (once)

1. Repository settings > Pages > Source: **GitHub Actions**.
2. `.github/workflows/pages.yml` builds on every push to `main` that touches the app and publishes to `https://vectode.github.io/linefm-radio-app/`. While Pages is not enabled, the deploy step is skipped with a note.
3. After each deploy the "Web quality gate" job checks the live URL (thresholds and reports: [PERFORMANCE.md](PERFORMANCE.md), section "Public web quality checks").

The build uses `--base-href /linefm-radio-app/` because the site lives under a sub path. Pages serves unknown paths as `404.html`; the workflow copies `index.html` there so deep links land in the app.

### What Pages cannot do

Pages reads neither `_headers`, `.htaccess`, `netlify.toml` nor any server configuration, so the workflow removes them from the upload (dot files except `.well-known`).

| Topic | Result on Pages |
|---|---|
| CSP, COOP, CORP, Permissions-Policy, Referrer-Policy, X-Frame-Options | Not sent. The protection of the other targets is missing here. |
| HSTS | Pages sends its own header for `github.io`. We control neither value nor preload status. |
| Cache-Control | Not configurable; the Pages default applies. The `immutable` rules of the other targets do not apply. |
| Compression, ETag | Set by Pages. |
| Unknown paths | Serve `404.html` with the app, including paths with a file extension that do not exist. |

A `<meta>` CSP is possible but would not enforce `frame-ancestors` and other directives, and is not built in. Security ratings (Mozilla Observatory and similar) are therefore lower on Pages than on nginx, Traefik, Cloudflare or Plesk. That is a platform limit, not an app defect.

Pages does not rewrite `index.html`, so the "do not rewrite HTML" rule (CSP hash, see the overview) is met. Without a header CSP it has no effect on Pages, though.

### What Pages is for

Preview and measurement (Lighthouse, PageSpeed, Seobility, WebsiteScorer). For production at `app.linefm.de`, choose a target that can set headers.
