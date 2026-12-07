-- ============================================================================
-- TutorSetu India - Migration 14: Manual UPI / QR Payment Proof & Udhar Khata
-- Plesk-compatible: NO USE statement. Idempotent.
-- ============================================================================

ALTER TABLE teacher_profiles
  ADD COLUMN IF NOT EXISTS payment_qr_url VARCHAR(500) NULL,
  ADD COLUMN IF NOT EXISTS payment_upi_id VARCHAR(150) NOT NULL DEFAULT 'punee98395@barodampay',
  ADD COLUMN IF NOT EXISTS payment_phone VARCHAR(20) NOT NULL DEFAULT '9005719111',
  ADD COLUMN IF NOT EXISTS payment_approval_message VARCHAR(500) NOT NULL DEFAULT 'Payment karne ke baad apna screenshot aur UPI details submit karein. Verification ke baad kuchh hi samay mein aapka access approve ho jayega.',
  ADD COLUMN IF NOT EXISTS udhar_khata_balance DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS udhar_khata_limit DECIMAL(10,2) NOT NULL DEFAULT 2000.00;

INSERT IGNORE INTO platform_settings (setting_key, setting_value) VALUES
  ('admin_payment_qr_url', ''),
  ('admin_payment_upi_id', 'punee98395@barodampay'),
  ('admin_payment_phone', '9005719111'),
  ('admin_payment_message', 'Payment karne ke baad apna screenshot aur UPI details submit karein. Verification ke baad kuchh hi samay mein aapka access approve ho jayega.');

CREATE TABLE IF NOT EXISTS manual_payment_proofs (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  payer_user_id BIGINT UNSIGNED NOT NULL,
  payee_type ENUM('Admin', 'Teacher', 'TeacherCommission') NOT NULL DEFAULT 'Admin',
  payee_teacher_id BIGINT UNSIGNED NULL,
  item_type ENUM('AppPremium', 'Batch', 'Subject', 'StudyMaterial', 'MockTest', 'Demo', 'TuitionFee', 'TeacherPlan', 'UdharKhata') NOT NULL DEFAULT 'Batch',
  item_id BIGINT UNSIGNED NULL,
  item_title VARCHAR(255) NOT NULL DEFAULT '',
  amount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  commission_amount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  screenshot_url VARCHAR(500) NOT NULL DEFAULT '',
  payer_upi_id VARCHAR(150) NOT NULL DEFAULT '',
  payer_phone VARCHAR(20) NOT NULL DEFAULT '',
  transaction_ref VARCHAR(150) NULL,
  status ENUM('Pending', 'Approved', 'Rejected') NOT NULL DEFAULT 'Pending',
  review_note VARCHAR(500) NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  reviewed_at DATETIME NULL,
  INDEX idx_mpp_payer (payer_user_id),
  INDEX idx_mpp_teacher (payee_teacher_id),
  INDEX idx_mpp_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
