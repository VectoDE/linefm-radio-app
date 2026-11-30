// Web app manifest and installability, checked the way Chrome DevTools does:
// the Application panel shows Page.getAppManifest errors and
// Page.getInstallabilityErrors. Lighthouse dropped its PWA category in
// version 12, so this script asks Chromium directly over CDP.
//
// Fails when the manifest has a parse or validation error, when Chromium
// reports any installability error, or when the screenshots (narrow and wide)
// or shortcuts are missing.
//
// Usage (after flutter build web and postbuild):
//   cd tool/a11y && node installability.mjs --web ../../build/web --out out-install
//
// Result: out-install/installability.json

import { createReadStream, existsSync, mkdirSync, mkdtempSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { extname, join, normalize, resolve, sep } from 'node:path';
import { parseArgs } from 'node:util';

import { chromium } from 'playwright';

const { values: args } = parseArgs({
  options: {
    web: { type: 'string', default: '../../build/web' },
    out: { type: 'string', default: 'out-install' },
  },
});

const WEB = resolve(args.web);
const OUT = resolve(args.out);
const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json',
  '.webmanifest': 'application/manifest+json',
  '.wasm': 'application/wasm',
  '.png': 'image/png',
  '.webp': 'image/webp',
  '.svg': 'image/svg+xml',
  '.css': 'text/css; charset=utf-8',
};

function serve(root) {
  const server = createServer((req, res) => {
    let decoded;
    try {
      decoded = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    } catch {
      res.writeHead(400).end();
      return;
    }
    const path = normalize(join(root, decoded));
    if (!path.startsWith(root + sep) && path !== root) {
      res.writeHead(403).end();
      return;
    }
    const file = existsSync(path) && statSync(path).isDirectory() ? join(path, 'index.html') : path;
    if (!existsSync(file)) {
      res.writeHead(404).end();
      return;
    }
    res.writeHead(200, { 'Content-Type': MIME[extname(file)] ?? 'application/octet-stream' });
    createReadStream(file).pipe(res);
  });
  return new Promise((ok) => server.listen(0, '127.0.0.1', () => ok(server)));
}

const server = await serve(WEB);
const base = `http://127.0.0.1:${server.address().port}`;
mkdirSync(OUT, { recursive: true });
// Full Chromium (channel "chromium"): the headless shell answers every
// installability query with an empty list. A persistent profile, because an
// incognito context is never installable.
const profile = mkdtempSync(join(tmpdir(), 'linefm-install-'));
const context = await chromium.launchPersistentContext(profile, { channel: 'chromium' });
const failures = [];
let report = {};
try {
  const page = context.pages()[0] ?? (await context.newPage());
  const response = await page.goto(`${base}/`, { waitUntil: 'load' });
  if (!response?.ok()) throw new Error(`index.html not served: ${response?.status()}`);
  const cdp = await context.newCDPSession(page);
  const manifest = await cdp.send('Page.getAppManifest');
  // Installability needs the manifest icons fetched; retry briefly while
  // Chromium is still loading them.
  let installability = { installabilityErrors: [] };
  for (let i = 0; i < 10; i++) {
    installability = await cdp.send('Page.getInstallabilityErrors');
    if (installability.installabilityErrors.length === 0) break;
    await page.waitForTimeout(500);
  }
  const data = manifest.data ? JSON.parse(manifest.data) : {};
  const factors = new Set((data.screenshots ?? []).map((s) => s.form_factor));
  for (const e of manifest.errors ?? []) failures.push(`manifest${e.critical ? ' (critical)' : ''}: ${e.message}`);
  for (const e of installability.installabilityErrors) {
    const extra = (e.errorArguments ?? []).map((a) => `${a.name}=${a.value}`).join(', ');
    failures.push(`not installable: ${e.errorId}${extra ? ` (${extra})` : ''}`);
  }
  if (!manifest.url) failures.push('no manifest linked from index.html');
  for (const f of ['narrow', 'wide']) if (!factors.has(f)) failures.push(`no screenshot with form_factor "${f}"`);
  if (!(data.shortcuts ?? []).length) failures.push('no shortcuts');
  report = {
    manifestUrl: manifest.url,
    manifestErrors: manifest.errors ?? [],
    installabilityErrors: installability.installabilityErrors,
    screenshots: (data.screenshots ?? []).map((s) => ({ src: s.src, sizes: s.sizes, form_factor: s.form_factor })),
    shortcuts: (data.shortcuts ?? []).map((s) => s.url),
    browser: context.browser()?.version() ?? (await page.evaluate(() => navigator.userAgent)),
  };
} catch (error) {
  failures.push(String(error).split('\n')[0]);
} finally {
  await context.close();
  server.close();
  rmSync(profile, { recursive: true, force: true });
}

writeFileSync(join(OUT, 'installability.json'), JSON.stringify({ ...report, failures }, null, 2));
for (const f of failures) console.log(`FAIL ${f}`);
console.log(
  failures.length
    ? `installability: ${failures.length} problem(s)`
    : `installability: ok (manifest without errors, installable, ${report.screenshots.length} screenshots, ${report.shortcuts.length} shortcuts)`,
);
process.exitCode = failures.length ? 1 : 0;
