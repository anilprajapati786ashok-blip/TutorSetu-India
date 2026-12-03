-- ============================================================================
-- TutorSetu India - Admin Operations Console v3 Migration (07_upgrade_admin_v3.sql)
-- Safe Idempotent Migration (NO USE statement - imports cleanly into Plesk tutorsetu_db)
-- ============================================================================

DROP PROCEDURE IF EXISTS ts_add_col_if_missing_a3;
DELIMITER $$
CREATE PROCEDURE ts_add_col_if_missing_a3(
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

-- 1. Support both Student & Teacher Premium Plans in student_premium_plans
CALL ts_add_col_if_missing_a3('student_premium_plans', 'target_role', "VARCHAR(30) NOT NULL DEFAULT 'Student'");

-- 2. Support Enable/Disable/Hide moderation on study_materials
CALL ts_add_col_if_missing_a3('study_materials', 'is_active', 'BOOLEAN NOT NULL DEFAULT TRUE');

DROP PROCEDURE IF EXISTS ts_add_col_if_missing_a3;

-- 3. Seed Teacher Pro & Premium Plans (Idempotent)
INSERT IGNORE INTO student_premium_plans (id, plan_name, target_role, duration_months, price, allows_unlimited_teacher_chat, features_summary, is_active) VALUES
(4, 'Teacher Pro Partner', 'Teacher', 1, 299.00, TRUE, 'Priority Search Rank • Unlimited Batch Creation • Verified Pro Badge', TRUE),
(5, 'Teacher Premium Partner', 'Teacher', 1, 599.00, TRUE, 'Featured Locality Pin • Zero Lead Pause • Dedicated Support & Analytics', TRUE);

-- 4. Seed Referral Reward Settings (Idempotent)
INSERT IGNORE INTO platform_settings (setting_key, setting_value, description) VALUES
('student_referral_reward', '50', 'Student referral wallet credit in INR'),
('teacher_referral_reward', '200', 'Teacher referral bonus in INR (100 to 300)');
