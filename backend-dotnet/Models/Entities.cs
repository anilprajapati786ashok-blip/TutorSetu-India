using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;

namespace TutorSetu.API.Models;

[Table("users")]
public class User
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("full_name")] public string FullName { get; set; } = string.Empty;
    [Column("mobile_number")] public string MobileNumber { get; set; } = string.Empty;
    [Column("email")] public string? Email { get; set; }
    [Column("role")] public string Role { get; set; } = "Student";
    [Column("city")] public string? City { get; set; }
    [Column("locality")] public string? Locality { get; set; }
    [Column("state")] public string? State { get; set; }
    [Column("pincode")] public string? Pincode { get; set; }
    [Column("password_hash")] public string? PasswordHash { get; set; }
    [Column("profile_photo_url")] public string? ProfilePhotoUrl { get; set; }
    [Column("is_mobile_verified")] public bool IsMobileVerified { get; set; }
    [Column("is_email_verified")] public bool IsEmailVerified { get; set; }
    [Column("email_verified_at")] public DateTime? EmailVerifiedAt { get; set; }
    [Column("is_active")] public bool IsActive { get; set; } = true;
    [Column("is_suspended")] public bool IsSuspended { get; set; }
    [Column("suspension_reason")] public string? SuspensionReason { get; set; }
    [Column("referral_code")] public string? ReferralCode { get; set; }
    [Column("referred_by_user_id")] public ulong? ReferredByUserId { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("otp_verifications")]
public class OtpVerification
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("mobile_number")] public string MobileNumber { get; set; } = string.Empty;
    [Column("email")] public string? Email { get; set; }
    [Column("purpose")] public string Purpose { get; set; } = "Signup";
    [Column("role")] public string? Role { get; set; }
    [Column("verification_id")] public string? VerificationId { get; set; }
    [Column("otp_code")] public string OtpCode { get; set; } = string.Empty;
    [Column("expires_at")] public DateTime ExpiresAt { get; set; }
    [Column("is_used")] public bool IsUsed { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("student_profiles")]
public class StudentProfile
{
    [Key][Column("user_id")] public ulong UserId { get; set; }
    [Column("class_grade")] public string ClassGrade { get; set; } = "Class 10";
    [Column("board")] public string? Board { get; set; }
    [Column("school_name")] public string? SchoolName { get; set; }
    [Column("is_minor")] public bool IsMinor { get; set; } = true;
    [Column("parent_name")] public string? ParentName { get; set; }
    [Column("parent_mobile")] public string? ParentMobile { get; set; }
    [Column("parent_consent_given")] public bool ParentConsentGiven { get; set; }
    [Column("subscription_tier")] public string SubscriptionTier { get; set; } = "Free";
    [Column("wallet_balance")] public decimal WalletBalance { get; set; }
}

[Table("teacher_profiles")]
public class TeacherProfile
{
    [Key][Column("user_id")] public ulong UserId { get; set; }
    [Column("profile_photo_url")] public string? ProfilePhotoUrl { get; set; }
    [Column("qualification")] public string Qualification { get; set; } = string.Empty;
    [Column("experience_years")] public decimal ExperienceYears { get; set; }
    [Column("subjects_csv")] public string SubjectsCsv { get; set; } = string.Empty;
    [Column("classes_csv")] public string ClassesCsv { get; set; } = string.Empty;
    [Column("languages_csv")] public string LanguagesCsv { get; set; } = "Hindi,English";
    [Column("teaching_mode")] public string TeachingMode { get; set; } = "Both";
    [Column("monthly_fee")] public decimal MonthlyFee { get; set; }
    [Column("per_session_fee")] public decimal PerSessionFee { get; set; }
    [Column("travel_radius_km")] public int TravelRadiusKm { get; set; } = 5;
    [Column("bio")] public string? Bio { get; set; }
    [Column("demo_available")] public bool DemoAvailable { get; set; } = true;
    [Column("verification_status")] public string VerificationStatus { get; set; } = "Draft";
    [Column("is_id_verified")] public bool IsIdVerified { get; set; }
    [Column("is_qualification_verified")] public bool IsQualificationVerified { get; set; }
    [Column("is_background_verified")] public bool IsBackgroundVerified { get; set; }
    [Column("is_paused_for_leads")] public bool IsPausedForLeads { get; set; }
    [Column("subscription_tier")] public string SubscriptionTier { get; set; } = "Free";
    [Column("rating_avg")] public decimal RatingAvg { get; set; }
    [Column("total_reviews")] public int TotalReviews { get; set; }
    [Column("wallet_balance")] public decimal WalletBalance { get; set; }
    [Column("free_chat_message_limit")] public int FreeChatMessageLimit { get; set; } = 5;
    [Column("offline_batch_address")] public string? OfflineBatchAddress { get; set; }
    [Column("demo_is_free")] public bool DemoIsFree { get; set; } = true;
    [Column("demo_fee")] public decimal DemoFee { get; set; }
    [Column("payment_qr_url")] public string? PaymentQrUrl { get; set; }
    [Column("payment_upi_id")] public string PaymentUpiId { get; set; } = string.Empty;
    [Column("payment_phone")] public string PaymentPhone { get; set; } = string.Empty;
    [Column("payment_approval_message")] public string PaymentApprovalMessage { get; set; } = string.Empty;
    [Column("udhar_khata_balance")] public decimal UdharKhataBalance { get; set; }
    [Column("udhar_khata_limit")] public decimal UdharKhataLimit { get; set; } = 2000.00m;
    [Column("resume_url")] public string? ResumeUrl { get; set; }
}

