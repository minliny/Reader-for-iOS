#!/usr/bin/env node
import { readdirSync, readFileSync } from 'node:fs';
import { dirname, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const IOS_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const DEFAULT_MAX_SOURCE_LINES = 1200;
const DEFAULT_MAX_TEST_LINES = 1000;

function countLines(text) {
  if (text.length === 0) return 0;
  return text.endsWith('\n') ? text.slice(0, -1).split('\n').length : text.split('\n').length;
}

function collectSwiftFiles(dir, acc = []) {
  for (const entry of readdirSync(dir, { withFileTypes: true }).sort((a, b) => a.name.localeCompare(b.name))) {
    const full = resolve(dir, entry.name);
    if (entry.isDirectory()) {
      if (['.build', 'DerivedData', 'Reader.xcodeproj', 'dist'].includes(entry.name)) continue;
      collectSwiftFiles(full, acc);
    } else if (entry.isFile() && entry.name.endsWith('.swift')) {
      const rel = relative(IOS_ROOT, full).split('\\').join('/');
      acc.push({ full, rel, lines: countLines(readFileSync(full, 'utf8')) });
    }
  }
  return acc;
}

const sourceFiles = collectSwiftFiles(resolve(IOS_ROOT, 'Sources'));
const testFiles = collectSwiftFiles(resolve(IOS_ROOT, 'Tests'));

const sourceViolations = sourceFiles
  .filter((f) => f.lines > DEFAULT_MAX_SOURCE_LINES)
  .map((f) => ({ path: f.rel, lines: f.lines, limit: DEFAULT_MAX_SOURCE_LINES }));

const testViolations = testFiles
  .filter((f) => f.lines > DEFAULT_MAX_TEST_LINES)
  .map((f) => ({ path: f.rel, lines: f.lines, limit: DEFAULT_MAX_TEST_LINES }));

const passed = sourceViolations.length === 0 && testViolations.length === 0;
const report = {
  status: passed ? 'PASS' : 'FAIL',
  scannedSourceFiles: sourceFiles.length,
  scannedTestFiles: testFiles.length,
  limits: {
    sourceMaxLines: DEFAULT_MAX_SOURCE_LINES,
    testMaxLines: DEFAULT_MAX_TEST_LINES,
  },
  maxSource: sourceFiles.reduce((best, f) => (!best || f.lines > best.lines ? { path: f.rel, lines: f.lines } : best), null),
  maxTest: testFiles.reduce((best, f) => (!best || f.lines > best.lines ? { path: f.rel, lines: f.lines } : best), null),
  sourceViolations,
  testViolations,
};

console.log(JSON.stringify(report, null, 2));
if (!passed) process.exit(1);
