#!/usr/bin/env node
/**
 * Offline & live smoke runner for WowGallery js-0.1 plugins (T-16).
 * Exercises search(), detail(), renderSurface() (+ SurfaceViewSpec validation),
 * onAction(), and proxy() using the device-aligned host simulator.
 */
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { createHostSimulator } from '../lib/host-runtime.mjs';
import { validateManifest, validateSourceCode, validateSurfaceView } from '../lib/schema-validator.mjs';

function parseArgs(argv) {
  const opts = { positional: [] };
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--unrestricted') {
      opts.unrestricted = true;
    } else if (arg.startsWith('--')) {
      const [key, inline] = arg.slice(2).split('=');
      if (inline !== undefined) opts[key] = inline;
      else { opts[key] = argv[i + 1]; i += 1; }
    } else {
      opts.positional.push(arg);
    }
  }
  return opts;
}

const opts = parseArgs(process.argv.slice(2));
const target = opts.positional[0];
if (!target) {
  console.error('Usage: node bin/smoke.mjs <plugin-dir> [--query=sea] [--surface=home] [--proxy-path=/stream.mp4] [--proxy-range=bytes=0-15] [--unrestricted]');
  process.exit(2);
}

const pluginDir = path.resolve(target);
const manifest = JSON.parse(fs.readFileSync(path.join(pluginDir, 'manifest.json'), 'utf8'));
const source = fs.readFileSync(path.join(pluginDir, 'index.js'), 'utf8');

const staticErrors = [...validateManifest(manifest), ...validateSourceCode(source)];
if (staticErrors.length > 0) {
  console.error('Static validation failed:', staticErrors);
  process.exit(1);
}

let fixtures = null;
const fixturePath = path.join(pluginDir, 'fixtures.mjs');
if (fs.existsSync(fixturePath)) {
  const mod = await import(pathToFileURL(fixturePath).href);
  fixtures = mod.default ?? mod.fixtures ?? null;
}

const { host, lru, stats } = createHostSimulator({
  manifest,
  unrestricted: Boolean(opts.unrestricted),
  fixtures,
});

const pluginMod = await import(pathToFileURL(path.join(pluginDir, 'index.js')).href);
const factory = pluginMod.default;
if (typeof factory !== 'function') {
  console.error('index.js must export default function createPlugin(host)');
  process.exit(1);
}
const plugin = factory(host);

const summary = {
  id: manifest.id,
  version: manifest.version,
  checks: [],
};

if (typeof plugin.search === 'function') {
  const query = opts.query ?? 'demo';
  const res = await plugin.search({ query });
  if (!res || !Array.isArray(res.items)) {
    throw new Error('search() must return { items: [...] }');
  }
  summary.checks.push({ step: 'search', query, count: res.items.length });

  if (res.items.length > 0 && typeof plugin.detail === 'function') {
    const firstId = res.items[0].id;
    const detail = await plugin.detail({ itemId: firstId });
    if (!detail || !detail.id || !detail.title) {
      throw new Error('detail() must return { id, title, ... }');
    }
    summary.checks.push({ step: 'detail', itemId: detail.id, title: detail.title });
  }
}

const declaredSurfaces = manifest.capabilities?.surfaces ?? [];
const surfaceId = opts.surface ?? declaredSurfaces[0]?.id;
if (surfaceId && typeof plugin.renderSurface === 'function') {
  const view = await plugin.renderSurface({ surfaceId, params: {}, state: {} });
  const surfaceErrors = validateSurfaceView(view);
  if (surfaceErrors.length > 0) {
    throw new Error(`renderSurface('${surfaceId}') schema violations:\n- ${surfaceErrors.join('\n- ')}`);
  }
  summary.checks.push({
    step: 'renderSurface',
    surfaceId,
    title: view.title,
    bodyNodes: view.layout.body.length,
  });
}

if (opts['proxy-path'] && typeof plugin.proxy === 'function') {
  const proxyRes = await plugin.proxy({
    method: 'GET',
    path: opts['proxy-path'],
    query: {},
    range: opts['proxy-range'],
    params: { streamPath: opts['proxy-path'] },
  });
  if (!proxyRes || typeof proxyRes.status !== 'number' || !proxyRes.contentType) {
    throw new Error('proxy() must return { status, contentType, ... }');
  }
  let bytes = 0;
  if (proxyRes.bodyCacheKey) {
    bytes = (await host.cache.size(proxyRes.bodyCacheKey)) ?? 0;
    if (proxyRes.releaseAfterSend) {
      await host.cache.remove(proxyRes.bodyCacheKey);
    }
  } else if (typeof proxyRes.body === 'string') {
    bytes = Buffer.byteLength(proxyRes.body, proxyRes.bodyEncoding === 'base64' ? 'base64' : 'utf8');
  }
  summary.checks.push({
    step: 'proxy',
    status: proxyRes.status,
    contentType: proxyRes.contentType,
    bytes,
    cacheBytesAfterRelease: lru.totalBytes,
  });
}

summary.stats = stats;
console.log(JSON.stringify(summary, null, 2));
