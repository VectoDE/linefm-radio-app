// Lighthouse assertions: fails when a median in summary.json misses its
// threshold in lighthouse_thresholds.json.
//
//   node lighthouse_assert.mjs --summary out/lighthouse/summary.json \
//     [--thresholds lighthouse_thresholds.json]
//
// Scores are minimums (0-100), metrics are maximums (ms, CLS unitless).
// A profile with fewer successful runs than minRuns fails, as does a missing
// value. Prints a Markdown table (also to GITHUB_STEP_SUMMARY when set).
// Exit code 1 on any miss. Node standard library only.

import { appendFileSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

/**
 * @param {object} summary  content of summary.json from lighthouse.mjs
 * @param {object} thresholds content of lighthouse_thresholds.json
 * @returns {{name: string, actual: number|null, limit: number, ok: boolean}[]}
 */
export function assertLighthouse(summary, thresholds) {
  const checks = [];
  const minRuns = thresholds.minRuns ?? 1;
  for (const [profile, t] of Object.entries(thresholds.profiles ?? {})) {
    const s = summary?.stats?.[profile];
    const okRuns = (summary?.results ?? []).filter((r) => r.profile === profile && !r.error).length;
    checks.push({ name: `${profile}: successful runs`, actual: okRuns, limit: minRuns, ok: okRuns >= minRuns, min: true });
    for (const [key, limit] of Object.entries(t.scores ?? {})) {
      const actual = s?.scores?.[key]?.median ?? null;
      checks.push({ name: `${profile}: ${key} score`, actual, limit, ok: actual !== null && actual >= limit, min: true });
    }
    for (const [key, limit] of Object.entries(t.metrics ?? {})) {
      const actual = s?.metrics?.[key]?.median ?? null;
      checks.push({ name: `${profile}: ${key}`, actual, limit, ok: actual !== null && actual <= limit, min: false });
    }
  }
  return checks;
}

export function render(checks) {
  const fmt = (x) => (x === null || x === undefined ? 'n/a' : Number.isInteger(x) ? String(x) : x.toFixed(3));
  const lines = ['| Check | Median | Limit | Result |', '|---|---|---|---|'];
  for (const c of checks) lines.push(`| ${c.name} | ${fmt(c.actual)} | ${c.min ? '≥' : '≤'} ${fmt(c.limit)} | ${c.ok ? 'ok' : 'MISS'} |`);
  return lines.join('\n');
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const { values } = parseArgs({
    options: {
      summary: { type: 'string', default: 'out/lighthouse/summary.json' },
      thresholds: { type: 'string', default: fileURLToPath(new URL('./lighthouse_thresholds.json', import.meta.url)) },
    },
  });
  const checks = assertLighthouse(
    JSON.parse(readFileSync(values.summary, 'utf8')),
    JSON.parse(readFileSync(values.thresholds, 'utf8')),
  );
  const table = `### Lighthouse assertions\n\n${render(checks)}\n`;
  console.log(table);
  if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, `${table}\n`);
  process.exitCode = checks.every((c) => c.ok) ? 0 : 1;
}
