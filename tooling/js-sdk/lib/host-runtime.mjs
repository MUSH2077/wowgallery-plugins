/**
 * Device-aligned host.* simulator for Node.js 20+ smoke testing.
 * Enforces the same security & resource limits as the mobile host:
 * - Origin allowlist unless unrestricted mode is enabled
 * - 16 MiB volatile in-memory LRU byte cache (host.cache)
 * - 128 keys / 256 KiB isolated KV store (host.storage)
 * - Async crypto helpers including batch AES-CTR and pure-JS SM3 (GB/T 32905-2016)
 */

import crypto from 'node:crypto';

const CACHE_MAX_BYTES = 16 * 1024 * 1024;
const STORAGE_MAX_KEYS = 128;
const STORAGE_MAX_BYTES = 256 * 1024;

function rotl32(x, n) {
  return ((x << n) | (x >>> (32 - n))) >>> 0;
}

export function sm3Digest(buffer) {
  const msg = Buffer.isBuffer(buffer) ? buffer : Buffer.from(buffer);
  const bitLen = BigInt(msg.length) * 8n;
  const padZeroBytes = (55 - (msg.length % 64) + 64) % 64;
  const padded = Buffer.alloc(msg.length + 1 + padZeroBytes + 8);
  msg.copy(padded, 0);
  padded[msg.length] = 0x80;
  padded.writeBigUInt64BE(bitLen, padded.length - 8);

  let v0 = 0x7380166f;
  let v1 = 0x4914b2b9;
  let v2 = 0x172442d7;
  let v3 = 0xda8a0600;
  let v4 = 0xa96f30bc;
  let v5 = 0x163138aa;
  let v6 = 0xe38dee4d;
  let v7 = 0xb0fb0e4e;

  const W = new Uint32Array(68);
  const W1 = new Uint32Array(64);

  for (let offset = 0; offset < padded.length; offset += 64) {
    for (let j = 0; j < 16; j += 1) {
      W[j] = padded.readUInt32BE(offset + j * 4);
    }
    for (let j = 16; j < 68; j += 1) {
      const x = W[j - 16] ^ W[j - 9] ^ rotl32(W[j - 3], 15);
      const p1 = x ^ rotl32(x, 15) ^ rotl32(x, 23);
      W[j] = (p1 ^ rotl32(W[j - 13], 7) ^ W[j - 6]) >>> 0;
    }
    for (let j = 0; j < 64; j += 1) {
      W1[j] = (W[j] ^ W[j + 4]) >>> 0;
    }

    let A = v0, B = v1, C = v2, D = v3, E = v4, F = v5, G = v6, H = v7;
    for (let j = 0; j < 64; j += 1) {
      const T = j < 16 ? 0x79cc4519 : 0x7a879d8a;
      const SS1 = rotl32((rotl32(A, 12) + E + rotl32(T, j % 32)) >>> 0, 7);
      const SS2 = (SS1 ^ rotl32(A, 12)) >>> 0;
      const FF = j < 16 ? (A ^ B ^ C) >>> 0 : ((A & B) | (A & C) | (B & C)) >>> 0;
      const GG = j < 16 ? (E ^ F ^ G) >>> 0 : ((E & F) | (~E & G)) >>> 0;
      const TT1 = (FF + D + SS2 + W1[j]) >>> 0;
      const TT2 = (GG + H + SS1 + W[j]) >>> 0;
      D = C;
      C = rotl32(B, 9);
      B = A;
      A = TT1;
      H = G;
      G = rotl32(F, 19);
      F = E;
      E = (TT2 ^ rotl32(TT2, 9) ^ rotl32(TT2, 17)) >>> 0;
    }
    v0 = (v0 ^ A) >>> 0; v1 = (v1 ^ B) >>> 0; v2 = (v2 ^ C) >>> 0; v3 = (v3 ^ D) >>> 0;
    v4 = (v4 ^ E) >>> 0; v5 = (v5 ^ F) >>> 0; v6 = (v6 ^ G) >>> 0; v7 = (v7 ^ H) >>> 0;
  }

  const out = Buffer.alloc(32);
  [v0, v1, v2, v3, v4, v5, v6, v7].forEach((val, idx) => out.writeUInt32BE(val, idx * 4));
  return out.toString('hex');
}

