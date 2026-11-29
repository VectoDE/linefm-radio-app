// Web icon evidence: favicon, apple-touch-icon and every icon of the web app
// manifest (any and maskable), rendered at real size on a light and a dark
// background. Fails when an icon is missing, is not a PNG, or its pixel size
// differs from the declared one.
//
// Usage (after flutter build web and postbuild):
//   cd tool/a11y && node icons.mjs --web ../../build/web --out out-icons
//
// Result: out-icons/icons.json, one screenshot per icon and background
// (<name>-light.png, <name>-dark.png) and sheet-light.png / sheet-dark.png.

import { createReadStream, existsSync, mkdirSync, statSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { basename, extname, join, normalize, resolve, sep } from 'node:path';
import { parseArgs } from 'node:util';

import { chromium } from 'playwright';

const { values: args } = parseArgs({
  options: {
    web: { type: 'string', default: '../../build/web' },
    out: { type: 'string', default: 'out-icons' },
  },
});

const WEB = resolve(args.web);
const OUT = resolve(args.out);
const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.json': 'application/json',
  '.webmanifest': 'application/manifest+json',
  '.png': 'image/png',
  '.svg': 'image/svg+xml',
};
const BACKGROUNDS = { light: '#ffffff', dark: '#0f1221' };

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
const browser = await chromium.launch();
const failures = [];
const icons = [];
try {
  const page = await browser.newPage();
  const response = await page.goto(`${base}/index.html`, { waitUntil: 'domcontentloaded' });
  if (!response?.ok()) throw new Error(`index.html not served: ${response?.status()}`);

  // Icons the page declares, plus the ones in the manifest.
  const links = await page.$$eval('link[rel~="icon"], link[rel="apple-touch-icon"]', (nodes) =>
    nodes.map((n) => ({ rel: n.getAttribute('rel'), href: n.getAttribute('href'), sizes: n.getAttribute('sizes') })));
  const manifestHref = await page.$eval('link[rel="manifest"]', (n) => n.getAttribute('href'));
  const manifest = await (await page.request.get(new URL(manifestHref, `${base}/`).href)).json();

  for (const l of links) {
    icons.push({ source: l.rel, href: l.href, sizes: l.sizes, purpose: 'any' });
  }
  for (const i of manifest.icons ?? []) {
    icons.push({ source: 'manifest', href: i.src, sizes: i.sizes, purpose: i.purpose ?? 'any' });
  }
  if (!icons.some((i) => i.purpose.includes('maskable'))) failures.push('no maskable icon in the manifest');

  for (const icon of icons) {
    const url = new URL(icon.href, `${base}/`).href;
    icon.name = `${icon.source}-${basename(icon.href, extname(icon.href))}`.replace(/[^A-Za-z0-9_-]/g, '_');
    const res = await page.request.get(url);
    if (!res.ok()) {
      failures.push(`${icon.href}: HTTP ${res.status()}`);
      continue;
    }
    if (!(res.headers()['content-type'] ?? '').startsWith('image/png')) {
      failures.push(`${icon.href}: not a PNG (${res.headers()['content-type']})`);
      continue;
    }
    const buf = await res.body();
    const w = buf.readUInt32BE(16);
    const h = buf.readUInt32BE(20);
    icon.actual = `${w}x${h}`;
    const declared = (icon.sizes ?? '').split(' ').filter((s) => s && s !== 'any');
    if (declared.length > 0 && !declared.includes(icon.actual)) {
      failures.push(`${icon.href}: declared ${declared.join(' ')} but is ${icon.actual}`);
    }
    if (declared.length === 0 && w !== h) failures.push(`${icon.href}: not square (${icon.actual})`);
    icon.dataUrl = `data:image/png;base64,${buf.toString('base64')}`;
    icon.w = w;
    icon.h = h;
  }

  const shot = await browser.newPage({ deviceScaleFactor: 1 });
  const ok = icons.filter((i) => i.dataUrl);
  for (const [theme, color] of Object.entries(BACKGROUNDS)) {
    const label = theme === 'light' ? '#222' : '#eee';
    for (const icon of ok) {
      const pad = 32;
      await shot.setViewportSize({ width: icon.w + pad * 2, height: icon.h + pad * 2 });
      await shot.setContent(`<body style="margin:0;background:${color}"><img src="${icon.dataUrl}" style="position:absolute;left:${pad}px;top:${pad}px;width:${icon.w}px;height:${icon.h}px"></body>`);
      await shot.screenshot({ path: join(OUT, `${icon.name}-${theme}.png`) });
    }
    const cells = ok
      .map((i) => `<figure style="margin:0;display:flex;flex-direction:column;align-items:center;gap:6px"><img src="${i.dataUrl}" width="${i.w}" height="${i.h}"><figcaption style="font:12px sans-serif;color:${label}">${i.name} ${i.actual} (${i.purpose})</figcaption></figure>`)
      .join('');
    await shot.setViewportSize({ width: 1400, height: 900 });
    await shot.setContent(`<body style="margin:0;padding:24px;background:${color};display:flex;flex-wrap:wrap;gap:24px;align-items:flex-end">${cells}</body>`);
    await shot.screenshot({ path: join(OUT, `sheet-${theme}.png`), fullPage: true });
  }
} finally {
  await browser.close();
  server.close();
}

writeFileSync(
  join(OUT, 'icons.json'),
  JSON.stringify(
    {
      commit: process.env.GITHUB_SHA ?? 'local',
      icons: icons.map(({ dataUrl, ...rest }) => rest),
      failures,
    },
    null,
    2,
  ),
);
for (const f of failures) console.error(`::error::${f}`);
console.log(`${icons.length} icons checked, ${failures.length} failures`);
process.exit(failures.length === 0 ? 0 : 1);
