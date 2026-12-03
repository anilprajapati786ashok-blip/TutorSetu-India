-- ============================================================================
-- TutorSetu India - Upgrade Migration Script v2 for Plesk (04_upgrade_plesk_v2.sql)
-- Safe Idempotent Migration (NO USE statement - imports cleanly into tutorsetu_db)
-- Adds: Teacher Growth Hub Resources, Platform Settings, and Exam-filtered Study Materials
-- ============================================================================

-- 21. Teacher Growth Hub Resources (Webinars, Teaching Tips, Subject Resources, Certificates)
CREATE TABLE IF NOT EXISTS teacher_growth_resources (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(200) NOT NULL,
    resource_type ENUM('Webinar', 'TeachingTip', 'SubjectResource', 'Certificate') NOT NULL DEFAULT 'Webinar',
    subject VARCHAR(100) NULL,
    description TEXT NULL,
    scheduled_at DATETIME NULL,
    resource_url VARCHAR(500) NULL,
    duration_minutes INT NOT NULL DEFAULT 45,
    is_free BOOLEAN NOT NULL DEFAULT TRUE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_tgr_type (resource_type, is_active)
) ENGINE=InnoDB;

-- 22. Platform Settings (Admin Configuration)
CREATE TABLE IF NOT EXISTS platform_settings (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    setting_key VARCHAR(100) NOT NULL UNIQUE,
    setting_value TEXT NOT NULL,
    description VARCHAR(300) NULL,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- Seed Teacher Growth Hub Resources (Idempotent)
INSERT IGNORE INTO teacher_growth_resources (id, title, resource_type, subject, description, scheduled_at, resource_url, duration_minutes, is_free, is_active) VALUES
(1, 'Mastering Online Whiteboard & Pen-Tablet Teaching', 'Webinar', 'All Subjects', 'Learn how top PhysicsWallah & UrbanPro educators engage students using interactive digital boards and structured pacing.', DATE_ADD(NOW(), INTERVAL 3 DAY), 'https://youtube.com/watch?v=dQw4w9WgXcQ', 60, TRUE, TRUE),
(2, 'How to Convert 80%+ Free Demo Classes into Monthly Tuitions', 'Webinar', 'Pedagogy', 'Proven 30-minute demo structure: 5-min rapport, 15-min concept clarity, 5-min parent feedback, 5-min study roadmap.', DATE_ADD(NOW(), INTERVAL 6 DAY), 'https://youtube.com/watch?v=dQw4w9WgXcQ', 45, TRUE, TRUE),
(3, 'NEP 2020 & CBSE Competency-Based Questions Workshop', 'Webinar', 'Mathematics & Science', 'Design assertion-reasoning and case-study questions for Class 9-12 Board & JEE/NEET foundation batches.', DATE_ADD(NOW(), INTERVAL 10 DAY), 'https://youtube.com/watch?v=dQw4w9WgXcQ', 60, TRUE, TRUE),
(4, 'Send Monthly Progress Reports Before Fee Renewal', 'TeachingTip', 'Parent Trust', 'Tutors who share monthly attendance & weak-topic reports retain students 2.4x longer.', NULL, NULL, 5, TRUE, TRUE),
(5, 'Start Every Class with a 3-Question Quick Recap', 'TeachingTip', 'Engagement', 'A 5-minute warm-up quiz boosts student recall by 40% and helps parents see measurable progress.', NULL, NULL, 5, TRUE, TRUE),
(6, 'JEE & NEET PYQ Question Bank Template (2019-2026)', 'SubjectResource', 'Physics & Chemistry', 'Chapter-wise curated previous year questions with difficulty tags for live batch practice.', NULL, 'https://tutorsetu.in/resources/jee-neet-pyq-template.pdf', 15, TRUE, TRUE),
(7, 'Class 10 CBSE Maths Formula & Blueprint Pack', 'SubjectResource', 'Mathematics', 'Printable revision sheets and chapter weightage guide for Board exam preparation.', NULL, 'https://tutorsetu.in/resources/cbse-10-maths-pack.pdf', 10, TRUE, TRUE),
(8, 'TutorSetu Certified Educator Badge', 'Certificate', 'All Subjects', 'Complete ID, Qualification, Background Verification + 3 completed demos with 4.5+ rating to unlock the Certified Educator badge.', NULL, NULL, 0, TRUE, TRUE);

-- Seed Platform Settings (Idempotent)
INSERT IGNORE INTO platform_settings (setting_key, setting_value, description) VALUES
('active_subjects', 'Mathematics,Physics,Chemistry,Biology,English,Accountancy,Economics,Computer Science,Reasoning,General Studies', 'Comma-separated active subjects across TutorSetu'),
('active_classes', 'Class 1-5,Class 6-8,Class 9,Class 10,Class 11,Class 12,JEE Main/Adv,NEET UG,UPSC / State PSC,One-Day Exams (SSC/Banking)', 'Comma-separated active classes and competitive exam tracks'),
('active_cities', 'Kanpur,Lucknow,Varanasi,Prayagraj,Delhi NCR,Jaipur,Patna,Indore', 'Comma-separated active cities for home & hybrid tutoring'),
('default_commission_pct', '10', 'Default platform commission percentage (5 to 15%)'),
('replacement_guarantee_days', '14', 'Free tutor replacement guarantee window in days');

-- Seed Extra Study Materials for K-12, JEE, NEET, One-Day Exams (Idempotent)
INSERT IGNORE INTO study_materials (id, title, subject, class_grade, category, exam_type, file_url, preview_url, price, is_free_tier, downloads_count) VALUES
(101, 'JEE Main Physics: Rotational Motion Formula & PYQ Sheet', 'Physics', 'Class 11-12', 'FormulaSheet', 'JEE', 'https://tutorsetu.in/materials/jee-rotational-motion.pdf', NULL, 0.00, TRUE, 342),
(102, 'NEET UG Biology: Human Physiology NCERT Line-by-Line Notes', 'Biology', 'Class 11-12', 'Notes', 'NEET', 'https://tutorsetu.in/materials/neet-human-physiology.pdf', NULL, 0.00, TRUE, 518),
(103, 'SSC CGL & Banking Quantitative Aptitude Speed Tricks', 'Mathematics', 'One-Day Exams', 'Worksheet', 'One-Day Exams', 'https://tutorsetu.in/materials/ssc-quant-tricks.pdf', NULL, 49.00, FALSE, 210),
(104, 'Class 10 CBSE Science: Light & Electricity Chapterwise PYQs', 'Science', 'Class 10', 'PYQ', 'K-12', 'https://tutorsetu.in/materials/cbse-10-science-pyq.pdf', NULL, 0.00, TRUE, 625);
