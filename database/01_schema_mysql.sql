-- ============================================================================
-- TutorSetu India - Production MySQL 8.0 / MariaDB Schema (Plesk Compatible)
-- Engine: InnoDB | Charset: utf8mb4_unicode_ci
-- ============================================================================

CREATE DATABASE IF NOT EXISTS tutorsetu_india
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE tutorsetu_india;

-- 1. Core Users Table (Student, Parent, Teacher, Admin)
CREATE TABLE users (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    full_name VARCHAR(150) NOT NULL,
    mobile_number VARCHAR(20) NOT NULL UNIQUE,
    email VARCHAR(150) NULL,
    role ENUM('Student', 'Parent', 'Teacher', 'Admin') NOT NULL,
    city VARCHAR(100) NULL,
    locality VARCHAR(150) NULL,
    is_mobile_verified BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    is_suspended BOOLEAN NOT NULL DEFAULT FALSE,
    suspension_reason VARCHAR(500) NULL,
    referral_code VARCHAR(30) UNIQUE NULL,
    referred_by_user_id BIGINT UNSIGNED NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_users_role_city (role, city),
    CONSTRAINT fk_users_referred_by FOREIGN KEY (referred_by_user_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- 2. OTP Verification Logs
CREATE TABLE otp_verifications (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    mobile_number VARCHAR(20) NOT NULL,
    otp_code VARCHAR(10) NOT NULL,
    expires_at DATETIME NOT NULL,
    is_used BOOLEAN NOT NULL DEFAULT FALSE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_otp_mobile (mobile_number, is_used)
) ENGINE=InnoDB;

-- 3. Student & Parent Profiles
CREATE TABLE student_profiles (
    user_id BIGINT UNSIGNED PRIMARY KEY,
    class_grade VARCHAR(50) NOT NULL,
    board VARCHAR(50) NULL COMMENT 'CBSE, ICSE, State, Competitive',
    school_name VARCHAR(200) NULL,
    date_of_birth DATE NULL,
    is_minor BOOLEAN NOT NULL DEFAULT TRUE,
    parent_name VARCHAR(150) NULL,
    parent_mobile VARCHAR(20) NULL,
    parent_consent_given BOOLEAN NOT NULL DEFAULT FALSE,
    parent_consent_at DATETIME NULL,
    subscription_tier ENUM('Free', 'Silver_99', 'Gold_199', 'Platinum_299') NOT NULL DEFAULT 'Free',
    subscription_expires_at DATETIME NULL,
    wallet_balance DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    CONSTRAINT fk_student_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 4. Teacher Profiles
CREATE TABLE teacher_profiles (
    user_id BIGINT UNSIGNED PRIMARY KEY,
    profile_photo_url VARCHAR(500) NULL,
    qualification VARCHAR(255) NOT NULL,
    experience_years DECIMAL(4,1) NOT NULL DEFAULT 0.0,
    subjects_csv VARCHAR(500) NOT NULL COMMENT 'Comma-separated subjects',
    classes_csv VARCHAR(500) NOT NULL COMMENT 'Comma-separated class/grades',
    languages_csv VARCHAR(255) NOT NULL DEFAULT 'Hindi,English',
    teaching_mode ENUM('Online', 'Offline', 'Both') NOT NULL DEFAULT 'Both',
    monthly_fee DECIMAL(10,2) NOT NULL DEFAULT 2000.00,
    per_session_fee DECIMAL(10,2) NOT NULL DEFAULT 300.00,
    travel_radius_km INT NOT NULL DEFAULT 5,
    bio TEXT NULL,
    demo_available BOOLEAN NOT NULL DEFAULT TRUE,
    verification_status ENUM('Draft', 'Submitted', 'UnderReview', 'Verified', 'Rejected', 'Suspended') NOT NULL DEFAULT 'Draft',
    is_id_verified BOOLEAN NOT NULL DEFAULT FALSE,
    is_qualification_verified BOOLEAN NOT NULL DEFAULT FALSE,
    is_background_verified BOOLEAN NOT NULL DEFAULT FALSE,
    is_paused_for_leads BOOLEAN NOT NULL DEFAULT FALSE,
    subscription_tier ENUM('Free', 'Pro_299', 'Premium_599') NOT NULL DEFAULT 'Free',
    subscription_expires_at DATETIME NULL,
    rating_avg DECIMAL(3,2) NOT NULL DEFAULT 0.00,
    total_reviews INT NOT NULL DEFAULT 0,
    wallet_balance DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    CONSTRAINT fk_teacher_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    INDEX idx_teacher_verif_mode (verification_status, teaching_mode, is_paused_for_leads)
) ENGINE=InnoDB;

-- 5. Teacher Documents (Private Signed-URL Storage)
CREATE TABLE teacher_documents (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    teacher_id BIGINT UNSIGNED NOT NULL,
    document_type ENUM('GovernmentID', 'QualificationCertificate', 'BackgroundCheck', 'ProfilePhoto') NOT NULL,
    file_url VARCHAR(500) NOT NULL,
    review_status ENUM('Pending', 'Approved', 'Rejected') NOT NULL DEFAULT 'Pending',
    rejection_reason VARCHAR(500) NULL,
    reviewed_by_admin_id BIGINT UNSIGNED NULL,
    reviewed_at DATETIME NULL,
    uploaded_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_doc_teacher FOREIGN KEY (teacher_id) REFERENCES teacher_profiles(user_id) ON DELETE CASCADE,
    CONSTRAINT fk_doc_admin FOREIGN KEY (reviewed_by_admin_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- 6. Teacher Availability Slots
CREATE TABLE teacher_availability_slots (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    teacher_id BIGINT UNSIGNED NOT NULL,
    day_of_week ENUM('Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun') NOT NULL,
    time_slot_label VARCHAR(50) NOT NULL COMMENT 'e.g., 04:00 PM - 05:00 PM',
    is_available BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT fk_slot_teacher FOREIGN KEY (teacher_id) REFERENCES teacher_profiles(user_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 7. Student Tuition Requirements
CREATE TABLE tuition_requirements (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id BIGINT UNSIGNED NOT NULL,
    subject VARCHAR(150) NOT NULL,
    class_grade VARCHAR(50) NOT NULL,
    teaching_mode ENUM('Online', 'Offline', 'Both') NOT NULL,
    city VARCHAR(100) NOT NULL,
    locality VARCHAR(150) NOT NULL,
    budget_min DECIMAL(10,2) NOT NULL DEFAULT 1000.00,
    budget_max DECIMAL(10,2) NOT NULL DEFAULT 5000.00,
    preferred_timing VARCHAR(100) NOT NULL,
    start_date DATE NULL,
    notes TEXT NULL,
    status ENUM('Open', 'Matched', 'DemoScheduled', 'Connected', 'Closed', 'Unmatched') NOT NULL DEFAULT 'Open',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_req_student FOREIGN KEY (student_id) REFERENCES users(id) ON DELETE CASCADE,
    INDEX idx_req_city_subject_status (city, subject, status)
) ENGINE=InnoDB;

-- 8. Smart Tutor Matching Results (30/20/20/10/10/10 Score Breakdown)
CREATE TABLE tutor_matches (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    requirement_id BIGINT UNSIGNED NOT NULL,
    teacher_id BIGINT UNSIGNED NOT NULL,
    total_score DECIMAL(5,2) NOT NULL,
    subject_score DECIMAL(5,2) NOT NULL COMMENT 'Max 30',
    grade_score DECIMAL(5,2) NOT NULL COMMENT 'Max 20',
    location_score DECIMAL(5,2) NOT NULL COMMENT 'Max 20',
    timing_score DECIMAL(5,2) NOT NULL COMMENT 'Max 10',
    budget_score DECIMAL(5,2) NOT NULL COMMENT 'Max 10',
    rating_score DECIMAL(5,2) NOT NULL COMMENT 'Max 10',
    algorithm_version VARCHAR(20) NOT NULL DEFAULT 'v1.0',
    lead_status ENUM('Suggested', 'SentToTeacher', 'Accepted', 'Declined', 'Expired') NOT NULL DEFAULT 'Suggested',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_match_req FOREIGN KEY (requirement_id) REFERENCES tuition_requirements(id) ON DELETE CASCADE,
    CONSTRAINT fk_match_teacher FOREIGN KEY (teacher_id) REFERENCES teacher_profiles(user_id) ON DELETE CASCADE,
    INDEX idx_match_req_score (requirement_id, total_score DESC)
) ENGINE=InnoDB;

-- 9. Free Demo Bookings
CREATE TABLE demo_bookings (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    requirement_id BIGINT UNSIGNED NULL,
    student_id BIGINT UNSIGNED NOT NULL,
    teacher_id BIGINT UNSIGNED NOT NULL,
    scheduled_at DATETIME NOT NULL,
    teaching_mode ENUM('Online', 'Offline') NOT NULL,
    status ENUM('Requested', 'Confirmed', 'Completed', 'Cancelled', 'Rescheduled') NOT NULL DEFAULT 'Requested',
    meeting_link_or_area VARCHAR(500) NULL,
    cancellation_reason VARCHAR(500) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_demo_req FOREIGN KEY (requirement_id) REFERENCES tuition_requirements(id) ON DELETE SET NULL,
    CONSTRAINT fk_demo_student FOREIGN KEY (student_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_demo_teacher FOREIGN KEY (teacher_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 10. Active 1-on-1 Tuition Connections
CREATE TABLE tuition_connections (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id BIGINT UNSIGNED NOT NULL,
    teacher_id BIGINT UNSIGNED NOT NULL,
    subject VARCHAR(150) NOT NULL,
    class_grade VARCHAR(50) NOT NULL,
    agreed_monthly_fee DECIMAL(10,2) NOT NULL,
    commission_pct DECIMAL(5,2) NOT NULL DEFAULT 10.00,
    teaching_mode ENUM('Online', 'Offline') NOT NULL,
    schedule_summary VARCHAR(255) NOT NULL,
    start_date DATE NOT NULL,
    replacement_guarantee_until DATE NULL,
    status ENUM('Active', 'Paused', 'Completed', 'ReplacementRequested', 'Cancelled') NOT NULL DEFAULT 'Active',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_conn_student FOREIGN KEY (student_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_conn_teacher FOREIGN KEY (teacher_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 11. Course Batches & YouTube Unlisted Live Classes
CREATE TABLE course_batches (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    teacher_id BIGINT UNSIGNED NOT NULL,
    title VARCHAR(200) NOT NULL,
    subject VARCHAR(150) NOT NULL,
    class_grade VARCHAR(50) NOT NULL,
    description TEXT NULL,
    monthly_fee DECIMAL(10,2) NOT NULL,
    schedule_text VARCHAR(200) NOT NULL COMMENT 'e.g., Mon-Wed-Fri 6:00 PM IST',
    max_students INT NOT NULL DEFAULT 30,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_batch_teacher FOREIGN KEY (teacher_id) REFERENCES teacher_profiles(user_id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE batch_enrollments (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    batch_id BIGINT UNSIGNED NOT NULL,
    student_id BIGINT UNSIGNED NOT NULL,
    payment_status ENUM('Pending', 'Paid', 'Expired') NOT NULL DEFAULT 'Paid',
    enrolled_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_batch_student (batch_id, student_id),
    CONSTRAINT fk_enroll_batch FOREIGN KEY (batch_id) REFERENCES course_batches(id) ON DELETE CASCADE,
    CONSTRAINT fk_enroll_student FOREIGN KEY (student_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE batch_live_sessions (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    batch_id BIGINT UNSIGNED NOT NULL,
    session_title VARCHAR(200) NOT NULL,
    topic_summary VARCHAR(500) NULL,
    scheduled_at DATETIME NOT NULL,
    duration_minutes INT NOT NULL DEFAULT 60,
    youtube_unlisted_url VARCHAR(500) NOT NULL COMMENT 'YouTube Unlisted Live or Video URL',
    youtube_video_id VARCHAR(50) NOT NULL COMMENT 'Extracted 11-char YouTube Video ID',
    is_live_now BOOLEAN NOT NULL DEFAULT FALSE,
    notes_pdf_url VARCHAR(500) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_live_batch FOREIGN KEY (batch_id) REFERENCES course_batches(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 12. Attendance, Homework, Doubts, Tests & Streaks
CREATE TABLE session_attendance (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    connection_id BIGINT UNSIGNED NULL,
    batch_session_id BIGINT UNSIGNED NULL,
    student_id BIGINT UNSIGNED NOT NULL,
    session_date DATE NOT NULL,
    status ENUM('Present', 'Absent', 'Late') NOT NULL DEFAULT 'Present',
    teacher_notes VARCHAR(500) NULL,
    CONSTRAINT fk_att_conn FOREIGN KEY (connection_id) REFERENCES tuition_connections(id) ON DELETE CASCADE,
    CONSTRAINT fk_att_batch_sess FOREIGN KEY (batch_session_id) REFERENCES batch_live_sessions(id) ON DELETE CASCADE,
    CONSTRAINT fk_att_student FOREIGN KEY (student_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE homework_assignments (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    connection_id BIGINT UNSIGNED NULL,
    batch_id BIGINT UNSIGNED NULL,
    teacher_id BIGINT UNSIGNED NOT NULL,
    student_id BIGINT UNSIGNED NULL,
    title VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    due_date DATE NOT NULL,
    submission_photo_url VARCHAR(500) NULL,
    submitted_at DATETIME NULL,
    marks_obtained DECIMAL(5,2) NULL,
    max_marks DECIMAL(5,2) NOT NULL DEFAULT 100.00,
    teacher_feedback TEXT NULL,
    status ENUM('Assigned', 'Submitted', 'Checked') NOT NULL DEFAULT 'Assigned',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_hw_teacher FOREIGN KEY (teacher_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE doubt_tickets (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id BIGINT UNSIGNED NOT NULL,
    teacher_id BIGINT UNSIGNED NOT NULL,
    subject VARCHAR(100) NOT NULL,
    question_text TEXT NOT NULL,
    question_photo_url VARCHAR(500) NULL,
    teacher_reply_text TEXT NULL,
    teacher_voice_or_video_url VARCHAR(500) NULL,
    status ENUM('Open', 'Answered', 'Closed') NOT NULL DEFAULT 'Open',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_doubt_student FOREIGN KEY (student_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_doubt_teacher FOREIGN KEY (teacher_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE student_streaks (
    student_id BIGINT UNSIGNED PRIMARY KEY,
    current_streak_days INT NOT NULL DEFAULT 0,
    longest_streak_days INT NOT NULL DEFAULT 0,
    reward_points INT NOT NULL DEFAULT 0,
    badges_json JSON NULL,
    last_activity_date DATE NULL,
    CONSTRAINT fk_streak_student FOREIGN KEY (student_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 13. Payments, Commissions, Payouts, Referrals, Reviews & Admin Audit Logs
CREATE TABLE payments_transactions (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    payer_user_id BIGINT UNSIGNED NOT NULL,
    payee_teacher_id BIGINT UNSIGNED NULL,
    connection_id BIGINT UNSIGNED NULL,
    batch_id BIGINT UNSIGNED NULL,
    payment_type ENUM('TuitionFee', 'BatchFee', 'StudentPlan', 'TeacherPlan', 'StudyMaterial') NOT NULL,
    gross_amount DECIMAL(10,2) NOT NULL,
    platform_commission DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    net_teacher_amount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    gateway_reference VARCHAR(150) NOT NULL,
    status ENUM('Pending', 'Paid', 'Failed', 'Refunded') NOT NULL DEFAULT 'Paid',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_pay_user FOREIGN KEY (payer_user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE teacher_payouts (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    teacher_id BIGINT UNSIGNED NOT NULL,
    amount DECIMAL(10,2) NOT NULL,
    status ENUM('Requested', 'Approved', 'Settled', 'Failed') NOT NULL DEFAULT 'Requested',
    settlement_reference VARCHAR(150) NULL,
    processed_by_admin_id BIGINT UNSIGNED NULL,
    requested_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    processed_at DATETIME NULL,
    CONSTRAINT fk_payout_teacher FOREIGN KEY (teacher_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE referrals (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    referrer_user_id BIGINT UNSIGNED NOT NULL,
    referred_user_id BIGINT UNSIGNED NOT NULL,
    reward_amount DECIMAL(10,2) NOT NULL,
    status ENUM('Pending', 'Qualified', 'Credited') NOT NULL DEFAULT 'Pending',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_ref_referrer FOREIGN KEY (referrer_user_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_ref_referred FOREIGN KEY (referred_user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE reviews_ratings (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    connection_id BIGINT UNSIGNED NOT NULL,
    student_id BIGINT UNSIGNED NOT NULL,
    teacher_id BIGINT UNSIGNED NOT NULL,
    rating TINYINT UNSIGNED NOT NULL CHECK (rating BETWEEN 1 AND 5),
    review_text TEXT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_rev_conn FOREIGN KEY (connection_id) REFERENCES tuition_connections(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE complaints_disputes (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    reporter_user_id BIGINT UNSIGNED NOT NULL,
    against_user_id BIGINT UNSIGNED NOT NULL,
    category ENUM('Safety', 'Quality', 'Payment', 'Replacement', 'Other') NOT NULL,
    description TEXT NOT NULL,
    status ENUM('Open', 'InProgress', 'Resolved', 'Closed') NOT NULL DEFAULT 'Open',
    resolution_notes TEXT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE audit_logs (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    actor_admin_id BIGINT UNSIGNED NOT NULL,
    action_type VARCHAR(100) NOT NULL,
    target_entity VARCHAR(100) NOT NULL,
    target_id BIGINT UNSIGNED NOT NULL,
    details_json JSON NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- 14. Weekly Mock Tests & MCQs
CREATE TABLE weekly_mock_tests (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(200) NOT NULL,
    subject VARCHAR(150) NOT NULL,
    class_grade VARCHAR(50) NOT NULL,
    exam_category VARCHAR(100) NOT NULL DEFAULT 'K12',
    duration_minutes INT NOT NULL DEFAULT 30,
    total_marks DECIMAL(5,2) NOT NULL DEFAULT 50.00,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_mock_subject_class (subject, class_grade)
) ENGINE=InnoDB;

CREATE TABLE test_questions (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    test_id BIGINT UNSIGNED NOT NULL,
    question_text TEXT NOT NULL,
    question_image_url VARCHAR(500) NULL,
    option_a VARCHAR(500) NOT NULL,
    option_b VARCHAR(500) NOT NULL,
    option_c VARCHAR(500) NOT NULL,
    option_d VARCHAR(500) NOT NULL,
    correct_option ENUM('A', 'B', 'C', 'D') NOT NULL,
    explanation TEXT NULL,
    marks DECIMAL(4,2) NOT NULL DEFAULT 1.00,
    CONSTRAINT fk_tq_test FOREIGN KEY (test_id) REFERENCES weekly_mock_tests(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE test_attempts (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    test_id BIGINT UNSIGNED NOT NULL,
    student_id BIGINT UNSIGNED NOT NULL,
    score_obtained DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    total_questions INT NOT NULL DEFAULT 0,
    correct_answers INT NOT NULL DEFAULT 0,
    wrong_answers INT NOT NULL DEFAULT 0,
    answers_json JSON NULL,
    completed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_ta_test FOREIGN KEY (test_id) REFERENCES weekly_mock_tests(id) ON DELETE CASCADE,
    CONSTRAINT fk_ta_student FOREIGN KEY (student_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 15. Study Materials Marketplace (Notes, Worksheets, PYQs)
CREATE TABLE study_materials (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(200) NOT NULL,
    subject VARCHAR(150) NOT NULL,
    class_grade VARCHAR(50) NOT NULL,
    category ENUM('Notes', 'Worksheet', 'PYQ', 'FormulaSheet') NOT NULL DEFAULT 'Notes',
    exam_type VARCHAR(100) NOT NULL DEFAULT 'CBSE',
    file_url VARCHAR(500) NOT NULL,
    preview_url VARCHAR(500) NULL,
    price DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    is_free_tier BOOLEAN NOT NULL DEFAULT TRUE,
    downloads_count INT NOT NULL DEFAULT 0,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_sm_cat_sub (category, subject, class_grade)
) ENGINE=InnoDB;

-- 16. Monthly Progress Reports
CREATE TABLE monthly_progress_reports (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    connection_id BIGINT UNSIGNED NULL,
    student_id BIGINT UNSIGNED NOT NULL,
    teacher_id BIGINT UNSIGNED NOT NULL,
    report_month VARCHAR(20) NOT NULL,
    attendance_percentage DECIMAL(5,2) NOT NULL DEFAULT 100.00,
    syllabus_completed_pct DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    weak_topics TEXT NULL,
    strengths TEXT NULL,
    teacher_remarks TEXT NOT NULL,
    next_month_plan TEXT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_mpr_conn FOREIGN KEY (connection_id) REFERENCES tuition_connections(id) ON DELETE SET NULL,
    CONSTRAINT fk_mpr_student FOREIGN KEY (student_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_mpr_teacher FOREIGN KEY (teacher_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 17. AI Study Plans
CREATE TABLE ai_study_plans (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id BIGINT UNSIGNED NOT NULL,
    teacher_id BIGINT UNSIGNED NULL,
    title VARCHAR(200) NOT NULL,
    target_exam_name VARCHAR(100) NOT NULL,
    target_exam_date DATE NOT NULL,
    daily_study_hours INT NOT NULL DEFAULT 4,
    schedule_json JSON NOT NULL,
    teacher_notes TEXT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_aisp_student FOREIGN KEY (student_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_aisp_teacher FOREIGN KEY (teacher_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- 18. Parent–Teacher Secure Chat & Safety
CREATE TABLE chat_messages (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    sender_id BIGINT UNSIGNED NOT NULL,
    receiver_id BIGINT UNSIGNED NOT NULL,
    connection_id BIGINT UNSIGNED NULL,
    message_text TEXT NOT NULL,
    attachment_url VARCHAR(500) NULL,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_chat_sender FOREIGN KEY (sender_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_chat_receiver FOREIGN KEY (receiver_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_chat_conn FOREIGN KEY (connection_id) REFERENCES tuition_connections(id) ON DELETE SET NULL,
    INDEX idx_chat_convo (sender_id, receiver_id, created_at)
) ENGINE=InnoDB;

CREATE TABLE user_blocks (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    blocker_user_id BIGINT UNSIGNED NOT NULL,
    blocked_user_id BIGINT UNSIGNED NOT NULL,
    reason VARCHAR(500) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_user_block (blocker_user_id, blocked_user_id),
    CONSTRAINT fk_ub_blocker FOREIGN KEY (blocker_user_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_ub_blocked FOREIGN KEY (blocked_user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 19. Promo Codes & Discounts
CREATE TABLE promo_codes (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(50) NOT NULL UNIQUE,
    discount_pct DECIMAL(5,2) NOT NULL DEFAULT 10.00,
    max_discount_amount DECIMAL(10,2) NOT NULL DEFAULT 500.00,
    min_order_amount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    valid_until DATETIME NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    times_used INT NOT NULL DEFAULT 0,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- 20. Replacement Guarantee Requests
CREATE TABLE replacement_requests (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    connection_id BIGINT UNSIGNED NOT NULL,
    student_id BIGINT UNSIGNED NOT NULL,
    teacher_id BIGINT UNSIGNED NOT NULL,
    reason VARCHAR(500) NOT NULL,
    requested_new_subject VARCHAR(150) NULL,
    status ENUM('Requested', 'InReview', 'Approved_Replaced', 'Rejected') NOT NULL DEFAULT 'Requested',
    admin_notes TEXT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_rr_conn FOREIGN KEY (connection_id) REFERENCES tuition_connections(id) ON DELETE CASCADE,
    CONSTRAINT fk_rr_student FOREIGN KEY (student_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT fk_rr_teacher FOREIGN KEY (teacher_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;
