-- Mesyuarat: perwakilan, agenda dan lampiran dokumen.
-- Run on databases that do not yet have these tables/columns.

CREATE TABLE IF NOT EXISTS `agenda` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `activity_type` int(11) NOT NULL DEFAULT 0,
  `lokaliti_type` int(11) NOT NULL DEFAULT 0,
  `title` varchar(255) NOT NULL,
  `sort` int(11) NOT NULL DEFAULT 0,
  `wajib_cadang_sokong` enum('YES','NO') NOT NULL DEFAULT 'NO',
  `wajib_perwakilan` int(11) NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_agenda_activity_type` (`activity_type`),
  KEY `idx_agenda_lokaliti_type` (`lokaliti_type`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `lokaliti_agenda` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `lokaliti_type` int(11) NOT NULL DEFAULT 0,
  `activity_type` int(11) NOT NULL DEFAULT 0,
  `agenda` int(11) NOT NULL,
  `sort` int(11) NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uniq_lokaliti_agenda` (`lokaliti_type`, `activity_type`, `agenda`),
  KEY `idx_lokaliti_agenda_agenda` (`agenda`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `activity_agenda` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `activity` int(11) NOT NULL,
  `agenda` int(11) NOT NULL,
  `result` text NULL,
  `pencadang` int(11) NOT NULL DEFAULT 0,
  `penyokong` int(11) NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uniq_activity_agenda` (`activity`, `agenda`),
  KEY `idx_activity_agenda_activity` (`activity`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `activity_perwakilan` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `activity_agenda` int(11) NOT NULL,
  `lokaliti` int(11) NOT NULL DEFAULT 0,
  `people` int(11) NOT NULL,
  `reg_user` int(11) NOT NULL DEFAULT 0,
  `reg_date` timestamp NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`id`),
  KEY `idx_activity_perwakilan_agenda` (`activity_agenda`),
  KEY `idx_activity_perwakilan_people` (`people`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP TABLE IF EXISTS `activity_perwakilan_mesyuarat`;
DROP TABLE IF EXISTS `activity_meeting_seed`;

-- Only run these if activity_hadir does not yet have status/excuse columns:
-- ALTER TABLE `activity_hadir`
--   ADD COLUMN `status` varchar(20) NOT NULL DEFAULT 'HADIR' AFTER `pay_method`,
--   ADD COLUMN `excuse` varchar(500) NULL AFTER `status`;