[Table("teacher_documents")]
public class TeacherDocument
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("document_type")] public string DocumentType { get; set; } = "GovernmentID";
    [Column("file_url")] public string FileUrl { get; set; } = string.Empty;
    [Column("review_status")] public string ReviewStatus { get; set; } = "Pending";
    [Column("rejection_reason")] public string? RejectionReason { get; set; }
    [Column("reviewed_by_admin_id")] public ulong? ReviewedByAdminId { get; set; }
    [Column("reviewed_at")] public DateTime? ReviewedAt { get; set; }
    [Column("uploaded_at")] public DateTime UploadedAt { get; set; } = DateTime.UtcNow;
}

[Table("teacher_availability_slots")]
public class TeacherAvailabilitySlot
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("day_of_week")] public string DayOfWeek { get; set; } = "Mon";
    [Column("time_slot_label")] public string TimeSlotLabel { get; set; } = string.Empty;
    [Column("is_available")] public bool IsAvailable { get; set; } = true;
}

[Table("tuition_requirements")]
public class TuitionRequirement
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("subject")] public string Subject { get; set; } = string.Empty;
    [Column("class_grade")] public string ClassGrade { get; set; } = string.Empty;
    [Column("teaching_mode")] public string TeachingMode { get; set; } = "Both";
    [Column("city")] public string City { get; set; } = string.Empty;
    [Column("locality")] public string Locality { get; set; } = string.Empty;
    [Column("budget_min")] public decimal BudgetMin { get; set; }
    [Column("budget_max")] public decimal BudgetMax { get; set; }
    [Column("preferred_timing")] public string PreferredTiming { get; set; } = string.Empty;
    [Column("notes")] public string? Notes { get; set; }
    [Column("status")] public string Status { get; set; } = "Open";
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("tutor_matches")]
public class TutorMatch
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("requirement_id")] public ulong RequirementId { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("total_score")] public decimal TotalScore { get; set; }
    [Column("subject_score")] public decimal SubjectScore { get; set; }
    [Column("grade_score")] public decimal GradeScore { get; set; }
    [Column("location_score")] public decimal LocationScore { get; set; }
    [Column("timing_score")] public decimal TimingScore { get; set; }
    [Column("budget_score")] public decimal BudgetScore { get; set; }
    [Column("rating_score")] public decimal RatingScore { get; set; }
    [Column("algorithm_version")] public string AlgorithmVersion { get; set; } = "v1.0";
    [Column("lead_status")] public string LeadStatus { get; set; } = "Suggested";
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("demo_bookings")]
public class DemoBooking
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("requirement_id")] public ulong? RequirementId { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("scheduled_at")] public DateTime ScheduledAt { get; set; }
    [Column("teaching_mode")] public string TeachingMode { get; set; } = "Online";
    [Column("status")] public string Status { get; set; } = "Requested";
    [Column("meeting_link_or_area")] public string? MeetingLinkOrArea { get; set; }
    [Column("cancellation_reason")] public string? CancellationReason { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("tuition_connections")]
public class TuitionConnection
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("subject")] public string Subject { get; set; } = string.Empty;
    [Column("class_grade")] public string ClassGrade { get; set; } = string.Empty;
    [Column("agreed_monthly_fee")] public decimal AgreedMonthlyFee { get; set; }
    [Column("commission_pct")] public decimal CommissionPct { get; set; } = 10.0m;
    [Column("teaching_mode")] public string TeachingMode { get; set; } = "Online";
    [Column("schedule_summary")] public string ScheduleSummary { get; set; } = string.Empty;
    [Column("start_date")] public DateTime StartDate { get; set; } = DateTime.UtcNow.Date;
    [Column("replacement_guarantee_until")] public DateTime? ReplacementGuaranteeUntil { get; set; }
    [Column("status")] public string Status { get; set; } = "Active";
}

