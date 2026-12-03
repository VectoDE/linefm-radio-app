// Renders the repository social preview (1280x640) from the newest captures.
//
//   node social_preview.mjs --out social-preview.png [--phone phone.png] [--desktop desktop.png] [--channel msedge]
//
// Left: icon, word mark and claim. Right: the newest phone and desktop player
// captures (if given; without them the station logo wall stands in). GitHub has no
// API for the repository social preview, so the owner uploads the file in the
// browser (Settings > General > Social preview).
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';
import { chromium } from 'playwright';
import { loadAssets } from '../media/template.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const repo = path.resolve(here, '..', '..');
const { values: args } = parseArgs({
  options: {
    out: { type: 'string', default: 'social-preview.png' },
    phone: { type: 'string', default: '' },
    desktop: { type: 'string', default: '' },
    channel: { type: 'string', default: '' },
  },
});

const dataUrl = (file) => `data:image/png;base64,${fs.readFileSync(file).toString('base64')}`;
const assets = loadAssets(repo);
const phone = args.phone && fs.existsSync(args.phone) ? dataUrl(args.phone) : null;
const desktop = args.desktop && fs.existsSync(args.desktop) ? dataUrl(args.desktop) : null;
const wall = ['main', 'rap', 'gaming', 'lofi', 'radio3fm', 'fobfm']
  .map((s) => `<img class="logo" src="${assets.stations[s]}" alt="">`)
  .join('');

const html = `<!doctype html><html><head><meta charset="utf-8"><style>${assets.fonts}
*{margin:0;box-sizing:border-box}html,body{width:1280px;height:640px;overflow:hidden}
body{background:#0F1221;color:#fff;font-family:Poppins,sans-serif;position:relative}
.copy{position:absolute;left:80px;top:0;bottom:0;width:520px;display:flex;flex-direction:column;justify-content:center}
.icon{width:88px;height:88px;border-radius:22px;margin-bottom:32px}
h1{font-family:Syncopate,sans-serif;font-weight:700;font-size:64px;line-height:1.1;text-transform:uppercase}
h1 span{color:#A4A7B6}
p{font-size:26px;line-height:1.4;color:#C9CCD8;margin-top:20px}
.foot{position:absolute;left:80px;bottom:44px;font-size:17px;color:#898DA1}
.desktop{position:absolute;left:640px;top:96px;width:560px;border-radius:14px;box-shadow:0 30px 60px -20px rgba(0,0,0,.7);border:1px solid #3A3E52}
.phone{position:absolute;left:1000px;top:150px;width:210px;border-radius:26px;box-shadow:0 30px 60px -20px rgba(0,0,0,.8);border:3px solid #3A3E52}
.wall{position:absolute;left:660px;top:90px;display:grid;grid-template-columns:repeat(3,170px);gap:20px;transform:rotate(-8deg)}
.logo{width:170px;height:170px;border-radius:24px;box-shadow:0 18px 30px -12px rgba(0,0,0,.7)}
</style></head><body>
<div class="copy"><img class="icon" src="${assets.icon}" alt="">
<h1>LINEFM<br><span>Radio</span></h1><p>Six stations. One tap. Every screen.</p></div>
<div class="foot">Android · iOS · Windows · macOS · Linux · Web</div>
${desktop || phone ? `${desktop ? `<img class="desktop" src="${desktop}" alt="">` : ''}${phone ? `<img class="phone" src="${phone}" alt="">` : ''}` : `<div class="wall">${wall}</div>`}
<script>document.fonts.ready.then(()=>{document.body.dataset.ready='1'})</script>
</body></html>`;

const browser = await chromium.launch(args.channel ? { channel: args.channel } : {});
const page = await browser.newPage({ viewport: { width: 1280, height: 640 } });
await page.setContent(html);
await page.waitForSelector('body[data-ready="1"]');
await page.screenshot({ path: args.out, clip: { x: 0, y: 0, width: 1280, height: 640 } });
await browser.close();
console.log(`wrote ${args.out} (1280x640)`);
