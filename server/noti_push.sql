-- API-ready push queue for the future MYAMANAH mobile app.
-- The app consumes pending rows via GET /api/v1/push/pending?user=<id>.
CREATE TABLE IF NOT EXISTS noti_push (
  id INT(11) NOT NULL AUTO_INCREMENT,
  user INT(11) NOT NULL,
  noti INT(11) NOT NULL,
  title VARCHAR(120) NOT NULL,
  body VARCHAR(255) NOT NULL,
  _queued DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  _delivered DATETIME NULL DEFAULT NULL,
  PRIMARY KEY (id),
  KEY user_pending (user, _delivered)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