[Table("course_batches")]
public class CourseBatch
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("title")] public string Title { get; set; } = string.Empty;
    [Column("subject")] public string Subject { get; set; } = string.Empty;
    [Column("class_grade")] public string ClassGrade { get; set; } = string.Empty;
    [Column("description")] public string? Description { get; set; }
    [Column("monthly_fee")] public decimal MonthlyFee { get; set; }
    [Column("original_price")] public decimal? OriginalPrice { get; set; }
    [Column("is_free")] public bool IsFree { get; set; }
    [Column("schedule_text")] public string ScheduleText { get; set; } = string.Empty;
    [Column("max_students")] public int MaxStudents { get; set; } = 30;
    [Column("is_active")] public bool IsActive { get; set; } = true;
    [Column("thumbnail_url")] public string? ThumbnailUrl { get; set; }
    [Column("category_name")] public string? CategoryName { get; set; }
    [Column("sub_category_name")] public string? SubCategoryName { get; set; }
    [Column("taxonomy_path")] public string? TaxonomyPath { get; set; }
    [Column("is_premium")] public bool IsPremium { get; set; }
    [Column("target_audience")] public string TargetAudience { get; set; } = "student";
    [Column("commission_percent")] public decimal? CommissionPercent { get; set; }
    [Column("promoted_from_teacher_id")] public ulong? PromotedFromTeacherId { get; set; }
    [Column("promotion_status")] public string PromotionStatus { get; set; } = "none";
    [Column("is_private_home_tuition")] public bool IsPrivateHomeTuition { get; set; }
    [Column("assigned_student_ids_csv")] public string? AssignedStudentIdsCsv { get; set; }
    [Column("is_deleted")] public bool IsDeleted { get; set; }
    [Column("deleted_at")] public DateTime? DeletedAt { get; set; }
    [Column("deleted_by_role")] public string? DeletedByRole { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("batch_enrollments")]
public class BatchEnrollment
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("batch_id")] public ulong BatchId { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("payment_status")] public string PaymentStatus { get; set; } = "Paid";
    [Column("enrolled_at")] public DateTime EnrolledAt { get; set; } = DateTime.UtcNow;
}

[Table("batch_live_sessions")]
public class BatchLiveSession
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("batch_id")] public ulong BatchId { get; set; }
    [Column("session_title")] public string SessionTitle { get; set; } = string.Empty;
    [Column("topic_summary")] public string? TopicSummary { get; set; }
    [Column("scheduled_at")] public DateTime ScheduledAt { get; set; }
    [Column("duration_minutes")] public int DurationMinutes { get; set; } = 60;
    [Column("youtube_unlisted_url")] public string YoutubeUnlistedUrl { get; set; } = string.Empty;
    [Column("youtube_video_id")] public string YoutubeVideoId { get; set; } = string.Empty;
    [Column("is_live_now")] public bool IsLiveNow { get; set; }
    [Column("notes_pdf_url")] public string? NotesPdfUrl { get; set; }
    [Column("meeting_platform")] public string MeetingPlatform { get; set; } = "InAppClassroom";
    [Column("zoom_meeting_url")] public string? ZoomMeetingUrl { get; set; }
    [Column("zoom_passcode")] public string? ZoomPasscode { get; set; }
    [Column("thumbnail_url")] public string? ThumbnailUrl { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("session_attendance")]
public class SessionAttendance
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("connection_id")] public ulong? ConnectionId { get; set; }
    [Column("batch_session_id")] public ulong? BatchSessionId { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("session_date")] public DateTime SessionDate { get; set; } = DateTime.UtcNow.Date;
    [Column("status")] public string Status { get; set; } = "Present";
    [Column("teacher_notes")] public string? TeacherNotes { get; set; }
}

[Table("homework_assignments")]
public class HomeworkAssignment
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("connection_id")] public ulong? ConnectionId { get; set; }
    [Column("batch_id")] public ulong? BatchId { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("student_id")] public ulong? StudentId { get; set; }
    [Column("title")] public string Title { get; set; } = string.Empty;
    [Column("description")] public string Description { get; set; } = string.Empty;
    [Column("due_date")] public DateTime DueDate { get; set; }
    [Column("submission_photo_url")] public string? SubmissionPhotoUrl { get; set; }
    [Column("submitted_at")] public DateTime? SubmittedAt { get; set; }
    [Column("marks_obtained")] public decimal? MarksObtained { get; set; }
    [Column("max_marks")] public decimal MaxMarks { get; set; } = 100m;
    [Column("teacher_feedback")] public string? TeacherFeedback { get; set; }
    [Column("status")] public string Status { get; set; } = "Assigned";
}

[Table("doubt_tickets")]
public class DoubtTicket
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("subject")] public string Subject { get; set; } = string.Empty;
    [Column("question_text")] public string QuestionText { get; set; } = string.Empty;
    [Column("question_photo_url")] public string? QuestionPhotoUrl { get; set; }
    [Column("teacher_reply_text")] public string? TeacherReplyText { get; set; }
    [Column("teacher_voice_or_video_url")] public string? TeacherVoiceOrVideoUrl { get; set; }
    [Column("status")] public string Status { get; set; } = "Open";
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("student_streaks")]
public class StudentStreak
{
    [Key][Column("student_id")] public ulong StudentId { get; set; }
    [Column("current_streak_days")] public int CurrentStreakDays { get; set; }
    [Column("longest_streak_days")] public int LongestStreakDays { get; set; }
    [Column("reward_points")] public int RewardPoints { get; set; }
    [Column("badges_json")] public string? BadgesJson { get; set; }
    [Column("last_activity_date")] public DateTime? LastActivityDate { get; set; }
}

