// Captures the web surfaces of inventory.json with Playwright.
//
//   node web_screens.mjs --base http://127.0.0.1:8080/ --out ../../build/screenshots [--app] [--channel msedge]
//
// --base     URL of the built web app (or of web/ served statically)
// --out      capture tree; files go to <out>/web/<surface>__<state>__<theme>__<lang>.png
// --app      also capture the Flutter app after the start button (needs a build with
//            --dart-define=SCREENSHOT_MODE=true, profile mode)
// --channel  browser channel, for example msedge on Windows
//
// Every combination of theme (color-scheme emulation) and language (?lang= and the
// browser locale) that the inventory expects for the web platform is written.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';
import { chromium } from 'playwright';

const here = path.dirname(fileURLToPath(import.meta.url));
const { values: args } = parseArgs({
  options: {
    base: { type: 'string', default: 'http://127.0.0.1:8080/' },
    out: { type: 'string', default: 'out' },
    app: { type: 'boolean', default: false },
    channel: { type: 'string', default: '' },
  },
});

const inventory = JSON.parse(fs.readFileSync(path.join(here, 'inventory.json'), 'utf8'));
const web = inventory.platforms.web;
const base = args.base.endsWith('/') ? args.base : `${args.base}/`;
const outDir = path.resolve(args.out, 'web');
fs.mkdirSync(outDir, { recursive: true });

/** Path of a static page per language: German at /<id>/, English at /<id>/en/. */
const pagePath = (id, lang) => (lang === 'en' ? `${id}/en/` : `${id}/`);

const browser = await chromium.launch(args.channel ? { channel: args.channel } : {});
let written = 0;
let failed = 0;

async function capture(surface, state, theme, lang) {
  const context = await browser.newContext({
    viewport: web.viewport,
    colorScheme: theme === 'light' ? 'light' : 'dark',
    locale: lang === 'de' ? 'de-DE' : 'en-US',
    reducedMotion: 'reduce',
  });
  const page = await context.newPage();
  try {
    if (surface.id === 'start-shell') {
      await page.goto(`${base}?lang=${lang}`, { waitUntil: 'domcontentloaded' });
      await page.waitForSelector('#static-shell', { state: 'visible' });
    } else if (surface.id === 'app-start') {
      if (!args.app) return;
      await page.goto(`${base}?lang=${lang}`, { waitUntil: 'domcontentloaded' });
      const start = page.locator('#start-app.ready');
      if (await start.count()) await start.click();
      await page.waitForSelector('flt-glass-pane', { timeout: 60000 });
      await page.waitForTimeout(3000);
    } else {
      await page.goto(`${base}${pagePath(surface.id, lang)}`, { waitUntil: 'load' });
    }
    await page.evaluate(() => document.fonts.ready);
    const file = path.join(outDir, `${surface.id}__${state}__${theme}__${lang}.png`);
    await page.screenshot({ path: file });
    written += 1;
    console.log(`ok   ${path.relative(process.cwd(), file)}`);
  } catch (error) {
    failed += 1;
    console.error(`FAIL ${surface.id} ${theme} ${lang}: ${error.message}`);
  } finally {
    await context.close();
  }
}

for (const surface of web.surfaces) {
  const themes = surface.themes ?? web.themes ?? inventory.themes;
  const langs = surface.languages ?? web.languages ?? inventory.languages;
  for (const state of surface.states) {
    for (const theme of themes) {
      for (const lang of langs) await capture(surface, state, theme, lang);
    }
  }
}
await browser.close();
console.log(`${written} captures, ${failed} failed`);
process.exit(failed ? 1 : 0);
