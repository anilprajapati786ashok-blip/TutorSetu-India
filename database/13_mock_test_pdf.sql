-- ============================================================================
-- TutorSetu India - Migration 13: Optional Test Paper PDF on Mock Tests
-- Plesk-compatible: NO USE statement. Idempotent.
-- ============================================================================

SET @col_exists := (
  SELECT COUNT(*)
  FROM INFORMATION_SCHEMA.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE()
    AND TABLE_NAME = 'weekly_mock_tests'
    AND COLUMN_NAME = 'test_pdf_url'
);

SET @sql := IF(
  @col_exists = 0,
  'ALTER TABLE weekly_mock_tests ADD COLUMN test_pdf_url VARCHAR(500) NULL AFTER thumbnail_url;',
  'SELECT ''test_pdf_url already exists'' AS info;'
);

PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;
