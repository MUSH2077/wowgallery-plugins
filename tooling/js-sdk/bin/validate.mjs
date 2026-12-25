#!/usr/bin/env node
/**
 * Validate a WowGallery js-0.1 plugin directory (manifest, source, optional surface fixtures).
 */
import fs from 'node:fs';
import path from 'node:path';
import { validateManifest, validateSourceCode, validateSurfaceView } from '../lib/schema-validator.mjs';

const targetArg = process.argv[2];
if (!targetArg) {
  console.error('Usage: node bin/validate.mjs <plugin-dir>');
  process.exit(2);
}

const pluginDir = path.resolve(targetArg);
const manifestPath = path.join(pluginDir, 'manifest.json');
const entryPath = path.join(pluginDir, 'index.js');

const errors = [];
if (!fs.existsSync(manifestPath)) {
  errors.push('Missing manifest.json');
} else {
  try {
    const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
    errors.push(...validateManifest(manifest));
  } catch (err) {
    errors.push(`Invalid manifest.json JSON: ${err.message}`);
  }
}

if (!fs.existsSync(entryPath)) {
  errors.push('Missing index.js');
} else {
  errors.push(...validateSourceCode(fs.readFileSync(entryPath, 'utf8')));
}

const surfaceFixture = path.join(pluginDir, 'surface.fixture.json');
if (fs.existsSync(surfaceFixture)) {
  try {
    const view = JSON.parse(fs.readFileSync(surfaceFixture, 'utf8'));
    errors.push(...validateSurfaceView(view));
  } catch (err) {
    errors.push(`Invalid surface.fixture.json: ${err.message}`);
  }
}

if (errors.length > 0) {
  console.error(`FAIL ${path.basename(pluginDir)} (${errors.length} error(s)):`);
  for (const e of errors) console.error(`  - ${e}`);
  process.exit(1);
}

console.log(`PASS ${path.basename(pluginDir)}: manifest, sandbox source, and schema checks clean.`);
