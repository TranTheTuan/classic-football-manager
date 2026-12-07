/**
 * telemetry-proxy.cjs - HTTPS through an HTTP proxy (`HTTPS_PROXY`, `NO_PROXY`) with a CONNECT tunnel, so the flusher
 * does not depend on the Node version: `https.request` follows the proxy variables only from Node 22.21 / 24.5 on and
 * ADF supports older Node. No dependency; the TLS session to the collector stays end to end.
 * @module telemetry-proxy
 */

'use strict';

const http = require('node:http');
const tls = require('node:tls');

/** True when `host` is excluded by a NO_PROXY list (`*`, a host, or a domain suffix with or without a leading dot). */
function bypassed(host, list) {
  const name = host.toLowerCase();
  // `*.example.com` is written by many tools for `.example.com`: a leading `*` before a dot is dropped, a lone `*` excludes everything
  return String(list || '').split(',').map((e) => e.trim().toLowerCase().replace(/:\d+$/, '')).filter(Boolean)
    .some((e) => e === '*' || name === e.replace(/^\*?\./, '') || name.endsWith(e.startsWith('*.') ? e.slice(1) : e.startsWith('.') ? e : `.${e}`));
}

/**
 * The proxy to tunnel `url` through, or null (not https, no proxy set, host excluded, or a proxy that is not plain http).
 * @param {URL} url
 * @param {NodeJS.ProcessEnv} env
 * @returns {URL|null}
 */
function proxyFor(url, env) {
  try {
    if (url.protocol !== 'https:') return null;
    const raw = env.HTTPS_PROXY || env.https_proxy;
    if (!raw || bypassed(url.hostname, env.NO_PROXY || env.no_proxy)) return null;
    const proxy = new URL(/^[a-z]+:\/\//i.test(raw) ? raw : `http://${raw}`);
    return proxy.protocol === 'http:' ? proxy : null;
  } catch {
    return null;
  }
}

/**
 * Open a CONNECT tunnel and wrap it in TLS for `url`.
 * @param {{ setTimer?: typeof setTimeout, clearTimer?: typeof clearTimeout }} [timers] the handshake timer (tests inject one)
 * @returns {Promise<import('node:tls').TLSSocket>} rejects when the proxy refuses or the connection fails or times out
 */
function tunnel(proxy, url, timeoutMs, { setTimer = setTimeout, clearTimer = clearTimeout } = {}) {
  return new Promise((resolve, reject) => {
    const port = url.port || '443';
    const headers = { Host: `${url.hostname}:${port}` };
    if (proxy.username) headers['Proxy-Authorization'] = `Basic ${Buffer.from(`${decodeURIComponent(proxy.username)}:${decodeURIComponent(proxy.password)}`).toString('base64')}`;
    const req = http.request({ host: proxy.hostname.replace(/^\[|\]$/g, ''), port: proxy.port || 80, method: 'CONNECT', path: `${url.hostname}:${port}`, headers, agent: false, timeout: timeoutMs });
    req.on('connect', (res, socket) => {
      if (res.statusCode !== 200) { socket.destroy(); reject(new Error(`proxy ${res.statusCode}`)); return; }
      const secure = tls.connect({ socket, servername: url.hostname.replace(/^\[|\]$/g, '') });
      // the handshake inside the tunnel is bounded by the same timeout as the proxy hop: a proxy that answers 200 and then goes
      // silent must not hold the flusher
      const timer = setTimer(() => secure.destroy(new Error('tls handshake timeout')), timeoutMs);
      if (timer && timer.unref) timer.unref();
      secure.once('secureConnect', () => { clearTimer(timer); resolve(secure); });
      secure.once('close', () => clearTimer(timer));
      secure.once('error', reject);
    });
    req.on('timeout', () => req.destroy(new Error('proxy timeout')));
    req.on('error', reject);
    req.end();
  });
}

module.exports = { proxyFor, tunnel, bypassed };
