SET FOREIGN_KEY_CHECKS = 0;
-- ============================================================================
-- TutorSetu India - Clean Production Start Script (11_clean_start_plesk.sql)
-- NO USE statement - imports cleanly into Plesk tutorsetu_db
-- Removes all sample/dummy users, batches, tests, materials, leads & payouts.
-- Preserves: Admin account (admin@tutorsetuindia.in), catalog_categories,
--            platform_settings, student_premium_plans, teacher_growth_resources.
-- ============================================================================

SET FOREIGN_KEY_CHECKS = 0;

-- 1. Clear sample transactional & content tables
DELETE FROM content_comments;
DELETE FROM in_app_downloads;
DELETE FROM starred_teachers;
DELETE FROM student_subscriptions;
DELETE FROM batch_playlist_items;
DELETE FROM batch_subject_folders;
DELETE FROM session_attendance;
DELETE FROM batch_live_sessions;
DELETE FROM batch_enrollments;
DELETE FROM course_batches;
DELETE FROM test_attempts;
DELETE FROM test_questions;
DELETE FROM weekly_mock_tests;
DELETE FROM study_materials;
DELETE FROM homework_assignments;
DELETE FROM doubt_tickets;
DELETE FROM monthly_progress_reports;
DELETE FROM ai_study_plans;
DELETE FROM chat_messages;
DELETE FROM user_blocks;
DELETE FROM replacement_requests;
DELETE FROM reviews_ratings;
DELETE FROM referrals;
DELETE FROM teacher_payouts;
DELETE FROM payments_transactions;
DELETE FROM complaints_disputes;
DELETE FROM demo_bookings;
DELETE FROM tutor_matches;
DELETE FROM tuition_connections;
DELETE FROM tuition_requirements;
DELETE FROM teacher_documents;
DELETE FROM teacher_availability_slots;
DELETE FROM otp_verifications;
DELETE FROM student_streaks;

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

SET FOREIGN_KEY_CHECKS = 1;
