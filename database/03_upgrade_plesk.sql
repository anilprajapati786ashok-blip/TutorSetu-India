-- ============================================================================
-- TutorSetu India - Upgrade Migration Script for Plesk (03_upgrade_plesk.sql)
-- Safe Idempotent Migration: Adds new tables and seed data for:
-- Mock Tests & MCQs, Study Materials Marketplace, Monthly Progress Reports,
-- AI Study Plans, Parent-Teacher Chat & Safety, Promo Codes, Replacement Requests
-- ============================================================================

USE tutorsetu_india;

-- 14. Weekly Mock Tests & MCQs
CREATE TABLE IF NOT EXISTS weekly_mock_tests (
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

CREATE TABLE IF NOT EXISTS test_questions (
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

CREATE TABLE IF NOT EXISTS test_attempts (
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
CREATE TABLE IF NOT EXISTS study_materials (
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
CREATE TABLE IF NOT EXISTS monthly_progress_reports (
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
CREATE TABLE IF NOT EXISTS ai_study_plans (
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
CREATE TABLE IF NOT EXISTS chat_messages (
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

CREATE TABLE IF NOT EXISTS user_blocks (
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
CREATE TABLE IF NOT EXISTS promo_codes (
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
CREATE TABLE IF NOT EXISTS replacement_requests (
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

-- ============================================================================
-- Seed Data for New Tables
-- ============================================================================

INSERT IGNORE INTO promo_codes (id, code, discount_pct, max_discount_amount, min_order_amount, valid_until, is_active) VALUES
(1, 'SETU100', 15.00, 300.00, 500.00, '2027-12-31 23:59:59', TRUE),
(2, 'WELCOME50', 10.00, 150.00, 200.00, '2027-12-31 23:59:59', TRUE),
(3, 'PREMIUM20', 20.00, 500.00, 999.00, '2027-12-31 23:59:59', TRUE);

INSERT IGNORE INTO weekly_mock_tests (id, title, subject, class_grade, exam_category, duration_minutes, total_marks) VALUES
(1, 'Class 10 CBSE Maths - Quadratic Equations & Trigonometry', 'Mathematics', 'Class 10', 'K12', 30, 20.00),
(2, 'Class 12 Physics - Electrostatics & Current Electricity', 'Physics', 'Class 12', 'K12', 45, 30.00),
(3, 'General Science & Arithmetic for One-Day Exams', 'General Science', 'One Day Exams', 'Competitive', 30, 25.00);

INSERT IGNORE INTO test_questions (id, test_id, question_text, option_a, option_b, option_c, option_d, correct_option, explanation, marks) VALUES
(1, 1, 'If one root of the quadratic equation 2x^2 + kx - 6 = 0 is 2, what is the value of k?', '-1', '1', '-2', '2', 'A', 'Substitute x=2: 2(4) + 2k - 6 = 0 => 8 - 6 + 2k = 0 => 2k = -2 => k = -1.', 1.00),
(2, 1, 'What is the value of sin^2(30°) + cos^2(30°)?', '0', '1/2', '1', '2', 'C', 'Standard trigonometric identity: sin^2(theta) + cos^2(theta) = 1 for any angle.', 1.00),
(3, 1, 'The discriminant of the quadratic equation ax^2 + bx + c = 0 is given by:', 'b^2 - 4ac', 'b^2 + 4ac', '2b - 4ac', '4ac - b^2', 'A', 'Discriminant D = b^2 - 4ac determines the nature of the roots.', 1.00),
(4, 2, 'The SI unit of electric flux is:', 'Volt-meter', 'Newton/Coulomb', 'Volt/meter', 'Tesla', 'A', 'Electric flux phi = E * A. Unit: (V/m) * m^2 = Volt-meter.', 1.00),
(5, 3, 'Which vitamin is essential for blood clotting in humans?', 'Vitamin A', 'Vitamin C', 'Vitamin K', 'Vitamin D', 'C', 'Vitamin K is critical for synthesizing prothrombin in the liver for blood coagulation.', 1.00);

INSERT IGNORE INTO study_materials (id, title, subject, class_grade, category, exam_type, file_url, price, is_free_tier) VALUES
(1, 'Class 10 Maths Complete Formula Sheet & Mind Map', 'Mathematics', 'Class 10', 'FormulaSheet', 'CBSE', 'https://tutorsetuindia.in/materials/class10_maths_formulas.pdf', 0.00, TRUE),
(2, 'Class 10 Science NCERT Exemplar Chapterwise Solutions', 'Science', 'Class 10', 'Notes', 'CBSE', 'https://tutorsetuindia.in/materials/class10_science_exemplar.pdf', 0.00, TRUE),
(3, 'Class 12 Physics 10-Year Previous Question Papers (Solved)', 'Physics', 'Class 12', 'PYQ', 'CBSE', 'https://tutorsetuindia.in/materials/class12_physics_pyqs.pdf', 49.00, FALSE),
(4, 'One-Day Exam Quantitative Aptitude Short Tricks Handbook', 'Mathematics', 'One Day Exams', 'Notes', 'SSC', 'https://tutorsetuindia.in/materials/quant_speed_tricks.pdf', 99.00, FALSE);

INSERT IGNORE INTO monthly_progress_reports (id, connection_id, student_id, teacher_id, report_month, attendance_percentage, syllabus_completed_pct, weak_topics, strengths, teacher_remarks, next_month_plan) VALUES
(1, 1, 5, 2, 'November 2026', 95.00, 72.00, 'Word problems on Linear Equations', 'Fast mental calculation and algebraic manipulation', 'Aarav shows excellent discipline and conceptual clarity. Practicing 5 word problems daily will overcome hesitation.', 'Target Chapter 5 & 6 (Arithmetic Progressions & Triangles) with 2 timed mock tests.');

INSERT IGNORE INTO ai_study_plans (id, student_id, teacher_id, title, target_exam_name, target_exam_date, daily_study_hours, schedule_json, teacher_notes) VALUES
(1, 5, 2, 'Class 10 CBSE Board Exam 90-Day Sprint Plan', 'CBSE Class 10 Board 2027', '2027-02-15', 4, 
JSON_OBJECT(
    'target', 'Class 10 Board 95%+',
    'daily_slots', JSON_ARRAY(
        JSON_OBJECT('time', '06:00 AM - 07:30 AM', 'subject', 'Mathematics (Practice & Theorems)'),
        JSON_OBJECT('time', '05:00 PM - 06:30 PM', 'subject', 'TutorSetu 1-on-1 Session / Batch'),
        JSON_OBJECT('time', '08:00 PM - 09:30 PM', 'subject', 'Science Concept Revision & MCQs')
    ),
    'weekly_milestone', 'Finish 1 full-length mock test every Sunday morning 10 AM.'
),
'Reviewed by Ananya Ma\'am. Stick strictly to morning Maths formula revision.');
