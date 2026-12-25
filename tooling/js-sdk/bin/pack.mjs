#!/usr/bin/env node
/**
 * Package a validated js-0.1 plugin into a deterministic uncompressed-or-deflated
 * zip bundle (.wgp.zip) and emit its SHA-256 manifest entry (zero npm deps).
 */
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { validateManifest, validateSourceCode } from '../lib/schema-validator.mjs';

function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i += 1) {
    c ^= buf[i];
    for (let k = 0; k < 8; k += 1) {
      c = (c >>> 1) ^ (0xedb88320 & -(c & 1));
    }
  }
  return (c ^ 0xffffffff) >>> 0;
}

function buildZip(files) {
  const localParts = [];
  const centralParts = [];
  let offset = 0;

  for (const { name, data } of files) {
    const nameBuf = Buffer.from(name, 'utf8');
    const compressed = zlib.deflateRawSync(data, { level: 9 });
    const crc = crc32(data);

    const local = Buffer.alloc(30 + nameBuf.length);
    local.writeUInt32LE(0x04034b50, 0);
    local.writeUInt16LE(20, 4);
    local.writeUInt16LE(0, 6);
    local.writeUInt16LE(8, 8);
    local.writeUInt16LE(0, 10);
    local.writeUInt16LE(0, 12);
    local.writeUInt32LE(crc, 14);
    local.writeUInt32LE(compressed.length, 18);
    local.writeUInt32LE(data.length, 22);
    local.writeUInt16LE(nameBuf.length, 26);
    local.writeUInt16LE(0, 28);
    nameBuf.copy(local, 30);
    localParts.push(local, compressed);

    const central = Buffer.alloc(46 + nameBuf.length);
    central.writeUInt32LE(0x02014b50, 0);
    central.writeUInt16LE(20, 4);
    central.writeUInt16LE(20, 6);
    central.writeUInt16LE(0, 8);
    central.writeUInt16LE(8, 10);
    central.writeUInt16LE(0, 12);
    central.writeUInt16LE(0, 14);
    central.writeUInt32LE(crc, 16);
    central.writeUInt32LE(compressed.length, 20);
    central.writeUInt32LE(data.length, 24);
    central.writeUInt16LE(nameBuf.length, 28);
    central.writeUInt16LE(0, 30);
    central.writeUInt16LE(0, 32);
    central.writeUInt16LE(0, 34);
    central.writeUInt16LE(0, 36);
    central.writeUInt32LE(0, 38);
    central.writeUInt32LE(offset, 42);
    nameBuf.copy(central, 46);
    centralParts.push(central);

    offset += local.length + compressed.length;
  }

  const centralBuf = Buffer.concat(centralParts);
  const eocd = Buffer.alloc(22);
  eocd.writeUInt32LE(0x06054b50, 0);
  eocd.writeUInt16LE(0, 4);
  eocd.writeUInt16LE(0, 6);
  eocd.writeUInt16LE(files.length, 8);
  eocd.writeUInt16LE(files.length, 10);
  eocd.writeUInt32LE(centralBuf.length, 12);
  eocd.writeUInt32LE(offset, 16);
  eocd.writeUInt16LE(0, 20);

  return Buffer.concat([...localParts, centralBuf, eocd]);
}

const target = process.argv[2];
const outArg = process.argv[3];
if (!target) {
  console.error('Usage: node bin/pack.mjs <plugin-dir> [output.zip]');
  process.exit(2);
}

const pluginDir = path.resolve(target);
const manifestBytes = fs.readFileSync(path.join(pluginDir, 'manifest.json'));
const sourceBytes = fs.readFileSync(path.join(pluginDir, 'index.js'));
const manifest = JSON.parse(manifestBytes.toString('utf8'));
const errors = [...validateManifest(manifest), ...validateSourceCode(sourceBytes.toString('utf8'))];
if (errors.length > 0) {
  console.error('Cannot pack invalid plugin:', errors);
  process.exit(1);
}

const zipBytes = buildZip([
  { name: 'index.js', data: sourceBytes },
  { name: 'manifest.json', data: manifestBytes },
]);
const sha256 = crypto.createHash('sha256').update(zipBytes).digest('hex');
const outPath = outArg
  ? path.resolve(outArg)
  : path.join(pluginDir, `${manifest.id}-${manifest.version}.wgp`);
fs.mkdirSync(path.dirname(outPath), { recursive: true });
fs.writeFileSync(outPath, zipBytes);

console.log(JSON.stringify({
  id: manifest.id,
  version: manifest.version,
  runtime: manifest.runtime,
  file: path.basename(outPath),
  bytes: zipBytes.length,
  sha256,
}, null, 2));
