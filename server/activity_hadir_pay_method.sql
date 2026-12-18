-- MYAMANAH: columns for manual attendance recording (Rekod Kehadiran).
-- Run once on any environment that still lacks the column.
ALTER TABLE activity_hadir
    ADD COLUMN pay_method VARCHAR(20) NOT NULL DEFAULT '' AFTER pay_ref;
