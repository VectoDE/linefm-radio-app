// Tests for tool/perf/lighthouse_assert.mjs, including negative cases.
//   node --test "tool/perf/test/*.test.mjs"
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

import { assertLighthouse } from '../lighthouse_assert.mjs';

const thresholds = JSON.parse(readFileSync(new URL('../lighthouse_thresholds.json', import.meta.url), 'utf8'));

const med = (median) => ({ median });
function profile(over = {}) {
  return {
    scores: { performance: med(100), accessibility: med(100), 'best-practices': med(100), seo: med(100), ...over.scores },
    metrics: {
      'first-contentful-paint': med(over.fcp ?? 239),
      'largest-contentful-paint': med(over.lcp ?? 150),
      'speed-index': med(239),
      'total-blocking-time': med(0),
      'cumulative-layout-shift': med(0.008),
    },
  };
}
function summary({ mobile = profile({ fcp: 863, lcp: 863 }), desktop = profile(), runs = 5 } = {}) {
  const results = [];
  for (const p of ['mobile', 'desktop']) for (let i = 1; i <= runs; i++) results.push({ profile: p, run: i });
  return { stats: { mobile, desktop }, results };
}
const failed = (checks) => checks.filter((c) => !c.ok).map((c) => c.name);

test('the measured values of the reference run pass', () => {
  assert.deepEqual(failed(assertLighthouse(summary(), thresholds)), []);
});

test('a desktop LCP above 180 ms fails while FCP and Speed Index keep their limit', () => {
  const s = summary({ desktop: profile({ lcp: 181 }) });
  assert.deepEqual(failed(assertLighthouse(s, thresholds)), ['desktop: largest-contentful-paint']);
});

test('a lower accessibility score fails', () => {
  const s = summary({ desktop: profile({ scores: { accessibility: med(96) } }) });
  assert.deepEqual(failed(assertLighthouse(s, thresholds)), ['desktop: accessibility score']);
});

test('a slower mobile LCP fails', () => {
  const s = summary({ mobile: profile({ fcp: 863, lcp: 1170 }) });
  assert.deepEqual(failed(assertLighthouse(s, thresholds)), ['mobile: largest-contentful-paint']);
});

test('a missing value fails instead of passing', () => {
  const s = summary();
  delete s.stats.desktop.metrics['total-blocking-time'];
  assert.deepEqual(failed(assertLighthouse(s, thresholds)), ['desktop: total-blocking-time']);
});

test('too few successful runs fail', () => {
  const s = summary();
  s.results = s.results.map((r) => (r.profile === 'mobile' && r.run > 2 ? { ...r, error: 'timeout' } : r));
  assert.ok(failed(assertLighthouse(s, thresholds)).includes('mobile: successful runs'));
});