[Table("payments_transactions")]
public class PaymentTransaction
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("payer_user_id")] public ulong PayerUserId { get; set; }
    [Column("payee_teacher_id")] public ulong? PayeeTeacherId { get; set; }
    [Column("connection_id")] public ulong? ConnectionId { get; set; }
    [Column("batch_id")] public ulong? BatchId { get; set; }
    [Column("payment_type")] public string PaymentType { get; set; } = "TuitionFee";
    [Column("gross_amount")] public decimal GrossAmount { get; set; }
    [Column("platform_commission")] public decimal PlatformCommission { get; set; }
    [Column("net_teacher_amount")] public decimal NetTeacherAmount { get; set; }
    [Column("gateway_reference")] public string GatewayReference { get; set; } = string.Empty;
    [Column("status")] public string Status { get; set; } = "Paid";
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("teacher_payouts")]
public class TeacherPayout
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("amount")] public decimal Amount { get; set; }
    [Column("status")] public string Status { get; set; } = "Requested";
    [Column("settlement_reference")] public string? SettlementReference { get; set; }
    [Column("processed_by_admin_id")] public ulong? ProcessedByAdminId { get; set; }
    [Column("payment_proof_id")] public ulong? PaymentProofId { get; set; }
    [Column("gross_amount")] public decimal GrossAmount { get; set; }
    [Column("commission_amount")] public decimal CommissionAmount { get; set; }
    [Column("item_title")] public string? ItemTitle { get; set; }
    [Column("requested_at")] public DateTime RequestedAt { get; set; } = DateTime.UtcNow;
    [Column("processed_at")] public DateTime? ProcessedAt { get; set; }
}

[Table("complaints_disputes")]
public class ComplaintDispute
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("reporter_user_id")] public ulong ReporterUserId { get; set; }
    [Column("against_user_id")] public ulong AgainstUserId { get; set; }
    [Column("category")] public string Category { get; set; } = "Quality";
    [Column("description")] public string Description { get; set; } = string.Empty;
    [Column("status")] public string Status { get; set; } = "Open";
    [Column("resolution_notes")] public string? ResolutionNotes { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("audit_logs")]
public class AuditLog
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("actor_admin_id")] public ulong ActorAdminId { get; set; }
    [Column("action_type")] public string ActionType { get; set; } = string.Empty;
    [Column("target_entity")] public string TargetEntity { get; set; } = string.Empty;
    [Column("target_id")] public ulong TargetId { get; set; }
    [Column("details_json")] public string? DetailsJson { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("reviews_ratings")]
public class ReviewRating
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("connection_id")] public ulong ConnectionId { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("rating")] public int Rating { get; set; } = 5;
    [Column("review_text")] public string? ReviewText { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("referrals")]
public class Referral
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("referrer_user_id")] public ulong ReferrerUserId { get; set; }
    [Column("referred_user_id")] public ulong ReferredUserId { get; set; }
    [Column("reward_amount")] public decimal RewardAmount { get; set; } = 50.00m;
    [Column("status")] public string Status { get; set; } = "Pending";
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("weekly_mock_tests")]
public class WeeklyMockTest
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("title")] public string Title { get; set; } = string.Empty;
    [Column("subject")] public string Subject { get; set; } = string.Empty;
    [Column("class_grade")] public string ClassGrade { get; set; } = string.Empty;
    [Column("exam_category")] public string ExamCategory { get; set; } = "K12";
    [Column("duration_minutes")] public int DurationMinutes { get; set; } = 30;
    [Column("total_marks")] public decimal TotalMarks { get; set; } = 50.00m;
    [Column("is_active")] public bool IsActive { get; set; } = true;
    [Column("teacher_id")] public ulong? TeacherId { get; set; }
    [Column("category_name")] public string? CategoryName { get; set; }
    [Column("sub_category_name")] public string? SubCategoryName { get; set; }
    [Column("taxonomy_path")] public string? TaxonomyPath { get; set; }
    [Column("thumbnail_url")] public string? ThumbnailUrl { get; set; }
    [Column("test_pdf_url")] public string? TestPdfUrl { get; set; }
    [Column("test_type")] public string? TestType { get; set; } = "MOCK_TEST";
    [Column("test_series_id")] public ulong? TestSeriesId { get; set; }
    [Column("folder_id")] public ulong? FolderId { get; set; }
    [Column("validity_days")] public int ValidityDays { get; set; } = 180;
    [Column("language_label")] public string LanguageLabel { get; set; } = "Bilingual (EN/HI)";
    [Column("is_free_preview")] public bool IsFreePreview { get; set; }
    [Column("price")] public decimal Price { get; set; }
    [Column("original_price")] public decimal? OriginalPrice { get; set; }
    [Column("is_free")] public bool IsFree { get; set; } = true;
    [Column("syllabus_summary")] public string? SyllabusSummary { get; set; }
    [Column("is_premium")] public bool IsPremium { get; set; }
    [Column("target_audience")] public string TargetAudience { get; set; } = "student";
    [Column("commission_percent")] public decimal? CommissionPercent { get; set; }
    [Column("promoted_from_teacher_id")] public ulong? PromotedFromTeacherId { get; set; }
    [Column("promotion_status")] public string PromotionStatus { get; set; } = "none";
    [Column("is_private_home_tuition")] public bool IsPrivateHomeTuition { get; set; }
    [Column("assigned_student_ids_csv")] public string? AssignedStudentIdsCsv { get; set; }
    [Column("is_deleted")] public bool IsDeleted { get; set; }
    [Column("deleted_at")] public DateTime? DeletedAt { get; set; }
    [Column("deleted_by_role")] public string? DeletedByRole { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("test_questions")]