function originMatches(urlStr, allowedOrigins) {
  const parsed = new URL(urlStr);
  if (parsed.protocol !== 'https:') return false;
  const targetOrigin = `${parsed.protocol}//${parsed.host}`;
  for (const pattern of allowedOrigins) {
    if (pattern === targetOrigin) return true;
    if (pattern.startsWith('https://*.')) {
      const suffix = pattern.slice('https://*'.length);
      if (parsed.host.endsWith(suffix) && parsed.host.length > suffix.length) {
        return true;
      }
    }
  }
  return false;
}

class MemoryLruCache {
  constructor(maxBytes = CACHE_MAX_BYTES) {
    this.maxBytes = maxBytes;
    this.totalBytes = 0;
    this.map = new Map();
  }

  _pruneExpired(now = Date.now()) {
    for (const [k, entry] of this.map) {
      if (entry.expiresAt && entry.expiresAt <= now) {
        this.totalBytes -= entry.buf.length;
        this.map.delete(k);
      }
    }
  }

  _touch(key, entry) {
    this.map.delete(key);
    this.map.set(key, entry);
  }

  setBytes(key, buf, ttlMs) {
    this._pruneExpired();
    if (buf.length > this.maxBytes) {
      throw new Error(`host.cache entry '${key}' exceeds ${this.maxBytes} byte limit`);
    }
    if (this.map.has(key)) {
      this.totalBytes -= this.map.get(key).buf.length;
      this.map.delete(key);
    }
    while (this.totalBytes + buf.length > this.maxBytes && this.map.size > 0) {
      const oldestKey = this.map.keys().next().value;
      this.totalBytes -= this.map.get(oldestKey).buf.length;
      this.map.delete(oldestKey);
    }
    const expiresAt = ttlMs ? Date.now() + ttlMs : 0;
    this.map.set(key, { buf: Buffer.from(buf), expiresAt });
    this.totalBytes += buf.length;
    return buf.length;
  }

  getBytes(key) {
    this._pruneExpired();
    const entry = this.map.get(key);
    if (!entry) return null;
    this._touch(key, entry);
    return entry.buf;
  }

  remove(key) {
    const entry = this.map.get(key);
    if (!entry) return false;
    this.totalBytes -= entry.buf.length;
    this.map.delete(key);
    return true;
  }

  clear() {
    this.map.clear();
    this.totalBytes = 0;
  }
}

