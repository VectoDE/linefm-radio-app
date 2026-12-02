// Playwright test of the screenshot gallery: builds a small capture tree with
// shots.py, opens the generated index.html and checks filters, counter and
// the URL state.   node --test gallery.test.mjs   (BROWSER_CHANNEL=msedge on Windows)
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { after, before, test } from 'node:test';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { chromium } from 'playwright';

const here = path.dirname(fileURLToPath(import.meta.url));
// 1x1 transparent PNG
const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==', 'base64');
const FILES = [
  'android/player__default__dark__de.png',
  'android/player__error__light__en.png',
  'web/start-shell__default__dark__en.png',
];

let root;
let browser;

before(async () => {
  root = fs.mkdtempSync(path.join(os.tmpdir(), 'gallery-'));
  for (const rel of FILES) {
    fs.mkdirSync(path.dirname(path.join(root, rel)), { recursive: true });
    fs.writeFileSync(path.join(root, rel), PNG);
  }
  execFileSync(process.env.PYTHON ?? 'python3', ['-I', path.join(here, 'shots.py'), 'gallery', root]);
  const channel = process.env.BROWSER_CHANNEL;
  browser = await chromium.launch(channel ? { channel } : {});
});

after(async () => {
  await browser?.close();
  fs.rmSync(root, { recursive: true, force: true });
});

const open = async (query = '') => {
  const page = await browser.newPage();
  await page.goto(`${pathToFileURL(path.join(root, 'index.html')).href}${query}`);
  return page;
};
const visible = (page) => page.locator('#grid li:not([hidden])').count();

test('shows every capture and the count', async () => {
  const page = await open();
  assert.equal(await visible(page), 3);
  assert.equal(await page.locator('#count').innerText(), '3 of 3 screenshots');
});

test('platform, language, theme and state filters narrow the grid', async () => {
  const page = await open();
  await page.selectOption('#f-platform', 'android');
  assert.equal(await visible(page), 2);
  await page.selectOption('#f-theme', 'light');
  assert.equal(await visible(page), 1);
  await page.selectOption('#f-state', 'error');
  assert.equal(await visible(page), 1);
  await page.selectOption('#f-lang', 'de');
  assert.equal(await visible(page), 0);
  assert.equal(await page.locator('#none').isVisible(), true);
});

test('the filter state is kept in the URL and restored', async () => {
  const page = await open('?lang=en&theme=dark');
  assert.equal(await visible(page), 1);
  assert.equal(await page.locator('#f-lang').inputValue(), 'en');
});

test('every image has alt text and the filters have labels', async () => {
  const page = await open();
  const noAlt = await page.locator('img:not([alt]), img[alt=""]').count();
  assert.equal(noAlt, 0);
  for (const key of ['platform', 'lang', 'theme', 'state']) {
    assert.ok(await page.locator(`label:has(#f-${key})`).count());
  }
});
