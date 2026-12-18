/*
 * Smoke test run by each packaged Node.js runtime inside its target environment.
 *
 * Usage: node smoke.js <expected version> <expected platform> <expected arch> <expected libc>
 *
 * The runtime has already loaded its shared libraries by the time this script runs, so a missing system
 * library (MIM-719: libatomic.so.1 on the Autoscan worker) fails before the first line. The checks below
 * then confirm that the binary is the expected flavor and that its core native subsystems work.
 */
'use strict';

const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const zlib = require('node:zlib');
const { Worker } = require('node:worker_threads');

const [expectedVersion, expectedPlatform, expectedArch, expectedLibc] = process.argv.slice(2);
assert.ok(expectedLibc, 'Usage: node smoke.js <version> <platform> <arch> <libc>');

function detectLibc() {
  if (process.platform !== 'linux') {
    return 'none';
  }
  return process.report.getReport().header.glibcVersionRuntime ? 'glibc' : 'musl';
}

const libc = detectLibc();
assert.equal(process.version, expectedVersion, 'Node.js version');
assert.equal(process.platform, expectedPlatform, 'platform');
assert.equal(process.arch, expectedArch, 'architecture');
assert.equal(libc, expectedLibc, 'C library');

assert.equal(crypto.createHash('sha256').update('sonar').digest('hex').length, 64, 'crypto');
assert.equal(zlib.gunzipSync(zlib.gzipSync('sonar')).toString(), 'sonar', 'zlib');

// A worker thread updating shared memory exercises threads and atomics.
const WORKER_INCREMENT = 42;
const shared = new Int32Array(new SharedArrayBuffer(4));
const worker = new Worker(
  `const { workerData } = require('node:worker_threads');
   Atomics.add(workerData.shared, 0, workerData.increment);`,
  { eval: true, workerData: { shared, increment: WORKER_INCREMENT } },
);
worker.on('error', error => {
  throw error;
});
worker.on('exit', code => {
  assert.equal(code, 0, 'worker exit code');
  assert.equal(Atomics.load(shared, 0), WORKER_INCREMENT, 'worker shared memory');
  console.log(
    JSON.stringify({
      result: 'passed',
      version: process.version,
      platform: process.platform,
      arch: process.arch,
      libc,
      glibcVersion: process.report.getReport().header.glibcVersionRuntime ?? null,
    }),
  );
});
