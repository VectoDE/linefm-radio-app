// Network check "Reichweitenmessung mit Google" (analytics with Google, Consent Mode v2).
//
// Checks in the real web build (after flutter build web, fetch_font_fallback and
// postbuild) that Google is only loaded after consent:
//   --mode none  Build without GTM_ID/GA4_MEASUREMENT_ID: no dialog, not a
//                single request to Google, consent default still "denied".
//   --mode ids   Build with test IDs (GTM-TEST000, G-TEST000000):
//                 1. before consent no request to Google, axe in the dialog 0,
//                 2. "Ablehnen" (decline) -> still no request, also after reload,
//                 3. "Erlauben" (allow) -> gtm.js is requested (intercepted in
//                    the test and discarded, nothing reaches the network), after
//                    a reload immediately again (stored consent).
//                 4. Revoking in the settings (same session) -> _ga-/_gid-/
//                    _gat cookies deleted, page reloads, afterwards no
//                    further request to Google and no new dialog,
//                 5. deny() via the JS interface immediately sets
//                    window['ga-disable-<ID>'] (also for IDs from _ga_<ID>).
// Every request to Google hosts is aborted before it reaches the network.
//
// Usage:
//   node analytics_net.mjs --web ../../build/web --mode none
//   node analytics_net.mjs --web ../../build/web_ga --mode ids
// Exit 1 on any violation.

import { createReadStream, existsSync, statSync } from 'node:fs';
import { createServer } from 'node:http';
import { extname, join, normalize, resolve, sep } from 'node:path';
import { parseArgs } from 'node:util';

import AxeBuilder from '@axe-core/playwright';
import { chromium } from 'playwright';

const { values: args } = parseArgs({
  options: {
    web: { type: 'string', default: '../../build/web' },
    mode: { type: 'string', default: 'none' },
  },
});
if (!['none', 'ids'].includes(args.mode)) {
  console.error('--mode must be none or ids');
  process.exit(64);
}

const WEB = resolve(args.web);
const GOOGLE = /(^|\.)(google|googletagmanager|google-analytics|googleapis|gstatic|doubleclick|googlesyndication|googleadservices)\.[a-z.]+$/i;
const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.wasm': 'application/wasm',
  '.json': 'application/json',
  '.png': 'image/png',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff2': 'font/woff2',
  '.txt': 'text/plain; charset=utf-8',
  '.webmanifest': 'application/manifest+json',
  '.bin': 'application/octet-stream',
};

function serve(root) {
  const server = createServer((req, res) => {
    const url = new URL(req.url, 'http://x');
    let path;
    try {
      path = normalize(join(root, decodeURIComponent(url.pathname)));
    } catch {
      res.writeHead(400).end();
      return;
    }
    if (!path.startsWith(root + sep) && path !== root) {
      res.writeHead(403).end();
      return;
    }
    if (existsSync(path) && statSync(path).isDirectory()) path = join(path, 'index.html');
    if (!existsSync(path)) {
      if (extname(url.pathname)) {
        res.writeHead(404).end();
        return;
      }
      path = join(root, 'index.html');
    }
    res.writeHead(200, { 'Content-Type': MIME[extname(path)] ?? 'application/octet-stream', 'Cache-Control': 'no-cache' });
    createReadStream(path).pipe(res);
  });
  return new Promise((ok) => server.listen(0, '127.0.0.1', () => ok(server)));
}

const failures = [];
function check(ok, msg) {
  console.log(`${ok ? 'OK    ' : 'FAIL  '} ${msg}`);
  if (!ok) failures.push(msg);
}

/** New context; every request to Google is recorded and discarded. */
async function newContext(browser) {
  const context = await browser.newContext({ locale: 'de-DE', viewport: { width: 390, height: 844 }, serviceWorkers: 'block' });
  // The engine starts on intent for first-time visitors; this check needs the app.
  await context.addInitScript(() => {
    try {
      localStorage.setItem('linefm.started', '1');
    } catch {
      /* no storage */
    }
  });
  const google = [];
  await context.route('**/*', (route) => {
    const url = new URL(route.request().url());
    if (GOOGLE.test(url.hostname)) {
      google.push(url.href);
      return route.abort();
    }
    if (url.hostname !== '127.0.0.1') return route.abort(); // laut.fm etc.: not needed here
    return route.continue();
  });
  return { context, google };
}

