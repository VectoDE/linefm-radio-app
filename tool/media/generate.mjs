// Renders the web share images (Open Graph 1200x630, Twitter 1200x600) for every
// page and language listed in social_images.json, with Playwright.
//
// Usage (in tool/media, after npm ci):
//   node generate.mjs [--repo=../..] [--out=<dir>] [--channel=msedge]
// --out      target directory (default: <repo>/web/social)
// --channel  browser channel, for example msedge on Windows; default is the
//            Chromium that "npx playwright install chromium" provides.
// --quantize reduce each PNG to 256 colours with ImageMagick ("magick" on PATH),
//            about a quarter of the size; used for the copy committed to web/social/.
//
// Each image is checked for text overflow and elements outside the frame;
// any finding ends the run with exit code 1. No image shows a version number.
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';
import { buildJobs } from './jobs.mjs';
import { loadAssets, renderHtml } from './template.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const arg = (name, fallback) => {
  const hit = process.argv.find((a) => a.startsWith(`--${name}=`));
  return hit ? hit.slice(name.length + 3) : fallback;
};
const repo = path.resolve(arg('repo', path.join(here, '..', '..')));
const spec = JSON.parse(fs.readFileSync(path.join(here, 'social_images.json'), 'utf8'));
const outDir = path.resolve(arg('out', path.join(repo, spec.outDir)));
const channel = arg('channel', undefined);
const quantize = process.argv.includes('--quantize');

const jobs = buildJobs(spec);
const assets = loadAssets(repo);
fs.mkdirSync(outDir, { recursive: true });
const browser = await chromium.launch(channel ? { channel } : {});
const page = await browser.newPage();
let failed = 0;
for (const job of jobs) {
  await page.setViewportSize({ width: job.width, height: job.height });
  await page.setContent(renderHtml(job, assets));
  await page.waitForSelector('body[data-ready="1"]');
  const problems = await page.evaluate(([w, h]) => [...document.querySelectorAll('.fit,.icon')].flatMap((e) => {
    const r = e.getBoundingClientRect();
    const out = [];
    if (e.scrollWidth > e.clientWidth + 1 || e.scrollHeight > e.clientHeight + 1) out.push(`overflow:${e.className}`);
    if (r.left < 0 || r.top < 0 || r.right > w || r.bottom > h) out.push(`outside:${e.className}`);
    return out;
  }), [job.width, job.height]);
  const file = path.join(outDir, job.file);
  await page.screenshot({ path: file, clip: { x: 0, y: 0, width: job.width, height: job.height } });
  if (quantize) execFileSync('magick', [file, '-strip', '-colors', '256', '-define', 'png:compression-level=9', file]);
  if (problems.length) failed += 1;
  console.log(`${problems.length ? 'FAIL' : 'ok  '} ${job.file} ${problems.join(' ')}`);
}
await browser.close();
console.log(`${jobs.length} images written to ${outDir}`);
process.exit(failed ? 1 : 0);
