DROP PROCEDURE IF EXISTS ts_add_col_if_missing;
DELIMITER //
CREATE PROCEDURE ts_add_col_if_missing(IN tbl VARCHAR(64), IN col VARCHAR(64), IN def TEXT)
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE()
          AND TABLE_NAME = CONVERT(tbl USING utf8mb3) COLLATE utf8mb3_general_ci
          AND COLUMN_NAME = CONVERT(col USING utf8mb3) COLLATE utf8mb3_general_ci
    ) THEN
        SET @sql = CONCAT('ALTER TABLE `', tbl, '` ADD COLUMN `', col, '` ', def);
        PREPARE stmt FROM @sql;
        EXECUTE stmt;
        DEALLOCATE PREPARE stmt;
    END IF;
END //
DELIMITER ;
-- ============================================================================
-- TutorSetu India - Student App v3 Upgrade Migration (05_upgrade_student_v3.sql)
-- Safe Idempotent Migration (NO USE statement - imports cleanly into Plesk tutorsetu_db)
-- ============================================================================

-- Helper procedure for idempotent column additions (MySQL 5.7 / 8.0 / MariaDB compatible)
DROP PROCEDURE IF EXISTS ts_add_col_if_missing;
DELIMITER $$
CREATE PROCEDURE ts_add_col_if_missing(
    IN tbl VARCHAR(64),
    IN col VARCHAR(64),
    IN col_def VARCHAR(255)
)
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = CONVERT(tbl USING utf8mb3) COLLATE utf8mb3_general_ci AND COLUMN_NAME = CONVERT(col USING utf8mb3) COLLATE utf8mb3_general_ci
    ) THEN
        SET @ddl = CONCAT('ALTER TABLE ', tbl, ' ADD COLUMN ', col, ' ', col_def);
        PREPARE stmt FROM @ddl;
        EXECUTE stmt;
        DEALLOCATE PREPARE stmt;
    END IF;
END$$
DELIMITER ;

-- 1. Extend users for Email/Password Auth, Address (State, Pincode), and Student DP Photo
CALL ts_add_col_if_missing('users', 'state', 'VARCHAR(100) NULL');
CALL ts_add_col_if_missing('users', 'pincode', 'VARCHAR(15) NULL');
CALL ts_add_col_if_missing('users', 'password_hash', 'VARCHAR(255) NULL');
CALL ts_add_col_if_missing('users', 'profile_photo_url', 'VARCHAR(500) NULL');

-- 2. Extend teacher_profiles for free chat cap & offline batch address
CALL ts_add_col_if_missing('teacher_profiles', 'free_chat_message_limit', 'INT NOT NULL DEFAULT 5');
CALL ts_add_col_if_missing('teacher_profiles', 'offline_batch_address', 'VARCHAR(300) NULL');

-- 3. Extend weekly_mock_tests & study_materials for teacher offerings, categories, thumbnails, pricing
CALL ts_add_col_if_missing('weekly_mock_tests', 'teacher_id', 'BIGINT UNSIGNED NULL');
CALL ts_add_col_if_missing('weekly_mock_tests', 'category_name', 'VARCHAR(100) NULL');
CALL ts_add_col_if_missing('weekly_mock_tests', 'sub_category_name', 'VARCHAR(100) NULL');
CALL ts_add_col_if_missing('weekly_mock_tests', 'thumbnail_url', 'VARCHAR(500) NULL');
CALL ts_add_col_if_missing('weekly_mock_tests', 'price', 'DECIMAL(10,2) NOT NULL DEFAULT 0.00');
CALL ts_add_col_if_missing('weekly_mock_tests', 'is_free', 'BOOLEAN NOT NULL DEFAULT TRUE');
CALL ts_add_col_if_missing('weekly_mock_tests', 'syllabus_summary', 'TEXT NULL');

