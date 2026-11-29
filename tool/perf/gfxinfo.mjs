// Parses the text of `adb shell dumpsys gfxinfo <package>` into numbers.
//
//   node gfxinfo.mjs < dump.txt      (prints JSON)
//
// Fields: totalFrames, jankyFrames, jankyPct, p50Ms, p90Ms, p95Ms, p99Ms.
// A field missing from the dump is null. Node standard library only.

import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const number = (text, re) => {
  const m = text.match(re);
  return m ? Number(m[1]) : null;
};

/** @param {string} text */
export function parseGfxinfo(text) {
  // Only the first block: later blocks repeat the numbers per window/layer.
  const t = String(text ?? '');
  return {
    totalFrames: number(t, /Total frames rendered:\s*(\d+)/),
    jankyFrames: number(t, /Janky frames:\s*(\d+)/),
    jankyPct: number(t, /Janky frames:\s*\d+\s*\(([\d.]+)%\)/),
    p50Ms: number(t, /50th percentile:\s*([\d.]+)ms/),
    p90Ms: number(t, /90th percentile:\s*([\d.]+)ms/),
    p95Ms: number(t, /95th percentile:\s*([\d.]+)ms/),
    p99Ms: number(t, /99th percentile:\s*([\d.]+)ms/),
  };
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  process.stdout.write(`${JSON.stringify(parseGfxinfo(readFileSync(0, 'utf8')))}\n`);
}
