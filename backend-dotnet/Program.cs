using System.Collections.Concurrent;
using System.Text;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi.Models;
using TutorSetu.API.Data;
using TutorSetu.API.Services;

var builder = WebApplication.CreateBuilder(args);

// MySQL Database (Plesk-compatible via Pomelo EF Core MySQL)
var connStr = builder.Configuration.GetConnectionString("DefaultConnection")
    ?? throw new InvalidOperationException("DefaultConnection is missing.");

builder.Services.AddDbContext<TutorSetuDbContext>(options =>
    options.UseMySql(connStr, ServerVersion.AutoDetect(connStr), mySqlOpts =>
    {
        mySqlOpts.EnableRetryOnFailure(3);
    }));

// JWT Authentication
var jwtKey = builder.Configuration["Jwt:Key"]!;
builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuer = true,
            ValidateAudience = true,
            ValidateLifetime = true,
            ValidateIssuerSigningKey = true,
            ValidIssuer = builder.Configuration["Jwt:Issuer"],
            ValidAudience = builder.Configuration["Jwt:Audience"],
            IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtKey))
        };
    });

builder.Services.AddAuthorization();
builder.Services.AddScoped<JwtService>();
builder.Services.AddScoped<MatchingService>();
builder.Services.AddHttpClient<BrevoEmailService>();
builder.Services.AddHttpClient<ISmsOtpService, SmsOtpService>();
builder.Services.AddHttpClient<AiStudioService>();

builder.Services.AddCors(options =>
{
    options.AddPolicy("TutorSetuCors", policy =>
        policy.AllowAnyOrigin().AllowAnyMethod().AllowAnyHeader());
});

builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(c =>
{
    c.CustomSchemaIds(t => t.FullName?.Replace("+", "."));
    c.SwaggerDoc("v1", new OpenApiInfo
    {
        Title = "TutorSetu India API",
        Version = "v1.0",
        Description = "Two-sided Tutoring Marketplace, Smart Matching, YouTube Unlisted Live Batches & Admin API"
    });
    c.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
    {
        Description = "JWT Authorization header using Bearer scheme. Example: 'Bearer {token}'",
        Name = "Authorization",
        In = ParameterLocation.Header,
        Type = SecuritySchemeType.ApiKey,
        Scheme = "Bearer"
    });
    c.AddSecurityRequirement(new OpenApiSecurityRequirement
    {
        {
            new OpenApiSecurityScheme
            {
                Reference = new OpenApiReference { Type = ReferenceType.SecurityScheme, Id = "Bearer" }
            },
            Array.Empty<string>()
        }
    });
});

var app = builder.Build();

