// Tests for the gate of tool/perf/lighthouse_pages.mjs, including negative cases.
//   node --test "tool/perf/test/*.test.mjs"
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

import { gatePage } from '../lighthouse_pages.mjs';

/** Minimal Lighthouse result: failing = audit ids with score 0. */
function lhr(failing = []) {
  const ids = { accessibility: ['color-contrast', 'document-title'], 'best-practices': ['errors-in-console'], seo: ['is-crawlable', 'meta-description'] };
  const audits = {};
  const categories = {};
  for (const [cat, list] of Object.entries(ids)) {
    categories[cat] = { score: 1, auditRefs: list.map((id) => ({ id, weight: 1 })) };
    for (const id of list) audits[id] = { id, score: failing.includes(id) ? 0 : 1 };
  }
  return { categories, audits };
}

test('clean page passes', () => {
  assert.deepEqual(gatePage(lhr(), {}), []);
});

test('accessibility failure blocks', () => {
  assert.deepEqual(gatePage(lhr(['color-contrast']), {}), ['accessibility: color-contrast']);
});

test('noindex page may fail is-crawlable only', () => {
  assert.deepEqual(gatePage(lhr(['is-crawlable']), { noindex: true }), []);
  assert.deepEqual(gatePage(lhr(['is-crawlable', 'meta-description']), { noindex: true }), ['seo: meta-description']);
});

test('indexable page must be crawlable', () => {
  assert.deepEqual(gatePage(lhr(['is-crawlable']), {}), ['seo: is-crawlable']);
});

test('noindex flag without noindex meta is reported', () => {
  assert.match(gatePage(lhr(), { noindex: true })[0], /crawlable/);
});

test('missing category is reported', () => {
  const r = lhr();
  delete r.categories.seo;
  assert.deepEqual(gatePage(r, {}), ['seo: category missing']);
});

test('page list is valid', () => {
  const { pages } = JSON.parse(readFileSync(new URL('../lighthouse_pages.json', import.meta.url), 'utf8'));
  assert.ok(pages.length > 0);
  for (const p of pages) assert.match(p.path, /^\/[a-z/]+\/$/);
});
