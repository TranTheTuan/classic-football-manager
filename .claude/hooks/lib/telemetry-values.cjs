'use strict';

/**
 * telemetry-values.cjs - the two small value rules every telemetry module shares: what a prompt id looks like and
 * what counts as a present string.
 * @module telemetry-values
 */

/** Ids the harness gives prompts: 1-64 word characters or dashes. Anything else is dropped, never sent. */
const PROMPT_ID = /^[\w-]{1,64}$/;

/** The value when it is a non-empty string, else null. */
const str = (value) => (typeof value === 'string' && value ? value : null);

module.exports = { PROMPT_ID, str };
