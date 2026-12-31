/**
 * Zero-dependency validator for WowGallery js-0.1 plugin manifests,
 * sandboxed JS source restrictions, and Declarative Surface ViewSpec v1.
 */

const ID_RE = /^[a-z][a-z0-9-]*(\.[a-z][a-z0-9-]*){2,}$|^[a-z][a-z0-9-]{1,31}$/;
const SEMVER_RE = /^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$/;
const ORIGIN_RE = /^https:\/\/(\*\.)?[a-z0-9.-]+(:[0-9]{1,5})?$/;
const SURFACE_ID_RE = /^[a-z][a-z0-9_-]{0,31}$/;

const MEDIA_TYPES = new Set([
  'image', 'gallery', 'video', 'audio', 'novel', 'manga', 'mixed',
]);
const DATA_CAPS = new Set([
  'search', 'browse', 'detail', 'read', 'resolve', 'proxy', 'comments', 'ratings',
]);
const SURFACE_ENTRIES = new Set(['source_tab', 'route', 'settings']);
const SURFACE_ICONS = new Set([
  'home', 'explore', 'ranking', 'creator', 'search', 'folder', 'video', 'audio', 'book', 'settings',
]);
const TONES = new Set(['default', 'accent', 'muted', 'danger']);
const ACTION_TYPES = new Set([
  'open_detail', 'open_reader', 'open_player', 'navigate_surface',
  'dispatch', 'open_web_auth', 'toast', 'confirm',
]);
const HEADER_TYPES = new Set(['filter_bar', 'search_header', 'tabs']);
const NODE_TYPES = new Set([
  'section', 'horizontal_rail', 'grid', 'masonry_grid', 'list',
  'banner_carousel', 'hero_header', 'stat_row', 'tag_cloud',
  'markdown_block', 'notice_banner', 'filter_bar', 'search_header',
  'tabs', 'form',
]);
const FORM_FIELD_TYPES = new Set(['text_input', 'select', 'switch', 'submit_button']);

