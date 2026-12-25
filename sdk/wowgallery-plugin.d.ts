// WowGallery JS-0.1 Plugin Contract (Data-First + Optional Declarative Surface)
// Runs inside QuickJS (Android, 32 MiB heap) or JavaScriptCore (iOS).
// Standard ECMAScript only: no window, document, fetch, Buffer, fs, or process.

import type { SurfaceActionResult, SurfaceViewSpec } from './surface';

export interface HostHttpRequest {
  url: string;
  method?: 'GET' | 'POST' | 'PUT' | 'DELETE' | 'PATCH' | 'HEAD';
  headers?: Record<string, string>;
  body?: string;
  bodyEncoding?: 'utf8' | 'base64';
  responseEncoding?: 'utf8' | 'base64';
  responseCacheKey?: string;
  responseCacheTtlMs?: number;
  charset?: 'utf-8' | 'gbk' | 'gb18030' | 'latin1';
  followRedirects?: boolean;
  cookieMode?: 'isolated' | 'manual' | 'shared';
  maxBytes?: number;
  domainSlot?: string;
}

export interface HostHttpResponse {
  status: number;
  url?: string;
  headers: Record<string, string>;
  setCookies?: string[];
  body: string;
  bodyCacheKey?: string;
  byteLength: number;
}

export interface HostHtmlNode {
  text: string;
  html: string;
  outerHtml: string;
  attrs: Record<string, string>;
}

export interface HostApi {
  readonly runtime: {
    readonly hostVersion: string;
    readonly apiVersion: '0.1';
    readonly platform: 'android' | 'ios' | 'node-smoke';
    readonly unrestricted: boolean;
    readonly locale: string;
    readonly brightness: 'light' | 'dark';
  };
  readonly http: {
    request(req: HostHttpRequest): Promise<HostHttpResponse>;
  };
  readonly cache: {
    get(key: string, opts?: { encoding?: 'utf8' | 'base64' | 'hex'; offset?: number; length?: number }): Promise<string | null>;
    readSlice(key: string, offset: number, length: number, encoding?: 'utf8' | 'base64' | 'hex'): Promise<string | null>;
    set(key: string, value: string, opts?: { encoding?: 'utf8' | 'base64' | 'hex'; ttlMs?: number }): Promise<number>;
    concat(destKey: string, parts: Array<{ cacheKey: string; offset?: number; length?: number } | { data: string; encoding?: 'utf8' | 'base64' | 'hex' }>, opts?: { ttlMs?: number }): Promise<number>;
    has(key: string): Promise<boolean>;
    size(key: string): Promise<number | null>;
    remove(key: string): Promise<boolean>;
    keys(): Promise<string[]>;
    clear(): Promise<void>;
  };
  readonly storage: {
    get(key: string): Promise<string | null>;
    set(key: string, value: string, opts?: { ttlMs?: number }): Promise<void>;
    remove(key: string): Promise<void>;
    keys(): Promise<string[]>;
    clear(): Promise<void>;
  };
  readonly cookies: {
    get(url: string): Promise<string>;
    set(url: string, setCookieHeader: string): Promise<void>;
    clear(url?: string): Promise<void>;
  };
  readonly html: {
    select(html: string, selector: string): Promise<HostHtmlNode[]>;
    first(html: string, selector: string): Promise<HostHtmlNode | null>;
    xpath(html: string, expr: string): Promise<{ text: string; texts: string[]; attrs: string[] }>;
  };
  readonly charset: {
    encodeComponent(text: string, charset: 'utf-8' | 'gbk' | 'gb18030'): Promise<string>;
    encodeForm(params: Record<string, string>, charset: 'utf-8' | 'gbk' | 'gb18030'): Promise<string>;
  };
  readonly crypto: {
    md5(input: string | { cacheKey: string; offset?: number; length?: number }): Promise<string>;
    sha1(input: string | { cacheKey: string; offset?: number; length?: number }): Promise<string>;
    sha256(input: string | { cacheKey: string; offset?: number; length?: number }): Promise<string>;
    sm3(input: string | { cacheKey: string; offset?: number; length?: number }): Promise<string>;
    hmacSha256(key: string, text: string, encoding?: 'hex' | 'base64'): Promise<string>;
    aesCtrDecryptBatch(opts: {
      key: string;
      keyEncoding?: 'hex' | 'base64';
      cacheKey: string;
      outputCacheKey: string;
      segments: Array<{ offset: number; length: number; iv: string; skipBytes?: number }>;
    }): Promise<{ cacheKey: string; byteLength: number }>;
  };
}

export interface CatalogItem {
  id: string;
  title: string;
  subtitle?: string;
  coverUrl?: string;
  mediaType: 'image' | 'gallery' | 'video' | 'audio' | 'novel' | 'manga';
  tags?: string[];
  badge?: string;
}

export interface SearchResult {
  items: CatalogItem[];
  nextCursor?: string | null;
  hasMore: boolean;
}

export interface DetailResult {
  id: string;
  title: string;
  description?: string;
  author?: { id?: string; name: string; surfaceId?: string };
  coverUrl?: string;
  tags?: string[];
  chapters?: Array<{ id: string; title: string; index: number }>;
}

export interface ProxyRequest {
  method: 'GET' | 'HEAD';
  path: string;
  query: Record<string, string>;
  range?: string;
  params: Record<string, string>;
}

export interface ProxyResponse {
  status: number;
  contentType: string;
  headers?: Record<string, string>;
  body?: string;
  bodyEncoding?: 'utf8' | 'base64';
  bodyCacheKey?: string;
  length?: number;
  releaseAfterSend?: boolean;
}

export interface WowGalleryPlugin {
  // Layer 1: Core Data Contract (required for global search, library, reader/player)
  search(input: { query: string; cursor?: string; filter?: Record<string, string> }): Promise<SearchResult>;
  detail(input: { itemId: string }): Promise<DetailResult>;
  read?(input: { itemId: string; chapterId?: string }): Promise<Record<string, unknown>>;
  resolve?(input: { itemId: string; episodeId?: string }): Promise<Record<string, unknown>>;

  // Optional loopback stream proxy for signed/encrypted/dynamic streams
  proxy?(req: ProxyRequest): Promise<ProxyResponse>;

  // Layer 2: Optional Declarative Independent UI Surfaces
  renderSurface?(input: {
    surfaceId: string;
    params?: Record<string, string | number | boolean | null>;
    state?: Record<string, string | number | boolean | null>;
  }): Promise<SurfaceViewSpec>;

  onAction?(input: {
    surfaceId: string;
    event: string;
    payload?: Record<string, unknown>;
    state?: Record<string, string | number | boolean | null>;
  }): Promise<SurfaceActionResult>;
}

export default function createPlugin(host: HostApi): WowGalleryPlugin;
