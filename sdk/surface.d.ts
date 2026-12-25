// WowGallery Declarative Surface Types (ViewSpec v1 + ActionSpec)

export type SemanticTone = 'default' | 'accent' | 'muted' | 'danger';
export type SurfaceDensity = 'compact' | 'regular';

export interface SurfaceImageRef {
  url: string;
  headers?: Record<string, string>;
  aspectRatio?: number;
}

export interface SurfacePagination {
  cursor?: string | null;
  hasMore: boolean;
  event?: string;
}

export type SurfaceAction =
  | { type: 'open_detail'; itemId: string; mediaType?: string; title?: string }
  | { type: 'open_reader'; itemId: string; chapterId?: string }
  | { type: 'open_player'; itemId: string; episodeId?: string }
  | { type: 'navigate_surface'; surfaceId: string; params?: Record<string, string | number | boolean | null> }
  | { type: 'dispatch'; event: string; payload?: Record<string, unknown> }
  | { type: 'open_web_auth'; url: string; title?: string; cookieOrigins?: string[] }
  | { type: 'toast'; message: string; tone?: SemanticTone }
  | { type: 'confirm'; title: string; message: string; confirmLabel?: string; tone?: SemanticTone; onConfirm: SurfaceAction };

export interface SurfaceMediaCard {
  id?: string;
  type: 'media_card';
  itemId: string;
  title: string;
  subtitle?: string;
  cover?: SurfaceImageRef;
  badge?: string;
  tone?: SemanticTone;
  progress?: number;
  onTap?: SurfaceAction;
}

export interface SurfaceFilterBar {
  id?: string;
  type: 'filter_bar';
  stateKey: string;
  selected?: string;
  options: Array<{ value: string; label: string }>;
  onChange?: SurfaceAction;
}

export interface SurfaceSearchHeader {
  id?: string;
  type: 'search_header';
  stateKey: string;
  placeholder?: string;
  value?: string;
  onSubmit?: SurfaceAction;
}

export interface SurfaceTabsNode {
  id?: string;
  type: 'tabs';
  stateKey: string;
  selected?: string;
  tabs: Array<{ id: string; label: string }>;
  onChange?: SurfaceAction;
}

export type SurfaceHeaderNode = SurfaceFilterBar | SurfaceSearchHeader | SurfaceTabsNode;

export type SurfaceFormField =
  | { type: 'text_input'; stateKey: string; label: string; placeholder?: string; value?: string; obscure?: boolean }
  | { type: 'select'; stateKey: string; label: string; value?: string; options: Array<{ value: string; label: string }> }
  | { type: 'switch'; stateKey: string; label: string; value?: boolean }
  | { type: 'submit_button'; stateKey?: string; label: string; tone?: SemanticTone; onTap: SurfaceAction };

export type SurfaceNode =
  | { id?: string; type: 'section'; title: string; subtitle?: string; moreLabel?: string; moreAction?: SurfaceAction; child: SurfaceNode }
  | { id?: string; type: 'horizontal_rail'; itemAspectRatio?: number; items: SurfaceMediaCard[] }
  | { id?: string; type: 'grid'; columns?: 'auto' | number; itemAspectRatio?: number; pagination?: SurfacePagination; items: SurfaceMediaCard[] }
  | { id?: string; type: 'masonry_grid'; columns?: 'auto' | number; pagination?: SurfacePagination; items: SurfaceMediaCard[] }
  | { id?: string; type: 'list'; pagination?: SurfacePagination; items: SurfaceMediaCard[] }
  | { id?: string; type: 'banner_carousel'; items: SurfaceMediaCard[] }
  | { id?: string; type: 'hero_header'; title: string; subtitle?: string; avatar?: SurfaceImageRef; banner?: SurfaceImageRef; primaryAction?: { label: string; tone?: SemanticTone; action: SurfaceAction } }
  | { id?: string; type: 'stat_row'; stats: Array<{ label: string; value: string; tone?: SemanticTone }> }
  | { id?: string; type: 'tag_cloud'; tags: Array<{ label: string; tone?: SemanticTone; onTap?: SurfaceAction }> }
  | { id?: string; type: 'markdown_block'; markdown: string }
  | { id?: string; type: 'notice_banner'; title?: string; message: string; tone?: SemanticTone; actionLabel?: string; onAction?: SurfaceAction }
  | SurfaceFilterBar
  | SurfaceSearchHeader
  | SurfaceTabsNode
  | { id?: string; type: 'form'; title?: string; fields: SurfaceFormField[] };

export interface SurfaceViewSpec {
  schemaVersion: 1;
  title: string;
  subtitle?: string;
  density?: SurfaceDensity;
  state?: Record<string, string | number | boolean | null>;
  layout: {
    refreshable?: boolean;
    header?: SurfaceHeaderNode;
    body: SurfaceNode[];
  };
}

export interface SurfaceActionResult {
  view?: SurfaceViewSpec;
  appendItems?: { targetId: string; items: SurfaceMediaCard[]; pagination?: SurfacePagination };
  patchState?: Record<string, string | number | boolean | null>;
  action?: SurfaceAction;
}
