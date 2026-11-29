// Smoke tests for tool/perf/gfxinfo.mjs and tool/perf/summarize.mjs.
//   node --test tool/perf/test/
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

import { parseGfxinfo } from '../gfxinfo.mjs';

const here = fileURLToPath(new URL('..', import.meta.url));

const DUMP = `Applications Graphics Acceleration Info:
** Graphics info for pid 1234 [de.linefm.app] **
Stats since: 1234ns
Total frames rendered: 240
Janky frames: 30 (12.50%)
50th percentile: 9ms
90th percentile: 21ms
95th percentile: 34ms
99th percentile: 81ms
Number Missed Vsync: 3
`;

test('parseGfxinfo reads the summary block', () => {
  assert.deepEqual(parseGfxinfo(DUMP), {
    totalFrames: 240, jankyFrames: 30, jankyPct: 12.5, p50Ms: 9, p90Ms: 21, p95Ms: 34, p99Ms: 81,
  });
});

test('parseGfxinfo returns null for missing fields', () => {
  assert.equal(parseGfxinfo('nothing here').p90Ms, null);
});

const start = (label, frames) => ({
  label,
  environment: { device: { model: 'emu', api: '34' } },
  results: [{ warmup: true, marksMs: { 'first-frame': 9999 } }, ...frames.map((f) => ({ warmup: false, marksMs: { 'first-frame': f } }))],
});
const frames = (label, p90) => ({
  label,
  results: p90.map((v) => ({ scroll: { jankyPct: 10, p90Ms: v, p99Ms: v * 2 }, pageChange: { jankyPct: 20, p90Ms: v + 5, p99Ms: v * 3 } })),
});

test('summarize prints Android frames and the before/after core table', () => {
  const dir = mkdtempSync(join(tmpdir(), 'perf-sum-'));
  writeFileSync(join(dir, 'android-start-baseline.json'), JSON.stringify(start('baseline', [4600, 4624, 4700])));
  writeFileSync(join(dir, 'android-start-current.json'), JSON.stringify(start('current', [2100, 2198, 2300])));
  writeFileSync(join(dir, 'android-frames-baseline.json'), JSON.stringify(frames('baseline', [40, 42, 44])));
  writeFileSync(join(dir, 'android-frames-current.json'), JSON.stringify(frames('current', [20, 21, 22])));
  const out = join(dir, 'summary.md');
  execFileSync(process.execPath, [join(here, 'summarize.mjs'), '--in', dir, '--out', out], { stdio: 'pipe' });
  const md = readFileSync(out, 'utf8');
  assert.match(md, /Android frames \(current\) \| Scroll station list: 90th percentile frame \| 21 ms/);
  assert.match(md, /\| Metric \| Before \| After \| Goal \| Change \| Goal state \|/);
  assert.match(md, /\| Android: cold start to first Flutter frame \| 4\.62 s \| 2\.20 s \| ≤ 2\.31 s \| −52 % \| met \|/);
  assert.match(md, /\| Android: scroll, 90th percentile frame \| 42 ms \| 21 ms \| – \| −50 % \| – \|/);
});
