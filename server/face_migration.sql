-- Pengenalan muka: jalankan pada pangkalan data MYAMANAH (localhost/live).
-- Selamat dijalankan sekali sahaja; abaikan ralat "Duplicate column name".
ALTER TABLE user
  ADD COLUMN face_image MEDIUMTEXT NULL AFTER avatar,
  ADD COLUMN face_descriptor TEXT NULL AFTER face_image,
  ADD COLUMN face_registered_at DATETIME NULL AFTER face_descriptor;