CALL ts_add_col_if_missing('study_materials', 'teacher_id', 'BIGINT UNSIGNED NULL');
CALL ts_add_col_if_missing('study_materials', 'category_name', 'VARCHAR(100) NULL');
CALL ts_add_col_if_missing('study_materials', 'sub_category_name', 'VARCHAR(100) NULL');
CALL ts_add_col_if_missing('study_materials', 'thumbnail_url', 'VARCHAR(500) NULL');
CALL ts_add_col_if_missing('study_materials', 'syllabus_summary', 'TEXT NULL');

DROP PROCEDURE IF EXISTS ts_add_col_if_missing;

-- 4. Admin-Controlled Catalog Categories & Sub-Categories
CREATE TABLE IF NOT EXISTS catalog_categories (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    parent_name VARCHAR(100) NOT NULL,
    sub_name VARCHAR(120) NOT NULL,
    subjects_csv VARCHAR(500) NOT NULL DEFAULT 'Mathematics,Science,English',
    sort_order INT NOT NULL DEFAULT 0,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_cat_parent_sub (parent_name, sub_name)
) ENGINE=InnoDB;

-- 5. Admin-Controlled Student Premium Plans
CREATE TABLE IF NOT EXISTS student_premium_plans (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    plan_name VARCHAR(120) NOT NULL,
    duration_months INT NOT NULL DEFAULT 1,
    price DECIMAL(10,2) NOT NULL DEFAULT 199.00,
    allows_unlimited_teacher_chat BOOLEAN NOT NULL DEFAULT TRUE,
    features_summary VARCHAR(500) NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- 6. Batch Subject Folders & Playlists
CREATE TABLE IF NOT EXISTS batch_subject_folders (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    batch_id BIGINT UNSIGNED NOT NULL,
    folder_name VARCHAR(150) NOT NULL,
    description VARCHAR(300) NULL,
    sort_order INT NOT NULL DEFAULT 0,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_bsf_batch (batch_id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS batch_playlist_items (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    folder_id BIGINT UNSIGNED NOT NULL,
    title VARCHAR(200) NOT NULL,
    item_type ENUM('Video', 'Note', 'Syllabus') NOT NULL DEFAULT 'Video',
    youtube_url VARCHAR(500) NULL,
    file_url VARCHAR(500) NULL,
    duration_minutes INT NOT NULL DEFAULT 45,
    is_free_preview BOOLEAN NOT NULL DEFAULT FALSE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_bpi_folder (folder_id)
) ENGINE=InnoDB;

-- 7. Unified Student Subscriptions (Batch, Subject, MockTest, StudyMaterial, AppPremium)
CREATE TABLE IF NOT EXISTS student_subscriptions (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id BIGINT UNSIGNED NOT NULL,
    item_type ENUM('Batch', 'Subject', 'MockTest', 'StudyMaterial', 'AppPremium') NOT NULL,
    item_id BIGINT UNSIGNED NOT NULL,
    teacher_id BIGINT UNSIGNED NULL,
    item_title VARCHAR(200) NULL,
    amount_paid DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    payment_reference VARCHAR(120) NULL,
    subscribed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at DATETIME NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    INDEX idx_ss_student (student_id, item_type, is_active)
) ENGINE=InnoDB;

-- 8. Starred Teachers
CREATE TABLE IF NOT EXISTS starred_teachers (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id BIGINT UNSIGNED NOT NULL,
    teacher_id BIGINT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_starred_teacher (student_id, teacher_id)
) ENGINE=InnoDB;

-- 9. In-App Downloads (Saved strictly inside Student Profile)
CREATE TABLE IF NOT EXISTS in_app_downloads (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id BIGINT UNSIGNED NOT NULL,
    category ENUM('Videos', 'Notes', 'TestSeries') NOT NULL DEFAULT 'Notes',
    title VARCHAR(200) NOT NULL,
    file_url VARCHAR(500) NOT NULL,
    teacher_name VARCHAR(150) NULL,
    saved_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_iad_student (student_id, category)
) ENGINE=InnoDB;

-- 10. Content Comments (Batch, LiveClass, DemoClass, Notes, TestSeries)
CREATE TABLE IF NOT EXISTS content_comments (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    user_name VARCHAR(150) NOT NULL,
    item_type ENUM('Batch', 'LiveClass', 'DemoClass', 'Notes', 'TestSeries') NOT NULL,
    item_id BIGINT UNSIGNED NOT NULL,
    comment_text TEXT NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_cc_item (item_type, item_id, created_at)
) ENGINE=InnoDB;

-- Seed Catalog Categories & Sub-Categories (Idempotent)
INSERT IGNORE INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active) VALUES
('Class 1-12', 'Class 1', 'Mathematics,English,EVS,Hindi', 1, TRUE),
('Class 1-12', 'Class 2', 'Mathematics,English,EVS,Hindi', 2, TRUE),
('Class 1-12', 'Class 3', 'Mathematics,English,Science,Hindi', 3, TRUE),
('Class 1-12', 'Class 4', 'Mathematics,English,Science,Social Studies', 4, TRUE),
('Class 1-12', 'Class 5', 'Mathematics,English,Science,Social Studies', 5, TRUE),
('Class 1-12', 'Class 6', 'Mathematics,Science,English,Social Science,Sanskrit', 6, TRUE),
('Class 1-12', 'Class 7', 'Mathematics,Science,English,Social Science,Computer', 7, TRUE),
('Class 1-12', 'Class 8', 'Mathematics,Science,English,Social Science,Computer', 8, TRUE),
('Class 1-12', 'Class 9', 'Mathematics,Science,Physics,Chemistry,Biology,English,Social Science', 9, TRUE),
('Class 1-12', 'Class 10', 'Mathematics,Science,Physics,Chemistry,Biology,English,Social Science', 10, TRUE),
('Class 1-12', 'Class 11', 'Mathematics,Physics,Chemistry,Biology,Accountancy,Economics,English,Computer Science', 11, TRUE),
('Class 1-12', 'Class 12', 'Mathematics,Physics,Chemistry,Biology,Accountancy,Economics,English,Computer Science', 12, TRUE),
('JEE', 'JEE Mains', 'Physics,Chemistry,Mathematics', 20, TRUE),
('JEE', 'JEE Advanced', 'Physics,Chemistry,Mathematics', 21, TRUE),
('NEET', 'NEET UG', 'Biology,Physics,Chemistry', 30, TRUE),
('UPSC', 'UPSC CSE (Prelims & Mains)', 'General Studies,CSAT,Polity,History,Geography,Economy,Ethics', 40, TRUE),
('UPSC', 'State PSC (UPPSC/BPSC/RAS)', 'General Studies,State GK,CSAT,Current Affairs', 41, TRUE),
('One-Day Exams', 'SSC CGL', 'Quantitative Aptitude,Reasoning,English,General Awareness', 50, TRUE),
('One-Day Exams', 'SSC CHSL', 'Quantitative Aptitude,Reasoning,English,General Awareness', 51, TRUE),
('One-Day Exams', 'SSC MTS', 'Numerical Ability,Reasoning,English,General Awareness', 52, TRUE),
('One-Day Exams', 'UP Police', 'General Hindi,Numerical Ability,Reasoning,UP GK', 53, TRUE),
('One-Day Exams', 'Delhi Police', 'Reasoning,Numerical Ability,General Knowledge,Computer', 54, TRUE);

-- Seed Student Premium Plans (Idempotent)
INSERT IGNORE INTO student_premium_plans (id, plan_name, duration_months, price, allows_unlimited_teacher_chat, features_summary, is_active) VALUES
(1, 'TutorSetu Starter Pass', 1, 149.00, TRUE, 'Unlimited Chat with ANY Verified Teacher • Priority Doubt Support • Free Weekly Mock Tests', TRUE),
(2, 'TutorSetu Scholar Pass', 3, 399.00, TRUE, '3 Months Unlimited Teacher Chat • All PYQ Notes • AI Study Plan & Exam Reminders', TRUE),
(3, 'TutorSetu Achiever Annual', 12, 1199.00, TRUE, '12 Months Unlimited Teacher Chat • Full Test Series Access • 1-on-1 Academic Advisor', TRUE);

-- Seed Sample Batch Folders & Playlist Items (Idempotent)
INSERT IGNORE INTO batch_subject_folders (id, batch_id, folder_name, description, sort_order) VALUES
(1, 1, 'Module 1: Real Numbers & Polynomials', 'Complete NCERT + Board PYQ lectures & formula sheets', 1),
(2, 1, 'Module 2: Quadratic Equations & AP', 'Concept lectures, DPP PDFs & live doubt sessions', 2),
(3, 2, 'Module 1: Electrostatics & Gauss Law', 'JEE Mains & Advanced derivations and numericals', 1);

INSERT IGNORE INTO batch_playlist_items (id, folder_id, title, item_type, youtube_url, file_url, duration_minutes, is_free_preview) VALUES
(1, 1, 'Lecture 1: Euclid Division Lemma & HCF Tricks', 'Video', 'https://www.youtube.com/watch?v=dQw4w9WgXcQ', NULL, 48, TRUE),
(2, 1, 'Module 1 Formula & NCERT Exemplar PDF', 'Note', NULL, 'https://tutorsetu.in/materials/real-numbers-notes.pdf', 0, TRUE),
(3, 2, 'Lecture 2: Quadratic Roots & Discriminant', 'Video', 'https://www.youtube.com/watch?v=dQw4w9WgXcQ', NULL, 55, FALSE),
(4, 3, 'Lecture 1: Coulomb Law & Electric Field Lines', 'Video', 'https://www.youtube.com/watch?v=dQw4w9WgXcQ', NULL, 60, TRUE);
-- ============================================================================
-- TutorSetu India - Teacher App v3 Upgrade Migration (06_upgrade_teacher_v3.sql)
-- Safe Idempotent Migration (NO USE statement - imports cleanly into Plesk tutorsetu_db)
-- ============================================================================

DROP PROCEDURE IF EXISTS ts_add_col_if_missing_t3;
DELIMITER $$
CREATE PROCEDURE ts_add_col_if_missing_t3(
    IN tbl VARCHAR(64),
    IN col VARCHAR(64),
    IN col_def VARCHAR(255)
)
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = CONVERT(tbl USING utf8mb3) COLLATE utf8mb3_general_ci AND COLUMN_NAME = CONVERT(col USING utf8mb3) COLLATE utf8mb3_general_ci
    ) THEN
        SET @ddl = CONCAT('ALTER TABLE ', tbl, ' ADD COLUMN ', col, ' ', col_def);
        PREPARE stmt FROM @ddl;
        EXECUTE stmt;
        DEALLOCATE PREPARE stmt;
    END IF;
END$$
DELIMITER ;

-- 1. Teacher Demo Free/Paid + Demo Fee
CALL ts_add_col_if_missing_t3('teacher_profiles', 'demo_is_free', 'BOOLEAN NOT NULL DEFAULT TRUE');
CALL ts_add_col_if_missing_t3('teacher_profiles', 'demo_fee', 'DECIMAL(10,2) NOT NULL DEFAULT 0.00');

-- 2. Course Batches Thumbnail & Category tags
CALL ts_add_col_if_missing_t3('course_batches', 'thumbnail_url', 'VARCHAR(500) NULL');
CALL ts_add_col_if_missing_t3('course_batches', 'category_name', 'VARCHAR(100) NULL');
CALL ts_add_col_if_missing_t3('course_batches', 'sub_category_name', 'VARCHAR(100) NULL');

-- 3. Teacher reply on content_comments
CALL ts_add_col_if_missing_t3('content_comments', 'teacher_reply', 'TEXT NULL');

DROP PROCEDURE IF EXISTS ts_add_col_if_missing_t3;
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
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = CONVERT(tbl USING utf8mb3) COLLATE utf8mb3_general_ci AND COLUMN_NAME = CONVERT(col USING utf8mb3) COLLATE utf8mb3_general_ci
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
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = CONVERT(tbl USING utf8mb3) COLLATE utf8mb3_general_ci AND COLUMN_NAME = CONVERT(col USING utf8mb3) COLLATE utf8mb3_general_ci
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
