-- ============================================================
-- FIX: Create missing RPC functions
-- Migration: 20240101000015_fix_rpc_functions.sql
-- ============================================================

-- Bug #4: increment/decrement like count
CREATE OR REPLACE FUNCTION increment_like_count(p_post_id UUID)
RETURNS void AS $$
BEGIN
  UPDATE papan_warga_posts SET like_count = like_count + 1 WHERE id = p_post_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION decrement_like_count(p_post_id UUID)
RETURNS void AS $$
BEGIN
  UPDATE papan_warga_posts SET like_count = GREATEST(like_count - 1, 0) WHERE id = p_post_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Bug #5: increment/decrement comment count
CREATE OR REPLACE FUNCTION increment_comment_count(p_post_id UUID)
RETURNS void AS $$
BEGIN
  UPDATE papan_warga_posts SET comment_count = comment_count + 1 WHERE id = p_post_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION decrement_comment_count(p_post_id UUID)
RETURNS void AS $$
BEGIN
  UPDATE papan_warga_posts SET comment_count = GREATEST(comment_count - 1, 0) WHERE id = p_post_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Bug #6: Full-text search RPC
CREATE OR REPLACE FUNCTION search_papan_warga_posts(search_query TEXT, filter_tag TEXT DEFAULT NULL)
RETURNS SETOF papan_warga_posts AS $$
BEGIN
  RETURN QUERY
  SELECT p.*
  FROM papan_warga_posts p
  WHERE
    p.tenant_id = get_tenant_id()
    AND (search_query IS NULL OR search_query = '' OR to_tsvector('indonesian', coalesce(p.content, '')) @@ plainto_tsquery('indonesian', search_query))
    AND (filter_tag IS NULL OR filter_tag = '' OR p.tag = filter_tag)
  ORDER BY p.created_at DESC
  LIMIT 50;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
