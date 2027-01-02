namespace TutorSetu.API.DTOs;

public record SendOtpRequest(string MobileNumber, string? Role = "Student");
public record VerifyOtpRequest(
    string MobileNumber,
    string OtpCode,
    string? FullName,
    string? Role,
    string? City,
    string? Locality,
    string? ReferralCode,
    bool? IsMinor = null,
    string? ParentMobile = null,
    bool? ParentConsentGiven = null
);

public record SubmitRequirementRequest(
    string Subject,
    string ClassGrade,
    string TeachingMode,
    string City,
    string Locality,
    decimal BudgetMin,
    decimal BudgetMax,
    string PreferredTiming,
    string? Notes
);

public record BookDemoRequest(ulong? RequirementId, ulong TeacherId, DateTime ScheduledAt, string TeachingMode, string? MeetingLinkOrArea);

public record ConfirmTuitionRequest(ulong StudentId, ulong TeacherId, string Subject, string ClassGrade, decimal AgreedMonthlyFee, string TeachingMode, string ScheduleSummary);

public record CreateBatchRequest(
    string Title,
    string Subject,
    string ClassGrade,
    string? Description,
    decimal MonthlyFee,
    string ScheduleText,
    int MaxStudents,
    string? ThumbnailUrl = null,
    string? CategoryName = null,
    string? SubCategoryName = null,
    bool IsPrivateHomeTuition = false,
    string? AssignedStudentIdsCsv = null,
    string? TaxonomyPath = null,
    bool RequestPremium = false,
    bool IsFree = false,
    decimal? OriginalPrice = null
);

public record CreateLiveSessionRequest(
    ulong BatchId,
    string SessionTitle,
    string? TopicSummary,
    DateTime ScheduledAt,
    int DurationMinutes,
    string? YoutubeUnlistedUrl,
    string? NotesPdfUrl,
    string MeetingPlatform = "InAppClassroom",
    string? ZoomMeetingUrl = null,
    string? ZoomPasscode = null,
    bool IsLiveNow = false,
    string? ThumbnailUrl = null
);

public record SubmitDoubtRequest(ulong TeacherId, string Subject, string QuestionText, string? QuestionPhotoUrl);

public record UpdateTeacherProfileRequest(
    string Qualification,
    decimal ExperienceYears,
    string SubjectsCsv,
    string ClassesCsv,
    string LanguagesCsv,
    string TeachingMode,
    decimal MonthlyFee,
    decimal PerSessionFee,
    int TravelRadiusKm,
    string? Bio,
    bool DemoAvailable
);

public record UploadDocumentRequest(string DocumentType, string FileUrl);
public record ReviewDocumentRequest(string Decision, string? RejectionReason);
public record CreatePaymentRequest(ulong? PayeeTeacherId, ulong? ConnectionId, ulong? BatchId, string PaymentType, decimal GrossAmount, string? PromoCode);

public record SubmitTestAttemptRequest(Dictionary<string, string> Answers);
public record SubmitHomeworkRequest(string SubmissionPhotoUrl, string? Notes);
public record AssignHomeworkRequest(ulong? ConnectionId, ulong? BatchId, ulong? StudentId, string Title, string Description, DateTime DueDate, decimal MaxMarks);
public record GradeHomeworkRequest(decimal MarksObtained, string? TeacherFeedback);
public record ReplyDoubtRequest(string? TeacherReplyText, string? TeacherVoiceOrVideoUrl);
public record CreateProgressReportRequest(ulong? ConnectionId, ulong StudentId, string ReportMonth, decimal AttendancePercentage, decimal SyllabusCompletedPct, string? WeakTopics, string? Strengths, string TeacherRemarks, string? NextMonthPlan);
public record GenerateStudyPlanRequest(string Title, string TargetExamName, DateTime TargetExamDate, int DailyStudyHours, string? Notes);
public record UpdateStudyPlanRequest(string? ScheduleJson, string? TeacherNotes);
public record SendMessageRequest(ulong ReceiverId, ulong? ConnectionId, string MessageText, string? AttachmentUrl);
public record BlockUserRequest(ulong BlockedUserId, string? Reason);
public record SubmitReviewRequest(ulong ConnectionId, ulong TeacherId, int Rating, string? ReviewText);
public record CreatePromoCodeRequest(string Code, decimal DiscountPct, decimal MaxDiscountAmount, decimal MinOrderAmount, DateTime ValidUntil);
public record SaveAvailabilitySlotRequest(string DayOfWeek, string TimeSlotLabel, bool IsAvailable);
public record UpdateUserStatusRequest(bool IsSuspended, string? SuspensionReason);
public record ManualAssignRequirementRequest(ulong TeacherId);
public record RequestReplacementDto(ulong ConnectionId, string Reason, string? RequestedNewSubject);
public record ReportUserRequest(ulong ReportedUserId, string Category, string Description);
public record UpdateTeacherPhotoRequest(string ProfilePhotoUrl);
public record UpdatePlatformSettingsRequest(Dictionary<string, string> Settings);

// Student App v3 Auth, Profile, Catalog, Subscriptions, Downloads & Comments
public record RegisterStudentRequest(
    string MobileNumber,
    string FullName,
    string State,
    string City,
    string Locality,
    string Pincode,
    string Email,
    string Password,
    string? Role = "Student",
    bool IsMinor = true,
    string? ParentMobile = null,
    bool ParentConsentGiven = false
);

public record EmailLoginRequest(string Email, string Password, string? ExpectedRole = null, string? Role = null);
public record ForgotPasswordRequest(string Email, string NewPassword, string? Role = null);

public record UpdateStudentProfileRequest(
    string FullName,
    string MobileNumber,
    string State,
    string City,
    string Locality,
    string Pincode,
    string Email,
    string ClassGrade,
    string? ProfilePhotoUrl
);