const FORBIDDEN_GLOBALS = [
  { name: 'window', re: /\bwindow\s*\./ },
  { name: 'document', re: /\bdocument\s*\./ },
  { name: 'fetch', re: /\bfetch\s*\(/ },
  { name: 'XMLHttpRequest', re: /\bXMLHttpRequest\b/ },
  { name: 'require', re: /\brequire\s*\(/ },
  { name: 'process', re: /\bprocess\s*\./ },
  { name: 'Buffer', re: /\bBuffer\s*\./ },
  { name: 'eval', re: /\beval\s*\(/ },
];

export const SURFACE_MAX_NODES = 500;
export const SURFACE_MAX_DEPTH = 8;

export function validateManifest(manifest) {
  const errors = [];
  if (!manifest || typeof manifest !== 'object' || Array.isArray(manifest)) {
    return ['manifest must be a JSON object'];
  }
  if (typeof manifest.id !== 'string' || !ID_RE.test(manifest.id)) {
    errors.push('id must be a reverse-domain string with at least 3 dot segments');
  }
  if (typeof manifest.name !== 'string' || manifest.name.trim().length === 0) {
    errors.push('name must be a non-empty string');
  }
  if (typeof manifest.version !== 'string' || !SEMVER_RE.test(manifest.version)) {
    errors.push('version must be valid semver (X.Y.Z)');
  }
  if (manifest.runtime !== 'js-0.1') {
    errors.push('runtime must be "js-0.1"');
  }
  if (manifest.apiVersion !== '0.1') {
    errors.push('apiVersion must be "0.1"');
  }
  if (manifest.entry !== 'index.js') {
    errors.push('entry must be "index.js"');
  }
  if (!MEDIA_TYPES.has(manifest.mediaType)) {
    errors.push(`unsupported mediaType: ${manifest.mediaType}`);
  }
  if (!Array.isArray(manifest.languages) || manifest.languages.length === 0) {
    errors.push('languages must be a non-empty array');
  }
  const origins = manifest.permissions?.network?.origins;
  if (!Array.isArray(origins)) {
    errors.push('permissions.network.origins must be an array');
  } else {
    for (const origin of origins) {
      if (typeof origin !== 'string' || !ORIGIN_RE.test(origin)) {
        errors.push(`invalid network origin (must be https://host[:port], no path): ${origin}`);
      }
    }
  }
  if (manifest.capabilities?.data !== undefined) {
    if (!Array.isArray(manifest.capabilities.data)) {
      errors.push('capabilities.data must be an array');
    } else {
      for (const cap of manifest.capabilities.data) {
        if (!DATA_CAPS.has(cap)) errors.push(`unknown data capability: ${cap}`);
      }
    }
  }
  if (manifest.capabilities?.surfaces !== undefined) {
    const surfaces = manifest.capabilities.surfaces;
    if (!Array.isArray(surfaces) || surfaces.length > 12) {
      errors.push('capabilities.surfaces must be an array of at most 12 entries');
    } else {
      const seen = new Set();
      for (const s of surfaces) {
        if (!s || typeof s !== 'object') {
          errors.push('surface entry must be an object');
          continue;
        }
        if (typeof s.id !== 'string' || !SURFACE_ID_RE.test(s.id)) {
          errors.push(`invalid surface id: ${s.id}`);
        } else if (seen.has(s.id)) {
          errors.push(`duplicate surface id: ${s.id}`);
        } else {
          seen.add(s.id);
        }
        if (typeof s.title !== 'string' || s.title.trim().length === 0) {
          errors.push(`surface ${s.id} must have a non-empty title`);
        }
        if (!SURFACE_ENTRIES.has(s.entry)) {
          errors.push(`surface ${s.id} has invalid entry: ${s.entry}`);
        }
        if (s.iconToken !== undefined && !SURFACE_ICONS.has(s.iconToken)) {
          errors.push(`surface ${s.id} has invalid iconToken: ${s.iconToken}`);
        }
      }
    }
  }
  return errors;
}

export function validateSourceCode(source) {
  const errors = [];
  if (typeof source !== 'string' || source.trim().length === 0) {
    return ['index.js source is empty'];
  }
  if (!/export\s+default\s+function\s+createPlugin\b/.test(source) &&
      !/export\s+default\s+/.test(source)) {
    errors.push('index.js must export a default createPlugin(host) factory');
  }
  const stripped = source
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/\/\/.*$/gm, '');
  for (const rule of FORBIDDEN_GLOBALS) {
    if (rule.re.test(stripped)) {
      errors.push(`forbidden host-incompatible global detected: ${rule.name}`);
    }
  }
  return errors;
}

function validateAction(action, path, errors, depth = 0) {
  if (!action || typeof action !== 'object') {
    errors.push(`${path}: action must be an object`);
    return;
  }
  if (!ACTION_TYPES.has(action.type)) {
    errors.push(`${path}: unknown action type "${action.type}"`);
    return;
  }
  if (action.tone !== undefined && !TONES.has(action.tone)) {
    errors.push(`${path}: invalid tone "${action.tone}"`);
  }
  switch (action.type) {
    case 'open_detail':
    case 'open_reader':
    case 'open_player':
      if (typeof action.itemId !== 'string' || !action.itemId) {
        errors.push(`${path}: ${action.type} requires non-empty itemId`);
      }
      break;
    case 'navigate_surface':
      if (typeof action.surfaceId !== 'string' || !SURFACE_ID_RE.test(action.surfaceId)) {
        errors.push(`${path}: navigate_surface requires valid surfaceId`);
      }
      break;
    case 'dispatch':
      if (typeof action.event !== 'string' || !action.event) {
        errors.push(`${path}: dispatch requires non-empty event`);
      }
      break;
    case 'open_web_auth':
      if (typeof action.url !== 'string' || !action.url.startsWith('https://')) {
        errors.push(`${path}: open_web_auth requires https:// url`);
      }
      break;
    case 'toast':
      if (typeof action.message !== 'string' || !action.message) {
        errors.push(`${path}: toast requires message`);
      }
      break;
    case 'confirm':
      if (depth >= 2) {
        errors.push(`${path}: nested confirm actions are not allowed`);
      } else {
        validateAction(action.onConfirm, `${path}.onConfirm`, errors, depth + 1);
      }
      break;
  }
}

export function validateSurfaceView(view) {
  const errors = [];
  if (!view || typeof view !== 'object' || Array.isArray(view)) {
    return ['surface view must be an object'];
  }
  if (view.schemaVersion !== 1) {
    errors.push(`surface schemaVersion must be 1, got ${view.schemaVersion}`);
  }
  if (typeof view.title !== 'string' || !view.title.trim()) {
    errors.push('surface title must be a non-empty string');
  }
  if (!view.layout || typeof view.layout !== 'object' || !Array.isArray(view.layout.body)) {
    errors.push('surface layout.body must be an array');
    return errors;
  }

  let nodeCount = 0;

  function visitNode(node, path, depth) {
    nodeCount += 1;
    if (nodeCount > SURFACE_MAX_NODES) {
      if (nodeCount === SURFACE_MAX_NODES + 1) {
        errors.push(`surface exceeds max node budget (${SURFACE_MAX_NODES})`);
      }
      return;
    }
    if (depth > SURFACE_MAX_DEPTH) {
      errors.push(`${path}: exceeds max nesting depth (${SURFACE_MAX_DEPTH})`);
      return;
    }
    if (!node || typeof node !== 'object') {
      errors.push(`${path}: node must be an object`);
      return;
    }
    if (!NODE_TYPES.has(node.type)) {
      errors.push(`${path}: unsupported node type "${node.type}"`);
      return;
    }
    if (node.tone !== undefined && !TONES.has(node.tone)) {
      errors.push(`${path}: invalid tone "${node.tone}"`);
    }
    if (node.type === 'section') {
      if (typeof node.title !== 'string' || !node.title) {
        errors.push(`${path}: section requires title`);
      }
      if (node.moreAction) validateAction(node.moreAction, `${path}.moreAction`, errors);
      visitNode(node.child, `${path}.child`, depth + 1);
      return;
    }
    if (['horizontal_rail', 'grid', 'masonry_grid', 'list', 'banner_carousel'].includes(node.type)) {
      if (!Array.isArray(node.items)) {
        errors.push(`${path}: ${node.type} requires items array`);
        return;
      }
      node.items.forEach((card, i) => {
        nodeCount += 1;
        if (!card || card.type !== 'media_card' || !card.itemId || !card.title) {
          errors.push(`${path}.items[${i}]: must be a valid media_card with itemId and title`);
          return;
        }
        if (card.tone !== undefined && !TONES.has(card.tone)) {
          errors.push(`${path}.items[${i}]: invalid tone "${card.tone}"`);
        }
        if (card.onTap) validateAction(card.onTap, `${path}.items[${i}].onTap`, errors);
      });
      return;
    }
    if (node.type === 'form') {
      if (!Array.isArray(node.fields) || node.fields.length === 0) {
        errors.push(`${path}: form requires non-empty fields`);
        return;
      }
      node.fields.forEach((field, i) => {
        if (!field || !FORM_FIELD_TYPES.has(field.type)) {
          errors.push(`${path}.fields[${i}]: invalid form field type`);
        } else if (field.type === 'submit_button') {
          validateAction(field.onTap, `${path}.fields[${i}].onTap`, errors);
        }
      });
      return;
    }
    if (node.type === 'tag_cloud' && Array.isArray(node.tags)) {
      node.tags.forEach((t, i) => {
        if (t?.onTap) validateAction(t.onTap, `${path}.tags[${i}].onTap`, errors);
      });
    }
    if (node.type === 'hero_header' && node.primaryAction?.action) {
      validateAction(node.primaryAction.action, `${path}.primaryAction.action`, errors);
    }
    if (node.type === 'notice_banner' && node.onAction) {
      validateAction(node.onAction, `${path}.onAction`, errors);
    }
    if (node.onChange) validateAction(node.onChange, `${path}.onChange`, errors);
    if (node.onSubmit) validateAction(node.onSubmit, `${path}.onSubmit`, errors);
  }

  if (view.layout.header !== undefined) {
    if (!HEADER_TYPES.has(view.layout.header?.type)) {
      errors.push(`layout.header must be one of filter_bar/search_header/tabs`);
    } else {
      visitNode(view.layout.header, 'layout.header', 1);
    }
  }
  view.layout.body.forEach((node, idx) => visitNode(node, `layout.body[${idx}]`, 1));
  return errors;
}
