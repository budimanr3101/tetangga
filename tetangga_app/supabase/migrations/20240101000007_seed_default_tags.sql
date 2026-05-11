-- ============================================================
-- DEFAULT TAG SEEDING FUNCTION
-- ============================================================
-- Creates a PostgreSQL function that seeds default tags for a tenant
-- based on community type. Called during tenant creation.

CREATE OR REPLACE FUNCTION seed_default_tags(p_tenant_id UUID, p_community_type TEXT)
RETURNS VOID AS $$
DECLARE
  v_tags TEXT[][];
  v_tag TEXT[];
  v_sort_order INTEGER := 0;
BEGIN
  -- Determine default tags based on community type
  CASE p_community_type
    WHEN 'cluster' THEN
      v_tags := ARRAY[
        ARRAY['info', 'Info'],
        ARRAY['jual-beli', 'Jual Beli'],
        ARRAY['kehilangan', 'Kehilangan'],
        ARRAY['diskusi', 'Diskusi'],
        ARRAY['keamanan', 'Keamanan']
      ];
    WHEN 'apartment' THEN
      v_tags := ARRAY[
        ARRAY['info', 'Info'],
        ARRAY['jual-beli', 'Jual Beli'],
        ARRAY['kehilangan', 'Kehilangan'],
        ARRAY['diskusi', 'Diskusi'],
        ARRAY['fasilitas', 'Fasilitas'],
        ARRAY['parkir', 'Parkir']
      ];
    WHEN 'kampung' THEN
      v_tags := ARRAY[
        ARRAY['info', 'Info'],
        ARRAY['jual-beli', 'Jual Beli'],
        ARRAY['kehilangan', 'Kehilangan'],
        ARRAY['diskusi', 'Diskusi'],
        ARRAY['gotong-royong', 'Gotong Royong']
      ];
    ELSE
      -- Default to cluster tags for unknown types
      v_tags := ARRAY[
        ARRAY['info', 'Info'],
        ARRAY['jual-beli', 'Jual Beli'],
        ARRAY['kehilangan', 'Kehilangan'],
        ARRAY['diskusi', 'Diskusi'],
        ARRAY['keamanan', 'Keamanan']
      ];
  END CASE;

  -- Insert each tag with incrementing sort_order
  FOR i IN 1..array_length(v_tags, 1) LOOP
    INSERT INTO papan_warga_tags (tenant_id, name, display_name, sort_order, is_active)
    VALUES (p_tenant_id, v_tags[i][1], v_tags[i][2], v_sort_order, true)
    ON CONFLICT (tenant_id, name) DO NOTHING;

    v_sort_order := v_sort_order + 1;
  END LOOP;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Grant execute permission to authenticated users (RLS on the table still applies)
GRANT EXECUTE ON FUNCTION seed_default_tags(UUID, TEXT) TO authenticated;

COMMENT ON FUNCTION seed_default_tags IS
  'Seeds default Papan Warga tags for a tenant based on community type. '
  'Called during tenant creation from the tenant creation service.';
