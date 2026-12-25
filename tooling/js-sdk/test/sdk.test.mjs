import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { createHostSimulator, sm3Digest } from '../lib/host-runtime.mjs';
import { validateManifest, validateSourceCode, validateSurfaceView } from '../lib/schema-validator.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const SDK_ROOT = path.resolve(__dirname, '..');
const REPO_ROOT = path.resolve(SDK_ROOT, '..', '..');
const TEMPLATES_DIR = path.join(REPO_ROOT, 'templates', 'js-0.1');

test('SM3 digest matches GB/T 32905-2016 vector', () => {
  assert.equal(
    sm3Digest('abc'),
    '66c7f0f462eeedd9d1f2d46bdc10e4e24167c4875cf2f7a2297da02b8f4ba8e0',
  );
});

test('validator rejects forbidden globals and surface ceiling violations', () => {
  const srcErrors = validateSourceCode('export default function createPlugin(){ return fetch("https://a.com"); }');
  assert.ok(srcErrors.some((e) => e.includes('fetch')));

  let deep = { type: 'markdown_block', markdown: 'leaf' };
  for (let i = 0; i < 10; i += 1) deep = { type: 'section', title: `L${i}`, child: deep };
  const depthErrors = validateSurfaceView({ schemaVersion: 1, title: 'Deep', layout: { body: [deep] } });
  assert.ok(depthErrors.some((e) => e.includes('nesting depth')));
});

test('host simulator enforces origin allowlist and 16 MiB LRU eviction', async () => {
  const { host, lru } = createHostSimulator({
    manifest: { permissions: { network: { origins: ['https://api.example.com'] } } },
    cacheMaxBytes: 10,
    fixtures: { 'https://api.example.com/ok': { status: 200, body: 'hello' } },
  });

  await assert.rejects(
    () => host.http.request({ url: 'https://blocked.example.net/x' }),
    /Blocked network origin/,
  );
  await host.cache.set('k1', '123456');
  await host.cache.set('k2', 'abcdef');
  assert.equal(await host.cache.has('k1'), false);
  assert.equal(await host.cache.has('k2'), true);
  assert.equal(lru.totalBytes, 6);
});

test('all 4 official templates pass validate, smoke, create, and pack', () => {
  const templates = [
    { name: 'data-only-gallery', extraSmoke: [] },
    { name: 'declarative-surface-source', extraSmoke: ['--surface=home'] },
    { name: 'video-proxy-protocol', extraSmoke: ['--proxy-path=/stream/vid-1.mp4', '--proxy-range=bytes=0-15'] },
    { name: 'web-auth-source', extraSmoke: ['--surface=settings'] },
  ];

  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'wg-sdk-test-'));
  try {
    for (const tpl of templates) {
      const tplDir = path.join(TEMPLATES_DIR, tpl.name);
      const manifest = JSON.parse(fs.readFileSync(path.join(tplDir, 'manifest.json'), 'utf8'));
      assert.deepEqual(validateManifest(manifest), []);

      execFileSync(process.execPath, [path.join(SDK_ROOT, 'bin', 'validate.mjs'), tplDir], { stdio: 'pipe' });
      const smokeOut = execFileSync(
        process.execPath,
        [path.join(SDK_ROOT, 'bin', 'smoke.mjs'), tplDir, '--query=demo', ...tpl.extraSmoke],
        { encoding: 'utf8' },
      );
      const parsed = JSON.parse(smokeOut);
      assert.ok(parsed.checks.length >= 1);

      const scaffoldOut = path.join(tmpDir, tpl.name);
      execFileSync(
        process.execPath,
        [
          path.join(SDK_ROOT, 'bin', 'create.mjs'),
          '--template', tpl.name,
          '--id', `org.test.${tpl.name.replace(/-/g, '')}`,
          '--name', `Test ${tpl.name}`,
          '--origin', 'https://api.example.com',
          '--out', scaffoldOut,
        ],
        { stdio: 'pipe' },
      );
      const packOut = execFileSync(
        process.execPath,
        [path.join(SDK_ROOT, 'bin', 'pack.mjs'), scaffoldOut, path.join(tmpDir, `${tpl.name}.wgp`)],
        { encoding: 'utf8' },
      );
      const packMeta = JSON.parse(packOut);
      assert.equal(packMeta.runtime, 'js-0.1');
      assert.ok(packMeta.bytes > 100);
    }
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});
