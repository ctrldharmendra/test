-- ============================================================
-- Dateish — migration 001
-- Features: (1) edit profile, (2) private profile + friends,
--           (3) last-seen visibility, (4) disappearing messages
-- Run this file top-to-bottom in phpMyAdmin / MySQL (XAMPP).
-- MySQL 5.7.6+ / MariaDB 10.2+ is required for the generated
-- columns used by friendships.
-- ============================================================

-- ------------------------------------------------------------
-- Pre-flight (verify manually, do NOT run blindly):
-- users.username must be UNIQUE. Check with:
--   SHOW INDEX FROM users WHERE Column_name = 'username';
-- If it is missing, uncomment the line below before running the
-- rest of this file (the project's schema dump may not include it):
-- ALTER TABLE users ADD UNIQUE KEY uq_users_username (username);
-- ------------------------------------------------------------

-- ============================================================
-- Feature 3 — last seen visibility
-- ============================================================
ALTER TABLE users
  ADD COLUMN is_last_seen_visible TINYINT(1) NOT NULL DEFAULT 1;

-- ============================================================
-- Feature 1 — username change cooldown
-- ============================================================
ALTER TABLE users
  ADD COLUMN username_changed_at TIMESTAMP NULL DEFAULT NULL;

-- ============================================================
-- Feature 2 — private profile, per-field privacy, friendships
-- ============================================================
ALTER TABLE users
  ADD COLUMN is_private TINYINT(1) NOT NULL DEFAULT 0;

CREATE TABLE user_privacy_settings (
  user_id INT PRIMARY KEY,
  hide_email TINYINT(1) NOT NULL DEFAULT 0,
  hide_distance TINYINT(1) NOT NULL DEFAULT 0,
  hide_dp TINYINT(1) NOT NULL DEFAULT 0,
  hide_posts TINYINT(1) NOT NULL DEFAULT 0,
  hide_age TINYINT(1) NOT NULL DEFAULT 0,
  hide_dp_likes TINYINT(1) NOT NULL DEFAULT 0,
  hide_address TINYINT(1) NOT NULL DEFAULT 0,
  hide_gender TINYINT(1) NOT NULL DEFAULT 0,
  hide_from_explore TINYINT(1) NOT NULL DEFAULT 0,
  hide_posts_from_feed TINYINT(1) NOT NULL DEFAULT 0,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE TABLE friendships (
  id INT AUTO_INCREMENT PRIMARY KEY,
  requester_id INT NOT NULL,
  addressee_id INT NOT NULL,
  status ENUM('pending','accepted','rejected') NOT NULL DEFAULT 'pending',
  user_low_id  INT GENERATED ALWAYS AS (LEAST(requester_id, addressee_id)) STORED,
  user_high_id INT GENERATED ALWAYS AS (GREATEST(requester_id, addressee_id)) STORED,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  responded_at TIMESTAMP NULL DEFAULT NULL,
  FOREIGN KEY (requester_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (addressee_id) REFERENCES users(id) ON DELETE CASCADE,
  UNIQUE KEY uq_pair (user_low_id, user_high_id),
  INDEX idx_addressee_status (addressee_id, status)
);

ALTER TABLE notifications
  ADD COLUMN friendship_id INT NULL,
  ADD CONSTRAINT fk_notif_friendship FOREIGN KEY (friendship_id)
    REFERENCES friendships(id) ON DELETE CASCADE;

-- If this index already exists, skip this statement.
CREATE INDEX idx_notifications_recipient_actor_type
  ON notifications (recipient_id, actor_id, type);

-- ============================================================
-- Feature 4 — disappearing messages
-- ============================================================
ALTER TABLE conversations
  ADD COLUMN disappear_mode ENUM('off','5h','12h','24h','no_store')
    NOT NULL DEFAULT 'off',
  ADD COLUMN disappear_set_by INT NULL,
  ADD COLUMN disappear_set_at TIMESTAMP NULL DEFAULT NULL;

ALTER TABLE messages
  ADD COLUMN expires_at TIMESTAMP NULL DEFAULT NULL,
  ADD INDEX idx_messages_expires_at (expires_at);

CREATE TABLE ephemeral_pending_messages (
  id INT AUTO_INCREMENT PRIMARY KEY,
  client_message_id CHAR(36) NOT NULL,
  conversation_id INT NOT NULL,
  sender_id INT NOT NULL,
  recipient_id INT NOT NULL,
  message_type ENUM('text','image') NOT NULL DEFAULT 'text',
  content TEXT NULL,
  image_url VARCHAR(500) NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  expires_at DATETIME NOT NULL,
  UNIQUE KEY uq_client_recipient (client_message_id, recipient_id),
  INDEX idx_recipient (recipient_id),
  FOREIGN KEY (conversation_id) REFERENCES conversations(id) ON DELETE CASCADE,
  FOREIGN KEY (sender_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (recipient_id) REFERENCES users(id) ON DELETE CASCADE
);
