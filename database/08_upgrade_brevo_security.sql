-- ============================================================================
-- TutorSetu India - Brevo Email OTP & 90-Day Verification Migration (08_upgrade_brevo_security.sql)
-- Safe Idempotent Migration (NO USE statement - imports cleanly into Plesk tutorsetu_db)
-- ============================================================================

DROP PROCEDURE IF EXISTS ts_add_col_if_missing_b8;
DELIMITER $$
CREATE PROCEDURE ts_add_col_if_missing_b8(
    IN tbl VARCHAR(64),
    IN col VARCHAR(64),
    IN col_def VARCHAR(255)
)
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = tbl AND COLUMN_NAME = col
    ) THEN
        SET @ddl = CONCAT('ALTER TABLE ', tbl, ' ADD COLUMN ', col, ' ', col_def);
        PREPARE stmt FROM @ddl;
        EXECUTE stmt;
        DEALLOCATE PREPARE stmt;
    END IF;
END$$
DELIMITER ;

-- 1. Email Verification & 90-Day Reverification Tracking on users
CALL ts_add_col_if_missing_b8('users', 'is_email_verified', 'BOOLEAN NOT NULL DEFAULT FALSE');
CALL ts_add_col_if_missing_b8('users', 'email_verified_at', 'DATETIME NULL');

-- 2. Extend otp_verifications for Brevo Email OTP + Purpose
CALL ts_add_col_if_missing_b8('otp_verifications', 'email', 'VARCHAR(150) NULL');
CALL ts_add_col_if_missing_b8('otp_verifications', 'purpose', "ENUM('Signup', 'Login', 'ForgotPassword', 'Reverify90Days') NOT NULL DEFAULT 'Signup'");

DROP PROCEDURE IF EXISTS ts_add_col_if_missing_b8;
