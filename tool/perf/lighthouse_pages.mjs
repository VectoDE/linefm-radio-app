// Lighthouse for the static pages (license, support, accessibility statement
// and the like): one mobile run per page against the served build, categories
// accessibility, best practices and SEO.
//
//   node lighthouse_pages.mjs --base http://127.0.0.1:8080 --out out/lighthouse-pages
//
// Pages and their expectations live in lighthouse_pages.json. Gate per page:
// accessibility and best practices 100; SEO 100, except that a page marked
// "noindex" may fail only the "is-crawlable" audit (it is not meant to be
// indexed yet). Writes summary.json and prints a Markdown table (also to
// GITHUB_STEP_SUMMARY when set). Exit code 1 on any miss.

import { execFileSync } from 'node:child_process';
import { appendFileSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

const CATEGORIES = ['accessibility', 'best-practices', 'seo'];

/**
 * Gate for one Lighthouse result.
 * @param {object} lhr Lighthouse result (report.json)
 * @param {{noindex?: boolean}} page entry from lighthouse_pages.json
 * @returns {string[]} problems, empty when the page passes
 */
export function gatePage(lhr, page) {
  const problems = [];
  for (const id of CATEGORIES) {
    const category = lhr.categories?.[id];
    if (!category) {
      problems.push(`${id}: category missing`);
      continue;
    }
    const failed = category.auditRefs
      .filter((r) => r.weight > 0)
      .map((r) => lhr.audits[r.id])
      .filter((a) => a && a.score !== null && a.score < 1)
      .map((a) => a.id);
    const allowed = id === 'seo' && page.noindex ? ['is-crawlable'] : [];
    const blocking = failed.filter((a) => !allowed.includes(a));
    if (blocking.length) problems.push(`${id}: ${blocking.join(', ')}`);
    if (page.noindex && id === 'seo' && !failed.includes('is-crawlable')) {
      problems.push('seo: page is marked noindex in lighthouse_pages.json but is crawlable');
    }
  }
  return problems;
}

function main() {
  const { values: args } = parseArgs({
    options: {
      base: { type: 'string', default: 'http://127.0.0.1:8080' },
      out: { type: 'string', default: 'out/lighthouse-pages' },
      pages: { type: 'string', default: 'lighthouse_pages.json' },
    },
  });
  const out = resolve(args.out);
  mkdirSync(out, { recursive: true });
  const pages = JSON.parse(readFileSync(args.pages, 'utf8')).pages;
  const lh = resolve('node_modules/lighthouse/cli/index.js');
  // Imported lazily so the gate above stays testable without Playwright.
  return import('playwright').then(({ chromium }) => {
    const chrome = chromium.executablePath();
    const rows = [];
    for (const page of pages) {
      const name = page.path.replaceAll('/', '-').replace(/^-|-$/g, '') || 'root';
      const base = join(out, name);
      let problems;
      let scores = {};
      try {
        execFileSync(
          process.execPath,
          [
            lh,
            `${args.base}${page.path}`,
            '--quiet',
            '--output=json',
            '--output=html',
            `--output-path=${base}`,
            `--only-categories=${CATEGORIES.join(',')}`,
            '--chrome-flags=--headless=new --no-sandbox --disable-dev-shm-usage',
          ],
          { stdio: 'inherit', env: { ...process.env, CHROME_PATH: chrome }, timeout: 180_000 },
        );
        const lhr = JSON.parse(readFileSync(`${base}.report.json`, 'utf8'));
        scores = Object.fromEntries(CATEGORIES.map((id) => [id, Math.round((lhr.categories[id]?.score ?? 0) * 100)]));
        problems = gatePage(lhr, page);
      } catch (e) {
        problems = [`run failed: ${String(e?.message ?? e).split('\n')[0]}`];
      }
      rows.push({ path: page.path, noindex: Boolean(page.noindex), scores, problems });
    }
    writeFileSync(join(out, 'summary.json'), JSON.stringify({ tool: 'tool/perf/lighthouse_pages.mjs', base: args.base, rows }, null, 2));
    const md = [
      '### Lighthouse static pages (mobile)',
      '',
      '| Page | A11y | BP | SEO | Result |',
      '|---|---|---|---|---|',
      ...rows.map(
        (r) =>
          `| ${r.path}${r.noindex ? ' (noindex)' : ''} | ${r.scores.accessibility ?? '-'} | ${r.scores['best-practices'] ?? '-'} | ${r.scores.seo ?? '-'} | ${r.problems.length ? r.problems.join('; ') : 'ok'} |`,
      ),
      '',
    ].join('\n');
    console.log(md);
    if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, md);
    process.exitCode = rows.some((r) => r.problems.length) ? 1 : 0;
  });
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  await main();
}
