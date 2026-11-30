// Frame times from `adb shell dumpsys SurfaceFlinger --latency <layer>`.
//
//   node sf_latency.mjs < dumps.txt      (prints JSON)
//
// Flutter draws into its own surface, outside the Android view renderer,
// so `dumpsys gfxinfo` counts no frames for it. SurfaceFlinger records the
// present time of every buffer a layer shows (ring of about 128 entries),
// for any build, without code in the app.
//
// Input: one or more dumps concatenated (one per gesture, the ring is
// cleared before each). A dump starts with the refresh period in ns on a
// line of its own, followed by lines "desiredPresent actualPresent
// frameReady" in ns. Rows with 0 or INT64_MAX are pending and skipped.
//
// Per dump the frame time is the gap between consecutive actual present
// times. A dump covers one gesture window of a few seconds, so gaps are
// never compared across dumps; gaps above IDLE_MS are still dropped as
// idle time. The limit is high on purpose: the CI emulator renders with
// SwiftShader on the CPU and presents a frame only every 300 to 600 ms,
// so a limit near one vsync would discard every real frame.
// A frame is janky when its gap exceeds 1.5 refresh periods (at least one
// vsync missed).
//
// Fields: presentedFrames (buffers shown), totalFrames (frame times
// measured), jankyFrames, jankyPct, p50Ms, p90Ms, p95Ms, p99Ms, refreshMs.
// Without frame times the time fields are null.
// Node standard library only.

import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

export const IDLE_MS = 2000;
const PENDING = 9223372036854775807n;

/** @param {number[]} sorted @param {number} p */
const percentile = (sorted, p) => {
  if (sorted.length === 0) return null;
  const i = Math.min(sorted.length - 1, Math.ceil((p / 100) * sorted.length) - 1);
  return Math.round(sorted[Math.max(0, i)] * 100) / 100;
};

/** @param {string} text */
export function parseSfLatency(text) {
  const blocks = [];
  let refreshNs = null;
  for (const raw of String(text ?? '').split(/\r?\n/)) {
    const parts = raw.trim().split(/\s+/).filter(Boolean);
    if (parts.length === 1 && /^\d+$/.test(parts[0])) {
      refreshNs = Number(parts[0]);
      blocks.push({ refreshNs, present: [] });
    } else if (parts.length === 3 && parts.every((p) => /^\d+$/.test(p)) && blocks.length > 0) {
      const actual = BigInt(parts[1]);
      if (actual === 0n || actual === PENDING) continue;
      blocks[blocks.length - 1].present.push(Number(actual) / 1e6);
    }
  }
  const gaps = [];
  let jankyFrames = 0;
  let presentedFrames = 0;
  for (const b of blocks) {
    const refreshMs = b.refreshNs / 1e6;
    presentedFrames += b.present.length;
    for (let i = 1; i < b.present.length; i++) {
      const gap = b.present[i] - b.present[i - 1];
      if (gap <= 0 || gap > IDLE_MS) continue;
      gaps.push(gap);
      if (gap > refreshMs * 1.5) jankyFrames++;
    }
  }
  gaps.sort((a, b) => a - b);
  const totalFrames = gaps.length;
  return {
    presentedFrames,
    totalFrames,
    jankyFrames,
    jankyPct: totalFrames ? Math.round((jankyFrames / totalFrames) * 10000) / 100 : null,
    p50Ms: percentile(gaps, 50),
    p90Ms: percentile(gaps, 90),
    p95Ms: percentile(gaps, 95),
    p99Ms: percentile(gaps, 99),
    refreshMs: refreshNs ? Math.round((refreshNs / 1e6) * 100) / 100 : null,
  };
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  process.stdout.write(`${JSON.stringify(parseSfLatency(readFileSync(0, 'utf8')))}\n`);
}
