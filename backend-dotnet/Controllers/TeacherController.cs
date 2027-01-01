using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using TutorSetu.API.Data;
using TutorSetu.API.DTOs;
using TutorSetu.API.Models;
using TutorSetu.API.Services;

namespace TutorSetu.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public class TeacherController : ControllerBase
{
    private readonly TutorSetuDbContext _db;
    private readonly AiStudioService _ai;
    private readonly IWebHostEnvironment _env;

    public TeacherController(TutorSetuDbContext db, AiStudioService ai, IWebHostEnvironment env)
    {
        _db = db;
        _ai = ai;
        _env = env;
    }

    private ulong CurrentUserId => ulong.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : 2;

    // 1. Dashboard KPIs
    [HttpGet("dashboard")]
    public async Task<IActionResult> GetDashboard()
    {
        var tid = CurrentUserId;
        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == tid);
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == tid);

        var activeStudents = await _db.TuitionConnections.CountAsync(c => c.TeacherId == tid && c.Status == "Active");
        var pendingDemos = await _db.DemoBookings.CountAsync(d => d.TeacherId == tid && d.Status == "Requested");
        var totalGross = await _db.PaymentTransactions.Where(p => p.PayeeTeacherId == tid && p.Status == "Paid").SumAsync(p => p.GrossAmount);
        var totalNet = await _db.PaymentTransactions.Where(p => p.PayeeTeacherId == tid && p.Status == "Paid").SumAsync(p => p.NetTeacherAmount);
        var platformCommission = await _db.PaymentTransactions.Where(p => p.PayeeTeacherId == tid && p.Status == "Paid").SumAsync(p => p.PlatformCommission);
        var pendingPayouts = await _db.TeacherPayouts.Where(p => p.TeacherId == tid && p.Status == "Requested").SumAsync(p => p.Amount);
        var newLeadsCount = await _db.TutorMatches.CountAsync(m => m.TeacherId == tid && m.LeadStatus == "Suggested");

        return Ok(new
        {
            fullName = user?.FullName ?? "Tutor Partner",
            mobileNumber = user?.MobileNumber,
            email = user?.Email,
            city = user?.City,
            locality = user?.Locality,
            profilePhotoUrl = profile?.ProfilePhotoUrl ?? user?.ProfilePhotoUrl,
            photoUrl = profile?.ProfilePhotoUrl ?? user?.ProfilePhotoUrl,
            verificationStatus = profile?.VerificationStatus ?? "Draft",
            isPausedForLeads = profile?.IsPausedForLeads ?? false,
            subscriptionTier = profile?.SubscriptionTier ?? "Free",
            ratingAvg = profile?.RatingAvg ?? 0m,
            totalReviews = profile?.TotalReviews ?? 0,
            activeStudents,
            pendingDemos,
            newLeadsCount,
            totalGrossEarnings = totalGross,
            totalNetEarnings = totalNet,
            platformCommissionPaid = platformCommission,
            walletBalance = profile?.WalletBalance ?? 0m,
            pendingPayouts,
            udharKhataBalance = profile?.UdharKhataBalance ?? 0m,
            udharKhataLimit = profile?.UdharKhataLimit ?? 2000.00m,
            paymentQrUrl = profile?.PaymentQrUrl ?? "",
            paymentUpiId = profile?.PaymentUpiId ?? "",
            paymentPhone = profile?.PaymentPhone ?? "",
            paymentApprovalMessage = profile?.PaymentApprovalMessage ?? "",
            badges = new
            {
                mobileVerified = user?.IsMobileVerified ?? false,
                idVerified = profile?.IsIdVerified ?? false,
                qualificationVerified = profile?.IsQualificationVerified ?? false,
                backgroundVerified = profile?.IsBackgroundVerified ?? false
            }
        });
    }

    // 2. Profile Management
    [HttpGet("profile")]
    public async Task<IActionResult> GetProfile()
    {
        var tid = CurrentUserId;
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == tid);
        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == tid);
        return Ok(new { user, profile });
    }

    [HttpPut("profile")]
    public async Task<IActionResult> UpdateProfile([FromBody] UpdateTeacherProfileRequest dto)
    {
        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == CurrentUserId);
        if (profile == null) return NotFound();

        profile.Qualification = dto.Qualification;
        profile.ExperienceYears = dto.ExperienceYears;
        profile.SubjectsCsv = dto.SubjectsCsv;
        profile.ClassesCsv = dto.ClassesCsv;
        profile.LanguagesCsv = dto.LanguagesCsv;
        profile.TeachingMode = dto.TeachingMode;
        profile.MonthlyFee = dto.MonthlyFee;
        profile.PerSessionFee = dto.PerSessionFee;
        profile.TravelRadiusKm = dto.TravelRadiusKm;
        profile.Bio = dto.Bio;
        profile.DemoAvailable = dto.DemoAvailable;

        await _db.SaveChangesAsync();
        return Ok(new { message = "Teacher profile updated successfully." });
    }

    [HttpPost("pause-leads")]
    [HttpPost("toggle-pause-leads")]
    public async Task<IActionResult> TogglePauseLeads([FromQuery] bool? paused)
    {
        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == CurrentUserId);
        if (profile == null) return NotFound();

        profile.IsPausedForLeads = paused ?? !profile.IsPausedForLeads;
        await _db.SaveChangesAsync();
        return Ok(new { isPausedForLeads = profile.IsPausedForLeads, message = profile.IsPausedForLeads ? "Leads paused. You will not receive new student enquiries." : "Leads active! You are visible for new matching." });
    }

    // 3. Weekly Availability Slots Grid (Mon–Sun)
    [HttpGet("availability")]
    public async Task<IActionResult> GetAvailabilitySlots()
    {
        var slots = await _db.TeacherAvailabilitySlots.Where(s => s.TeacherId == CurrentUserId).ToListAsync();
        return Ok(slots);
    }

    [HttpPost("availability")]
    public async Task<IActionResult> SaveAvailabilitySlots([FromBody] List<SaveAvailabilitySlotRequest> slotsDto)
    {
        var existing = await _db.TeacherAvailabilitySlots.Where(s => s.TeacherId == CurrentUserId).ToListAsync();
        _db.TeacherAvailabilitySlots.RemoveRange(existing);

        foreach (var s in slotsDto)
        {
            _db.TeacherAvailabilitySlots.Add(new TeacherAvailabilitySlot
            {
                TeacherId = CurrentUserId,
                DayOfWeek = s.DayOfWeek,
                TimeSlotLabel = s.TimeSlotLabel,
                IsAvailable = s.IsAvailable
            });
        }

        await _db.SaveChangesAsync();
        return Ok(new { message = "Weekly availability schedule updated successfully!" });
    }

    // 4. Verification Documents (Govt ID, Qualification, Background, Photo)
    [HttpGet("documents")]
    public async Task<IActionResult> GetDocuments()
    {
        var docs = await _db.TeacherDocuments.Where(d => d.TeacherId == CurrentUserId).ToListAsync();
        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == CurrentUserId);
        return Ok(new
        {
            verificationStatus = profile?.VerificationStatus ?? "Draft",
            isIdVerified = profile?.IsIdVerified ?? false,
            isQualificationVerified = profile?.IsQualificationVerified ?? false,
            isBackgroundVerified = profile?.IsBackgroundVerified ?? false,
            documents = docs
        });
    }

    [HttpPost("documents")]
    public async Task<IActionResult> UploadDocument([FromBody] UploadDocumentRequest dto)
    {
        var doc = new TeacherDocument
        {
            TeacherId = CurrentUserId,
            DocumentType = dto.DocumentType,
            FileUrl = dto.FileUrl,
            ReviewStatus = "Pending"
        };
        _db.TeacherDocuments.Add(doc);

        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == CurrentUserId);
        if (profile != null)
        {
            if (string.Equals(dto.DocumentType, "Resume", StringComparison.OrdinalIgnoreCase))
            {
                profile.ResumeUrl = dto.FileUrl;
            }
            if (profile.VerificationStatus == "Draft" || profile.VerificationStatus == "Rejected")
            {
                profile.VerificationStatus = "Submitted";
            }
        }

        await _db.SaveChangesAsync();
        return Ok(new { message = "Document submitted for admin verification.", documentId = doc.Id });
    }

    // 5. Genuine Lead Inbox & Demo Manager
    [HttpGet("leads")]
    public async Task<IActionResult> GetLeadInbox()
    {
        var tid = CurrentUserId;
        var leads = await (
            from m in _db.TutorMatches
            join r in _db.TuitionRequirements on m.RequirementId equals r.Id
            join s in _db.Users on r.StudentId equals s.Id
            where m.TeacherId == tid
            orderby m.CreatedAt descending
            select new
            {
                matchId = m.Id,
                requirementId = r.Id,
                studentName = s.FullName,
                studentCity = s.City,
                studentLocality = s.Locality,
                r.Subject,
                r.ClassGrade,
                r.TeachingMode,
                r.BudgetMin,
                r.BudgetMax,
                r.PreferredTiming,
                r.Notes,
                m.TotalScore,
                m.SubjectScore,
                m.GradeScore,
                m.LocationScore,
                m.TimingScore,
                m.BudgetScore,
                m.RatingScore,
                m.LeadStatus,
                m.CreatedAt
            }
        ).ToListAsync();

        return Ok(leads);
    }

    [HttpPost("leads/{matchId}/respond")]
    public async Task<IActionResult> RespondToLead(ulong matchId, [FromQuery] string decision)
    {
        var match = await _db.TutorMatches.FirstOrDefaultAsync(m => m.Id == matchId && m.TeacherId == CurrentUserId);
        if (match == null) return NotFound();

        match.LeadStatus = decision == "Accept" ? "Accepted" : "Declined";
        await _db.SaveChangesAsync();
        return Ok(new { matchId, leadStatus = match.LeadStatus, message = $"Lead {match.LeadStatus.ToLower()}." });
    }

    [HttpGet("demo-bookings")]
    public async Task<IActionResult> GetDemoBookings()
    {
        var demos = await (
            from d in _db.DemoBookings
            join s in _db.Users on d.StudentId equals s.Id
            where d.TeacherId == CurrentUserId
            orderby d.ScheduledAt descending
            select new
            {
                d.Id,
                studentName = s.FullName,
                studentMobile = s.MobileNumber,
                studentCity = s.City,
                studentLocality = s.Locality,
                d.ScheduledAt,
                d.TeachingMode,
                d.Status,
                d.MeetingLinkOrArea,
                d.CancellationReason,
                d.CreatedAt
            }
        ).ToListAsync();

        return Ok(demos);
    }

    [HttpPost("demo-bookings/{id}/respond")]
    public async Task<IActionResult> RespondToDemo(ulong id, [FromQuery] string status, [FromQuery] string? meetingLink, [FromQuery] string? reason)
    {
        var demo = await _db.DemoBookings.FirstOrDefaultAsync(d => d.Id == id && d.TeacherId == CurrentUserId);
        if (demo == null) return NotFound();

        demo.Status = status; // Confirmed, Cancelled, Rescheduled, Completed
        if (!string.IsNullOrWhiteSpace(meetingLink)) demo.MeetingLinkOrArea = meetingLink;
        if (!string.IsNullOrWhiteSpace(reason)) demo.CancellationReason = reason;

        await _db.SaveChangesAsync();
        return Ok(new { message = $"Demo status updated to {status}.", demoId = demo.Id, status = demo.Status });
    }

    // 6. Active Students & Tuition Tools
    [HttpGet("students")]
    public async Task<IActionResult> GetActiveStudents()
    {
        var conns = await (
            from c in _db.TuitionConnections
            join s in _db.Users on c.StudentId equals s.Id
            where c.TeacherId == CurrentUserId
            select new
            {
                c.Id,
                studentId = s.Id,
                studentName = s.FullName,
                studentMobile = s.MobileNumber,
                studentCity = s.City,
                studentLocality = s.Locality,
                c.Subject,
                c.ClassGrade,
                c.AgreedMonthlyFee,
                c.TeachingMode,
                c.ScheduleSummary,
                c.StartDate,
                c.Status,
                c.ReplacementGuaranteeUntil
            }
        ).ToListAsync();

        return Ok(conns);
    }

    [HttpPost("attendance")]
    public async Task<IActionResult> MarkAttendance([FromQuery] ulong studentId, [FromQuery] ulong? connectionId, [FromQuery] string status, [FromQuery] string? notes)
    {
        var att = new SessionAttendance
        {
            StudentId = studentId,
            ConnectionId = connectionId,
            SessionDate = DateTime.UtcNow.Date,
            Status = status, // Present, Absent, Late
            TeacherNotes = notes
        };
        _db.SessionAttendances.Add(att);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Attendance marked.", attendanceId = att.Id });
    }

    // 7. Homework & Grading
    [HttpGet("homework")]
    public async Task<IActionResult> GetHomeworkList()
    {
        var hw = await _db.HomeworkAssignments
            .Where(h => h.TeacherId == CurrentUserId)
            .OrderByDescending(h => h.DueDate)
            .ToListAsync();
        return Ok(hw);
    }

    [HttpPost("homework")]
    public async Task<IActionResult> AssignHomework([FromBody] AssignHomeworkRequest dto)
    {
        var hw = new HomeworkAssignment
        {
            TeacherId = CurrentUserId,
            ConnectionId = dto.ConnectionId,
            BatchId = dto.BatchId,
            StudentId = dto.StudentId,
            Title = dto.Title,
            Description = dto.Description,
            DueDate = dto.DueDate,
            MaxMarks = dto.MaxMarks > 0 ? dto.MaxMarks : 100m,
            Status = "Assigned"
        };
        _db.HomeworkAssignments.Add(hw);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Homework assigned successfully.", homeworkId = hw.Id });
    }

    [HttpPost("homework/{id}/grade")]
    public async Task<IActionResult> GradeHomework(ulong id, [FromBody] GradeHomeworkRequest dto)
    {
        var hw = await _db.HomeworkAssignments.FirstOrDefaultAsync(h => h.Id == id && h.TeacherId == CurrentUserId);
        if (hw == null) return NotFound();

        hw.MarksObtained = dto.MarksObtained;
        hw.TeacherFeedback = dto.TeacherFeedback;
        hw.Status = "Checked";
        await _db.SaveChangesAsync();
        return Ok(new { message = "Homework graded with marks and feedback.", homeworkId = hw.Id, status = hw.Status });
    }

    // 8. Doubt-Solving Tickets
    [HttpGet("doubts")]
    public async Task<IActionResult> GetDoubtTickets()
    {
        var doubts = await (
            from d in _db.DoubtTickets
            join s in _db.Users on d.StudentId equals s.Id
            where d.TeacherId == CurrentUserId
            orderby d.CreatedAt descending
            select new
            {
                d.Id,
                studentName = s.FullName,
                d.Subject,
                d.QuestionText,
                d.QuestionPhotoUrl,
                d.TeacherReplyText,
                d.TeacherVoiceOrVideoUrl,
                d.Status,
                d.CreatedAt
            }
        ).ToListAsync();

        return Ok(doubts);
    }

    [HttpPost("doubts/{id}/reply")]
    public async Task<IActionResult> ReplyToDoubt(ulong id, [FromBody] ReplyDoubtRequest dto)
    {
        var doubt = await _db.DoubtTickets.FirstOrDefaultAsync(d => d.Id == id && d.TeacherId == CurrentUserId);
        if (doubt == null) return NotFound();

        doubt.TeacherReplyText = dto.TeacherReplyText;
        doubt.TeacherVoiceOrVideoUrl = dto.TeacherVoiceOrVideoUrl;
        doubt.Status = "Answered";
        await _db.SaveChangesAsync();
        return Ok(new { message = "Doubt reply sent to student.", doubtId = doubt.Id, status = doubt.Status });
    }

    // 9. Monthly Progress Report Cards
    [HttpGet("progress-reports")]
    public async Task<IActionResult> GetProgressReports()
    {
        var reports = await (
            from r in _db.MonthlyProgressReports
            join s in _db.Users on r.StudentId equals s.Id
            where r.TeacherId == CurrentUserId
            orderby r.CreatedAt descending
            select new
            {
                r.Id,
                r.StudentId,
                studentName = s.FullName,
                r.ReportMonth,
                r.AttendancePercentage,
                r.SyllabusCompletedPct,
                r.WeakTopics,
                r.Strengths,
                r.TeacherRemarks,
                r.NextMonthPlan,
                r.CreatedAt
            }
        ).ToListAsync();

        return Ok(reports);
    }

    [HttpPost("progress-reports")]
    public async Task<IActionResult> CreateProgressReport([FromBody] CreateProgressReportRequest dto)
    {
        var rep = new MonthlyProgressReport
        {
            ConnectionId = dto.ConnectionId,
            StudentId = dto.StudentId,
            TeacherId = CurrentUserId,
            ReportMonth = dto.ReportMonth,
            AttendancePercentage = dto.AttendancePercentage,
            SyllabusCompletedPct = dto.SyllabusCompletedPct,
            WeakTopics = dto.WeakTopics,
            Strengths = dto.Strengths,
            TeacherRemarks = dto.TeacherRemarks,
            NextMonthPlan = dto.NextMonthPlan
        };
        _db.MonthlyProgressReports.Add(rep);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Monthly Progress Report Card created and shared with parent.", reportId = rep.Id });
    }

    // 10. AI Study Plan View & Edit
    [HttpGet("student/{studentId}/ai-study-plan")]
    public async Task<IActionResult> GetStudentStudyPlan(ulong studentId)
    {
        var plan = await _db.AiStudyPlans.FirstOrDefaultAsync(p => p.StudentId == studentId);
        return Ok(plan);
    }

    [HttpPut("student/{studentId}/ai-study-plan")]
    public async Task<IActionResult> UpdateStudentStudyPlan(ulong studentId, [FromBody] UpdateStudyPlanRequest dto)
    {
        var plan = await _db.AiStudyPlans.FirstOrDefaultAsync(p => p.StudentId == studentId);
        if (plan == null) return NotFound();

        if (!string.IsNullOrWhiteSpace(dto.ScheduleJson)) plan.ScheduleJson = dto.ScheduleJson;
        if (!string.IsNullOrWhiteSpace(dto.TeacherNotes)) plan.TeacherNotes = dto.TeacherNotes;
        plan.TeacherId = CurrentUserId;
        plan.UpdatedAt = DateTime.UtcNow;

        await _db.SaveChangesAsync();
        return Ok(new { message = "Student's AI study plan updated by tutor.", plan });
    }

    // 11. Earnings, Commission Ledger & Payouts
    [HttpGet("earnings")]
    public async Task<IActionResult> GetEarningsLedger()
    {
        var tid = CurrentUserId;
        var transactions = await _db.PaymentTransactions
            .Where(p => p.PayeeTeacherId == tid && p.Status == "Paid")
            .OrderByDescending(p => p.CreatedAt)
            .ToListAsync();

        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == tid);
        var payouts = await _db.TeacherPayouts
            .Where(p => p.TeacherId == tid)
            .OrderByDescending(p => p.RequestedAt)
            .ToListAsync();

        var totalGross = transactions.Sum(t => t.GrossAmount);
        var totalCommission = transactions.Sum(t => t.PlatformCommission);
        var totalNet = transactions.Sum(t => t.NetTeacherAmount);

        return Ok(new
        {
            walletBalance = profile?.WalletBalance ?? 0m,
            totalGrossEarnings = totalGross,
            totalPlatformCommission = totalCommission,
            commissionRate = "10%",
            totalNetEarned = totalNet,
            ledger = transactions.Select(t => new
            {
                t.Id,
                t.PaymentType,
                t.GrossAmount,
                platformFee = t.PlatformCommission,
                netPayable = t.NetTeacherAmount,
                t.GatewayReference,
                t.CreatedAt
            }),
            payoutHistory = payouts
        });
    }

    [HttpPost("payouts/request")]
    public async Task<IActionResult> RequestPayout([FromQuery] decimal amount)
    {
        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == CurrentUserId);
        if (profile == null) return NotFound();
        if (amount <= 0 || amount > profile.WalletBalance)
            return BadRequest(new { message = "Insufficient wallet balance for payout." });

        profile.WalletBalance -= amount;
        var payout = new TeacherPayout { TeacherId = CurrentUserId, Amount = amount, Status = "Requested" };
        _db.TeacherPayouts.Add(payout);
        await _db.SaveChangesAsync();

        return Ok(new { message = "Payout request submitted. Settlement via UPI/Bank transfer in 24 hours.", payoutId = payout.Id, remainingWallet = profile.WalletBalance });
    }

    // 12. Teacher Plans & Growth
    [HttpGet("plans")]
    public async Task<IActionResult> GetTeacherPlans()
    {
        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == CurrentUserId);
        return Ok(new
        {
            currentTier = profile?.SubscriptionTier ?? "Free",
            tiers = new[]
            {
                new { name = "Free", price = 0, commission = "10%", features = "Standard Matching, Basic Lead Inbox, Batch Live Streaming" },
                new { name = "Pro_299", price = 299, commission = "10%", features = "Featured Search Badge, Up to 5 Active Batches, Priority Lead Notifications, Doubt Solver" },
                new { name = "Premium_599", price = 599, commission = "10%", features = "Top Listing on City Search, Unlimited Batches, Zero Convenience Fee, Dedicated Support" }
            }
        });
    }

    [HttpPost("subscription/upgrade")]
    public async Task<IActionResult> UpgradeSubscription([FromQuery] string tier)
    {
        var valid = new[] { "Pro_299", "Premium_599" };
        if (!valid.Contains(tier)) return BadRequest(new { message = "Invalid teacher plan tier." });

        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == CurrentUserId);
        if (profile != null)
        {
            profile.SubscriptionTier = tier;
            await _db.SaveChangesAsync();
        }
        return Ok(new { message = $"Upgraded to {tier}!", tier });
    }

    // 13. Teacher Referral Program
    [HttpGet("referrals")]
    public async Task<IActionResult> GetTeacherReferrals()
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == CurrentUserId);
        var refCode = user?.ReferralCode ?? $"TCH{CurrentUserId}SETU";
        var referrals = await _db.Referrals.Where(r => r.ReferrerUserId == CurrentUserId).ToListAsync();
        var totalEarned = referrals.Where(r => r.Status == "Credited").Sum(r => r.RewardAmount);

        return Ok(new
        {
            referralCode = refCode,
            shareMessage = $"Join TutorSetu as a verified Tutor Partner! Use my invite code {refCode} to get ₹100 bonus on your first verified connection: https://tutorsetuindia.in/teacher-partner",
            rewardPerTeacher = "₹100 upon first active tuition connection",
            totalReferrals = referrals.Count,
            totalBonusEarned = totalEarned,
            referrals
        });
    }

    // 14. Chat with Student / Parent
    [HttpGet("chat/{studentId}")]
    public async Task<IActionResult> GetChat(ulong studentId)
    {
        var messages = await _db.ChatMessages
            .Where(m => (m.SenderId == CurrentUserId && m.ReceiverId == studentId) || (m.SenderId == studentId && m.ReceiverId == CurrentUserId))
            .OrderBy(m => m.CreatedAt)
            .Take(100)
            .ToListAsync();
        return Ok(messages);
    }

    [HttpPost("chat")]
    public async Task<IActionResult> SendMessage([FromBody] SendMessageRequest dto)
    {
        var msg = new ChatMessage
        {
            SenderId = CurrentUserId,
            ReceiverId = dto.ReceiverId,
            ConnectionId = dto.ConnectionId,
            MessageText = dto.MessageText,
            AttachmentUrl = dto.AttachmentUrl,
            IsRead = false,
            CreatedAt = DateTime.UtcNow
        };
        _db.ChatMessages.Add(msg);
        await _db.SaveChangesAsync();
        return Ok(msg);
    }

    // 15. Profile Photo Update
    [HttpPost("profile-photo")]
    public async Task<IActionResult> UpdateProfilePhoto([FromBody] UpdateTeacherPhotoRequest dto)
    {
        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == CurrentUserId);
        if (profile == null) return NotFound();
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == CurrentUserId);

        profile.ProfilePhotoUrl = dto.ProfilePhotoUrl;
        if (user != null) user.ProfilePhotoUrl = dto.ProfilePhotoUrl;
        await _db.SaveChangesAsync();
        return Ok(new { message = "Profile photo updated successfully.", profilePhotoUrl = profile.ProfilePhotoUrl, photoUrl = profile.ProfilePhotoUrl });
    }

    // 16. Teacher Growth Hub (Webinars, Teaching Tips, Subject Resources, Profile Completeness & Certificate)
    [HttpGet("growth-hub")]
    public async Task<IActionResult> GetGrowthHub()
    {
        var tid = CurrentUserId;
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == tid);
        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == tid);
        var docsCount = await _db.TeacherDocuments.CountAsync(d => d.TeacherId == tid);
        var slotsCount = await _db.TeacherAvailabilitySlots.CountAsync(s => s.TeacherId == tid && s.IsAvailable);
        var completedDemos = await _db.DemoBookings.CountAsync(d => d.TeacherId == tid && d.Status == "Completed");

        int score = 15; // Mobile verified base
        var tips = new List<string>();
        if (!string.IsNullOrWhiteSpace(profile?.ProfilePhotoUrl)) score += 15;
        else tips.Add("Upload a clear, friendly profile photo (+15%)");

        if (!string.IsNullOrWhiteSpace(profile?.Bio) && profile.Bio.Length >= 20) score += 15;
        else tips.Add("Add a detailed teaching bio highlighting your results (+15%)");

        if (!string.IsNullOrWhiteSpace(profile?.SubjectsCsv)) score += 15;
        else tips.Add("List all subjects & exam categories you teach (+15%)");

        if (docsCount >= 2) score += 20;
        else tips.Add("Upload Govt ID & Qualification Certificate for Verified badge (+20%)");

        if (slotsCount >= 3) score += 10;
        else tips.Add("Mark at least 3 weekly availability slots (+10%)");

        if (profile?.IsBackgroundVerified == true) score += 10;
        else tips.Add("Complete Police/Background verification for top search rank (+10%)");

        var resources = await _db.TeacherGrowthResources
            .Where(r => r.IsActive)
            .OrderBy(r => r.ScheduledAt)
            .ToListAsync();

        var certUnlocked = (profile?.IsIdVerified == true) && (profile?.IsQualificationVerified == true) && (profile?.RatingAvg >= 4.5m || completedDemos >= 1);

        return Ok(new
        {
            profileCompleteness = Math.Min(score, 100),
            improvementTips = tips,
            certificateStatus = new
            {
                isUnlocked = certUnlocked,
                badgeName = "TutorSetu Certified Educator",
                idVerified = profile?.IsIdVerified ?? false,
                qualificationVerified = profile?.IsQualificationVerified ?? false,
                backgroundVerified = profile?.IsBackgroundVerified ?? false,
                completedDemos,
                ratingAvg = profile?.RatingAvg ?? 0m
            },
            webinars = resources.Where(r => r.ResourceType == "Webinar"),
            teachingTips = resources.Where(r => r.ResourceType == "TeachingTip"),
            subjectResources = resources.Where(r => r.ResourceType == "SubjectResource")
        });
    }

    // 17. Weekly Class & Demo Schedule Calendar
    [HttpGet("calendar")]
    public async Task<IActionResult> GetCalendar()
    {
        var tid = CurrentUserId;
        var demos = await (
            from d in _db.DemoBookings
            join u in _db.Users on d.StudentId equals u.Id
            where d.TeacherId == tid && d.Status != "Cancelled"
            orderby d.ScheduledAt
            select new
            {
                id = d.Id,
                type = "FreeDemo",
                title = $"Free Demo: {u.FullName}",
                subtitle = $"{d.TeachingMode} • {d.Status}",
                scheduledAt = d.ScheduledAt,
                status = d.Status
            }
        ).ToListAsync();

        var connections = await (
            from c in _db.TuitionConnections
            join u in _db.Users on c.StudentId equals u.Id
            where c.TeacherId == tid && c.Status == "Active"
            select new
            {
                id = c.Id,
                type = "OneOnOne",
                title = $"{c.Subject} ({c.ClassGrade}) — {u.FullName}",
                subtitle = c.ScheduleSummary,
                scheduledAt = c.StartDate,
                status = c.Status
            }
        ).ToListAsync();

        var batchSessions = await (
            from b in _db.CourseBatches
            join s in _db.BatchLiveSessions on b.Id equals s.BatchId
            where b.TeacherId == tid
            orderby s.ScheduledAt
            select new
            {
                id = s.Id,
                type = "LiveBatch",
                title = $"{b.Title}: {s.SessionTitle}",
                subtitle = $"{b.Subject} • {s.DurationMinutes} mins",
                scheduledAt = s.ScheduledAt,
                status = s.IsLiveNow ? "LiveNow" : "Scheduled"
            }
        ).Take(20).ToListAsync();

        return Ok(new { demos, connections, batchSessions });
    }

    // 18. Teacher Chat Safety: Block & Report
    [HttpPost("block")]
    public async Task<IActionResult> BlockUser([FromBody] BlockUserRequest dto)
    {
        var exists = await _db.UserBlocks.AnyAsync(b => b.BlockerUserId == CurrentUserId && b.BlockedUserId == dto.BlockedUserId);
        if (!exists)
        {
            _db.UserBlocks.Add(new UserBlock
            {
                BlockerUserId = CurrentUserId,
                BlockedUserId = dto.BlockedUserId,
                Reason = dto.Reason
            });
            await _db.SaveChangesAsync();
        }
        return Ok(new { message = "User blocked successfully." });
    }

    [HttpPost("report")]
    public async Task<IActionResult> ReportUser([FromBody] ReportUserRequest dto)
    {
        var complaint = new ComplaintDispute
        {
            ReporterUserId = CurrentUserId,
            AgainstUserId = dto.ReportedUserId,
            Category = string.IsNullOrWhiteSpace(dto.Category) ? "Safety" : dto.Category,
            Description = dto.Description,
            Status = "Open",
            CreatedAt = DateTime.UtcNow
        };
        _db.ComplaintsDisputes.Add(complaint);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Report submitted to TutorSetu Trust & Safety team.", reportId = complaint.Id });
    }

    // 19. Teacher Full Profile & Settings Update (Contact, Free Chat Limit, Demo Free/Paid)
    [HttpPut("profile/full")]
    public async Task<IActionResult> UpdateFullProfile([FromBody] UpdateTeacherFullProfileRequest dto)
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == CurrentUserId);
        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == CurrentUserId);
        if (user == null || profile == null) return NotFound();

        user.FullName = dto.FullName.Trim();
        user.MobileNumber = dto.MobileNumber.Trim();
        user.Email = dto.Email.Trim().ToLowerInvariant();
        user.State = dto.State.Trim();
        user.City = dto.City.Trim();
        user.Locality = dto.Locality.Trim();
        user.Pincode = dto.Pincode.Trim();
        if (!string.IsNullOrWhiteSpace(dto.ProfilePhotoUrl))
        {
            user.ProfilePhotoUrl = dto.ProfilePhotoUrl;
            profile.ProfilePhotoUrl = dto.ProfilePhotoUrl;
        }

        profile.OfflineBatchAddress = dto.OfflineBatchAddress.Trim();
        profile.Qualification = dto.Qualification.Trim();
        profile.ExperienceYears = dto.ExperienceYears;
        profile.SubjectsCsv = dto.SubjectsCsv.Trim();
        profile.ClassesCsv = dto.ClassesCsv.Trim();
        profile.LanguagesCsv = dto.LanguagesCsv.Trim();
        profile.TeachingMode = dto.TeachingMode.Trim();
        profile.MonthlyFee = dto.MonthlyFee;
        profile.PerSessionFee = dto.PerSessionFee;
        profile.TravelRadiusKm = dto.TravelRadiusKm;
        profile.Bio = dto.Bio;
        profile.DemoAvailable = dto.DemoAvailable;
        profile.DemoIsFree = dto.DemoIsFree;
        profile.DemoFee = dto.DemoIsFree ? 0m : dto.DemoFee;
        profile.FreeChatMessageLimit = Math.Max(0, dto.FreeChatMessageLimit);
        if (!string.IsNullOrWhiteSpace(dto.ResumeUrl))
        {
            profile.ResumeUrl = dto.ResumeUrl.Trim();
        }

        await _db.SaveChangesAsync();
        return Ok(new { message = "Teacher profile & settings saved successfully!" });
    }

    // 20. Publish Notes / Syllabus / PYQs
    [HttpGet("study-materials")]
    public async Task<IActionResult> GetMyStudyMaterials()
    {
        var list = await _db.StudyMaterials
            .Where(m => m.TeacherId == CurrentUserId)
            .OrderByDescending(m => m.CreatedAt)
            .ToListAsync();
        return Ok(list);
    }

    [HttpPost("study-materials")]
    public async Task<IActionResult> PublishStudyMaterial([FromBody] PublishStudyMaterialRequest dto)
    {
        var mat = new StudyMaterial
        {
            TeacherId = CurrentUserId,
            Title = dto.Title.Trim(),
            Subject = dto.Subject.Trim(),
            ClassGrade = dto.ClassGrade.Trim(),
            Category = string.IsNullOrWhiteSpace(dto.Category) ? "Notes" : dto.Category,
            ExamType = dto.CategoryName ?? "K-12",
            CategoryName = dto.CategoryName,
            SubCategoryName = dto.SubCategoryName,
            FileUrl = dto.FileUrl,
            ThumbnailUrl = dto.ThumbnailUrl,
            Price = dto.IsFree ? 0m : dto.Price,
            IsFreeTier = dto.IsFree,
            SyllabusSummary = dto.SyllabusSummary,
            IsPrivateHomeTuition = dto.IsPrivateHomeTuition,
            AssignedStudentIdsCsv = dto.AssignedStudentIdsCsv
        };
        _db.StudyMaterials.Add(mat);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Study material published to Student App!", material = mat });
    }

    // 21. Create Digital Mock Tests / Test Series + Subject Folders + Questions
    [HttpGet("mock-tests")]
    public async Task<IActionResult> GetMyMockTests()
    {
        var seriesList = await _db.WeeklyMockTests
            .Where(t => t.TeacherId == CurrentUserId && t.TestSeriesId == null)
            .OrderByDescending(t => t.CreatedAt)
            .ToListAsync();

        var seriesIds = seriesList.Select(s => s.Id).ToList();
        var folders = seriesIds.Count > 0
            ? await _db.TestSeriesFolders.Where(f => seriesIds.Contains(f.TestSeriesId)).OrderBy(f => f.SortOrder).ThenBy(f => f.Id).ToListAsync()
            : new List<TestSeriesFolder>();
        var childTests = seriesIds.Count > 0
            ? await _db.WeeklyMockTests.Where(c => c.TestSeriesId != null && seriesIds.Contains(c.TestSeriesId.Value)).OrderBy(c => c.Id).ToListAsync()
            : new List<WeeklyMockTest>();
        var allIds = seriesIds.Concat(childTests.Select(c => c.Id)).ToList();
        var qCounts = allIds.Count > 0
            ? await _db.TestQuestions.Where(q => allIds.Contains(q.TestId)).GroupBy(q => q.TestId).Select(g => new { id = g.Key, cnt = g.Count() }).ToDictionaryAsync(x => x.id, x => x.cnt)
            : new Dictionary<ulong, int>();

        var result = seriesList.Select(t => new
        {
            t.Id,
            t.Title,
            t.Subject,
            t.ClassGrade,
            t.ExamCategory,
            t.DurationMinutes,
            t.TotalMarks,
            t.ValidityDays,
            t.LanguageLabel,
            t.IsActive,
            t.TeacherId,
            t.CategoryName,
            t.SubCategoryName,
            t.TaxonomyPath,
            testType = string.IsNullOrWhiteSpace(t.TestType) ? "FULL_LENGTH_MOCK" : t.TestType,
            t.ThumbnailUrl,
            t.TestPdfUrl,
            t.Price,
            t.IsFree,
            t.IsPremium,
            t.PromotionStatus,
            t.SyllabusSummary,
            t.CreatedAt,
            questionCount = qCounts.GetValueOrDefault(t.Id, 0),
            folderCount = folders.Count(f => f.TestSeriesId == t.Id),
            testCount = childTests.Count(c => c.TestSeriesId == t.Id),
            folders = folders.Where(f => f.TestSeriesId == t.Id).Select(f => new
            {
                f.Id,
                f.FolderName,
                f.Description,
                f.SortOrder,
                f.ThumbnailUrl,
                tests = childTests.Where(c => c.FolderId == f.Id).Select(c => new
                {
                    c.Id,
                    c.Title,
                    c.Subject,
                    c.DurationMinutes,
                    c.TotalMarks,
                    c.ThumbnailUrl,
                    c.TestPdfUrl,
                    testType = string.IsNullOrWhiteSpace(c.TestType) ? "FULL_LENGTH_MOCK" : c.TestType,
                    c.IsFree,
                    c.IsFreePreview,
                    questionCount = qCounts.GetValueOrDefault(c.Id, 0)
                })
            })
        });
        return Ok(result);
    }

    [HttpGet("test-series/{seriesId}/detail")]
    public async Task<IActionResult> GetMyTestSeriesDetail(ulong seriesId)
    {
        var series = await _db.WeeklyMockTests.AsNoTracking()
            .FirstOrDefaultAsync(t => t.Id == seriesId && (t.TeacherId == CurrentUserId || IsAdminRole));
        if (series == null) return NotFound(new { message = "Test series not found." });

        var folders = await _db.TestSeriesFolders.AsNoTracking()
            .Where(f => f.TestSeriesId == seriesId)
            .OrderBy(f => f.SortOrder)
            .ThenBy(f => f.Id)
            .ToListAsync();
        var childTests = await _db.WeeklyMockTests.AsNoTracking()
            .Where(c => c.TestSeriesId == seriesId)
            .OrderBy(c => c.Id)
            .ToListAsync();
        var ids = childTests.Select(c => c.Id).Append(series.Id).ToList();
        var qCounts = await _db.TestQuestions.AsNoTracking()
            .Where(q => ids.Contains(q.TestId))
            .GroupBy(q => q.TestId)
            .Select(g => new { id = g.Key, cnt = g.Count() })
            .ToDictionaryAsync(x => x.id, x => x.cnt);

        return Ok(new
        {
            series,
            folders = folders.Select(f => new
            {
                f.Id,
                f.FolderName,
                f.Description,
                f.SortOrder,
                f.ThumbnailUrl,
                tests = childTests.Where(c => c.FolderId == f.Id).Select(c => new
                {
                    c.Id,
                    c.Title,
                    c.Subject,
                    c.ClassGrade,
                    c.DurationMinutes,
                    c.TotalMarks,
                    c.ThumbnailUrl,
                    c.TestPdfUrl,
                    testType = string.IsNullOrWhiteSpace(c.TestType) ? "FULL_LENGTH_MOCK" : c.TestType,
                    c.IsFree,
                    c.IsFreePreview,
                    c.Price,
                    questionCount = qCounts.GetValueOrDefault(c.Id, 0)
                })
            }),
            standaloneTests = childTests.Where(c => c.FolderId == null).Select(c => new
            {
                c.Id,
                c.Title,
                c.Subject,
                c.ClassGrade,
                c.DurationMinutes,
                c.TotalMarks,
                c.ThumbnailUrl,
                c.TestPdfUrl,
                testType = string.IsNullOrWhiteSpace(c.TestType) ? "FULL_LENGTH_MOCK" : c.TestType,
                c.IsFree,
                c.IsFreePreview,
                c.Price,
                questionCount = qCounts.GetValueOrDefault(c.Id, 0)
            })
        });
    }

    [HttpPost("test-series/{seriesId}/folders")]
    public async Task<IActionResult> CreateTestSeriesFolder(ulong seriesId, [FromBody] CreateTestSeriesFolderRequest dto)
    {
        var series = await _db.WeeklyMockTests.FirstOrDefaultAsync(t => t.Id == seriesId && (t.TeacherId == CurrentUserId || IsAdminRole));
        if (series == null) return NotFound(new { message = "Test series not found." });

        var folder = new TestSeriesFolder
        {
            TestSeriesId = seriesId,
            FolderName = dto.FolderName.Trim(),
            Description = dto.Description?.Trim(),
            SortOrder = dto.SortOrder,
            ThumbnailUrl = string.IsNullOrWhiteSpace(dto.ThumbnailUrl) ? null : dto.ThumbnailUrl.Trim()
        };
        _db.TestSeriesFolders.Add(folder);
        await _db.SaveChangesAsync();
        return Ok(folder);
    }

    [HttpPut("test-series/folders/{folderId}")]
    [HttpPost("test-series/folders/{folderId}/update")]
    public async Task<IActionResult> UpdateTestSeriesFolder(ulong folderId, [FromBody] CreateTestSeriesFolderRequest dto)
    {
        var folder = await _db.TestSeriesFolders.FirstOrDefaultAsync(f => f.Id == folderId);
        if (folder == null) return NotFound(new { message = "Folder not found." });
        var owns = IsAdminRole || await _db.WeeklyMockTests.AnyAsync(t => t.Id == folder.TestSeriesId && t.TeacherId == CurrentUserId);
        if (!owns) return Forbid();

        folder.FolderName = dto.FolderName.Trim();
        folder.Description = dto.Description?.Trim();
        folder.SortOrder = dto.SortOrder;
        if (dto.ThumbnailUrl != null) folder.ThumbnailUrl = string.IsNullOrWhiteSpace(dto.ThumbnailUrl) ? null : dto.ThumbnailUrl.Trim();
        await _db.SaveChangesAsync();
        return Ok(folder);
    }

    [HttpDelete("test-series/folders/{folderId}")]
    [HttpPost("test-series/folders/{folderId}/delete")]
    public async Task<IActionResult> DeleteTestSeriesFolder(ulong folderId)
    {
        var folder = await _db.TestSeriesFolders.FirstOrDefaultAsync(f => f.Id == folderId);
        if (folder == null) return NotFound(new { message = "Folder not found." });
        var owns = IsAdminRole || await _db.WeeklyMockTests.AnyAsync(t => t.Id == folder.TestSeriesId && t.TeacherId == CurrentUserId);
        if (!owns) return Forbid();

        var role = IsAdminRole ? "Admin" : "Teacher";
        var now = DateTime.UtcNow;
        folder.IsDeleted = true;
        folder.DeletedAt = now;
        folder.DeletedByRole = role;

        var childTests = await _db.WeeklyMockTests.Where(t => t.FolderId == folderId).ToListAsync();
        foreach (var ct in childTests)
        {
            ct.IsActive = false;
            ct.IsDeleted = true;
            ct.DeletedAt = now;
            ct.DeletedByRole = role;
        }
        await _db.SaveChangesAsync();
        return Ok(new { deleted = true, message = "Folder deleted." });
    }

    [HttpPost("mock-tests")]
    public async Task<IActionResult> CreateMockTest([FromBody] CreateMockTestRequest dto)
    {
        WeeklyMockTest? parent = null;
        if (dto.TestSeriesId.HasValue)
        {
            parent = await _db.WeeklyMockTests.AsNoTracking().FirstOrDefaultAsync(t => t.Id == dto.TestSeriesId.Value && (t.TeacherId == CurrentUserId || IsAdminRole));
            if (parent == null) return NotFound(new { message = "Parent test series not found." });
        }

        var test = new WeeklyMockTest
        {
            TeacherId = parent?.TeacherId ?? CurrentUserId,
            Title = dto.Title.Trim(),
            Subject = dto.Subject.Trim(),
            ClassGrade = string.IsNullOrWhiteSpace(dto.ClassGrade) ? (parent?.ClassGrade ?? "All") : dto.ClassGrade.Trim(),
            ExamCategory = dto.CategoryName ?? parent?.ExamCategory ?? "K12",
            CategoryName = dto.CategoryName ?? parent?.CategoryName,
            SubCategoryName = dto.SubCategoryName ?? parent?.SubCategoryName,
            TaxonomyPath = string.IsNullOrWhiteSpace(dto.TaxonomyPath) ? parent?.TaxonomyPath : dto.TaxonomyPath.Trim(),
            DurationMinutes = dto.DurationMinutes > 0 ? dto.DurationMinutes : 30,
            TotalMarks = dto.TotalMarks > 0 ? dto.TotalMarks : 50m,
            ValidityDays = dto.ValidityDays > 0 ? dto.ValidityDays : 180,
            LanguageLabel = string.IsNullOrWhiteSpace(dto.LanguageLabel) ? (parent?.LanguageLabel ?? "Bilingual (EN/HI)") : dto.LanguageLabel.Trim(),
            ThumbnailUrl = dto.ThumbnailUrl,
            TestPdfUrl = dto.TestPdfUrl,
            TestType = string.IsNullOrWhiteSpace(dto.TestType) ? "FULL_LENGTH_MOCK" : dto.TestType.Trim().ToUpperInvariant(),
            TestSeriesId = dto.TestSeriesId,
            FolderId = dto.FolderId,
            IsFreePreview = dto.IsFreePreview,
            Price = dto.IsFree ? 0m : dto.Price,
            IsFree = dto.IsFree,
            SyllabusSummary = dto.SyllabusSummary,
            IsPrivateHomeTuition = dto.IsPrivateHomeTuition,
            AssignedStudentIdsCsv = dto.AssignedStudentIdsCsv,
            IsPremium = parent?.IsPremium ?? false,
            TargetAudience = parent?.TargetAudience ?? "student",
            PromotionStatus = parent != null ? parent.PromotionStatus : (dto.RequestPremium ? "pending" : "none"),
            PromotedFromTeacherId = dto.RequestPremium ? CurrentUserId : parent?.PromotedFromTeacherId,
            IsActive = true
        };
        _db.WeeklyMockTests.Add(test);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Mock Test / Test Series created!", test });
    }

    [HttpPut("mock-tests/{testId}")]
    [HttpPost("mock-tests/{testId}/update")]
    public async Task<IActionResult> UpdateMockTest(ulong testId, [FromBody] CreateMockTestRequest dto)
    {
        var test = await _db.WeeklyMockTests.FirstOrDefaultAsync(t => t.Id == testId && (t.TeacherId == CurrentUserId || IsAdminRole));
        if (test == null) return NotFound(new { message = "Mock test not found." });

        test.Title = dto.Title.Trim();
        test.Subject = dto.Subject.Trim();
        test.ClassGrade = dto.ClassGrade.Trim();
        test.ExamCategory = dto.CategoryName ?? test.ExamCategory;
        test.CategoryName = dto.CategoryName;
        test.SubCategoryName = dto.SubCategoryName;
        if (!string.IsNullOrWhiteSpace(dto.TaxonomyPath)) test.TaxonomyPath = dto.TaxonomyPath.Trim();
        test.DurationMinutes = dto.DurationMinutes;
        test.TotalMarks = dto.TotalMarks;
        if (dto.ValidityDays > 0) test.ValidityDays = dto.ValidityDays;
        if (!string.IsNullOrWhiteSpace(dto.LanguageLabel)) test.LanguageLabel = dto.LanguageLabel.Trim();
        test.IsFreePreview = dto.IsFreePreview;
        if (dto.FolderId.HasValue) test.FolderId = dto.FolderId;
        if (dto.ThumbnailUrl != null) test.ThumbnailUrl = string.IsNullOrWhiteSpace(dto.ThumbnailUrl) ? null : dto.ThumbnailUrl.Trim();
        if (dto.TestPdfUrl != null) test.TestPdfUrl = string.IsNullOrWhiteSpace(dto.TestPdfUrl) ? null : dto.TestPdfUrl.Trim();
        if (!string.IsNullOrWhiteSpace(dto.TestType)) test.TestType = dto.TestType.Trim().ToUpperInvariant();
        test.Price = dto.IsFree ? 0m : dto.Price;
        test.IsFree = dto.IsFree;
        test.SyllabusSummary = dto.SyllabusSummary;
        test.IsPrivateHomeTuition = dto.IsPrivateHomeTuition;
        test.AssignedStudentIdsCsv = dto.AssignedStudentIdsCsv;

        await _db.SaveChangesAsync();
        return Ok(new { message = "Mock Test updated!", test });
    }

    [HttpPost("mock-tests/{testId}/questions")]
    public async Task<IActionResult> AddMockTestQuestion(ulong testId, [FromBody] AddTestQuestionRequest dto)
    {
        var q = new TestQuestion
        {
            TestId = testId,
            QuestionText = dto.QuestionText.Trim(),
            OptionA = dto.OptionA.Trim(),
            OptionB = dto.OptionB.Trim(),
            OptionC = dto.OptionC.Trim(),
            OptionD = dto.OptionD.Trim(),
            CorrectOption = dto.CorrectOption.Trim().ToUpperInvariant(),
            Explanation = dto.Explanation,
            Marks = dto.Marks
        };
        _db.TestQuestions.Add(q);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Question added to Mock Test!", question = q });
    }

    [Authorize(Roles = "Teacher,Admin")]
    [HttpPost("mock-tests/{testId}/extract-questions-from-pdf")]
    public async Task<IActionResult> ExtractQuestionsFromPdf(ulong testId, CancellationToken ct)
    {
        var test = await _db.WeeklyMockTests.FirstOrDefaultAsync(t => t.Id == testId && (t.TeacherId == CurrentUserId || IsAdminRole), ct);
        if (test == null) return NotFound(new { message = "Mock test not found or not owned by you." });
        if (string.IsNullOrWhiteSpace(test.TestPdfUrl))
            return BadRequest(new { message = "No Question Paper PDF is attached to this mock test." });

        byte[]? pdfBytes = null;
        var rawUrl = test.TestPdfUrl.Trim();
        var uploadsIdx = rawUrl.IndexOf("/uploads/", StringComparison.OrdinalIgnoreCase);
        if (uploadsIdx >= 0)
        {
            var rel = rawUrl[(uploadsIdx + 1)..].Split('?')[0].Replace('/', Path.DirectorySeparatorChar);
            var webRoot = string.IsNullOrWhiteSpace(_env.WebRootPath)
                ? Path.Combine(Directory.GetCurrentDirectory(), "wwwroot")
                : _env.WebRootPath;
            var fullPath = Path.Combine(webRoot, rel);
            if (System.IO.File.Exists(fullPath))
                pdfBytes = await System.IO.File.ReadAllBytesAsync(fullPath, ct);
        }

        if (pdfBytes == null && (rawUrl.StartsWith("http://", StringComparison.OrdinalIgnoreCase) || rawUrl.StartsWith("https://", StringComparison.OrdinalIgnoreCase)))
        {
            try
            {
                using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(45) };
                pdfBytes = await http.GetByteArrayAsync(rawUrl, ct);
            }
            catch (Exception ex)
            {
                return BadRequest(new { message = $"Could not download PDF for extraction: {ex.Message}" });
            }
        }

        if (pdfBytes == null || pdfBytes.Length == 0)
            return NotFound(new { message = "Uploaded PDF file could not be found on server." });

        var (ok, err, extracted) = await _ai.ExtractMcqsFromPdfAsync(pdfBytes, test.Subject, test.ClassGrade, ct);
        if (!ok) return BadRequest(new { message = err ?? "Failed to extract MCQs from PDF." });

        var added = new List<TestQuestion>();
        await _db.Database.CreateExecutionStrategy().ExecuteAsync(async () =>
        {
            await using var tx = await _db.Database.BeginTransactionAsync(ct);
            foreach (var item in extracted)
            {
                var q = new TestQuestion
                {
                    TestId = testId,
                    QuestionText = item.QuestionText,
                    OptionA = item.OptionA,
                    OptionB = item.OptionB,
                    OptionC = item.OptionC,
                    OptionD = item.OptionD,
                    CorrectOption = item.CorrectOption,
                    Explanation = item.Explanation,
                    Marks = item.Marks
                };
                _db.TestQuestions.Add(q);
                added.Add(q);
            }
            if (test.TotalMarks <= 0)
                test.TotalMarks = added.Sum(x => x.Marks);

            await _db.SaveChangesAsync(ct);
            await tx.CommitAsync(ct);
        });

        return Ok(new
        {
            extractedCount = added.Count,
            message = $"Extracted {added.Count} live CBT questions from PDF!",
            questions = added
        });
    }

    // 22. Student Comments & Feedback across Teacher's Offerings
    [HttpGet("comments")]
    public async Task<IActionResult> GetStudentComments()
    {
        var tid = CurrentUserId;
        var myBatchIds = await _db.CourseBatches.Where(b => b.TeacherId == tid).Select(b => b.Id).ToListAsync();
        var myNoteIds = await _db.StudyMaterials.Where(m => m.TeacherId == tid).Select(m => m.Id).ToListAsync();
        var myTestIds = await _db.WeeklyMockTests.Where(t => t.TeacherId == tid).Select(t => t.Id).ToListAsync();

        var comments = await _db.ContentComments
            .Where(c =>
                (c.ItemType == "DemoClass" && c.ItemId == tid) ||
                (c.ItemType == "Batch" && myBatchIds.Contains(c.ItemId)) ||
                (c.ItemType == "Notes" && myNoteIds.Contains(c.ItemId)) ||
                (c.ItemType == "TestSeries" && myTestIds.Contains(c.ItemId)))
            .OrderByDescending(c => c.CreatedAt)
            .Take(100)
            .ToListAsync();

        return Ok(comments);
    }

    [HttpPost("comments/{commentId}/reply")]
    public async Task<IActionResult> ReplyToComment(ulong commentId, [FromBody] ReplyCommentRequest dto)
    {
        var comment = await _db.ContentComments.FirstOrDefaultAsync(c => c.Id == commentId);
        if (comment == null) return NotFound();
        comment.TeacherReply = dto.ReplyText.Trim();
        await _db.SaveChangesAsync();
        return Ok(new { message = "Reply posted!", comment });
    }

    // 22. Teacher UPI / QR Payment Settings, Incoming Student Proofs & ₹2,000 Udhar Khata
    [Authorize(Roles = "Teacher,Admin")]
    [HttpPut("payment-settings")]
    public async Task<IActionResult> UpdatePaymentSettings([FromBody] UpdatePaymentSettingsRequest dto)
    {
        var tp = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == CurrentUserId);
        if (tp == null) return NotFound(new { message = "Teacher profile not found." });

        tp.PaymentQrUrl = dto.PaymentQrUrl?.Trim();
        tp.PaymentUpiId = dto.PaymentUpiId?.Trim() ?? "";
        tp.PaymentPhone = dto.PaymentPhone?.Trim() ?? "";
        tp.PaymentApprovalMessage = dto.PaymentApprovalMessage?.Trim() ?? "";

        await _db.SaveChangesAsync();
        return Ok(new
        {
            message = "Teacher UPI / QR payment settings saved!",
            paymentQrUrl = tp.PaymentQrUrl ?? "",
            paymentUpiId = tp.PaymentUpiId,
            paymentPhone = tp.PaymentPhone,
            paymentApprovalMessage = tp.PaymentApprovalMessage
        });
    }

    [HttpGet("payment-proofs")]
    public async Task<IActionResult> GetStudentPaymentProofs()
    {
        var tid = CurrentUserId;
        var list = await (
            from p in _db.ManualPaymentProofs
            join s in _db.Users on p.PayerUserId equals s.Id into sJoin
            from s in sJoin.DefaultIfEmpty()
            where p.PayeeType == "Teacher" && p.PayeeTeacherId == tid
            orderby p.CreatedAt descending
            select new
            {
                p.Id,
                p.PayerUserId,
                studentName = s != null ? s.FullName : $"Student #{p.PayerUserId}",
                studentMobile = s != null ? s.MobileNumber : "",
                p.ItemType,
                p.ItemId,
                p.ItemTitle,
                p.Amount,
                p.CommissionAmount,
                p.ScreenshotUrl,
                p.PayerUpiId,
                p.PayerPhone,
                p.TransactionRef,
                p.Status,
                p.ReviewNote,
                p.CreatedAt,
                p.ReviewedAt
            }
        ).Take(200).ToListAsync();

        return Ok(list);
    }

    [Authorize(Roles = "Teacher,Admin")]
    [HttpPost("payment-proofs/{id}/review")]
    public async Task<IActionResult> ReviewStudentPaymentProof(ulong id, [FromBody] ReviewPaymentProofRequest dto)
    {
        var tid = CurrentUserId;
        var proof = await _db.ManualPaymentProofs.FirstOrDefaultAsync(p => p.Id == id && p.PayeeType == "Teacher" && p.PayeeTeacherId == tid);
        if (proof == null) return NotFound(new { message = "Payment proof not found." });

        if (!string.Equals(proof.Status, "Pending", StringComparison.OrdinalIgnoreCase))
            return BadRequest(new { message = $"This payment proof has already been {proof.Status}." });

        var tp = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == tid);
        if (tp == null) return NotFound(new { message = "Teacher profile not found." });

        var isApprove = string.Equals(dto.Decision, "Approve", StringComparison.OrdinalIgnoreCase)
            || string.Equals(dto.Decision, "Approved", StringComparison.OrdinalIgnoreCase);

        if (isApprove && tp.UdharKhataBalance + proof.CommissionAmount > tp.UdharKhataLimit)
        {
            return BadRequest(new
            {
                code = "UDHAR_LIMIT_EXCEEDED",
                message = $"Udhar Khata ₹{tp.UdharKhataLimit:0} limit reached! Please pay your pending 10% commission (₹{tp.UdharKhataBalance:0}) to Admin first to approve more students."
            });
        }

        var strategy = _db.Database.CreateExecutionStrategy();
        await strategy.ExecuteAsync(async () =>
        {
            await using var tx = await _db.Database.BeginTransactionAsync();

            if (isApprove)
            {
                proof.Status = "Approved";
                proof.ReviewNote = dto.ReviewNote;
                proof.ReviewedAt = DateTime.UtcNow;

                tp.UdharKhataBalance += proof.CommissionAmount;
                tp.WalletBalance += Math.Max(0m, proof.Amount - proof.CommissionAmount);

                _db.StudentSubscriptions.Add(new StudentSubscription
                {
                    StudentId = proof.PayerUserId,
                    ItemType = proof.ItemType,
                    ItemId = proof.ItemId ?? 0,
                    TeacherId = tid,
                    ItemTitle = proof.ItemTitle,
                    AmountPaid = proof.Amount,
                    PaymentReference = proof.TransactionRef ?? $"UPI_TCH_{proof.Id}",
                    SubscribedAt = DateTime.UtcNow,
                    ExpiresAt = DateTime.UtcNow.AddMonths(1),
                    IsActive = true
                });

                if (proof.ItemType == "Batch" && proof.ItemId.HasValue)
                {
                    var enrolled = await _db.BatchEnrollments.FirstOrDefaultAsync(e => e.BatchId == proof.ItemId.Value && e.StudentId == proof.PayerUserId);
                    if (enrolled == null)
                    {
                        _db.BatchEnrollments.Add(new BatchEnrollment
                        {
                            BatchId = proof.ItemId.Value,
                            StudentId = proof.PayerUserId,
                            PaymentStatus = "Paid"
                        });
                    }
                    else
                    {
                        enrolled.PaymentStatus = "Paid";
                    }
                }

                _db.PaymentTransactions.Add(new PaymentTransaction
                {
                    PayerUserId = proof.PayerUserId,
                    PayeeTeacherId = tid,
                    BatchId = proof.ItemType == "Batch" ? proof.ItemId : null,
                    PaymentType = proof.ItemType,
                    GrossAmount = proof.Amount,
                    PlatformCommission = proof.CommissionAmount,
                    NetTeacherAmount = Math.Max(0m, proof.Amount - proof.CommissionAmount),
                    GatewayReference = proof.TransactionRef ?? $"UPI_TCH_{proof.Id}",
                    Status = "Paid"
                });
            }
            else
            {
                proof.Status = "Rejected";
                proof.ReviewNote = dto.ReviewNote;
                proof.ReviewedAt = DateTime.UtcNow;
            }

            await _db.SaveChangesAsync();
            await tx.CommitAsync();
        });
        return Ok(new
        {
            message = isApprove
                ? $"Payment approved! Student unlocked & ₹{proof.CommissionAmount:0.00} added to Udhar Khata."
                : "Payment proof rejected.",
            proof,
            udharKhataBalance = tp.UdharKhataBalance,
            udharKhataLimit = tp.UdharKhataLimit
        });
    }

    // 23. Student Doubts (Live + Offline Photo Doubts) & Session Attendance
    [HttpGet("photo-doubts")]
    public async Task<IActionResult> GetTeacherDoubts()
    {
        var tid = CurrentUserId;
        var list = await (
            from d in _db.StudentDoubts
            join s in _db.Users on d.StudentId equals s.Id into sJoin
            from s in sJoin.DefaultIfEmpty()
            where d.TeacherId == tid
            orderby d.CreatedAt descending
            select new
            {
                d.Id,
                d.StudentId,
                studentName = s != null ? s.FullName : $"Student #{d.StudentId}",
                d.BatchId,
                d.LiveSessionId,
                d.QuestionText,
                d.PhotoUrl,
                d.TeacherReply,
                d.ReplyPhotoUrl,
                d.Status,
                d.CreatedAt
            }
        ).Take(150).ToListAsync();

        return Ok(list);
    }

    [HttpPost("photo-doubts/{id}/reply")]
    public async Task<IActionResult> ReplyStudentDoubt(ulong id, [FromBody] ReplyStudentDoubtRequest dto)
    {
        var doubt = await _db.StudentDoubts.FirstOrDefaultAsync(d => d.Id == id && d.TeacherId == CurrentUserId);
        if (doubt == null) return NotFound(new { message = "Doubt not found." });

        doubt.TeacherReply = dto.TeacherReply.Trim();
        if (!string.IsNullOrWhiteSpace(dto.ReplyPhotoUrl)) doubt.ReplyPhotoUrl = dto.ReplyPhotoUrl.Trim();
        doubt.Status = "Resolved";
        await _db.SaveChangesAsync();
        return Ok(new { message = "Doubt reply sent!", doubt });
    }

    [HttpGet("sessions/{sessionId}/attendance")]
    public async Task<IActionResult> GetTeacherSessionAttendance(ulong sessionId)
    {
        var records = await (
            from a in _db.SessionAttendances
            join u in _db.Users on a.StudentId equals u.Id into uJoin
            from u in uJoin.DefaultIfEmpty()
            where a.BatchSessionId == sessionId
            orderby a.SessionDate descending
            select new
            {
                a.Id,
                a.StudentId,
                studentName = u != null ? u.FullName : $"Student #{a.StudentId}",
                a.Status,
                a.SessionDate
            }
        ).ToListAsync();
        return Ok(new { presentCount = records.Count(r => r.Status == "Present"), records });
    }

    private bool IsAdminRole => User.IsInRole("Admin") || User.IsInRole("SuperAdmin");

    // 24. Owner-Scoped Soft-Delete Endpoints (preserves full archive & timestamps for Admin)
    [HttpDelete("batches/{id}")]
    [HttpPost("batches/{id}/delete")]
    public async Task<IActionResult> DeleteBatch(ulong id)
    {
        var batch = await _db.CourseBatches.FirstOrDefaultAsync(b => b.Id == id && (b.TeacherId == CurrentUserId || IsAdminRole));
        if (batch == null) return NotFound(new { message = "Batch not found or not owned by you." });

        var roleLabel = IsAdminRole ? "Admin" : "Teacher";
        var now = DateTime.UtcNow;
        await _db.Database.CreateExecutionStrategy().ExecuteAsync(async () =>
        {
            await using var tx = await _db.Database.BeginTransactionAsync();
            var folders = await _db.BatchSubjectFolders.Where(f => f.BatchId == id).ToListAsync();
            var folderIds = folders.Select(f => f.Id).ToList();
            if (folderIds.Count > 0)
            {
                var items = await _db.BatchPlaylistItems.Where(i => folderIds.Contains(i.FolderId)).ToListAsync();
                foreach (var it in items)
                {
                    it.IsDeleted = true;
                    it.DeletedAt = now;
                    it.DeletedByRole = roleLabel;
                }
                foreach (var f in folders)
                {
                    f.IsDeleted = true;
                    f.DeletedAt = now;
                    f.DeletedByRole = roleLabel;
                }
            }

            batch.IsActive = false;
            batch.IsDeleted = true;
            batch.DeletedAt = now;
            batch.DeletedByRole = roleLabel;
            await _db.SaveChangesAsync();
            await tx.CommitAsync();
        });
        return Ok(new { deleted = true, message = "Batch moved to archive (soft-deleted)." });
    }

    [HttpDelete("batches/folders/{id}")]
    [HttpPost("batches/folders/{id}/delete")]
    public async Task<IActionResult> DeleteBatchFolder(ulong id)
    {
        var folder = await _db.BatchSubjectFolders.FirstOrDefaultAsync(f => f.Id == id);
        if (folder == null) return NotFound(new { message = "Folder not found." });

        var ownsBatch = IsAdminRole || await _db.CourseBatches.AnyAsync(b => b.Id == folder.BatchId && b.TeacherId == CurrentUserId);
        if (!ownsBatch) return Forbid();

        var roleLabel = IsAdminRole ? "Admin" : "Teacher";
        var now = DateTime.UtcNow;
        await _db.Database.CreateExecutionStrategy().ExecuteAsync(async () =>
        {
            await using var tx = await _db.Database.BeginTransactionAsync();
            var items = await _db.BatchPlaylistItems.Where(i => i.FolderId == id).ToListAsync();
            foreach (var it in items)
            {
                it.IsDeleted = true;
                it.DeletedAt = now;
                it.DeletedByRole = roleLabel;
            }
            folder.IsDeleted = true;
            folder.DeletedAt = now;
            folder.DeletedByRole = roleLabel;
            await _db.SaveChangesAsync();
            await tx.CommitAsync();
        });
        return Ok(new { deleted = true, message = "Folder deleted." });
    }

    [HttpDelete("batches/items/{id}")]
    [HttpPost("batches/items/{id}/delete")]
    [HttpPost("batches/playlist-items/{id}/delete")]
    public async Task<IActionResult> DeleteBatchPlaylistItem(ulong id)
    {
        var item = await _db.BatchPlaylistItems.FirstOrDefaultAsync(i => i.Id == id);
        if (item == null) return NotFound(new { message = "Playlist item not found." });

        var folder = await _db.BatchSubjectFolders.FirstOrDefaultAsync(f => f.Id == item.FolderId);
        var ownsBatch = IsAdminRole || (folder != null && await _db.CourseBatches.AnyAsync(b => b.Id == folder.BatchId && b.TeacherId == CurrentUserId));
        if (!ownsBatch) return Forbid();

        item.IsDeleted = true;
        item.DeletedAt = DateTime.UtcNow;
        item.DeletedByRole = IsAdminRole ? "Admin" : "Teacher";
        await _db.SaveChangesAsync();
        return Ok(new { deleted = true, message = "Playlist item deleted." });
    }

    [HttpDelete("live-sessions/{id}")]
    [HttpPost("live-sessions/{id}/delete")]
    public async Task<IActionResult> DeleteLiveSession(ulong id)
    {
        var session = await _db.BatchLiveSessions.FirstOrDefaultAsync(s => s.Id == id);
        if (session == null) return NotFound(new { message = "Live session not found." });

        var ownsBatch = IsAdminRole || await _db.CourseBatches.AnyAsync(b => b.Id == session.BatchId && b.TeacherId == CurrentUserId);
        if (!ownsBatch) return Forbid();

        await _db.Database.CreateExecutionStrategy().ExecuteAsync(async () =>
        {
            await using var tx = await _db.Database.BeginTransactionAsync();
            var att = await _db.SessionAttendances.Where(a => a.BatchSessionId == id).ToListAsync();
            _db.SessionAttendances.RemoveRange(att);
            var doubts = await _db.StudentDoubts.Where(d => d.LiveSessionId == id).ToListAsync();
            _db.StudentDoubts.RemoveRange(doubts);
            _db.BatchLiveSessions.Remove(session);
            await _db.SaveChangesAsync();
            await tx.CommitAsync();
        });
        return Ok(new { deleted = true, message = "Live session deleted." });
    }

    [HttpDelete("study-materials/{id}")]
    [HttpPost("study-materials/{id}/delete")]
    public async Task<IActionResult> DeleteStudyMaterial(ulong id)
    {
        var mat = await _db.StudyMaterials.FirstOrDefaultAsync(m => m.Id == id && (m.TeacherId == CurrentUserId || IsAdminRole));
        if (mat == null) return NotFound(new { message = "Study material not found or not owned by you." });

        mat.IsActive = false;
        mat.IsDeleted = true;
        mat.DeletedAt = DateTime.UtcNow;
        mat.DeletedByRole = IsAdminRole ? "Admin" : "Teacher";
        await _db.SaveChangesAsync();
        return Ok(new { deleted = true, message = "Study material deleted." });
    }

    [HttpDelete("mock-tests/{id}")]
    [HttpPost("mock-tests/{id}/delete")]
    public async Task<IActionResult> DeleteMockTest(ulong id)
    {
        var test = await _db.WeeklyMockTests.FirstOrDefaultAsync(t => t.Id == id && (t.TeacherId == CurrentUserId || IsAdminRole));
        if (test == null) return NotFound(new { message = "Mock test not found or not owned by you." });

        test.IsActive = false;
        test.IsDeleted = true;
        test.DeletedAt = DateTime.UtcNow;
        test.DeletedByRole = IsAdminRole ? "Admin" : "Teacher";
        await _db.SaveChangesAsync();
        return Ok(new { deleted = true, message = "Mock test deleted." });
    }

    [HttpDelete("mock-tests/questions/{id}")]
    [HttpPost("mock-tests/questions/{id}/delete")]
    public async Task<IActionResult> DeleteMockTestQuestion(ulong id)
    {
        var question = await _db.TestQuestions.FirstOrDefaultAsync(q => q.Id == id);
        if (question == null) return NotFound(new { message = "Question not found." });

        var ownsTest = IsAdminRole || await _db.WeeklyMockTests.AnyAsync(t => t.Id == question.TestId && t.TeacherId == CurrentUserId);
        if (!ownsTest) return Forbid();

        await _db.Database.CreateExecutionStrategy().ExecuteAsync(async () =>
        {
            await using var tx = await _db.Database.BeginTransactionAsync();
            _db.TestQuestions.Remove(question);
            await _db.SaveChangesAsync();
            await tx.CommitAsync();
        });
        return Ok(new { deleted = true, message = "Question deleted." });
    }

    // 25. Teacher Request Premium Listing for Batch or Mock Test
    [HttpPost("request-premium/{itemType}/{id}")]
    public async Task<IActionResult> RequestPremiumListing(string itemType, ulong id)
    {
        if (string.Equals(itemType, "batch", StringComparison.OrdinalIgnoreCase))
        {
            var b = await _db.CourseBatches.FirstOrDefaultAsync(x => x.Id == id && x.TeacherId == CurrentUserId);
            if (b == null) return NotFound(new { message = "Batch not found." });
            b.PromotionStatus = "pending";
            b.PromotedFromTeacherId = CurrentUserId;
        }
        else if (string.Equals(itemType, "mocktest", StringComparison.OrdinalIgnoreCase))
        {
            var t = await _db.WeeklyMockTests.FirstOrDefaultAsync(x => x.Id == id && x.TeacherId == CurrentUserId);
            if (t == null) return NotFound(new { message = "Mock test not found." });
            t.PromotionStatus = "pending";
            t.PromotedFromTeacherId = CurrentUserId;
        }
        else return BadRequest(new { message = "Invalid item type." });

        await _db.SaveChangesAsync();
        return Ok(new { message = "Premium listing request sent to Admin!" });
    }
}