public class TestQuestion
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("test_id")] public ulong TestId { get; set; }
    [Column("question_text")] public string QuestionText { get; set; } = string.Empty;
    [Column("question_image_url")] public string? QuestionImageUrl { get; set; }
    [Column("option_a")] public string OptionA { get; set; } = string.Empty;
    [Column("option_b")] public string OptionB { get; set; } = string.Empty;
    [Column("option_c")] public string OptionC { get; set; } = string.Empty;
    [Column("option_d")] public string OptionD { get; set; } = string.Empty;
    [Column("correct_option")] public string CorrectOption { get; set; } = "A";
    [Column("explanation")] public string? Explanation { get; set; }
    [Column("marks")] public decimal Marks { get; set; } = 1.00m;
}

[Table("test_attempts")]
public class TestAttempt
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("test_id")] public ulong TestId { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("score_obtained")] public decimal ScoreObtained { get; set; }
    [Column("total_questions")] public int TotalQuestions { get; set; }
    [Column("correct_answers")] public int CorrectAnswers { get; set; }
    [Column("wrong_answers")] public int WrongAnswers { get; set; }
    [Column("answers_json")] public string? AnswersJson { get; set; }
    [Column("completed_at")] public DateTime CompletedAt { get; set; } = DateTime.UtcNow;
}

[Table("study_materials")]
public class StudyMaterial
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("title")] public string Title { get; set; } = string.Empty;
    [Column("subject")] public string Subject { get; set; } = string.Empty;
    [Column("class_grade")] public string ClassGrade { get; set; } = string.Empty;
    [Column("category")] public string Category { get; set; } = "Notes";
    [Column("exam_type")] public string ExamType { get; set; } = "CBSE";
    [Column("file_url")] public string FileUrl { get; set; } = string.Empty;
    [Column("preview_url")] public string? PreviewUrl { get; set; }
    [Column("price")] public decimal Price { get; set; }
    [Column("is_free_tier")] public bool IsFreeTier { get; set; } = true;
    [Column("downloads_count")] public int DownloadsCount { get; set; }
    [Column("teacher_id")] public ulong? TeacherId { get; set; }
    [Column("category_name")] public string? CategoryName { get; set; }
    [Column("sub_category_name")] public string? SubCategoryName { get; set; }
    [Column("thumbnail_url")] public string? ThumbnailUrl { get; set; }
    [Column("syllabus_summary")] public string? SyllabusSummary { get; set; }
    [Column("is_active")] public bool IsActive { get; set; } = true;
    [Column("is_private_home_tuition")] public bool IsPrivateHomeTuition { get; set; }
    [Column("assigned_student_ids_csv")] public string? AssignedStudentIdsCsv { get; set; }
    [Column("is_deleted")] public bool IsDeleted { get; set; }
    [Column("deleted_at")] public DateTime? DeletedAt { get; set; }
    [Column("deleted_by_role")] public string? DeletedByRole { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("monthly_progress_reports")]
public class MonthlyProgressReport
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("connection_id")] public ulong? ConnectionId { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("report_month")] public string ReportMonth { get; set; } = string.Empty;
    [Column("attendance_percentage")] public decimal AttendancePercentage { get; set; } = 100m;
    [Column("syllabus_completed_pct")] public decimal SyllabusCompletedPct { get; set; }
    [Column("weak_topics")] public string? WeakTopics { get; set; }
    [Column("strengths")] public string? Strengths { get; set; }
    [Column("teacher_remarks")] public string TeacherRemarks { get; set; } = string.Empty;
    [Column("next_month_plan")] public string? NextMonthPlan { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("ai_study_plans")]
