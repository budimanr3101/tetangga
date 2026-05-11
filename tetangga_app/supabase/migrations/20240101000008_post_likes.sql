-- ============================================================
-- POST LIKES (UPVOTES) TABLE
-- Migration: 20240101000008_post_likes.sql
-- ============================================================

-- Post likes (upvotes) — one per user per post
CREATE TABLE papan_warga_likes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID NOT NULL REFERENCES tenants(id),
  post_id UUID NOT NULL REFERENCES papan_warga_posts(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(post_id, user_id)
);

-- Add like_count to posts table
ALTER TABLE papan_warga_posts ADD COLUMN like_count INTEGER NOT NULL DEFAULT 0;

-- Index for querying likes
CREATE INDEX idx_likes_post ON papan_warga_likes(post_id);
CREATE INDEX idx_likes_user_post ON papan_warga_likes(user_id, post_id);

-- RLS
ALTER TABLE papan_warga_likes ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view likes in their tenant"
  ON papan_warga_likes FOR SELECT
  USING (tenant_id = get_tenant_id());

CREATE POLICY "Users can like posts"
  ON papan_warga_likes FOR INSERT
  WITH CHECK (tenant_id = get_tenant_id() AND user_id = auth.uid());

CREATE POLICY "Users can unlike their own likes"
  ON papan_warga_likes FOR DELETE
  USING (tenant_id = get_tenant_id() AND user_id = auth.uid());
