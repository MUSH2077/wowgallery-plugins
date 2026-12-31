import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { createHostSimulator } from '../lib/host-runtime.mjs';
import { validateManifest, validateSourceCode, validateSurfaceView } from '../lib/schema-validator.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const SDK_ROOT = path.resolve(__dirname, '..');
const REPO_ROOT = path.resolve(SDK_ROOT, '..', '..');
const PLUGINS_JS_DIR = path.join(REPO_ROOT, 'plugins-js');

async function loadJsPlugin(name) {
  const file = path.join(PLUGINS_JS_DIR, name, 'index.js');
  const mod = await import(`${pathToFileURL(file).href}?t=${Date.now()}`);
  return mod.default;
}

test('all 3 js-0.1 manga pilots validate and pack cleanly', () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'wg-manga-js-'));
  try {
    for (const name of ['e-hentai', 'jmcomic', 'pikapika']) {
      const dir = path.join(PLUGINS_JS_DIR, name);
      const manifest = JSON.parse(fs.readFileSync(path.join(dir, 'manifest.json'), 'utf8'));
      const source = fs.readFileSync(path.join(dir, 'index.js'), 'utf8');
      assert.deepEqual(validateManifest(manifest), []);
      assert.deepEqual(validateSourceCode(source), []);
      const packed = JSON.parse(
        execFileSync(
          process.execPath,
          [path.join(SDK_ROOT, 'bin', 'pack.mjs'), dir, path.join(tmpDir, `${name}.wgp`)],
          { encoding: 'utf8' },
        ),
      );
      assert.equal(packed.runtime, 'js-0.1');
      assert.equal(packed.id, name);
    }
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});

test('e-hentai js-0.1 Surface guide passes ViewSpec validation and action dispatch', async () => {
  const manifest = JSON.parse(fs.readFileSync(path.join(PLUGINS_JS_DIR, 'e-hentai', 'manifest.json'), 'utf8'));
  const { host } = createHostSimulator({ manifest });
  const plugin = (await loadJsPlugin('e-hentai'))(host);
  const view = await plugin.renderSurface({ surfaceId: 'eh_guide' });
  assert.deepEqual(validateSurfaceView(view), []);
  const acted = await plugin.onAction({ surfaceId: 'eh_guide', event: 'select_category', payload: { value: '1019' } });
  assert.equal(acted.ok, true);
  assert.equal(acted.state.category, '1019');
  assert.deepEqual(validateSurfaceView(acted.view), []);
});

test('jmcomic js-0.1 batches 50 tiled pages into a single md5Batch RPC', async () => {
  const manifest = JSON.parse(fs.readFileSync(path.join(PLUGINS_JS_DIR, 'jmcomic', 'manifest.json'), 'utf8'));
  const names = Array.from({ length: 50 }, (_, i) => `${String(i + 1).padStart(5, '0')}.jpg`);
  const { host } = createHostSimulator({
    manifest,
    fixtures: {
      'https://18comic.ink/photo/500000': {
        status: 200,
        body: `<script>var scramble_id = 220980; var page_arr = ${JSON.stringify(names)};</script>`,
      },
    },
  });
  let batchCalls = 0;
  const origBatch = host.crypto.md5Batch;
  host.crypto.md5Batch = async (texts) => {
    batchCalls += 1;
    assert.equal(texts.length, 50);
    return origBatch(texts);
  };
  const plugin = (await loadJsPlugin('jmcomic'))(host);
  const res = await plugin.getWork({ id: '127:photo:500000' });
  assert.equal(batchCalls, 1);
  assert.equal(res.assets.length, 50);
  assert.ok(res.assets.every((a) => a.extensions.verticalBands >= 2 && a.extensions.verticalBands <= 20));
});

