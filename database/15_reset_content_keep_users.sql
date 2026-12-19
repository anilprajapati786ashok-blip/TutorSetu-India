-- ============================================================================
-- TutorSetu India - Safe Content & Activity Data Reset Script
-- Deletes old test content, batches, live sessions, materials, tests, doubts,
-- bookings, subscriptions, and payment proofs while STRICTLY PRESERVING:
--   users, teacher_profiles, student_profiles, teacher_documents,
--   teacher_availability_slots, platform_settings, catalog_categories,
--   student_premium_plans, promo_codes, teacher_growth_resources
-- Run manually in phpMyAdmin (NO USE statement for Plesk compatibility).
-- ============================================================================

SET FOREIGN_KEY_CHECKS = 0;

DELETE FROM session_attendance;
DELETE FROM batch_playlist_items;
DELETE FROM batch_subject_folders;
DELETE FROM batch_live_sessions;
DELETE FROM batch_enrollments;
DELETE FROM course_batches;

DELETE FROM test_attempts;
DELETE FROM test_questions;
DELETE FROM weekly_mock_tests;
DELETE FROM study_materials;

DELETE FROM student_doubts;
DELETE FROM doubt_tickets;
DELETE FROM homework_assignments;
DELETE FROM monthly_progress_reports;
DELETE FROM ai_study_plans;
DELETE FROM student_streaks;

DELETE FROM demo_bookings;
DELETE FROM tutor_matches;
DELETE FROM tuition_connections;
DELETE FROM tuition_requirements;

DELETE FROM student_subscriptions;
DELETE FROM manual_payment_proofs;
DELETE FROM payments_transactions;
DELETE FROM teacher_payouts;

DELETE FROM content_comments;
DELETE FROM reviews_ratings;
DELETE FROM chat_messages;
DELETE FROM in_app_downloads;
DELETE FROM starred_teachers;
DELETE FROM complaints_disputes;
DELETE FROM replacement_requests;
DELETE FROM referrals;
DELETE FROM user_blocks;
DELETE FROM audit_logs;

SET FOREIGN_KEY_CHECKS = 1;
