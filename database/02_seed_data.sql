-- ============================================================================
-- TutorSetu India - Initial Seed Data (Sample Indian Tutors, Students & Live Batches)
-- ============================================================================
USE tutorsetu_india;

-- Admin, Teachers, and Student/Parent Users
INSERT INTO users (id, full_name, mobile_number, email, role, city, locality, is_mobile_verified, referral_code) VALUES
(1, 'TutorSetu Operations Admin', '9999900001', 'admin@tutorsetuindia.in', 'Admin', 'Kanpur', 'Civil Lines', TRUE, 'ADMIN001'),
(2, 'Ananya Sharma', '9876543210', 'ananya.sharma@example.in', 'Teacher', 'Kanpur', 'Swaroop Nagar', TRUE, 'TCHANANYA'),
(3, 'Rajesh Verma', '9876543211', 'rajesh.verma@example.in', 'Teacher', 'Kanpur', 'Kakadeo', TRUE, 'TCHRAJESH'),
(4, 'Priya Mishra', '9876543212', 'priya.mishra@example.in', 'Teacher', 'Lucknow', 'Gomti Nagar', TRUE, 'TCHPRIYA'),
(5, 'Aarav Gupta', '9811122233', 'aarav.gupta@example.in', 'Student', 'Kanpur', 'Swaroop Nagar', TRUE, 'STUAARAV'),
(6, 'Meera Gupta', '9811122234', 'meera.gupta@example.in', 'Parent', 'Kanpur', 'Swaroop Nagar', TRUE, 'PARMEERA');

INSERT INTO student_profiles (user_id, class_grade, board, school_name, is_minor, parent_name, parent_mobile, parent_consent_given, subscription_tier, wallet_balance) VALUES
(5, 'Class 10', 'CBSE', 'Delhi Public School Kanpur', TRUE, 'Meera Gupta', '9811122234', TRUE, 'Gold_199', 150.00);

INSERT INTO teacher_profiles (user_id, qualification, experience_years, subjects_csv, classes_csv, languages_csv, teaching_mode, monthly_fee, per_session_fee, travel_radius_km, bio, demo_available, verification_status, is_id_verified, is_qualification_verified, is_background_verified, subscription_tier, rating_avg, total_reviews, wallet_balance) VALUES
(2, 'M.Sc. Mathematics, B.Ed.', 6.0, 'Mathematics,Science,Physics', 'Class 8,Class 9,Class 10,Class 11,Class 12', 'Hindi,English', 'Both', 2500.00, 350.00, 6, 'CBSE & ICSE Board specialist with 6+ years of result-oriented home & online live batch teaching.', TRUE, 'Verified', TRUE, TRUE, TRUE, 'Pro_299', 4.85, 42, 4500.00),
(3, 'B.Tech IIT Kanpur', 8.0, 'Mathematics,Physics,Chemistry,JEE', 'Class 10,Class 11,Class 12,One Day Exams', 'Hindi,English', 'Online', 3000.00, 400.00, 10, 'Concept-first Physics & Maths mentor for Class 10-12 and competitive exams.', TRUE, 'Verified', TRUE, TRUE, FALSE, 'Premium_599', 4.92, 68, 8200.00),
(4, 'M.A. English, CTET Qualified', 4.5, 'English,Social Science,Hindi', 'Class 5,Class 6,Class 7,Class 8,Class 9,Class 10', 'Hindi,English', 'Both', 1800.00, 250.00, 5, 'Interactive grammar, writing skills, and NCERT Social Studies mentor.', TRUE, 'Verified', TRUE, TRUE, FALSE, 'Free', 4.70, 21, 1800.00);

INSERT INTO teacher_availability_slots (teacher_id, day_of_week, time_slot_label, is_available) VALUES
(2, 'Mon', '05:00 PM - 06:00 PM', TRUE),
(2, 'Wed', '05:00 PM - 06:00 PM', TRUE),
(2, 'Fri', '05:00 PM - 06:00 PM', TRUE),
(3, 'Tue', '07:00 PM - 08:30 PM', TRUE),
(3, 'Thu', '07:00 PM - 08:30 PM', TRUE),
(4, 'Sat', '10:00 AM - 11:30 AM', TRUE);

INSERT INTO tuition_requirements (id, student_id, subject, class_grade, teaching_mode, city, locality, budget_min, budget_max, preferred_timing, status) VALUES
(1, 5, 'Mathematics', 'Class 10', 'Both', 'Kanpur', 'Swaroop Nagar', 1500.00, 3000.00, '05:00 PM - 06:00 PM', 'Matched'),
(2, 5, 'Physics', 'Class 11', 'Offline', 'Kanpur', 'Kalyanpur', 2000.00, 3500.00, '06:00 PM - 07:00 PM', 'Unmatched');

INSERT INTO tuition_connections (id, student_id, teacher_id, subject, class_grade, agreed_monthly_fee, commission_pct, teaching_mode, schedule_summary, start_date, replacement_guarantee_until, status) VALUES
(1, 5, 2, 'Mathematics', 'Class 10', 2500.00, 10.00, 'Both', 'Mon-Wed-Fri 5:00 PM', CURDATE(), DATE_ADD(CURDATE(), INTERVAL 14 DAY), 'Active');

-- Course Batch with YouTube Unlisted Live Class
INSERT INTO course_batches (id, teacher_id, title, subject, class_grade, description, monthly_fee, schedule_text, max_students, is_active) VALUES
(1, 2, 'Class 10 CBSE Maths Board Mastery Batch', 'Mathematics', 'Class 10', 'Complete NCERT + Exemplar + Weekly Tests via Unlisted YouTube Live Classes.', 999.00, 'Mon-Wed-Fri 6:30 PM IST', 40, TRUE);

INSERT INTO batch_enrollments (batch_id, student_id, payment_status) VALUES
(1, 5, 'Paid');

INSERT INTO batch_live_sessions (batch_id, session_title, topic_summary, scheduled_at, duration_minutes, youtube_unlisted_url, youtube_video_id, is_live_now) VALUES
(1, 'Quadratic Equations - Lecture 1 (Live)', 'Factorization, Discriminant & Board PYQs', NOW(), 60, 'https://www.youtube.com/watch?v=dQw4w9WgXcQ', 'dQw4w9WgXcQ', TRUE);

INSERT INTO student_streaks (student_id, current_streak_days, longest_streak_days, reward_points, badges_json, last_activity_date) VALUES
(5, 7, 14, 320, JSON_ARRAY('7-Day Streak', 'First Demo Completed', 'Maths Quiz Star'), CURDATE());
