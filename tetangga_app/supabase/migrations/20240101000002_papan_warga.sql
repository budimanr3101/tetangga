-- ============================================================
-- PAPAN WARGA MODULE TABLES
-- Migration: 20240101000002_papan_warga.sql
-- ============================================================

CREATE TABLE papan_warga_posts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  author_id UUID NOT NULL REFERENCES profiles(id),
  content TEXT, -- nullable if images-only (but at least one of content/images required)
  images TEXT[] NOT NULL DEFAULT '{}', -- array of storage URLs, max 3
  tag TEXT NOT NULL, -- validated at application level against papan_warga_tags
  comment_count INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  -- Constraint: must have content or at least one image
  CONSTRAINT content_or_images CHECK (content IS NOT NULL OR array_length(images, 1) > 0)
);

CREATE TABLE papan_warga_comments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  post_id UUID NOT NULL REFERENCES papan_warga_posts(id) ON DELETE CASCADE,
  author_id UUID NOT NULL REFERENCES profiles(id),
  content TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Configurable tags per tenant (replaces hardcoded CHECK constraint)
CREATE TABLE papan_warga_tags (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  name TEXT NOT NULL, -- e.g., 'info', 'jual-beli', 'keamanan'
  display_name TEXT NOT NULL, -- e.g., 'Info', 'Jual Beli', 'Keamanan'
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(tenant_id, name)
);

-- Indexes for timeline and search
CREATE INDEX idx_posts_tenant_created ON papan_warga_posts(tenant_id, created_at DESC);
CREATE INDEX idx_posts_tenant_tag ON papan_warga_posts(tenant_id, tag);
CREATE INDEX idx_posts_content_search ON papan_warga_posts USING gin(to_tsvector('indonesian', coalesce(content, '')));
CREATE INDEX idx_comments_post ON papan_warga_comments(post_id, created_at);
CREATE INDEX idx_tags_tenant_active ON papan_warga_tags(tenant_id, is_active, sort_order);
