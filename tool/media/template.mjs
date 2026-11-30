// HTML template for the web share images (style E: tilted station-logo wall on
// the right, copy on the left). Assets are embedded as data URLs so the page
// renders without a server.
import fs from 'node:fs';
import path from 'node:path';

const STATIONS = ['main', 'rap', 'gaming', 'lofi', 'radio3fm', 'fobfm'];
const MOSAIC = ['lofi', 'rap', 'gaming', 'main', 'fobfm', 'radio3fm', 'rap', 'gaming', 'lofi', 'radio3fm', 'main', 'fobfm'];

export const THEMES = {
  dark: { bg: '#0F1221', text: '#FFFFFF', muted: '#A4A7B6', soft: '#C9CCD8', faint: '#898DA1', fade: '15,18,33', shadow: 'rgba(0,0,0,.7)' },
  light: { bg: '#F4F5FA', text: '#0F1221', muted: '#565A6E', soft: '#3A3E52', faint: '#565A6E', fade: '244,245,250', shadow: 'rgba(15,18,33,.28)' },
};

/** Reads the fonts, the app icon and the station logos from the repository. */
export function loadAssets(repo) {
  const b64 = (p) => fs.readFileSync(path.join(repo, p)).toString('base64');
  const png = (p) => `data:image/png;base64,${b64(p)}`;
  return {
    fonts: `
@font-face{font-family:Syncopate;font-weight:700;src:url(data:font/ttf;base64,${b64('assets/fonts/Syncopate-Bold.ttf')})}
@font-face{font-family:Poppins;font-weight:400;src:url(data:font/ttf;base64,${b64('assets/fonts/Poppins-Regular.ttf')})}
@font-face{font-family:Poppins;font-weight:600;src:url(data:font/ttf;base64,${b64('assets/fonts/Poppins-SemiBold.ttf')})}`,
    icon: png('assets/branding/icon_1024.png'),
    stations: Object.fromEntries(STATIONS.map((s) => [s, png(`assets/images/stations/${s}.png`)])),
  };
}

const escape = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);

// Shrinks every .fit element until its text fits its box (no clipping), then marks the page ready.
const FIT = `<script>
document.fonts.ready.then(()=>{for(const e of document.querySelectorAll('.fit')){let s=parseFloat(getComputedStyle(e).fontSize);
while((e.scrollWidth>e.clientWidth+1||e.scrollHeight>e.clientHeight+1)&&s>8){s-=1;e.style.fontSize=s+'px';}}
document.body.dataset.ready='1';});</script>`;

/** Full HTML page for one job (see jobs.mjs). */
export function renderHtml(job, assets) {
  const { width: w, height: h, text } = job;
  const c = THEMES[job.theme];
  const k = Math.min(w / 1280, h / 640);
  const tile = Math.round(236 * (h / 640));
  const gap = Math.round(tile * 0.085);
  const pad = Math.round(84 * k);
  const copyW = Math.round(w * 0.46) - pad;
  const tiles = MOSAIC.map((s) => `<img src="${assets.stations[s]}" alt="">`).join('');
  const titleSize = Math.round(78 * k);
  const css = `${assets.fonts}
*{margin:0;box-sizing:border-box}html,body{width:${w}px;height:${h}px;overflow:hidden}
body{background:${c.bg};color:${c.text};font-family:Poppins,sans-serif;position:relative}
.sync{font-family:Syncopate,sans-serif;font-weight:700;text-transform:uppercase}.fit{overflow:hidden;white-space:nowrap}
.grid{position:absolute;left:${Math.round(w * 0.44)}px;top:${Math.round(-tile * 0.42)}px;display:grid;grid-template-columns:repeat(3,${tile}px);gap:${gap}px;transform:rotate(-12deg);transform-origin:0 0}
.grid img{width:${tile}px;height:${tile}px;border-radius:${Math.round(tile * 0.135)}px;box-shadow:0 ${Math.round(tile * 0.1)}px ${Math.round(tile * 0.21)}px -${Math.round(tile * 0.05)}px ${c.shadow}}
.fade{position:absolute;inset:0;background:linear-gradient(90deg,${c.bg} 36%,rgba(${c.fade},.86) 48%,rgba(${c.fade},0) 70%)}
.copy{position:absolute;left:${pad}px;top:0;bottom:0;width:${copyW}px;display:flex;flex-direction:column;justify-content:center}
.icon{width:${Math.round(84 * k)}px;height:${Math.round(84 * k)}px;border-radius:${Math.round(20 * k)}px;margin-bottom:${Math.round(34 * k)}px}
.kick{font:600 ${Math.round(18 * k)}px Poppins;letter-spacing:.2em;text-transform:uppercase;color:${c.muted};margin-bottom:${Math.round(14 * k)}px;height:${Math.round(28 * k)}px}
h1{font-size:${titleSize}px;line-height:1.08;height:${Math.round(titleSize * 1.1)}px}
h1.second{color:${c.muted}}
.sub{font:400 ${Math.round(25 * k)}px/1.4 Poppins;color:${c.soft};margin-top:${Math.round(22 * k)}px;height:${Math.round(25 * k * 1.45)}px}
.foot{position:absolute;left:${pad}px;bottom:${Math.round(48 * k)}px;width:${copyW}px;height:${Math.round(26 * k)}px;font-size:${Math.round(17 * k)}px;color:${c.faint}}`;
  const body = `<div class="grid">${tiles}</div><div class="fade"></div>
<div class="copy"><img class="icon" src="${assets.icon}" alt="">
${text.kicker ? `<div class="kick fit">${escape(text.kicker)}</div>` : ''}
<h1 class="sync fit">${escape(text.title)}</h1>${text.title2 ? `<h1 class="sync fit second">${escape(text.title2)}</h1>` : ''}
<div class="sub fit">${escape(text.sub)}</div></div>
${text.foot ? `<div class="foot fit">${escape(text.foot)}</div>` : ''}`;
  return `<!doctype html><html><head><meta charset="utf-8"><style>${css}</style></head><body>${body}${FIT}</body></html>`;
}
