-- Auto-update read_count on pengumuman_announcements based on read receipts
CREATE OR REPLACE FUNCTION fn_update_announcement_read_count()
RETURNS TRIGGER AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    UPDATE pengumuman_announcements
    SET read_count = read_count + 1
    WHERE id = NEW.announcement_id;
    RETURN NEW;
  ELSIF TG_OP = 'DELETE' THEN
    UPDATE pengumuman_announcements
    SET read_count = GREATEST(read_count - 1, 0)
    WHERE id = OLD.announcement_id;
    RETURN OLD;
  END IF;
  RETURN NULL;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_update_read_count ON pengumuman_read_receipts;

CREATE TRIGGER trg_update_read_count
AFTER INSERT OR DELETE ON pengumuman_read_receipts
FOR EACH ROW
EXECUTE FUNCTION fn_update_announcement_read_count();