public class AiStudyPlan
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("teacher_id")] public ulong? TeacherId { get; set; }
    [Column("title")] public string Title { get; set; } = string.Empty;
    [Column("target_exam_name")] public string TargetExamName { get; set; } = string.Empty;
    [Column("target_exam_date")] public DateTime TargetExamDate { get; set; }
    [Column("daily_study_hours")] public int DailyStudyHours { get; set; } = 4;
    [Column("schedule_json")] public string ScheduleJson { get; set; } = "{}";
    [Column("teacher_notes")] public string? TeacherNotes { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    [Column("updated_at")] public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

[Table("chat_messages")]
public class ChatMessage
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("sender_id")] public ulong SenderId { get; set; }
    [Column("receiver_id")] public ulong ReceiverId { get; set; }
    [Column("connection_id")] public ulong? ConnectionId { get; set; }
    [Column("message_text")] public string MessageText { get; set; } = string.Empty;
    [Column("attachment_url")] public string? AttachmentUrl { get; set; }
    [Column("is_read")] public bool IsRead { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("user_blocks")]
public class UserBlock
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("blocker_user_id")] public ulong BlockerUserId { get; set; }
    [Column("blocked_user_id")] public ulong BlockedUserId { get; set; }
    [Column("reason")] public string? Reason { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("promo_codes")]
public class PromoCode
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("code")] public string Code { get; set; } = string.Empty;
    [Column("discount_pct")] public decimal DiscountPct { get; set; } = 10m;
    [Column("max_discount_amount")] public decimal MaxDiscountAmount { get; set; } = 500m;
    [Column("min_order_amount")] public decimal MinOrderAmount { get; set; } = 0m;
    [Column("valid_until")] public DateTime ValidUntil { get; set; }
    [Column("is_active")] public bool IsActive { get; set; } = true;
    [Column("times_used")] public int TimesUsed { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("replacement_requests")]
public class ReplacementRequest
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("connection_id")] public ulong ConnectionId { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("reason")] public string Reason { get; set; } = string.Empty;
    [Column("requested_new_subject")] public string? RequestedNewSubject { get; set; }
    [Column("status")] public string Status { get; set; } = "Requested";
    [Column("admin_notes")] public string? AdminNotes { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("teacher_growth_resources")]
public class TeacherGrowthResource
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("title")] public string Title { get; set; } = string.Empty;
    [Column("resource_type")] public string ResourceType { get; set; } = "Webinar";
    [Column("subject")] public string? Subject { get; set; }
    [Column("description")] public string? Description { get; set; }
    [Column("scheduled_at")] public DateTime? ScheduledAt { get; set; }
    [Column("resource_url")] public string? ResourceUrl { get; set; }
    [Column("duration_minutes")] public int DurationMinutes { get; set; } = 45;
    [Column("is_free")] public bool IsFree { get; set; } = true;
    [Column("is_active")] public bool IsActive { get; set; } = true;
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("platform_settings")]
public class PlatformSetting
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("setting_key")] public string SettingKey { get; set; } = string.Empty;
    [Column("setting_value")] public string SettingValue { get; set; } = string.Empty;
    [Column("description")] public string? Description { get; set; }
    [Column("updated_at")] public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

[Table("catalog_categories")]
public class CatalogCategory
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("parent_name")] public string ParentName { get; set; } = string.Empty;
    [Column("sub_name")] public string SubName { get; set; } = string.Empty;
    [Column("subjects_csv")] public string SubjectsCsv { get; set; } = string.Empty;
    [Column("sort_order")] public int SortOrder { get; set; }
    [Column("is_active")] public bool IsActive { get; set; } = true;
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("student_premium_plans")]
public class StudentPremiumPlan
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("plan_name")] public string PlanName { get; set; } = string.Empty;
    [Column("target_role")] public string TargetRole { get; set; } = "Student";
    [Column("duration_months")] public int DurationMonths { get; set; } = 1;
    [Column("price")] public decimal Price { get; set; }
    [Column("allows_unlimited_teacher_chat")] public bool AllowsUnlimitedTeacherChat { get; set; } = true;
    [Column("features_summary")] public string? FeaturesSummary { get; set; }
    [Column("is_active")] public bool IsActive { get; set; } = true;
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("batch_subject_folders")]
public class BatchSubjectFolder
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("batch_id")] public ulong BatchId { get; set; }
    [Column("folder_name")] public string FolderName { get; set; } = string.Empty;
    [Column("description")] public string? Description { get; set; }
    [Column("sort_order")] public int SortOrder { get; set; }
    [Column("thumbnail_url")] public string? ThumbnailUrl { get; set; }
    [Column("parent_folder_id")] public ulong? ParentFolderId { get; set; }
    [Column("is_deleted")] public bool IsDeleted { get; set; }
    [Column("deleted_at")] public DateTime? DeletedAt { get; set; }
    [Column("deleted_by_role")] public string? DeletedByRole { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("batch_playlist_items")]
public class BatchPlaylistItem
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("folder_id")] public ulong FolderId { get; set; }
    [Column("title")] public string Title { get; set; } = string.Empty;
    [Column("item_type")] public string ItemType { get; set; } = "Video";
    [Column("youtube_url")] public string? YoutubeUrl { get; set; }
    [Column("file_url")] public string? FileUrl { get; set; }
    [Column("duration_minutes")] public int DurationMinutes { get; set; } = 45;
    [Column("is_free_preview")] public bool IsFreePreview { get; set; }
    [Column("thumbnail_url")] public string? ThumbnailUrl { get; set; }
    [Column("mock_test_id")] public ulong? MockTestId { get; set; }
    [Column("is_deleted")] public bool IsDeleted { get; set; }
    [Column("deleted_at")] public DateTime? DeletedAt { get; set; }
    [Column("deleted_by_role")] public string? DeletedByRole { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("student_subscriptions")]
