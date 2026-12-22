const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {
  isAllowedTpkomUrl,
  bumpVersion,
  validateDataset,
  convertTpkomHtmlToSchedule,
} = require('../converter');

const baseSchedule = JSON.parse(
  fs.readFileSync(path.join(__dirname, '..', 'schedule.json'), 'utf8')
);

test('isAllowedTpkomUrl allows tp-kom.pl and blocks arbitrary hosts', () => {
  assert.equal(isAllowedTpkomUrl('https://www.tp-kom.pl/wp-content/uploads/2026/01/test.html').ok, true);
  assert.equal(isAllowedTpkomUrl('https://tp-kom.pl/harmonogram.html').ok, true);
  assert.equal(isAllowedTpkomUrl('https://evil.com/test.html').ok, false);
  assert.equal(isAllowedTpkomUrl('https://tp-kom.pl.evil.com/test.html').ok, false);
  assert.equal(isAllowedTpkomUrl('file:///etc/passwd').ok, false);
});

test('bumpVersion increments within same year and resets on new year', () => {
  assert.equal(bumpVersion('2026.1', 2026), '2026.2');
  assert.equal(bumpVersion('2026.9', 2026), '2026.10');
  assert.equal(bumpVersion('2026.3', 2027), '2027.1');
});

test('validateDataset passes on bundled schedule.json', () => {
  const errors = validateDataset(baseSchedule);
  assert.deepEqual(errors, []);
});

test('convertTpkomHtmlToSchedule reproduces 2026 schedule when HTML fixture is present', () => {
  const fixturePath = process.env.TPKOM_HTML_FIXTURE;
  if (!fixturePath || !fs.existsSync(fixturePath)) {
    return;
  }
  const html = fs.readFileSync(fixturePath, 'utf8');
  const result = convertTpkomHtmlToSchedule(html, {
    sourceUrl: baseSchedule.sourceUrl,
    baseSchedule,
  });
  assert.deepEqual(result.validationErrors, []);
  assert.deepEqual(result.warnings, []);
  assert.equal(result.diff.totalDateChanges, 0);
  assert.equal(result.dataset.year, 2026);
  assert.equal(result.dataset.version, '2026.2');
});