async function boot(page, base) {
  await page.goto(base, { waitUntil: 'load' });
  await page.waitForSelector('flt-semantics-placeholder, flt-semantics', { state: 'attached', timeout: 90_000 });
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
  await page.waitForFunction(() => document.querySelectorAll('flt-semantics').length > 3, null, { timeout: 30_000 });
}

/** The consent default is in the data layer before anything is loaded. */
async function defaultDenied(page) {
  return page.evaluate(() =>
    (window.dataLayer || []).some(
      (e) => e && e[0] === 'consent' && e[1] === 'default' && e[2] && e[2].analytics_storage === 'denied' && e[2].ad_storage === 'denied',
    ),
  );
}

/** Cookies as Google Analytics would set them, plus a foreign control cookie. */
async function setGaCookies(page) {
  await page.evaluate(() => {
    for (const c of ['_ga=GA1.1.1.1', '_ga_COOKIE1=GS1.1.1', '_ga_TEST000000=GS1.1.1', '_gid=GA1.1.1', '_gat=1', '_gat_UA1=1', 'linefm_test=1']) {
      document.cookie = `${c}; path=/`;
    }
  });
}

async function gaCookies(page) {
  return page.evaluate(() =>
    document.cookie
      .split(';')
      .map((c) => c.split('=')[0].trim())
      .filter((n) => n === '_ga' || n.startsWith('_ga_') || n === '_gid' || n.startsWith('_gat')),
  );
}

/** Open the settings (narrow: button in the header). */
async function openSettings(page) {
  const name = /^Einstellungen$/i;
  const target = page.getByRole('button', { name }).or(page.getByRole('tab', { name })).first();
  await target.waitFor({ state: 'attached', timeout: 15_000 });
  await target.evaluate((el) => el.click());
  await page.waitForTimeout(1200);
}

/** The "Reichweitenmessung mit Google" switch; scrolls until Flutter creates it. */
async function findSwitch(page) {
  const name = /Reichweitenmessung mit Google/;
  const target = page.getByRole('switch', { name }).or(page.getByRole('checkbox', { name })).first();
  const size = page.viewportSize();
  // Wheel in the upper third: the storage notice sits at the bottom and does
  // not scroll the list.
  for (let i = 0; i < 20 && (await target.count()) === 0; i++) {
    await page.mouse.move(size.width / 2, size.height / 3);
    await page.mouse.wheel(0, size.height * 0.5);
    await page.waitForTimeout(400);
  }
  await target.waitFor({ state: 'attached', timeout: 15_000 });
  return target;
}

const dialog = (page) => page.getByRole('alertdialog', { name: 'Reichweitenmessung mit Google' });
const button = (page, name) => dialog(page).getByRole('button', { name });

