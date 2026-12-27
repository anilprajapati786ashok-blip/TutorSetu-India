-- ============================================================================
-- TutorSetu India - AI Test Series & Notes Studio Schema
-- Run manually or applied automatically by Program.cs on startup.
-- NO USE statement for Plesk compatibility.
-- ============================================================================

CREATE TABLE IF NOT EXISTS ai_studio_subscriptions (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  teacher_user_id BIGINT UNSIGNED NOT NULL UNIQUE,
  is_enabled BOOLEAN NOT NULL DEFAULT FALSE,
  plan_name VARCHAR(60) NOT NULL DEFAULT 'Free Trial',
  total_quota INT NOT NULL DEFAULT 0,
  used_quota INT NOT NULL DEFAULT 0,
  max_items_per_job INT NOT NULL DEFAULT 30,
  expires_at DATETIME NULL,
  can_export_pdf BOOLEAN NOT NULL DEFAULT TRUE,
  can_export_images BOOLEAN NOT NULL DEFAULT TRUE,
  can_publish_app BOOLEAN NOT NULL DEFAULT TRUE,
  updated_by_admin_id BIGINT UNSIGNED NULL,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_ai_sub_enabled (is_enabled)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS ai_studio_requests (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  teacher_user_id BIGINT UNSIGNED NOT NULL,
  requested_plan VARCHAR(60) NOT NULL DEFAULT 'Starter',
  requested_quota INT NOT NULL DEFAULT 25,
  payment_utr VARCHAR(120) NULL,
  amount_paid DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  note VARCHAR(500) NULL,
  status VARCHAR(30) NOT NULL DEFAULT 'Pending',
  admin_note VARCHAR(500) NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  resolved_at DATETIME NULL,
  INDEX idx_ai_req_teacher (teacher_user_id),
  INDEX idx_ai_req_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS ai_studio_documents (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  teacher_user_id BIGINT UNSIGNED NOT NULL,
  title VARCHAR(250) NOT NULL,
  doc_type VARCHAR(50) NOT NULL DEFAULT 'mcq_slide',
  language_mode VARCHAR(40) NOT NULL DEFAULT 'bilingual_hi_top',
  theme_preset VARCHAR(60) NOT NULL DEFAULT 'manthan_classic',
  config_json LONGTEXT NOT NULL,
  content_json LONGTEXT NOT NULL,
  source_type VARCHAR(30) NOT NULL DEFAULT 'prompt',
  item_count INT NOT NULL DEFAULT 0,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_ai_doc_teacher (teacher_user_id),
  INDEX idx_ai_doc_type (doc_type)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS ai_studio_usage_logs (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  teacher_user_id BIGINT UNSIGNED NOT NULL,
  document_id BIGINT UNSIGNED NULL,
  action_type VARCHAR(40) NOT NULL DEFAULT 'generate',
  credits_used INT NOT NULL DEFAULT 1,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_ai_log_teacher (teacher_user_id),
  INDEX idx_ai_log_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