try
{
    using var scope = app.Services.CreateScope();
    var db = scope.ServiceProvider.GetRequiredService<TutorSetuDbContext>();
    await db.Database.ExecuteSqlRawAsync(
        "ALTER TABLE weekly_mock_tests ADD COLUMN IF NOT EXISTS test_pdf_url VARCHAR(500) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE otp_verifications
          ADD COLUMN IF NOT EXISTS role VARCHAR(30) NULL,
          ADD COLUMN IF NOT EXISTS verification_id VARCHAR(200) NULL,
          ADD COLUMN IF NOT EXISTS created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE teacher_profiles
          ADD COLUMN IF NOT EXISTS payment_qr_url VARCHAR(500) NULL,
          ADD COLUMN IF NOT EXISTS payment_upi_id VARCHAR(150) NOT NULL DEFAULT '',
          ADD COLUMN IF NOT EXISTS payment_phone VARCHAR(20) NOT NULL DEFAULT '',
          ADD COLUMN IF NOT EXISTS payment_approval_message VARCHAR(500) NOT NULL DEFAULT '',
          ADD COLUMN IF NOT EXISTS udhar_khata_balance DECIMAL(10,2) NOT NULL DEFAULT 0.00,
          ADD COLUMN IF NOT EXISTS udhar_khata_limit DECIMAL(10,2) NOT NULL DEFAULT 2000.00,
          ADD COLUMN IF NOT EXISTS resume_url VARCHAR(500) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE teacher_profiles
          MODIFY COLUMN payment_upi_id VARCHAR(150) NOT NULL DEFAULT '',
          MODIFY COLUMN payment_phone VARCHAR(20) NOT NULL DEFAULT '';");
    await db.Database.ExecuteSqlRawAsync(@"
        UPDATE teacher_profiles SET payment_upi_id = '' WHERE payment_upi_id = 'punee98395@barodampay';
        UPDATE teacher_profiles SET payment_phone = '' WHERE payment_phone = '9005719111';");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE batch_live_sessions
          ADD COLUMN IF NOT EXISTS meeting_platform VARCHAR(50) NOT NULL DEFAULT 'InAppClassroom',
          ADD COLUMN IF NOT EXISTS zoom_meeting_url VARCHAR(500) NULL,
          ADD COLUMN IF NOT EXISTS zoom_passcode VARCHAR(100) NULL,
          ADD COLUMN IF NOT EXISTS thumbnail_url VARCHAR(500) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        CREATE TABLE IF NOT EXISTS student_doubts (
          id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
          student_id BIGINT UNSIGNED NOT NULL,
          teacher_id BIGINT UNSIGNED NOT NULL,
          batch_id BIGINT UNSIGNED NULL,
          live_session_id BIGINT UNSIGNED NULL,
          question_text TEXT NOT NULL,
          photo_url VARCHAR(500) NULL,
          teacher_reply TEXT NULL,
          reply_photo_url VARCHAR(500) NULL,
          status VARCHAR(30) NOT NULL DEFAULT 'Open',
          created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
          INDEX idx_sd_student (student_id),
          INDEX idx_sd_teacher (teacher_id),
          INDEX idx_sd_session (live_session_id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    await db.Database.ExecuteSqlRawAsync(@"
        CREATE TABLE IF NOT EXISTS manual_payment_proofs (
          id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
          payer_user_id BIGINT UNSIGNED NOT NULL,
          payee_type ENUM('Admin', 'Teacher', 'TeacherCommission') NOT NULL DEFAULT 'Admin',
          payee_teacher_id BIGINT UNSIGNED NULL,
          item_type ENUM('AppPremium', 'Batch', 'Subject', 'StudyMaterial', 'MockTest', 'Demo', 'TuitionFee', 'TeacherPlan', 'UdharKhata') NOT NULL DEFAULT 'Batch',
          item_id BIGINT UNSIGNED NULL,
          item_title VARCHAR(255) NOT NULL DEFAULT '',
          amount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
          commission_amount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
          screenshot_url VARCHAR(500) NOT NULL DEFAULT '',
          payer_upi_id VARCHAR(150) NOT NULL DEFAULT '',
          payer_phone VARCHAR(20) NOT NULL DEFAULT '',
          transaction_ref VARCHAR(150) NULL,
          status ENUM('Pending', 'Approved', 'Rejected') NOT NULL DEFAULT 'Pending',
          review_note VARCHAR(500) NULL,
          created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
          reviewed_at DATETIME NULL,
          INDEX idx_mpp_payer (payer_user_id),
          INDEX idx_mpp_teacher (payee_teacher_id),
          INDEX idx_mpp_status (status)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    await db.Database.ExecuteSqlRawAsync(@"
        INSERT IGNORE INTO platform_settings (setting_key, setting_value) VALUES
          ('admin_payment_qr_url', ''),
          ('admin_payment_upi_id', ''),
          ('admin_payment_phone', ''),
          ('admin_payment_message', 'Payment karne ke baad apna screenshot aur UPI details submit karein. Verification ke baad kuchh hi samay mein aapka access approve ho jayega.');");

    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE course_batches
          ADD COLUMN IF NOT EXISTS category_name VARCHAR(100) NULL,
          ADD COLUMN IF NOT EXISTS sub_category_name VARCHAR(100) NULL,
          ADD COLUMN IF NOT EXISTS taxonomy_path VARCHAR(255) NULL,
          ADD COLUMN IF NOT EXISTS thumbnail_url VARCHAR(500) NULL,
          ADD COLUMN IF NOT EXISTS is_premium BOOLEAN NOT NULL DEFAULT FALSE,
          ADD COLUMN IF NOT EXISTS target_audience VARCHAR(20) NOT NULL DEFAULT 'student',
          ADD COLUMN IF NOT EXISTS commission_percent DECIMAL(5,2) NULL,
          ADD COLUMN IF NOT EXISTS promoted_from_teacher_id BIGINT UNSIGNED NULL,
          ADD COLUMN IF NOT EXISTS promotion_status VARCHAR(20) NOT NULL DEFAULT 'none',
          ADD COLUMN IF NOT EXISTS is_private_home_tuition BOOLEAN NOT NULL DEFAULT FALSE,
          ADD COLUMN IF NOT EXISTS assigned_student_ids_csv VARCHAR(500) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE study_materials
          ADD COLUMN IF NOT EXISTS is_private_home_tuition BOOLEAN NOT NULL DEFAULT FALSE,
          ADD COLUMN IF NOT EXISTS assigned_student_ids_csv VARCHAR(500) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE weekly_mock_tests
          ADD COLUMN IF NOT EXISTS category_name VARCHAR(100) NULL,
          ADD COLUMN IF NOT EXISTS sub_category_name VARCHAR(100) NULL,
          ADD COLUMN IF NOT EXISTS taxonomy_path VARCHAR(255) NULL,
          ADD COLUMN IF NOT EXISTS thumbnail_url VARCHAR(500) NULL,
          ADD COLUMN IF NOT EXISTS test_series_id BIGINT UNSIGNED NULL,
          ADD COLUMN IF NOT EXISTS folder_id BIGINT UNSIGNED NULL,
          ADD COLUMN IF NOT EXISTS validity_days INT NOT NULL DEFAULT 180,
          ADD COLUMN IF NOT EXISTS language_label VARCHAR(80) NOT NULL DEFAULT 'Bilingual (EN/HI)',
          ADD COLUMN IF NOT EXISTS is_free_preview BOOLEAN NOT NULL DEFAULT FALSE,
          ADD COLUMN IF NOT EXISTS is_private_home_tuition BOOLEAN NOT NULL DEFAULT FALSE,
          ADD COLUMN IF NOT EXISTS assigned_student_ids_csv VARCHAR(500) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        CREATE TABLE IF NOT EXISTS test_series_folders (
          id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
          test_series_id BIGINT UNSIGNED NOT NULL,
          folder_name VARCHAR(200) NOT NULL,
          description VARCHAR(500) NULL,
          sort_order INT NOT NULL DEFAULT 0,
          thumbnail_url VARCHAR(500) NULL,
          is_deleted TINYINT(1) NOT NULL DEFAULT 0,
          deleted_at DATETIME NULL,
          deleted_by_role VARCHAR(20) NULL,
          created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
          INDEX idx_tsf_series (test_series_id)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    await db.Database.ExecuteSqlRawAsync(@"
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'School Classes', 'Class 6', 'Maths,Science,English,Social Science,Hindi', 1, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'Class 6');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'School Classes', 'Class 7', 'Maths,Science,English,Social Science,Hindi', 2, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'Class 7');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'School Classes', 'Class 8', 'Maths,Science,English,Social Science,Hindi', 3, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'Class 8');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'School Classes', 'Class 9', 'Maths,Science,English,Social Science,Hindi', 4, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'Class 9');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'School Classes', 'Class 10', 'Maths,Science,English,Social Science,Hindi', 5, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'Class 10');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'School Classes', 'Class 11', 'Physics,Chemistry,Maths,Biology,Accountancy,Business Studies,Economics,English', 6, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'Class 11');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'School Classes', 'Class 12', 'Physics,Chemistry,Maths,Biology,Accountancy,Business Studies,Economics,English', 7, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'Class 12');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'JEE', 'JEE Main', 'Physics,Chemistry,Mathematics', 8, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'JEE Main');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'JEE', 'JEE Advanced', 'Physics,Chemistry,Mathematics', 9, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'JEE Advanced');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'NEET', 'NEET', 'Physics,Chemistry,Biology', 10, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'NEET');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'UPSC', 'UPSC', 'GS Prelims,CSAT,Current Affairs,Mains Essay', 11, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'UPSC');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'One Day Exams', 'SSC CGL', 'Maths,Reasoning,English,GK/GS', 12, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'SSC CGL');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'One Day Exams', 'SSC CHSL', 'Maths,Reasoning,English,GK/GS', 13, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'SSC CHSL');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'One Day Exams', 'SSC MTS', 'Maths,Reasoning,English,GK/GS', 14, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'SSC MTS');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'One Day Exams', 'UP Police', 'Hindi,Maths,Reasoning,GK/UP Special', 15, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'UP Police');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'One Day Exams', 'Delhi Police', 'Maths,Reasoning,Computer,GK/GS', 16, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'Delhi Police');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'One Day Exams', 'Railway NTPC', 'Maths,Reasoning,General Science,GA', 17, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'Railway NTPC');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'One Day Exams', 'Banking', 'Quant,Reasoning,English,Banking Awareness', 18, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'Banking');
        INSERT INTO catalog_categories (parent_name, sub_name, subjects_csv, sort_order, is_active)
        SELECT 'One Day Exams', 'UPSSSC PET', 'Maths,Hindi,Reasoning,GK/GS,DI', 19, TRUE WHERE NOT EXISTS (SELECT 1 FROM catalog_categories WHERE sub_name = 'UPSSSC PET');");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE weekly_mock_tests
          ADD COLUMN IF NOT EXISTS is_premium BOOLEAN NOT NULL DEFAULT FALSE,
          ADD COLUMN IF NOT EXISTS target_audience VARCHAR(20) NOT NULL DEFAULT 'student',
          ADD COLUMN IF NOT EXISTS commission_percent DECIMAL(5,2) NULL,
          ADD COLUMN IF NOT EXISTS promoted_from_teacher_id BIGINT UNSIGNED NULL,
          ADD COLUMN IF NOT EXISTS promotion_status VARCHAR(20) NOT NULL DEFAULT 'none';");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE batch_subject_folders
          ADD COLUMN IF NOT EXISTS parent_folder_id BIGINT UNSIGNED NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE batch_playlist_items
          ADD COLUMN IF NOT EXISTS mock_test_id BIGINT UNSIGNED NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE teacher_payouts
          ADD COLUMN IF NOT EXISTS payment_proof_id BIGINT UNSIGNED NULL,
          ADD COLUMN IF NOT EXISTS gross_amount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
          ADD COLUMN IF NOT EXISTS commission_amount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
          ADD COLUMN IF NOT EXISTS item_title VARCHAR(250) NULL;");

    await db.Database.ExecuteSqlRawAsync(@"
        CREATE TABLE IF NOT EXISTS ai_studio_subscriptions (
          id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
          teacher_user_id BIGINT UNSIGNED NOT NULL UNIQUE,
          is_enabled BOOLEAN NOT NULL DEFAULT FALSE,
          plan_name VARCHAR(60) NOT NULL DEFAULT 'Free Trial',
          total_quota INT NOT NULL DEFAULT 0,
          used_quota INT NOT NULL DEFAULT 0,
          max_items_per_job INT NOT NULL DEFAULT 30,
          expires_at DATETIME NULL,
          can_export_pdf BOOLEAN NOT NULL DEFAULT TRUE,
          can_export_images BOOLEAN NOT NULL DEFAULT TRUE,
          can_publish_app BOOLEAN NOT NULL DEFAULT TRUE,
          updated_by_admin_id BIGINT UNSIGNED NULL,
          updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
          INDEX idx_ai_sub_enabled (is_enabled)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    await db.Database.ExecuteSqlRawAsync(@"
        CREATE TABLE IF NOT EXISTS ai_studio_requests (
          id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
          teacher_user_id BIGINT UNSIGNED NOT NULL,
          requested_plan VARCHAR(60) NOT NULL DEFAULT 'Starter',
          requested_quota INT NOT NULL DEFAULT 25,
          payment_utr VARCHAR(120) NULL,
          amount_paid DECIMAL(10,2) NOT NULL DEFAULT 0.00,
          note VARCHAR(500) NULL,
          status VARCHAR(30) NOT NULL DEFAULT 'Pending',
          admin_note VARCHAR(500) NULL,
          created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
          resolved_at DATETIME NULL,
          INDEX idx_ai_req_teacher (teacher_user_id),
          INDEX idx_ai_req_status (status)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE ai_studio_requests
          ADD COLUMN IF NOT EXISTS screenshot_url VARCHAR(500) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE batch_subject_folders
          ADD COLUMN IF NOT EXISTS thumbnail_url VARCHAR(500) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE batch_playlist_items
          ADD COLUMN IF NOT EXISTS thumbnail_url VARCHAR(500) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        CREATE TABLE IF NOT EXISTS ai_studio_plans (
          id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
          name VARCHAR(100) NOT NULL,
          price_inr DECIMAL(10,2) NOT NULL DEFAULT 0.00,
          credits INT NOT NULL DEFAULT 25,
          validity_days INT NOT NULL DEFAULT 30,
          is_free_trial BOOLEAN NOT NULL DEFAULT FALSE,
          is_active BOOLEAN NOT NULL DEFAULT TRUE,
          sort_order INT NOT NULL DEFAULT 0,
          updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    await db.Database.ExecuteSqlRawAsync(@"
        INSERT INTO ai_studio_plans (name, price_inr, credits, validity_days, is_free_trial, is_active, sort_order)
        SELECT 'Free Trial', 0.00, 5, 7, TRUE, TRUE, 1
        WHERE NOT EXISTS (SELECT 1 FROM ai_studio_plans);
        INSERT INTO ai_studio_plans (name, price_inr, credits, validity_days, is_free_trial, is_active, sort_order)
        SELECT 'Starter', 199.00, 25, 30, FALSE, TRUE, 2
        WHERE NOT EXISTS (SELECT 1 FROM ai_studio_plans WHERE name = 'Starter');
        INSERT INTO ai_studio_plans (name, price_inr, credits, validity_days, is_free_trial, is_active, sort_order)
        SELECT 'Pro', 499.00, 75, 30, FALSE, TRUE, 3
        WHERE NOT EXISTS (SELECT 1 FROM ai_studio_plans WHERE name = 'Pro');");
    await db.Database.ExecuteSqlRawAsync(@"
        CREATE TABLE IF NOT EXISTS ai_studio_documents (
          id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
          teacher_user_id BIGINT UNSIGNED NOT NULL,
          title VARCHAR(250) NOT NULL,
          doc_type VARCHAR(50) NOT NULL DEFAULT 'mcq_slide',
          language_mode VARCHAR(40) NOT NULL DEFAULT 'bilingual_hi_top',
          theme_preset VARCHAR(60) NOT NULL DEFAULT 'manthan_classic',
          config_json LONGTEXT NOT NULL,
          content_json LONGTEXT NOT NULL,
          source_type VARCHAR(30) NOT NULL DEFAULT 'prompt',
          item_count INT NOT NULL DEFAULT 0,
          created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
          updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
          INDEX idx_ai_doc_teacher (teacher_user_id),
          INDEX idx_ai_doc_type (doc_type)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    await db.Database.ExecuteSqlRawAsync(@"
        CREATE TABLE IF NOT EXISTS ai_studio_usage_logs (
          id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
          teacher_user_id BIGINT UNSIGNED NOT NULL,
          document_id BIGINT UNSIGNED NULL,
          action_type VARCHAR(40) NOT NULL DEFAULT 'generate',
          credits_used INT NOT NULL DEFAULT 1,
          created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
          INDEX idx_ai_log_teacher (teacher_user_id),
          INDEX idx_ai_log_created (created_at)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");

    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE course_batches
          ADD COLUMN IF NOT EXISTS is_deleted TINYINT(1) NOT NULL DEFAULT 0,
          ADD COLUMN IF NOT EXISTS deleted_at DATETIME NULL,
          ADD COLUMN IF NOT EXISTS deleted_by_role VARCHAR(20) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE batch_subject_folders
          ADD COLUMN IF NOT EXISTS is_deleted TINYINT(1) NOT NULL DEFAULT 0,
          ADD COLUMN IF NOT EXISTS deleted_at DATETIME NULL,
          ADD COLUMN IF NOT EXISTS deleted_by_role VARCHAR(20) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE batch_playlist_items
          ADD COLUMN IF NOT EXISTS is_deleted TINYINT(1) NOT NULL DEFAULT 0,
          ADD COLUMN IF NOT EXISTS deleted_at DATETIME NULL,
          ADD COLUMN IF NOT EXISTS deleted_by_role VARCHAR(20) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE study_materials
          ADD COLUMN IF NOT EXISTS is_deleted TINYINT(1) NOT NULL DEFAULT 0,
          ADD COLUMN IF NOT EXISTS deleted_at DATETIME NULL,
          ADD COLUMN IF NOT EXISTS deleted_by_role VARCHAR(20) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE weekly_mock_tests
          ADD COLUMN IF NOT EXISTS is_deleted TINYINT(1) NOT NULL DEFAULT 0,
          ADD COLUMN IF NOT EXISTS deleted_at DATETIME NULL,
          ADD COLUMN IF NOT EXISTS deleted_by_role VARCHAR(20) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        CREATE TABLE IF NOT EXISTS admin_message_templates (
          id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
          template_key VARCHAR(80) NOT NULL UNIQUE,
          title VARCHAR(200) NOT NULL,
          body_template TEXT NOT NULL,
          is_active BOOLEAN NOT NULL DEFAULT TRUE,
          updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    await db.Database.ExecuteSqlRawAsync(@"
        INSERT INTO admin_message_templates (template_key, title, body_template, is_active)
        SELECT 'payment_verified_student', 'Payment Verified! 🎉', 'Namaste {student_name}, aapka ₹{amount} payment verify ho gaya hai aur ""{item_title}"" ab unlock ho chuka hai. Happy learning on TutorSetu India!', TRUE
        WHERE NOT EXISTS (SELECT 1 FROM admin_message_templates WHERE template_key = 'payment_verified_student');
        INSERT INTO admin_message_templates (template_key, title, body_template, is_active)
        SELECT 'payment_received_student', 'Payment Proof Received', 'Namaste {student_name}, ""{item_title}"" (₹{amount}) ke liye aapka payment screenshot & UTR receive ho gaya hai. Admin verification ke baad turant access chalu ho jayega.', TRUE
        WHERE NOT EXISTS (SELECT 1 FROM admin_message_templates WHERE template_key = 'payment_received_student');
        INSERT INTO admin_message_templates (template_key, title, body_template, is_active)
        SELECT 'batch_enrolled_student', 'Batch Enrolled Successfully', 'Welcome {student_name}! Aap ""{item_title}"" batch mein enroll ho chuke hain. Live classes aur notes ab App mein open kar sakte hain.', TRUE
        WHERE NOT EXISTS (SELECT 1 FROM admin_message_templates WHERE template_key = 'batch_enrolled_student');
        INSERT INTO admin_message_templates (template_key, title, body_template, is_active)
        SELECT 'ai_plan_approved_teacher', 'AI Studio Plan Activated! ⚡', 'Namaste {teacher_name}, aapka ""{item_title}"" AI Studio plan approve ho gaya hai! Ab aap notes aur mock tests generate kar sakte hain.', TRUE
        WHERE NOT EXISTS (SELECT 1 FROM admin_message_templates WHERE template_key = 'ai_plan_approved_teacher');");
    await db.Database.ExecuteSqlRawAsync(@"
        CREATE TABLE IF NOT EXISTS notifications (
          id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
          user_id BIGINT UNSIGNED NULL,
          target_role VARCHAR(20) NOT NULL DEFAULT 'all',
          title VARCHAR(200) NOT NULL,
          message TEXT NOT NULL,
          type VARCHAR(30) NOT NULL DEFAULT 'system',
          is_read BOOLEAN NOT NULL DEFAULT FALSE,
          created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
          INDEX idx_notif_user (user_id),
          INDEX idx_notif_role (target_role),
          INDEX idx_notif_created (created_at)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");

    await db.Database.ExecuteSqlRawAsync(@"
        CREATE TABLE IF NOT EXISTS catalog_taxonomy_nodes (
          id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
          parent_id BIGINT UNSIGNED NULL,
          name VARCHAR(150) NOT NULL,
          slug_path VARCHAR(500) NOT NULL DEFAULT '',
          full_path VARCHAR(500) NOT NULL DEFAULT '',
          scope VARCHAR(20) NOT NULL DEFAULT 'BOTH',
          thumbnail_url VARCHAR(500) NULL,
          accent_color VARCHAR(30) NULL,
          sort_order INT NOT NULL DEFAULT 0,
          is_active TINYINT(1) NOT NULL DEFAULT 1,
          is_deleted TINYINT(1) NOT NULL DEFAULT 0,
          deleted_at DATETIME NULL,
          deleted_by_role VARCHAR(20) NULL,
          created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
          updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
          INDEX idx_ctn_parent (parent_id),
          INDEX idx_ctn_scope (scope),
          INDEX idx_ctn_sort (sort_order)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE course_batches
          ADD COLUMN IF NOT EXISTS is_free TINYINT(1) NOT NULL DEFAULT 0,
          ADD COLUMN IF NOT EXISTS original_price DECIMAL(10,2) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        ALTER TABLE weekly_mock_tests
          ADD COLUMN IF NOT EXISTS original_price DECIMAL(10,2) NULL,
          ADD COLUMN IF NOT EXISTS test_type VARCHAR(50) NULL;");
    await db.Database.ExecuteSqlRawAsync(@"
        UPDATE course_batches SET is_free = 1 WHERE monthly_fee <= 0 AND is_free = 0;");
    await CatalogTaxonomySeeder.SeedIfEmptyAsync(db);

    await db.Database.ExecuteSqlRawAsync(@"
        CREATE TABLE IF NOT EXISTS app_migrations (
          migration_key VARCHAR(120) PRIMARY KEY,
          applied_at DATETIME NOT NULL
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");

    var conn = db.Database.GetDbConnection();
    if (conn.State != System.Data.ConnectionState.Open)
        await conn.OpenAsync();
    await using var checkCmd = conn.CreateCommand();
    checkCmd.CommandText = "SELECT COUNT(*) FROM app_migrations WHERE migration_key = 'reset_content_keep_users_v1';";
    var appliedCount = Convert.ToInt32(await checkCmd.ExecuteScalarAsync());
    if (appliedCount == 0)
    {
        var tablesToReset = new[]
        {
            "session_attendance", "batch_playlist_items", "batch_subject_folders", "batch_live_sessions",
            "batch_enrollments", "course_batches", "test_attempts", "test_questions", "weekly_mock_tests",
            "study_materials", "student_doubts", "doubt_tickets", "homework_assignments",
            "monthly_progress_reports", "ai_study_plans", "student_streaks", "demo_bookings",
            "tutor_matches", "tuition_connections", "tuition_requirements", "student_subscriptions",
            "manual_payment_proofs", "payments_transactions", "teacher_payouts", "content_comments",
            "reviews_ratings", "chat_messages", "in_app_downloads", "starred_teachers",
            "complaints_disputes", "replacement_requests", "referrals", "user_blocks", "audit_logs"
        };

        await db.Database.ExecuteSqlRawAsync("SET FOREIGN_KEY_CHECKS = 0;");
        try
        {
            foreach (var table in tablesToReset)
            {
                try
                {
                    await using var delCmd = conn.CreateCommand();
                    delCmd.CommandText = "DELETE FROM `" + table + "`;";
                    await delCmd.ExecuteNonQueryAsync();
                }
                catch (Exception tblEx)
                {
                    app.Logger.LogWarning(tblEx, "Skipped resetting table {TableName} (may not exist yet).", table);
                }
            }
        }
        finally
        {
            await db.Database.ExecuteSqlRawAsync("SET FOREIGN_KEY_CHECKS = 1;");
        }

        await db.Database.ExecuteSqlRawAsync(
            "INSERT INTO app_migrations (migration_key, applied_at) VALUES ('reset_content_keep_users_v1', UTC_TIMESTAMP());");
        app.Logger.LogInformation("Applied one-time content reset migration: reset_content_keep_users_v1");
    }

    // Multi-role per email/mobile composite index migration (idempotent)
    try
    {
        var idxConn = db.Database.GetDbConnection();
        if (idxConn.State != System.Data.ConnectionState.Open)
            await idxConn.OpenAsync();

        var dropList = new List<string>();
        await using (var idxCmd = idxConn.CreateCommand())
        {
            idxCmd.CommandText = @"
                SELECT s.INDEX_NAME
                FROM INFORMATION_SCHEMA.STATISTICS s
                WHERE s.TABLE_SCHEMA = DATABASE()
                  AND s.TABLE_NAME = 'users'
                  AND s.NON_UNIQUE = 0
                  AND s.INDEX_NAME <> 'PRIMARY'
                GROUP BY s.INDEX_NAME
                HAVING COUNT(*) = 1 AND MAX(s.COLUMN_NAME) IN ('email', 'mobile_number');";
            await using var reader = await idxCmd.ExecuteReaderAsync();
            while (await reader.ReadAsync())
            {
                dropList.Add(reader.GetString(0));
            }
        }

        foreach (var idxName in dropList)
        {
            try
            {
                await using var dropCmd = idxConn.CreateCommand();
                dropCmd.CommandText = "ALTER TABLE `users` DROP INDEX `" + idxName + "`;";
                await dropCmd.ExecuteNonQueryAsync();
            }
            catch (Exception dropEx)
            {
                app.Logger.LogWarning(dropEx, "Could not drop single-column unique index {IndexName}", idxName);
            }
        }

        try
        {
            await db.Database.ExecuteSqlRawAsync("CREATE UNIQUE INDEX idx_users_email_role ON users (email, role);");
        }
        catch { /* Already exists */ }

        try
        {
            await db.Database.ExecuteSqlRawAsync("CREATE UNIQUE INDEX idx_users_mobile_role ON users (mobile_number, role);");
        }
        catch { /* Already exists or legacy duplicate empty mobiles */ }
    }
    catch (Exception idxEx)
    {
        app.Logger.LogWarning(idxEx, "Multi-role index migration skipped.");
    }
}
catch (Exception ex)
{
    app.Logger.LogWarning(ex, "Startup schema check skipped or already applied.");
}

var webRoot = app.Environment.WebRootPath ?? Path.Combine(Directory.GetCurrentDirectory(), "wwwroot");
Directory.CreateDirectory(Path.Combine(webRoot, "uploads"));

app.UseSwagger();
app.UseSwaggerUI();

app.UseCors("TutorSetuCors");

app.UseStaticFiles(new StaticFileOptions
{
    OnPrepareResponse = ctx =>
    {
        ctx.Context.Response.Headers["Access-Control-Allow-Origin"] = "*";
        ctx.Context.Response.Headers["Access-Control-Allow-Methods"] = "GET, HEAD, OPTIONS";
        ctx.Context.Response.Headers["Cross-Origin-Resource-Policy"] = "cross-origin";
    }
});

// Production Security Headers & Auth Rate Limiting
var authRateLimiter = new ConcurrentDictionary<string, (int Count, DateTime WindowStart)>();
app.Use(async (ctx, next) =>
{
    ctx.Response.Headers["X-Content-Type-Options"] = "nosniff";
    ctx.Response.Headers["X-Frame-Options"] = "SAMEORIGIN";
    ctx.Response.Headers["Referrer-Policy"] = "strict-origin-when-cross-origin";
    ctx.Response.Headers["X-XSS-Protection"] = "1; mode=block";

    if (ctx.Request.Path.StartsWithSegments("/api/auth"))
    {
        var ip = ctx.Connection.RemoteIpAddress?.ToString() ?? "unknown";
        var now = DateTime.UtcNow;
        var entry = authRateLimiter.AddOrUpdate(
            ip,
            _ => (1, now),
            (_, existing) => (now - existing.WindowStart).TotalMinutes >= 1 ? (1, now) : (existing.Count + 1, existing.WindowStart)
        );
        if (entry.Count > 25)
        {
            ctx.Response.StatusCode = StatusCodes.Status429TooManyRequests;
            await ctx.Response.WriteAsJsonAsync(new { message = "Too many authentication requests. Please wait 1 minute." });
            return;
        }
    }
    await next();
});

app.UseCors("TutorSetuCors");
app.UseAuthentication();
app.UseAuthorization();
app.MapControllers();

app.Run();
