'use strict';

// Test preload (node --require): logs every child process a hook starts to $ADF_SPAWN_LOG as JSON lines
// {fn, telemetry}, `telemetry` true when the call came from the telemetry emitter. The detached flusher is
// never started: a spawn of telemetry-flush.cjs is logged and answered with an inert child, so a test can read
// the spool it just wrote.

const cp = require('node:child_process');
const fs = require('node:fs');

const LOG = process.env.ADF_SPAWN_LOG;
const FROM_TELEMETRY = /[\\/]hooks[\\/](lib[\\/]telemetry[\\/]|telemetry-emit\.cjs)/;

for (const fn of ['spawn', 'spawnSync', 'execFile', 'execFileSync', 'exec', 'execSync', 'fork']) {
  const original = cp[fn];
  cp[fn] = function counted(...args) {
    if (LOG) {
      const flush = fn === 'spawn' && Array.isArray(args[1]) && /telemetry-flush\.cjs$/.test(String(args[1][0]));
      try { fs.appendFileSync(LOG, `${JSON.stringify({ fn, telemetry: FROM_TELEMETRY.test(new Error().stack), flush })}\n`); } catch { /* log is best-effort */ }
      if (flush) return { on() { return this; }, unref() {}, pid: 0 };
    }
    return original.apply(this, args);
  };
}
