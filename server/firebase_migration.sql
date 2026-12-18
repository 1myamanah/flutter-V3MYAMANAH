-- Firebase Authentication + Firebase SQL Connect configuration.
-- Adds storage for Firebase web config, service account and SQL Connect
-- connection details on `project`, and Firebase identity/verification on `user`.
-- Run this on databases that do not yet have these columns.

ALTER TABLE `project`
  ADD COLUMN `firebase_project_id` varchar(100) NOT NULL DEFAULT '' AFTER `sisAhliV1_api_key`,
  ADD COLUMN `firebase_api_key` varchar(255) NOT NULL DEFAULT '' AFTER `firebase_project_id`,
  ADD COLUMN `firebase_auth_domain` varchar(255) NOT NULL DEFAULT '' AFTER `firebase_api_key`,
  ADD COLUMN `firebase_app_id` varchar(255) NOT NULL DEFAULT '' AFTER `firebase_auth_domain`,
  ADD COLUMN `firebase_sender_id` varchar(100) NOT NULL DEFAULT '' AFTER `firebase_app_id`,
  ADD COLUMN `firebase_measurement_id` varchar(100) NOT NULL DEFAULT '' AFTER `firebase_sender_id`,
  ADD COLUMN `firebase_service_account` mediumtext NULL AFTER `firebase_measurement_id`,
  ADD COLUMN `sqlconnect_service_id` varchar(100) NOT NULL DEFAULT '' AFTER `firebase_service_account`,
  ADD COLUMN `sqlconnect_location` varchar(100) NOT NULL DEFAULT '' AFTER `sqlconnect_service_id`,
  ADD COLUMN `sqlconnect_instance_id` varchar(255) NOT NULL DEFAULT '' AFTER `sqlconnect_location`,
  ADD COLUMN `sqlconnect_database` varchar(100) NOT NULL DEFAULT '' AFTER `sqlconnect_instance_id`;

ALTER TABLE `user`
  ADD COLUMN `firebase_uid` varchar(128) NOT NULL DEFAULT '' AFTER `approver`,
  ADD COLUMN `email_verified_at` datetime NULL DEFAULT NULL AFTER `firebase_uid`,
  ADD COLUMN `phone_verified_at` datetime NULL DEFAULT NULL AFTER `email_verified_at`,
  ADD KEY `idx_user_firebase_uid` (`firebase_uid`);
