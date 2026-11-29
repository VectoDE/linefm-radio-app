// Station list check of a web build made from a changed config/stations.yaml.
//
// CI builds the web app after tool/ci/apply_station_variant.sh copied the
// variant (test/fixtures/stations/stations_variant.yaml) over
// config/stations.yaml: "fobfm" removed, "teststation" added. This check proves
// that the built app follows the file:
//   1. build/web/assets/config/stations.yaml lists exactly the variant,
//   2. the station list in the running app shows a card for the new station and
//      none for the removed one.
//
// Usage (after flutter build web, fetch_font_fallback and postbuild):
//   cd tool/a11y && npm ci && npx playwright install --with-deps chromium
//   node stations_variant.mjs --web ../../build/web --out out-stations

import { createReadStream, existsSync, mkdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { extname, join, normalize, resolve, sep } from 'node:path';
import { parseArgs } from 'node:util';

import { chromium } from 'playwright';

const { values: args } = parseArgs({
  options: {
    web: { type: 'string', default: '../../build/web' },
    out: { type: 'string', default: 'out-stations' },
  },
});

const WEB = resolve(args.web);
const OUT = resolve(args.out);
const EXPECTED = ['linefm', 'linefmrap', 'linefmgaming', 'linefmlofi', 'radio3fm', 'teststation'];
const ADDED_NAME = 'Variant Test FM';
const REMOVED_NAME = 'FobFM';
const REMOVED_SLUG = 'fobfm';

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.wasm': 'application/wasm',
  '.json': 'application/json',
  '.yaml': 'text/yaml; charset=utf-8',
  '.png': 'image/png',
  '.svg': 'image/svg+xml',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff2': 'font/woff2',
  '.txt': 'text/plain; charset=utf-8',
  '.webmanifest': 'application/manifest+json',
  '.bin': 'application/octet-stream',
};

const failures = [];
function check(ok, what) {
  console.log(`${ok ? 'OK  ' : 'FAIL'} ${what}`);
  if (!ok) failures.push(what);
}

/** Static server like the hosting targets: folder -> index.html, paths without extension -> SPA. */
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
    res.writeHead(200, {
      'Content-Type': MIME[extname(path)] ?? 'application/octet-stream',
      'Cache-Control': 'no-cache',
    });
    createReadStream(path).pipe(res);
  });
  return new Promise((ok) => server.listen(0, '127.0.0.1', () => ok(server)));
}

/** Slugs of the bundled list file, in file order. */
function slugsOf(text) {
  return [...text.matchAll(/^\s*-\s*kuerzel:\s*([a-z0-9_-]+)\s*$/gm)].map((m) => m[1]);
}

mkdirSync(OUT, { recursive: true });

// 1. The file inside the build output.
const bundled = join(WEB, 'assets', 'config', 'stations.yaml');
check(existsSync(bundled), `build contains assets/config/stations.yaml`);
const text = existsSync(bundled) ? readFileSync(bundled, 'utf8') : '';
const slugs = slugsOf(text);
check(
  JSON.stringify(slugs) === JSON.stringify(EXPECTED),
  `bundled list is the variant (${slugs.join(', ')})`,
);
check(!slugs.includes(REMOVED_SLUG), `bundled list has no ${REMOVED_SLUG}`);
check(text.includes(ADDED_NAME), `bundled list has the name "${ADDED_NAME}"`);

// 2. The running app.
const server = await serve(WEB);
const base = `http://127.0.0.1:${server.address().port}/`;
const browser = await chromium.launch();
try {
  const context = await browser.newContext({
    viewport: { width: 1280, height: 800 },
    locale: 'de-DE',
    reducedMotion: 'reduce',
  });
  // Behave like a returning visitor: the app starts on load (as in run.mjs).
  await context.addInitScript(() => {
    try {
      localStorage.setItem('linefm.started', '1');
    } catch {
      /* no storage */
    }
  });
  const page = await context.newPage();
  const problems = [];
  page.on('pageerror', (e) => problems.push(`pageerror: ${e.message}`));
  await page.goto(base, { waitUntil: 'load' });
  await page.waitForSelector('flt-semantics-placeholder, flt-semantics', {
    state: 'attached',
    timeout: 60_000,
  });
  await page.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
  await page.waitForFunction(() => document.querySelectorAll('flt-semantics').length > 10, null, {
    timeout: 30_000,
  });
  // Cards carry the station name in their accessible name.
  const added = page.getByRole('button', { name: new RegExp(`^${ADDED_NAME}`) }).first();
  await added.waitFor({ state: 'attached', timeout: 30_000 });
  await page.waitForTimeout(1500);
  await page.screenshot({ path: join(OUT, 'stations-variant-web.png') });

  const names = await page.evaluate(() =>
    [...document.querySelectorAll('flt-semantics')]
      .map((el) => (el.getAttribute('aria-label') || el.textContent || '').trim())
      .filter(Boolean),
  );
  const cards = names.filter((n) => /^(LineFM|Radio3FM|FobFM|Variant Test FM)/.test(n));
  writeFileSync(join(OUT, 'stations-variant-web.txt'), cards.join('\n') + '\n');
  console.log(`Names in the accessibility tree:\n  ${cards.join('\n  ')}`);
  check(names.some((n) => n.startsWith(ADDED_NAME)), `list shows "${ADDED_NAME}"`);
  check(!names.some((n) => n.includes(REMOVED_NAME)), `list shows no "${REMOVED_NAME}"`);
  for (const name of ['LineFM +MAIN', 'LineFM +RAP', 'LineFM +GAMING', 'LineFM +LOFI', 'Radio3FM']) {
    check(names.some((n) => n.startsWith(name)), `list still shows "${name}"`);
  }
  check(problems.length === 0, `no page errors ${problems.join('; ')}`);
} finally {
  await browser.close();
  server.close();
}

if (failures.length > 0) {
  console.error(`\n${failures.length} check(s) failed.`);
  process.exit(1);
}
console.log('\nAll checks passed.');
