'use strict';

/**
 * transcript-read-lines.cjs - the byte-bounded line reader of transcript-delta.cjs. Sync, fail soft, never throws.
 * @module transcript-read-lines
 */

const fs = require('fs');

// Bytes of one file read in one step: a transcript that grew a lot while telemetry was off (or whose state was swept) is
// taken in slices, one per Stop, so memory and the time the session lock is held stay bounded
const MAX_READ_BYTES = 16 * 1024 * 1024;

/**
 * Read `file` from `offset`; return the complete lines and the new offset.
 * A final line without a newline is consumed only when it parses as JSON.
 * `more` is true when the slice stopped before the end of the file (the byte cap), so the rest is read by a later call.
 * @returns {{ lines: string[], offset: number, tail: boolean, more: boolean }|null} null when the file cannot be read
 */
function readLines(file, offset, maxBytes = MAX_READ_BYTES) {
  let fd;
  try {
    fd = fs.openSync(file, 'r');
    const size = fs.fstatSync(fd).size;
    const start = offset > size ? 0 : offset; // shrunk file: rotated, start over
    // A slice ends at its last newline; a line longer than the slice is read on in further chunks until a newline shows up.
    // Each chunk is scanned once for a newline and the chunks are joined once, so the cost is linear in the bytes read
    // whatever the budget left (a tiny budget must not make a long line re-read from its start for every chunk).
    const chunks = [];
    let length = 0;
    let lastNewline = -1;
    let want = Math.min(size - start, maxBytes);
    for (;;) {
      const buf = Buffer.alloc(want);
      let read = 0;
      while (read < buf.length) {
        const n = fs.readSync(fd, buf, read, buf.length - read, start + length + read);
        if (n <= 0) break;
        read += n;
      }
      const chunk = read === buf.length ? buf : buf.subarray(0, read);
      const nl = chunk.lastIndexOf(10);
      if (nl >= 0) lastNewline = length + nl;
      chunks.push(chunk);
      length += read;
      if (read < want || start + length >= size || lastNewline >= 0) break;
      // Each further chunk is as long as everything read so far, so the total doubles: few reads for a long line, and the
      // total stops below twice the line (the total before the last chunk was still short of the newline)
      want = Math.min(size - start - length, length);
    }
    const data = chunks.length === 1 ? chunks[0] : Buffer.concat(chunks, length);
    let end = lastNewline + 1;
    // a partial last line is only the file's own unfinished line when this slice reaches the end of the file
    let tail = end < data.length && start + data.length >= size;
    if (tail) {
      try { JSON.parse(data.subarray(end).toString('utf8')); end = data.length; tail = false; } catch { /* partial line, left for the next call */ }
    }
    const lines = data.subarray(0, end).toString('utf8').split('\n').filter((l) => l.trim());
    return { lines, offset: start + end, tail, more: start + data.length < size, bytes: data.length };
  } catch {
    return null;
  } finally {
    if (fd !== undefined) try { fs.closeSync(fd); } catch { /* closed */ }
  }
}

module.exports = { readLines, MAX_READ_BYTES };
