// Tests for tool/perf/sf_latency.mjs against raw dumps from the CI emulator.
//   node --test tool/perf/test/
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

import { IDLE_MS, parseSfLatency } from '../sf_latency.mjs';

const fixture = (name) => readFileSync(new URL(`./fixtures/${name}`, import.meta.url), 'utf8');

test('emulator scroll dump yields the slow frame it contains', () => {
  // Six gestures, one dump each; SwiftShader shows one buffer per window
  // except one window with two buffers 537 ms apart.
  const r = parseSfLatency(fixture('sf-latency-emulator-scroll.txt'));
  assert.equal(r.presentedFrames, 5);
  assert.equal(r.totalFrames, 1);
  assert.equal(r.jankyFrames, 1);
  assert.equal(r.p50Ms, 537.08);
  assert.equal(r.p99Ms, 537.08);
  assert.equal(r.refreshMs, 16.67);
});

test('emulator page dump with a single buffer has no frame time', () => {
  const r = parseSfLatency(fixture('sf-latency-emulator-pages.txt'));
  assert.equal(r.presentedFrames, 1);
  assert.equal(r.totalFrames, 0);
  assert.equal(r.p90Ms, null);
});

test('idle limit keeps slow emulator frames but drops long pauses', () => {
  assert.ok(IDLE_MS >= 1000);
  const dump = ['16666666', '0 1000000000 0', '0 1600000000 0', '0 9000000000 0'].join('\n');
  const r = parseSfLatency(dump);
  assert.equal(r.presentedFrames, 3);
  assert.equal(r.totalFrames, 1);
  assert.equal(r.p50Ms, 600);
});
