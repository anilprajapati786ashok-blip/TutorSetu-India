-- ============================================================================
-- TutorSetu India - Admin Login & Security Setup (12_admin_login_setup.sql)
-- Safe Idempotent Migration (NO USE statement - imports cleanly into Plesk tutorsetu_db)
-- ============================================================================

-- 1. Ensure Admin user uses owner's real email and is email-verified
UPDATE users
SET email = 'anilprajapati786ashok@gmail.com',
    is_email_verified = TRUE,
    email_verified_at = UTC_TIMESTAMP()
WHERE role = 'Admin'
ORDER BY id ASC
LIMIT 1;

-- 2. If no Admin user exists yet, insert one (password can be set immediately via Brevo Email OTP)
INSERT INTO users (full_name, mobile_number, email, role, city, is_mobile_verified, is_email_verified, email_verified_at, is_active, is_suspended)
SELECT 'Anil Prajapati (SuperAdmin)', '9999999999', 'anilprajapati786ashok@gmail.com', 'Admin', 'Kanpur', TRUE, TRUE, UTC_TIMESTAMP(), TRUE, FALSE
WHERE NOT EXISTS (SELECT 1 FROM users WHERE role = 'Admin');

-- 3. Extend otp_verifications.purpose ENUM to include ChangePassword
ALTER TABLE otp_verifications
MODIFY COLUMN purpose ENUM('Signup', 'Login', 'ForgotPassword', 'Reverify90Days', 'ChangePassword') NOT NULL DEFAULT 'Signup';
