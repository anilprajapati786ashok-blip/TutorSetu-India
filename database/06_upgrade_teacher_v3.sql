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
        WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = tbl AND COLUMN_NAME = col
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