public record SubscribeItemRequest(string ItemType, ulong ItemId, ulong? TeacherId, string? ItemTitle, decimal AmountPaid);
public record SaveDownloadRequest(string Category, string Title, string FileUrl, string? TeacherName);
public record PostCommentRequest(string ItemType, ulong ItemId, string CommentText);
public record UpsertCatalogCategoryRequest(string ParentName, string SubName, string SubjectsCsv, int SortOrder = 0, bool IsActive = true);
public record UpsertPremiumPlanRequest(string PlanName, int DurationMonths, decimal Price, bool AllowsUnlimitedTeacherChat, string? FeaturesSummary, bool IsActive = true, string TargetRole = "Student");
public record VerifyTeacherBadgesRequest(bool MobileVerified, bool IdVerified, bool QualificationVerified, bool BackgroundVerified);

// Brevo Email OTP & 90-Day Reverification DTOs
public record SendEmailOtpRequest(string Email, string Purpose = "Signup", string? Role = null);
public record VerifyEmailOtpRequest(string Email, string OtpCode, string Purpose = "Signup", string? Role = null);
public record ResetPasswordWithOtpRequest(string Email, string OtpCode, string NewPassword, string? Role = null);
public record ChangePasswordRequest(string? CurrentPassword, string? OtpCode, string NewPassword);
public record SendMobileOtpRequest(string MobileNumber, string? Role = "Student");
public record VerifyMobileOtpRequest(string MobileNumber, string? Otp = null, string? VerificationId = null, string? Role = "Student", string? OtpCode = null);

// Teacher App v3 DTOs
public record UpdateTeacherFullProfileRequest(
    string FullName,
    string MobileNumber,
    string Email,
    string State,
    string City,
    string Locality,
    string Pincode,
    string OfflineBatchAddress,
    string Qualification,
    decimal ExperienceYears,
    string SubjectsCsv,
    string ClassesCsv,
    string LanguagesCsv,
    string TeachingMode,
    decimal MonthlyFee,
    decimal PerSessionFee,
    int TravelRadiusKm,
    string? Bio,
    bool DemoAvailable,
    bool DemoIsFree,
    decimal DemoFee,
    int FreeChatMessageLimit,
    string? ProfilePhotoUrl,
    string? ResumeUrl = null
);

public record CreateBatchFolderRequest(string FolderName, string? Description, int SortOrder = 0, string? ThumbnailUrl = null);
public record CreatePlaylistItemRequest(string Title, string ItemType, string? YoutubeUrl, string? FileUrl, int DurationMinutes = 45, bool IsFreePreview = false, string? ThumbnailUrl = null);

public record PublishStudyMaterialRequest(
    string Title,
    string Subject,
    string ClassGrade,
    string Category,
    string? CategoryName,
    string? SubCategoryName,
    string FileUrl,
    string? ThumbnailUrl,
    decimal Price,
    bool IsFree,
    string? SyllabusSummary,
    bool IsPrivateHomeTuition = false,
    string? AssignedStudentIdsCsv = null
);

public record CreateTestSeriesFolderRequest(string FolderName, string? Description, int SortOrder = 0, string? ThumbnailUrl = null);

public record CatalogTaxonomyNodeUpsertRequest(
    ulong? ParentId,
    string Name,
    string Scope = "BOTH",
    string? ThumbnailUrl = null,
    string? AccentColor = null,
    int SortOrder = 0,
    bool IsActive = true
);

public record TaxonomyReorderItem(ulong Id, int SortOrder);
public record TaxonomyReorderRequest(List<TaxonomyReorderItem> Items);

public record CreateMockTestRequest(
    string Title,
    string Subject,
    string ClassGrade,
    string? CategoryName,
    string? SubCategoryName,
    int DurationMinutes,
    decimal TotalMarks,
    string? ThumbnailUrl,
    decimal Price,
    bool IsFree,
    string? SyllabusSummary,
    string? TestPdfUrl = null,
    bool IsPrivateHomeTuition = false,
    string? AssignedStudentIdsCsv = null,
    string? TaxonomyPath = null,
    bool RequestPremium = false,
    ulong? TestSeriesId = null,
    ulong? FolderId = null,
    int ValidityDays = 180,
    string? LanguageLabel = null,
    bool IsFreePreview = false,
    string? TestType = null
);

public record AddTestQuestionRequest(
    string QuestionText,
    string OptionA,
    string OptionB,
    string OptionC,
    string OptionD,
    string CorrectOption,
    string? Explanation,
    decimal Marks = 1.0m
);

public record ReplyCommentRequest(string ReplyText);

public record UpdatePaymentSettingsRequest(
    string? PaymentQrUrl,
    string PaymentUpiId,
    string PaymentPhone,
    string PaymentApprovalMessage
);

public record SubmitPaymentProofRequest(
    string PayeeType,
    ulong? PayeeTeacherId,
    string ItemType,
    ulong? ItemId,
    string ItemTitle,
    decimal Amount,
    string ScreenshotUrl,
    string PayerUpiId,
    string PayerPhone,
    string? TransactionRef = null
);

public record ReviewPaymentProofRequest(
    string Decision,
    string? ReviewNote = null
);

public record CreateStudentDoubtRequest(
    ulong TeacherId,
    ulong? BatchId,
    ulong? LiveSessionId,
    string QuestionText,
    string? PhotoUrl = null
);

public record ReplyStudentDoubtRequest(
    string TeacherReply,
    string? ReplyPhotoUrl = null
);

public record MarkStudentAttendanceRequest(
    ulong? BatchSessionId = null,
    ulong? ConnectionId = null,
    string Status = "Present"
);
