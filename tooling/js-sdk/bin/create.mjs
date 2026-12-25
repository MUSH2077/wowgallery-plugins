#!/usr/bin/env node
/**
 * Scaffold a new WowGallery js-0.1 plugin from official templates (T-16).
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..', '..', '..');
const TEMPLATES_DIR = path.join(REPO_ROOT, 'templates', 'js-0.1');

function parseArgs(argv) {
  const opts = {};
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg.startsWith('--')) {
      const [key, inline] = arg.slice(2).split('=');
      if (inline !== undefined) {
        opts[key] = inline;
      } else {
        opts[key] = argv[i + 1];
        i += 1;
      }
    }
  }
  return opts;
}

const opts = parseArgs(process.argv.slice(2));
const templateName = opts.template || 'declarative-surface-source';
const id = opts.id || 'org.example.myplugin';
const name = opts.name || 'Example Source';
const origin = opts.origin || 'https://api.example.com';
const outDir = opts.out ? path.resolve(opts.out) : path.join(process.cwd(), 'plugins-js', id.split('.').pop());

const srcDir = path.join(TEMPLATES_DIR, templateName);
if (!fs.existsSync(srcDir)) {
  const available = fs.existsSync(TEMPLATES_DIR)
    ? fs.readdirSync(TEMPLATES_DIR).join(', ')
    : '(none)';
  console.error(`Unknown template '${templateName}'. Available: ${available}`);
  process.exit(1);
}

fs.mkdirSync(outDir, { recursive: true });
for (const file of fs.readdirSync(srcDir)) {
  const srcPath = path.join(srcDir, file);
  const dstPath = path.join(outDir, file);
  if (!fs.statSync(srcPath).isFile()) continue;
  let content = fs.readFileSync(srcPath, 'utf8');
  content = content
    .replaceAll('org.example.template', id)
    .replaceAll('Example Template Source', name)
    .replaceAll('https://api.example.com', origin);
  fs.writeFileSync(dstPath, content, 'utf8');
}

console.log(`Scaffolded '${templateName}' plugin at ${outDir}`);