test('pikapika js-0.1 uses randomHex/hmacSha256 and fetches 5 pages cleanly', async () => {
  const manifest = JSON.parse(fs.readFileSync(path.join(PLUGINS_JS_DIR, 'pikapika', 'manifest.json'), 'utf8'));
  const id = 'ab1234567890123456789012';
  const { host, secrets } = createHostSimulator({
    manifest,
    fixtures: (req) => {
      const page = Number(new URL(req.url).searchParams.get('page') || 1);
      return {
        status: 200,
        body: JSON.stringify({
          code: 200,
          data: { eps: { docs: [{ order: page, title: `Ep ${page}` }], page, pages: 5 } },
        }),
      };
    },
  });
  secrets.set('apiKey', 'test-app');
  secrets.set('clientSecret', 'test-secret');
  secrets.set('authToken', 'test-session');
  let randomCalls = 0;
  let hmacCalls = 0;
  const origRng = host.crypto.randomHex;
  const origHmac = host.crypto.hmacSha256;
  host.crypto.randomHex = async (n) => { randomCalls += 1; return origRng(n); };
  host.crypto.hmacSha256 = async (k, m) => { hmacCalls += 1; return origHmac(k, m); };

  const plugin = (await loadJsPlugin('pikapika'))(host);
  const res = await plugin.getWork({ id });
  assert.equal(randomCalls, 5);
  assert.equal(hmacCalls, 5);
  assert.deepEqual(res.extensions.chapters.map((c) => c.order), [1, 2, 3, 4, 5]);
});

test('all 3 js-0.1 manga pilots declare read-only comments and parse fixtures', async () => {
  const ehManifest = JSON.parse(fs.readFileSync(path.join(PLUGINS_JS_DIR, 'e-hentai', 'manifest.json'), 'utf8'));
  const ehSim = createHostSimulator({
    manifest: ehManifest,
    fixtures: {
      'https://e-hentai.org/g/12345/abcdef1234/': {
        status: 200,
        body: '<div class="c1"><a name="c1"></a><div class="c3">Posted on 31 December 2026, 10:00 by <a href="u">Bob</a></div><div class="c6">Cool!</div></div></div>',
      },
    },
  });
  const eh = (await loadJsPlugin('e-hentai'))(ehSim.host);
  assert.equal(eh.describe().commentFeed.readOnly, true);
  const ehComments = await eh.comments({ id: '12345:abcdef1234' });
  assert.equal(ehComments.comments.length, 1);
  assert.equal(ehComments.comments[0].text, 'Cool!');

  const jmManifest = JSON.parse(fs.readFileSync(path.join(PLUGINS_JS_DIR, 'jmcomic', 'manifest.json'), 'utf8'));
  const jmSim = createHostSimulator({
    manifest: jmManifest,
    fixtures: {
      'https://18comic.ink/album/127': {
        status: 200,
        body: '<div class="timeline-content">Nice book</div>',
      },
    },
  });
  const jm = (await loadJsPlugin('jmcomic'))(jmSim.host);
  assert.equal(jm.describe().commentFeed.readOnly, true);
  const jmComments = await jm.comments({ id: '127:photo:500000' });
  assert.equal(jmComments.comments.length, 1);
  assert.equal(jmComments.comments[0].text, 'Nice book');

  const pikaManifest = JSON.parse(fs.readFileSync(path.join(PLUGINS_JS_DIR, 'pikapika', 'manifest.json'), 'utf8'));
  const pikaSim = createHostSimulator({
    manifest: pikaManifest,
    fixtures: {
      'https://picaapi.picacomic.com/comics/ab1234567890123456789012/comments?page=1': {
        status: 200,
        body: JSON.stringify({
          code: 200,
          data: {
            comments: {
              docs: [{ _id: 'c1', content: 'Pika!', _user: { _id: 'u1', name: 'Alice' } }],
              pages: 1,
            },
          },
        }),
      },
    },
  });
  pikaSim.secrets.set('apiKey', 'k');
  pikaSim.secrets.set('clientSecret', 's');
  const pika = (await loadJsPlugin('pikapika'))(pikaSim.host);
  assert.equal(pika.describe().commentFeed.readOnly, true);
  assert.equal(pika.describe().commentFeed.threads, true);
  const pikaComments = await pika.comments({ id: 'ab1234567890123456789012' });
  assert.equal(pikaComments.comments.length, 1);
  assert.equal(pikaComments.comments[0].text, 'Pika!');
});
