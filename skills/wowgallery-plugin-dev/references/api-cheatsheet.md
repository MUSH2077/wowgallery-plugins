# WowGallery `host.*` API Cheatsheet (`js-0.1`)

1. **`host.runtime`**: `{ hostVersion, apiVersion: '0.1', platform, unrestricted, locale, brightness }`
2. **`host.http.request(req)`**:
   - `{ url, method?, headers?, body?, bodyEncoding?, responseEncoding?, responseCacheKey?, responseCacheTtlMs?, followRedirects?, cookieMode?, domainSlot? }`
   - Setting `responseCacheKey` writes raw bytes directly into `host.cache` (zero-copy, `body: ''`).
3. **`host.cache`** (16 MiB volatile in-memory LRU, never written to disk):
   - `get(key, { encoding?, offset?, length? })`, `readSlice(key, offset, length, encoding?)`, `set(key, value, { encoding?, ttlMs? })`, `concat(destKey, parts, { ttlMs? })`, `has(key)`, `size(key)`, `remove(key)`, `keys()`, `clear()`.
4. **`host.storage`** (isolated KV, max 128 keys / 256 KiB): `get`, `set`, `remove`, `keys`, `clear`.
5. **`host.cookies`** (domain-scoped): `get(url)`, `set(url, setCookie)`, `clear(url?)`.
6. **`host.html` & `host.charset`**: `select(html, selector)`, `first(html, selector)`, `xpath(html, expr)`, `encodeComponent(text, charset)`, `encodeForm(params, charset)`.
7. **`host.crypto`**: `md5`, `sha1`, `sha256`, `sm3` (GB/T 32905-2016), `hmacSha256`, `aesCtrDecryptBatch({ key, keyEncoding, cacheKey, outputCacheKey, segments })`.
8. **Loopback Proxy `proxy(req)`**:
   - Receives `{ method: 'GET'|'HEAD', path, query, range?, params }`.
   - Returns `{ status, contentType, headers?, bodyCacheKey?, length?, releaseAfterSend?: true }`.