public class StudentSubscription
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("item_type")] public string ItemType { get; set; } = "Batch";
    [Column("item_id")] public ulong ItemId { get; set; }
    [Column("teacher_id")] public ulong? TeacherId { get; set; }
    [Column("item_title")] public string? ItemTitle { get; set; }
    [Column("amount_paid")] public decimal AmountPaid { get; set; }
    [Column("payment_reference")] public string? PaymentReference { get; set; }
    [Column("subscribed_at")] public DateTime SubscribedAt { get; set; } = DateTime.UtcNow;
    [Column("expires_at")] public DateTime? ExpiresAt { get; set; }
    [Column("is_active")] public bool IsActive { get; set; } = true;
}

[Table("starred_teachers")]
public class StarredTeacher
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("in_app_downloads")]
public class InAppDownload
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("category")] public string Category { get; set; } = "Notes";
    [Column("title")] public string Title { get; set; } = string.Empty;
    [Column("file_url")] public string FileUrl { get; set; } = string.Empty;
    [Column("teacher_name")] public string? TeacherName { get; set; }
    [Column("saved_at")] public DateTime SavedAt { get; set; } = DateTime.UtcNow;
}

[Table("content_comments")]
public class ContentComment
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("user_id")] public ulong UserId { get; set; }
    [Column("user_name")] public string UserName { get; set; } = string.Empty;
    [Column("item_type")] public string ItemType { get; set; } = "Batch";
    [Column("item_id")] public ulong ItemId { get; set; }
    [Column("comment_text")] public string CommentText { get; set; } = string.Empty;
    [Column("teacher_reply")] public string? TeacherReply { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("manual_payment_proofs")]
public class ManualPaymentProof
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("payer_user_id")] public ulong PayerUserId { get; set; }
    [Column("payee_type")] public string PayeeType { get; set; } = "Admin";
    [Column("payee_teacher_id")] public ulong? PayeeTeacherId { get; set; }
    [Column("item_type")] public string ItemType { get; set; } = "Batch";
    [Column("item_id")] public ulong? ItemId { get; set; }
    [Column("item_title")] public string ItemTitle { get; set; } = string.Empty;
    [Column("amount")] public decimal Amount { get; set; }
    [Column("commission_amount")] public decimal CommissionAmount { get; set; }
    [Column("screenshot_url")] public string ScreenshotUrl { get; set; } = string.Empty;
    [Column("payer_upi_id")] public string PayerUpiId { get; set; } = string.Empty;
    [Column("payer_phone")] public string PayerPhone { get; set; } = string.Empty;
    [Column("transaction_ref")] public string? TransactionRef { get; set; }
    [Column("status")] public string Status { get; set; } = "Pending";
    [Column("review_note")] public string? ReviewNote { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    [Column("reviewed_at")] public DateTime? ReviewedAt { get; set; }
}

[Table("student_doubts")]
public class StudentDoubt
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("student_id")] public ulong StudentId { get; set; }
    [Column("teacher_id")] public ulong TeacherId { get; set; }
    [Column("batch_id")] public ulong? BatchId { get; set; }
    [Column("live_session_id")] public ulong? LiveSessionId { get; set; }
    [Column("question_text")] public string QuestionText { get; set; } = string.Empty;
    [Column("photo_url")] public string? PhotoUrl { get; set; }
    [Column("teacher_reply")] public string? TeacherReply { get; set; }
    [Column("reply_photo_url")] public string? ReplyPhotoUrl { get; set; }
    [Column("status")] public string Status { get; set; } = "Open";
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("ai_studio_subscriptions")]
public class AiStudioSubscription
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("teacher_user_id")] public ulong TeacherUserId { get; set; }
    [Column("is_enabled")] public bool IsEnabled { get; set; }
    [Column("plan_name")] public string PlanName { get; set; } = "Free Trial";
    [Column("total_quota")] public int TotalQuota { get; set; }
    [Column("used_quota")] public int UsedQuota { get; set; }
    [Column("max_items_per_job")] public int MaxItemsPerJob { get; set; } = 150;
    [Column("expires_at")] public DateTime? ExpiresAt { get; set; }
    [Column("can_export_pdf")] public bool CanExportPdf { get; set; } = true;
    [Column("can_export_images")] public bool CanExportImages { get; set; } = true;
    [Column("can_publish_app")] public bool CanPublishApp { get; set; } = true;
    [Column("updated_by_admin_id")] public ulong? UpdatedByAdminId { get; set; }
    [Column("updated_at")] public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

