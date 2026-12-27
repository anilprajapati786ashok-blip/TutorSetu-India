-- ============================================================================
-- TutorSetu India - Premium Catalog, Nested Folders & Centralized Admin UPI
-- NO USE statement for Plesk compatibility.
-- ============================================================================

ALTER TABLE course_batches
  ADD COLUMN IF NOT EXISTS is_premium BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS target_audience VARCHAR(20) NOT NULL DEFAULT 'student',
  ADD COLUMN IF NOT EXISTS commission_percent DECIMAL(5,2) NULL,
  ADD COLUMN IF NOT EXISTS promoted_from_teacher_id BIGINT UNSIGNED NULL,
  ADD COLUMN IF NOT EXISTS promotion_status VARCHAR(20) NOT NULL DEFAULT 'none';

ALTER TABLE weekly_mock_tests
  ADD COLUMN IF NOT EXISTS is_premium BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS target_audience VARCHAR(20) NOT NULL DEFAULT 'student',
  ADD COLUMN IF NOT EXISTS commission_percent DECIMAL(5,2) NULL,
  ADD COLUMN IF NOT EXISTS promoted_from_teacher_id BIGINT UNSIGNED NULL,
  ADD COLUMN IF NOT EXISTS promotion_status VARCHAR(20) NOT NULL DEFAULT 'none';

ALTER TABLE batch_subject_folders
  ADD COLUMN IF NOT EXISTS parent_folder_id BIGINT UNSIGNED NULL;

ALTER TABLE batch_playlist_items
  ADD COLUMN IF NOT EXISTS mock_test_id BIGINT UNSIGNED NULL;

ALTER TABLE teacher_payouts
  ADD COLUMN IF NOT EXISTS payment_proof_id BIGINT UNSIGNED NULL,
  ADD COLUMN IF NOT EXISTS gross_amount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS commission_amount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS item_title VARCHAR(250) NULL;