async function main() {
  const server = await serve(WEB);
  const base = `http://127.0.0.1:${server.address().port}/`;
  const browser = await chromium.launch();
  try {
    if (args.mode === 'none') {
      const { context, google } = await newContext(browser);
      const page = await context.newPage();
      await boot(page, base);
      await page.waitForTimeout(6000);
      check(await defaultDenied(page), 'consent default "denied" in the data layer');
      check((await dialog(page).count()) === 0, 'no Google dialog without IDs');
      check(google.length === 0, `no request to Google without IDs (${google.length}: ${google.join(', ')})`);
      await context.close();
    } else {
      // Decline
      {
        const { context, google } = await newContext(browser);
        const page = await context.newPage();
        await boot(page, base);
        await dialog(page).waitFor({ state: 'attached', timeout: 30_000 });
        await page.waitForTimeout(3000);
        check(await defaultDenied(page), 'consent default "denied" before the choice');
        // Accessibility of the dialog (same rules as run.mjs).
        const axe = await new AxeBuilder({ page })
          .withTags(['wcag2a', 'wcag2aa', 'wcag2aaa', 'wcag21a', 'wcag21aa', 'wcag22aa', 'best-practice'])
          .analyze();
        check(
          axe.violations.length === 0,
          `axe in the Google dialog: ${axe.violations.length} violations ${axe.violations.map((v) => v.id).join(', ')}`,
        );
        check(google.length === 0, `no request to Google before consent (${google.join(', ')})`);
        await button(page, 'Ablehnen').evaluate((el) => el.click());
        await page.waitForTimeout(3000);
        check(google.length === 0, `no request to Google after "Ablehnen" (${google.join(', ')})`);
        await boot(page, base);
        await page.waitForTimeout(4000);
        check((await dialog(page).count()) === 0, 'no new dialog after "Ablehnen" and reload');
        check(google.length === 0, `no request after "Ablehnen" and reload (${google.join(', ')})`);
        await context.close();
      }
      // Allow
      {
        const { context, google } = await newContext(browser);
        const page = await context.newPage();
        await boot(page, base);
        await dialog(page).waitFor({ state: 'attached', timeout: 30_000 });
        check(google.length === 0, 'no request to Google before "Erlauben"');
        const gtm = page.waitForRequest((r) => r.url().startsWith('https://www.googletagmanager.com/gtm.js?id=GTM-TEST000'), {
          timeout: 15_000,
        });
        await button(page, 'Erlauben').evaluate((el) => el.click());
        check(await gtm.then(() => true, () => false), 'gtm.js is requested after "Erlauben" (intercepted)');
        const update = await page.evaluate(() =>
          (window.dataLayer || []).some((e) => e && e[0] === 'consent' && e[1] === 'update' && e[2]?.analytics_storage === 'granted'),
        );
        check(update, 'consent update analytics_storage=granted before loading');
        const adsGranted = await page.evaluate(() =>
          (window.dataLayer || []).some((e) => e && e[0] === 'consent' && e[2] && (e[2].ad_storage === 'granted' || e[2].ad_user_data === 'granted')),
        );
        check(!adsGranted, 'advertising categories stay denied');
        const before = google.length;
        const again = page.waitForRequest((r) => r.url().includes('googletagmanager.com/gtm.js'), { timeout: 30_000 });
        await page.reload({ waitUntil: 'load' });
        check(await again.then(() => true, () => false), 'stored consent: loaded again after reload');
        await page.waitForTimeout(1000); // the route handler runs after the request event
        check(google.length > before, 'second request intercepted');
        check(google.every((u) => /^https:\/\/www\.googletagmanager\.com\//.test(u)), `only googletagmanager.com requested (${[...new Set(google)].join(', ')})`);

        // Revoke in the same session (settings): cookies gone, page
        // reloads, afterwards no request to Google any more.
        await boot(page, base);
        await setGaCookies(page);
        await openSettings(page);
        const toggle = await findSwitch(page);
        check((await toggle.getAttribute('aria-checked')) === 'true', 'the "Reichweitenmessung mit Google" switch is on');
        const reloaded = page.waitForEvent('load', { timeout: 15_000 });
        const beforeRevoke = google.length;
        await toggle.evaluate((el) => el.click());
        check(await reloaded.then(() => true, () => false), 'revoking reloads the page (the loaded Google tag is discarded)');
        await boot(page, base);
        await page.waitForTimeout(4000);
        check((await page.evaluate(() => localStorage.getItem('linefm.googleAnalytics'))) === 'denied', 'revocation stored ("denied")');
        const left = await gaCookies(page);
        check(left.length === 0, `no _ga-/_gid-/_gat cookies after revoking (${left.join(', ')})`);
        check(await page.evaluate(() => document.cookie.includes('linefm_test=1')), 'foreign cookies stay untouched');
        check(google.length === beforeRevoke, `no further request to Google after revoking (${google.slice(beforeRevoke).join(', ')})`);
        check((await dialog(page).count()) === 0, 'no new dialog after revoking');
        await context.close();
      }
      // Revoking via the JS interface: GA4 is switched off immediately.
      {
        const { context } = await newContext(browser);
        const page = await context.newPage();
        await page.goto(base, { waitUntil: 'load' });
        await page.evaluate(() => {
          localStorage.setItem('linefm.googleAnalytics', 'granted');
        });
        await boot(page, base);
        await page.waitForFunction(() => (window.dataLayer || []).some((e) => e && e.event === 'gtm.js'), null, { timeout: 30_000 });
        await setGaCookies(page);
        const state = await page.evaluate(() => {
          window.linefmAnalytics.deny();
          return {
            configured: window['ga-disable-G-TEST000000'] === true,
            fromCookie: window['ga-disable-G-COOKIE1'] === true,
            cookies: document.cookie,
          };
        });
        check(state.configured, "deny(): window['ga-disable-G-TEST000000'] = true");
        check(state.fromCookie, 'deny(): ID from the _ga_<ID> cookie is switched off as well');
        check(!/(^|; )_g(a|id|at)/.test(state.cookies), `deny(): cookies deleted immediately (${state.cookies})`);
        await context.close();
      }
    }
  } finally {
    await browser.close();
    server.close();
  }
  console.log(failures.length === 0 ? 'Network check: all good' : `Network check: ${failures.length} violations`);
  process.exit(failures.length === 0 ? 0 : 1);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
