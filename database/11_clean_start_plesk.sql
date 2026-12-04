-- ============================================================================
-- TutorSetu India - Clean Production Start Script (11_clean_start_plesk.sql)
-- NO USE statement - imports cleanly into Plesk tutorsetu_db
-- Removes all sample/dummy users, batches, tests, materials, leads & payouts.
-- Preserves: Admin account (admin@tutorsetuindia.in), catalog_categories,
--            platform_settings, student_premium_plans, teacher_growth_resources.
-- ============================================================================

SET FOREIGN_KEY_CHECKS = 0;

-- 1. Clear sample transactional & content tables
TRUNCATE TABLE content_comments;
TRUNCATE TABLE in_app_downloads;
TRUNCATE TABLE starred_teachers;
TRUNCATE TABLE student_subscriptions;
TRUNCATE TABLE batch_playlist_items;
TRUNCATE TABLE batch_subject_folders;
TRUNCATE TABLE session_attendance;
TRUNCATE TABLE batch_live_sessions;
TRUNCATE TABLE batch_enrollments;
TRUNCATE TABLE course_batches;
TRUNCATE TABLE test_attempts;
TRUNCATE TABLE test_questions;
TRUNCATE TABLE weekly_mock_tests;
TRUNCATE TABLE study_materials;
TRUNCATE TABLE homework_assignments;
TRUNCATE TABLE doubt_tickets;
TRUNCATE TABLE monthly_progress_reports;
TRUNCATE TABLE ai_study_plans;
TRUNCATE TABLE chat_messages;
TRUNCATE TABLE user_blocks;
TRUNCATE TABLE replacement_requests;
TRUNCATE TABLE reviews_ratings;
TRUNCATE TABLE referrals;
TRUNCATE TABLE teacher_payouts;
TRUNCATE TABLE payments_transactions;
TRUNCATE TABLE complaints_disputes;
TRUNCATE TABLE demo_bookings;
TRUNCATE TABLE tutor_matches;
TRUNCATE TABLE tuition_connections;
TRUNCATE TABLE tuition_requirements;
TRUNCATE TABLE teacher_documents;
TRUNCATE TABLE teacher_availability_slots;
TRUNCATE TABLE otp_verifications;
TRUNCATE TABLE student_streaks;

-- 2. Remove all sample/dummy Students & Teachers (preserve Admin account)
DELETE sp FROM student_profiles sp
INNER JOIN users u ON sp.user_id = u.id
WHERE u.role <> 'Admin' AND COALESCE(u.email, '') <> 'admin@tutorsetuindia.in';

DELETE tp FROM teacher_profiles tp
INNER JOIN users u ON tp.user_id = u.id
WHERE u.role <> 'Admin' AND COALESCE(u.email, '') <> 'admin@tutorsetuindia.in';

DELETE FROM users
WHERE role <> 'Admin' AND COALESCE(email, '') <> 'admin@tutorsetuindia.in';

SET FOREIGN_KEY_CHECKS = 1;