[Table("ai_studio_plans")]
public class AiStudioPlan
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("name")] public string Name { get; set; } = string.Empty;
    [Column("price_inr")] public decimal PriceInr { get; set; }
    [Column("credits")] public int Credits { get; set; } = 25;
    [Column("validity_days")] public int ValidityDays { get; set; } = 30;
    [Column("is_free_trial")] public bool IsFreeTrial { get; set; }
    [Column("is_active")] public bool IsActive { get; set; } = true;
    [Column("sort_order")] public int SortOrder { get; set; }
    [Column("updated_at")] public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

[Table("ai_studio_requests")]
public class AiStudioRequest
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("teacher_user_id")] public ulong TeacherUserId { get; set; }
    [Column("requested_plan")] public string RequestedPlan { get; set; } = "Starter";
    [Column("requested_quota")] public int RequestedQuota { get; set; } = 25;
    [Column("payment_utr")] public string? PaymentUtr { get; set; }
    [Column("screenshot_url")] public string? ScreenshotUrl { get; set; }
    [Column("amount_paid")] public decimal AmountPaid { get; set; }
    [Column("note")] public string? Note { get; set; }
    [Column("status")] public string Status { get; set; } = "Pending";
    [Column("admin_note")] public string? AdminNote { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    [Column("resolved_at")] public DateTime? ResolvedAt { get; set; }
}

[Table("ai_studio_documents")]
public class AiStudioDocument
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("teacher_user_id")] public ulong TeacherUserId { get; set; }
    [Column("title")] public string Title { get; set; } = string.Empty;
    [Column("doc_type")] public string DocType { get; set; } = "mcq_slide";
    [Column("language_mode")] public string LanguageMode { get; set; } = "bilingual_hi_top";
    [Column("theme_preset")] public string ThemePreset { get; set; } = "manthan_classic";
    [Column("config_json")] public string ConfigJson { get; set; } = "{}";
    [Column("content_json")] public string ContentJson { get; set; } = "{}";
    [Column("source_type")] public string SourceType { get; set; } = "prompt";
    [Column("item_count")] public int ItemCount { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    [Column("updated_at")] public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

[Table("ai_studio_usage_logs")]
public class AiStudioUsageLog
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("teacher_user_id")] public ulong TeacherUserId { get; set; }
    [Column("document_id")] public ulong? DocumentId { get; set; }
    [Column("action_type")] public string ActionType { get; set; } = "generate";
    [Column("credits_used")] public int CreditsUsed { get; set; } = 1;
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("test_series_folders")]
public class TestSeriesFolder
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("test_series_id")] public ulong TestSeriesId { get; set; }
    [Column("folder_name")] public string FolderName { get; set; } = string.Empty;
    [Column("description")] public string? Description { get; set; }
    [Column("sort_order")] public int SortOrder { get; set; }
    [Column("thumbnail_url")] public string? ThumbnailUrl { get; set; }
    [Column("is_deleted")] public bool IsDeleted { get; set; }
    [Column("deleted_at")] public DateTime? DeletedAt { get; set; }
    [Column("deleted_by_role")] public string? DeletedByRole { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

[Table("catalog_taxonomy_nodes")]
public class CatalogTaxonomyNode
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("parent_id")] public ulong? ParentId { get; set; }
    [Column("name")] public string Name { get; set; } = string.Empty;
    [Column("slug_path")] public string SlugPath { get; set; } = string.Empty;
    [Column("full_path")] public string FullPath { get; set; } = string.Empty;
    [Column("scope")] public string Scope { get; set; } = "BOTH";
    [Column("thumbnail_url")] public string? ThumbnailUrl { get; set; }
    [Column("accent_color")] public string? AccentColor { get; set; }
    [Column("sort_order")] public int SortOrder { get; set; }
    [Column("is_active")] public bool IsActive { get; set; } = true;
    [Column("is_deleted")] public bool IsDeleted { get; set; }
    [Column("deleted_at")] public DateTime? DeletedAt { get; set; }
    [Column("deleted_by_role")] public string? DeletedByRole { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    [Column("updated_at")] public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

[Table("admin_message_templates")]
public class AdminMessageTemplate
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("template_key")] public string TemplateKey { get; set; } = string.Empty;
    [Column("title")] public string Title { get; set; } = string.Empty;
    [Column("body_template")] public string BodyTemplate { get; set; } = string.Empty;
    [Column("is_active")] public bool IsActive { get; set; } = true;
    [Column("updated_at")] public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

[Table("notifications")]
public class AppNotification
{
    [Key][Column("id")] public ulong Id { get; set; }
    [Column("user_id")] public ulong? UserId { get; set; }
    [Column("target_role")] public string TargetRole { get; set; } = "all";
    [Column("title")] public string Title { get; set; } = string.Empty;
    [Column("message")] public string Message { get; set; } = string.Empty;
    [Column("type")] public string Type { get; set; } = "system";
    [Column("is_read")] public bool IsRead { get; set; }
    [Column("created_at")] public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
