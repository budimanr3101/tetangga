CREATE OR REPLACE FUNCTION get_daily_activity(days_back INT DEFAULT 14)
RETURNS TABLE(activity_date DATE, posts BIGINT, comments BIGINT, announcements BIGINT) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    d::date as activity_date,
    (SELECT count(*) FROM papan_warga_posts WHERE tenant_id = get_tenant_id() AND created_at::date = d::date) as posts,
    (SELECT count(*) FROM papan_warga_comments WHERE tenant_id = get_tenant_id() AND created_at::date = d::date) as comments,
    (SELECT count(*) FROM pengumuman_announcements WHERE tenant_id = get_tenant_id() AND created_at::date = d::date) as announcements
  FROM generate_series(
    current_date - (days_back - 1),
    current_date,
    '1 day'::interval
  ) d
  ORDER BY d;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
