// Smoke tests for tool/perf/sf_latency.mjs and tool/perf/summarize.mjs.
//   node --test tool/perf/test/
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

import { parseSfLatency } from '../sf_latency.mjs';

const here = fileURLToPath(new URL('..', import.meta.url));

const R = 16666666;
const row3 = (t) => `${t - 1000} ${t} ${t - 500}`;
// Two gestures: frames every 16.7 ms with one missed vsync, then an idle gap.
const DUMP = [
  String(R),
  '0 0 0',
  row3(1_000_000_000),
  row3(1_016_666_666),
  row3(1_033_333_332),
  row3(1_066_666_664),
  '9223372036854775807 9223372036854775807 9223372036854775807',
  String(R),
  row3(5_000_000_000),
  row3(5_016_666_666),
  row3(9_000_000_000),
].join('\n');

test('parseSfLatency reads frame gaps across gestures', () => {
  const r = parseSfLatency(DUMP);
  assert.equal(r.totalFrames, 4);
  assert.equal(r.jankyFrames, 1);
  assert.equal(r.jankyPct, 25);
  assert.equal(r.p50Ms, 16.67);
  assert.equal(r.p99Ms, 33.33);
  assert.equal(r.refreshMs, 16.67);
});

test('parseSfLatency returns nulls without frames', () => {
  const r = parseSfLatency('nothing here');
  assert.equal(r.totalFrames, 0);
  assert.equal(r.p90Ms, null);
  assert.equal(r.jankyPct, null);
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