export function createHostSimulator({
  manifest,
  unrestricted = false,
  fixtures = null,
  locale = 'zh-CN',
  brightness = 'dark',
  cacheMaxBytes = CACHE_MAX_BYTES,
} = {}) {
  const allowedOrigins = manifest?.permissions?.network?.origins ?? [];
  const lru = new MemoryLruCache(cacheMaxBytes);
  const kv = new Map();
  const cookies = new Map();
  const secrets = new Map();
  const sessionSlots = new Map();
  const stats = { httpCalls: 0, cacheHits: 0 };

  function resolveInputBuffer(input) {
    if (typeof input === 'string') return Buffer.from(input, 'utf8');
    if (input && typeof input === 'object' && input.cacheKey) {
      const raw = lru.getBytes(input.cacheKey);
      if (!raw) throw new Error(`host.cache key not found: ${input.cacheKey}`);
      const offset = input.offset ?? 0;
      const length = input.length ?? (raw.length - offset);
      return raw.subarray(offset, offset + length);
    }
    throw new Error('Unsupported crypto input');
  }

  async function performHttp(req) {
    stats.httpCalls += 1;
    const method = (req.method ?? 'GET').toUpperCase();
    if (!unrestricted) {
      if (!['GET', 'POST'].includes(method)) {
        throw new Error(`HTTP method ${method} requires unrestricted mode`);
      }
      if (!originMatches(req.url, allowedOrigins)) {
        throw new Error(`Blocked network origin (not in manifest.permissions.network.origins): ${req.url}`);
      }
    }

    let status = 200;
    let headers = {};
    let rawBytes;

    if (typeof fixtures === 'function') {
      const mocked = await fixtures(req);
      status = mocked.status ?? 200;
      headers = Object.fromEntries(
        Object.entries(mocked.headers ?? {}).map(([k, v]) => [k.toLowerCase(), String(v)]),
      );
      rawBytes = Buffer.isBuffer(mocked.body)
        ? mocked.body
        : Buffer.from(mocked.body ?? '', mocked.bodyEncoding ?? 'utf8');
    } else if (fixtures && typeof fixtures === 'object' && req.url in fixtures) {
      const mocked = fixtures[req.url];
      status = mocked.status ?? 200;
      headers = Object.fromEntries(
        Object.entries(mocked.headers ?? {}).map(([k, v]) => [k.toLowerCase(), String(v)]),
      );
      rawBytes = Buffer.isBuffer(mocked.body)
        ? mocked.body
        : Buffer.from(mocked.body ?? '', 'utf8');
    } else {
      const res = await fetch(req.url, {
        method,
        headers: req.headers,
        body: req.body !== undefined
          ? (req.bodyEncoding === 'base64' ? Buffer.from(req.body, 'base64') : req.body)
          : undefined,
        redirect: req.followRedirects === false ? 'manual' : 'follow',
      });
      status = res.status;
      res.headers.forEach((v, k) => { headers[k.toLowerCase()] = v; });
      rawBytes = Buffer.from(await res.arrayBuffer());
    }

    if (req.responseCacheKey) {
      lru.setBytes(req.responseCacheKey, rawBytes, req.responseCacheTtlMs);
      return {
        status,
        url: req.url,
        headers,
        body: '',
        bodyCacheKey: req.responseCacheKey,
        byteLength: rawBytes.length,
      };
    }

    const encoding = req.responseEncoding === 'base64' ? 'base64' : 'utf8';
    return {
      status,
      url: req.url,
      headers,
      body: rawBytes.toString(encoding),
      byteLength: rawBytes.length,
    };
  }

  const host = {
    runtime: Object.freeze({
      hostVersion: '0.4.0',
      apiVersion: '0.1',
      platform: 'node-smoke',
      unrestricted: Boolean(unrestricted),
      locale,
      brightness,
    }),
    http: { request: performHttp },
    cache: {
      async get(key, opts = {}) {
        const raw = lru.getBytes(key);
        if (!raw) return null;
        stats.cacheHits += 1;
        const offset = opts.offset ?? 0;
        const length = opts.length ?? (raw.length - offset);
        return raw.subarray(offset, offset + length).toString(opts.encoding ?? 'utf8');
      },
      async readSlice(key, offset, length, encoding = 'base64') {
        return host.cache.get(key, { offset, length, encoding });
      },
      async set(key, value, opts = {}) {
        const buf = Buffer.from(value, opts.encoding ?? 'utf8');
        return lru.setBytes(key, buf, opts.ttlMs);
      },
      async concat(destKey, parts, opts = {}) {
        const chunks = parts.map((p) => {
          if ('cacheKey' in p) {
            const raw = lru.getBytes(p.cacheKey);
            if (!raw) throw new Error(`Missing cacheKey: ${p.cacheKey}`);
            const off = p.offset ?? 0;
            const len = p.length ?? (raw.length - off);
            return raw.subarray(off, off + len);
          }
          return Buffer.from(p.data, p.encoding ?? 'utf8');
        });
        return lru.setBytes(destKey, Buffer.concat(chunks), opts.ttlMs);
      },
      async has(key) { return lru.getBytes(key) !== null; },
      async size(key) { const b = lru.getBytes(key); return b ? b.length : null; },
      async remove(key) { return lru.remove(key); },
      async keys() { return Array.from(lru.map.keys()); },
      async clear() { lru.clear(); },
    },
    storage: {
      async get(key) { return kv.has(key) ? kv.get(key) : null; },
      async set(key, value) {
        const str = String(value);
        if (!kv.has(key) && kv.size >= STORAGE_MAX_KEYS) {
          throw new Error(`host.storage key limit exceeded (${STORAGE_MAX_KEYS})`);
        }
        const total = Array.from(kv.entries())
          .reduce((acc, [k, v]) => acc + (k === key ? 0 : Buffer.byteLength(v)), 0)
          + Buffer.byteLength(str);
        if (total > STORAGE_MAX_BYTES) {
          throw new Error(`host.storage byte limit exceeded (${STORAGE_MAX_BYTES})`);
        }
        kv.set(key, str);
      },
      async remove(key) { kv.delete(key); },
      async keys() { return Array.from(kv.keys()); },
      async clear() { kv.clear(); },
    },
    cookies: {
      async get(url) { return cookies.get(new URL(url).host) ?? ''; },
      async set(url, header) { cookies.set(new URL(url).host, String(header)); },
      async clear(url) {
        if (url) cookies.delete(new URL(url).host);
        else cookies.clear();
      },
    },
    html: {
      async select(html, selector) {
        const tag = selector.replace(/[^a-zA-Z0-9_-]/g, '');
        if (!tag) return [];
        const re = new RegExp(`<${tag}([^>]*)>([\\s\\S]*?)<\\/${tag}>`, 'gi');
        const results = [];
        for (const match of String(html).matchAll(re)) {
          const attrs = {};
          for (const attr of match[1].matchAll(/([a-zA-Z0-9_-]+)=["']([^"']*)["']/g)) {
            attrs[attr[1]] = attr[2];
          }
          results.push({
            text: match[2].replace(/<[^>]+>/g, '').trim(),
            html: match[2],
            outerHtml: match[0],
            attrs,
          });
        }
        return results;
      },
      async first(html, selector) {
        const all = await host.html.select(html, selector);
        return all[0] ?? null;
      },
      async xpath(html, expr) {
        const matches = Array.from(String(html).matchAll(/href=["']([^"']+)["']/gi)).map((m) => m[1]);
        return { text: matches[0] ?? '', texts: matches, attrs: matches, expr };
      },
      async parse({ html = '', groups = [] } = {}) {
        const text = String(html);
        const out = {};
        for (const group of groups) {
          out[group.key] = [{ _raw: text }];
        }
        return out;
      },
    },
    charset: {
      async encodeComponent(text) { return encodeURIComponent(text); },
      async encodeForm(params) { return new URLSearchParams(params).toString(); },
    },
    crypto: {
      async md5(input) { return crypto.createHash('md5').update(resolveInputBuffer(input)).digest('hex'); },
      async md5Batch(texts) {
        if (!Array.isArray(texts) || texts.length > 1000) {
          throw new Error('md5Batch input exceeds 1000 items');
        }
        return texts.map((item) => crypto.createHash('md5').update(Buffer.from(String(item), 'utf8')).digest('hex'));
      },
      async randomHex(bytes = 16) {
        const count = Number.isInteger(bytes) ? bytes : 16;
        if (count < 8 || count > 64) throw new Error('randomHex byte count out of range');
        return crypto.randomBytes(count).toString('hex');
      },
      async sha1(input) { return crypto.createHash('sha1').update(resolveInputBuffer(input)).digest('hex'); },
      async sha256(input) { return crypto.createHash('sha256').update(resolveInputBuffer(input)).digest('hex'); },
      async sm3(input) { return sm3Digest(resolveInputBuffer(input)); },
      async hmacSha256(key, text, encoding = 'hex') {
        return crypto.createHmac('sha256', key).update(text).digest(encoding);
      },
      async aesCtrDecryptBatch({ key, keyEncoding = 'hex', cacheKey, outputCacheKey, segments }) {
        const keyBuf = Buffer.from(key, keyEncoding);
        const cipherName = keyBuf.length === 16 ? 'aes-128-ctr' : 'aes-256-ctr';
        const src = lru.getBytes(cacheKey);
        if (!src) throw new Error(`Missing source cacheKey: ${cacheKey}`);
        const outputs = [];
        for (const seg of segments) {
          const ivBuf = Buffer.from(seg.iv, 'hex');
          const iv16 = Buffer.alloc(16);
          ivBuf.copy(iv16, 0, 0, Math.min(16, ivBuf.length));
          const slice = src.subarray(seg.offset, seg.offset + seg.length);
          const skip = seg.skipBytes ?? 0;
          const paddedIn = skip > 0 ? Buffer.concat([Buffer.alloc(skip), slice]) : slice;
          const decipher = crypto.createDecipheriv(cipherName, keyBuf, iv16);
          const decrypted = Buffer.concat([decipher.update(paddedIn), decipher.final()]);
          outputs.push(skip > 0 ? decrypted.subarray(skip) : decrypted);
        }
        const combined = Buffer.concat(outputs);
        lru.setBytes(outputCacheKey, combined);
        return { cacheKey: outputCacheKey, byteLength: combined.length };
      },
    },
    credentials: async () => Object.fromEntries(secrets.entries()),
    secretWrite: async (field, value) => {
      if (value === null || value === undefined || value === '') secrets.delete(String(field));
      else secrets.set(String(field), String(value));
      return { ok: true };
    },
    sessionCache: {
      async get(key) {
        const slot = sessionSlots.get(String(key));
        if (!slot) return { hit: false, revision: 0, value: null };
        return { hit: true, revision: slot.revision, value: slot.value };
      },
      async put(key, value, expectedRevision = 0) {
        const current = sessionSlots.get(String(key));
        const rev = current ? current.revision : 0;
        if (expectedRevision !== undefined && expectedRevision !== rev) {
          return { ok: false, revision: rev };
        }
        sessionSlots.set(String(key), { revision: rev + 1, value });
        return { ok: true, revision: rev + 1 };
      },
    },
  };

  async function hostCall(op, args = {}) {
    switch (op) {
      case 'http': {
        const u = new URL(args.url);
        if (args.query && typeof args.query === 'object') {
          for (const [k, v] of Object.entries(args.query)) {
            if (v !== undefined && v !== null && v !== '') u.searchParams.set(k, String(v));
          }
        }
        const res = await host.http.request({
          url: u.toString(),
          method: args.method || 'GET',
          headers: args.headers || {},
          body: args.data !== undefined ? (typeof args.data === 'string' ? args.data : JSON.stringify(args.data)) : undefined,
          followRedirects: args.redirectPolicy !== 'reject',
        });
        let data = res.body;
        if (args.responseType !== 'text') {
          try { data = JSON.parse(res.body); } catch { /* keep raw string */ }
        }
        return { status: res.status, headers: res.headers, data };
      }
      case 'crypto': {
        if (args.kind === 'md5') return { value: await host.crypto.md5(String(args.text ?? '')) };
        if (args.kind === 'md5Batch') return { values: await host.crypto.md5Batch(args.texts) };
        if (args.kind === 'sha256') return { value: await host.crypto.sha256(String(args.text ?? '')) };
        if (args.kind === 'hmacSha256') return { value: await host.crypto.hmacSha256(String(args.key), String(args.message)) };
        if (args.kind === 'randomHex') return { value: await host.crypto.randomHex(args.bytes ?? 16) };
        throw new Error(`Unsupported crypto kind: ${args.kind}`);
      }
      case 'credentials':
        return await host.credentials();
      case 'secretWrite':
        return await host.secretWrite(args.field, args.value);
      case 'sessionCache':
        if (args.action === 'get') return await host.sessionCache.get(args.key);
        return await host.sessionCache.put(args.key, args.value, args.expectedRevision);
      case 'html':
        return await host.html.parse(args);
      default:
        throw new Error(`Unsupported hostCall op: ${op}`);
    }
  }

  return { host, hostCall, lru, stats, secrets };
}
