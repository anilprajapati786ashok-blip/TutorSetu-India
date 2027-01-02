using System.Security.Claims;
using System.Text.Json;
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
public class AdminController : ControllerBase
{
    private readonly TutorSetuDbContext _db;
    private readonly AiStudioService _ai;
    private readonly IWebHostEnvironment _env;

    public AdminController(TutorSetuDbContext db, AiStudioService ai, IWebHostEnvironment env)
    {
        _db = db;
        _ai = ai;
        _env = env;
    }

    private ulong CurrentAdminId => ulong.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : 1;

    // 1. Live KPIs + City-wise & Subject-wise Demand vs Supply
    [HttpGet("overview")]
    [HttpGet("dashboard")]
    public async Task<IActionResult> GetOverview()
    {
        var totalStudents = await _db.Users.CountAsync(u => u.Role == "Student" || u.Role == "Parent");
        var totalTeachers = await _db.Users.CountAsync(u => u.Role == "Teacher");
        var verifiedTeachers = await _db.TeacherProfiles.CountAsync(t => t.VerificationStatus == "Verified");
        var pendingVerifications = await _db.TeacherProfiles.CountAsync(t => t.VerificationStatus == "Submitted" || t.VerificationStatus == "UnderReview");
        var activeTuitions = await _db.TuitionConnections.CountAsync(c => c.Status == "Active");
        var unmatchedCount = await _db.TuitionRequirements.CountAsync(r => r.Status == "Unmatched" || r.Status == "Open");
        var monthlyRevenue = await _db.PaymentTransactions.Where(p => p.Status == "Paid").SumAsync(p => (decimal?)p.GrossAmount) ?? 0m;
        var platformCommission = await _db.PaymentTransactions.Where(p => p.Status == "Paid").SumAsync(p => (decimal?)p.PlatformCommission) ?? 0m;
        var openComplaints = await _db.ComplaintsDisputes.CountAsync(c => c.Status == "Open");
        var pendingPayoutCount = await _db.TeacherPayouts.CountAsync(p => p.Status == "Requested");
        var activeBatches = await _db.CourseBatches.CountAsync(b => b.IsActive);

        // City-wise & Subject-wise demand vs supply analytics
        var requirements = await _db.TuitionRequirements.ToListAsync();
        var teachers = await _db.TeacherProfiles.ToListAsync();

        var cityAnalytics = requirements
            .GroupBy(r => r.City ?? "Unknown")
            .Select(g => new
            {
                city = g.Key,
                studentDemand = g.Count(),
                teacherSupply = teachers.Count()
            })
            .OrderByDescending(x => x.studentDemand)
            .Take(10);

        var subjectAnalytics = requirements
            .GroupBy(r => r.Subject ?? "General")
            .Select(g => new
            {
                subject = g.Key,
                studentDemand = g.Count()
            })
            .OrderByDescending(x => x.studentDemand)
            .Take(10);

        var leadTotal = await _db.TutorMatches.CountAsync();
        var leadAccepted = await _db.TutorMatches.CountAsync(m => m.LeadStatus == "Accepted" || m.LeadStatus == "DemoBooked");
        var leadConversionRate = leadTotal > 0 ? Math.Round((decimal)leadAccepted * 100m / leadTotal, 1) : 0m;

        var monthlyRevenueTrend = monthlyRevenue > 0
            ? new[]
            {
                new { month = DateTime.UtcNow.ToString("MMM"), revenue = monthlyRevenue, commission = platformCommission }
            }
            : Array.Empty<object>();

        return Ok(new
        {
            totalStudents,
            totalTeachers,
            verifiedTeachers,
            pendingVerifications,
            activeTuitions,
            unmatchedRequirements = unmatchedCount,
            monthlyRevenue,
            platformCommission,
            openComplaints,
            pendingPayoutCount,
            activeBatches,
            leadConversionRate,
            monthlyRevenueTrend,
            cityAnalytics,
            subjectAnalytics
        });
    }

    // 2. Unmatched Requirements & Manual Shortlist / Assign
    [HttpGet("unmatched-requirements")]
    public async Task<IActionResult> GetUnmatchedRequirements()
    {
        var unmatched = await (
            from r in _db.TuitionRequirements
            join s in _db.Users on r.StudentId equals s.Id
            where r.Status == "Unmatched" || r.Status == "Open"
            orderby r.CreatedAt descending
            select new
            {
                r.Id,
                r.StudentId,
                studentName = s.FullName,
                studentMobile = s.MobileNumber,
                r.Subject,
                r.ClassGrade,
                r.TeachingMode,
                r.City,
                r.Locality,
                r.BudgetMin,
                r.BudgetMax,
                r.PreferredTiming,
                r.Notes,
                r.Status,
                r.CreatedAt
            }
        ).ToListAsync();

        var citySubjectDemand = unmatched
            .GroupBy(r => new { r.City, r.Subject })
            .Select(g => new { g.Key.City, g.Key.Subject, demandCount = g.Count() })
            .OrderByDescending(x => x.demandCount);

        return Ok(new { unmatched, citySubjectDemand });
    }

    [HttpPost("unmatched-requirements/{id}/assign")]
    public async Task<IActionResult> ManuallyAssignTutor(ulong id, [FromBody] ManualAssignRequirementRequest dto)
    {
        var req = await _db.TuitionRequirements.FirstOrDefaultAsync(r => r.Id == id);
        if (req == null) return NotFound(new { message = "Requirement not found." });

        var teacher = await _db.Users.FirstOrDefaultAsync(u => u.Id == dto.TeacherId && u.Role == "Teacher");
        if (teacher == null) return BadRequest(new { message = "Teacher not found." });

        req.Status = "Matched";

        var match = await _db.TutorMatches.FirstOrDefaultAsync(m => m.RequirementId == id && m.TeacherId == dto.TeacherId);
        if (match == null)
        {
            match = new TutorMatch
            {
                RequirementId = id,
                TeacherId = dto.TeacherId,
                TotalScore = 95m,
                SubjectScore = 30m,
                GradeScore = 20m,
                LocationScore = 15m,
                TimingScore = 10m,
                BudgetScore = 10m,
                RatingScore = 10m,
                LeadStatus = "SentToTeacher"
            };
            _db.TutorMatches.Add(match);
        }
        else
        {
            match.LeadStatus = "SentToTeacher";
        }

        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = "Manual_Tutor_Assigned",
            TargetEntity = "tuition_requirements",
            TargetId = req.Id,
            DetailsJson = JsonSerializer.Serialize(new { req.Id, dto.TeacherId, teacher.FullName })
        });

        await _db.SaveChangesAsync();
        return Ok(new { message = $"Tutor {teacher.FullName} assigned to Requirement #{req.Id} successfully." });
    }

    // 3. Document Verification Queue
    [HttpGet("documents/pending")]
    [HttpGet("documents-queue")]
    public async Task<IActionResult> GetPendingDocuments()
    {
        var docs = await (
            from d in _db.TeacherDocuments
            join u in _db.Users on d.TeacherId equals u.Id into uJoin
            from u in uJoin.DefaultIfEmpty()
            join tp in _db.TeacherProfiles on d.TeacherId equals tp.UserId into tpJoin
            from tp in tpJoin.DefaultIfEmpty()
            where d.ReviewStatus == "Pending"
            orderby d.UploadedAt descending
            select new
            {
                d.Id,
                d.TeacherId,
                teacherName = u != null ? u.FullName : "Unknown Teacher",
                mobile = u != null ? u.MobileNumber : "",
                city = u != null ? (u.City ?? "") : "",
                qualification = tp != null ? tp.Qualification : null,
                d.DocumentType,
                docType = d.DocumentType,
                d.FileUrl,
                docUrl = d.FileUrl,
                status = d.ReviewStatus,
                d.UploadedAt
            }
        ).ToListAsync();

        return Ok(docs);
    }

    [HttpPost("documents/{docId}/review")]
    [HttpPost("documents-queue/{docId}/review")]
    public async Task<IActionResult> ReviewDocument(ulong docId, [FromBody] ReviewDocumentRequest dto)
    {
        var doc = await _db.TeacherDocuments.FirstOrDefaultAsync(d => d.Id == docId);
        if (doc == null) return NotFound();

        var isApprove = string.Equals(dto.Decision, "Approve", StringComparison.OrdinalIgnoreCase)
            || string.Equals(dto.Decision, "Approved", StringComparison.OrdinalIgnoreCase);
        doc.ReviewStatus = isApprove ? "Approved" : "Rejected";
        doc.RejectionReason = dto.RejectionReason;
        doc.ReviewedByAdminId = CurrentAdminId;
        doc.ReviewedAt = DateTime.UtcNow;

        var tp = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == doc.TeacherId);
        if (tp != null && doc.ReviewStatus == "Approved")
        {
            if (doc.DocumentType == "GovernmentID") tp.IsIdVerified = true;
            if (doc.DocumentType == "QualificationCertificate") tp.IsQualificationVerified = true;
            if (doc.DocumentType == "BackgroundCheck") tp.IsBackgroundVerified = true;
            if (tp.IsIdVerified && tp.IsQualificationVerified) tp.VerificationStatus = "Verified";
        }

        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = $"Document_{doc.ReviewStatus}",
            TargetEntity = "teacher_documents",
            TargetId = doc.Id,
            DetailsJson = JsonSerializer.Serialize(new { doc.TeacherId, doc.DocumentType, dto.RejectionReason })
        });

        await _db.SaveChangesAsync();
        return Ok(new { message = $"Document {doc.ReviewStatus}.", teacherVerificationStatus = tp?.VerificationStatus });
    }

    // 4. Users Management (Search/Filter Students & Teachers, Suspend/Reactivate)
    [HttpGet("users")]
    public async Task<IActionResult> GetUsers([FromQuery] string? role, [FromQuery] string? search, [FromQuery] string? city)
    {
        var query = _db.Users.AsQueryable();
        if (!string.IsNullOrWhiteSpace(role))
        {
            var r = role.Trim().ToLower();
            query = query.Where(u => u.Role != null && u.Role.ToLower() == r);
        }
        else
        {
            query = query.Where(u => u.Role != null && (u.Role.ToLower() == "student" || u.Role.ToLower() == "parent" || u.Role.ToLower() == "teacher"));
        }

        if (!string.IsNullOrWhiteSpace(city))
            query = query.Where(u => (u.City ?? "").Contains(city));

        if (!string.IsNullOrWhiteSpace(search))
        {
            query = query.Where(u =>
                (u.FullName ?? "").Contains(search) ||
                (u.MobileNumber ?? "").Contains(search) ||
                (u.Email != null && u.Email.Contains(search)));
        }

        var enriched = await (
            from u in query
            join tp in _db.TeacherProfiles on u.Id equals tp.UserId into tpJoin
            from tp in tpJoin.DefaultIfEmpty()
            join sp in _db.StudentProfiles on u.Id equals sp.UserId into spJoin
            from sp in spJoin.DefaultIfEmpty()
            orderby u.Id descending
            select new
            {
                u.Id,
                u.FullName,
                u.MobileNumber,
                u.Email,
                u.Role,
                u.State,
                u.City,
                u.Locality,
                u.IsSuspended,
                u.SuspensionReason,
                u.IsActive,
                u.CreatedAt,
                profilePhotoUrl = u.ProfilePhotoUrl ?? (tp != null ? tp.ProfilePhotoUrl : null),
                resumeUrl = u.Role.ToLower() == "teacher" && tp != null ? tp.ResumeUrl : null,
                subscriptionTier = u.Role.ToLower() == "teacher"
                    ? (tp != null && tp.SubscriptionTier != null ? tp.SubscriptionTier : "Free")
                    : (sp != null && sp.SubscriptionTier != null ? sp.SubscriptionTier : "Free"),
                verificationStatus = u.Role.ToLower() == "teacher"
                    ? (tp != null && tp.VerificationStatus != null ? tp.VerificationStatus : "Pending")
                    : null,
                verificationBadges = u.Role.ToLower() == "teacher" ? new
                {
                    mobileVerified = u.IsMobileVerified,
                    idVerified = tp != null && tp.IsIdVerified,
                    qualificationVerified = tp != null && tp.IsQualificationVerified,
                    backgroundVerified = tp != null && tp.IsBackgroundVerified
                } : null
            }
        ).Take(200).ToListAsync();

        return Ok(enriched);
    }

    [HttpPost("users/{id}/status")]
    [HttpPost("users/{id}/toggle-suspend")]
    public async Task<IActionResult> UpdateUserStatus(ulong id, [FromBody] UpdateUserStatusRequest dto)
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == id);
        if (user == null) return NotFound(new { message = "User not found." });

        user.IsSuspended = dto.IsSuspended;
        user.SuspensionReason = dto.SuspensionReason;
        user.IsActive = !dto.IsSuspended;

        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = dto.IsSuspended ? "User_Suspended" : "User_Reactivated",
            TargetEntity = "users",
            TargetId = user.Id,
            DetailsJson = JsonSerializer.Serialize(new { user.Id, user.FullName, dto.SuspensionReason })
        });

        await _db.SaveChangesAsync();
        return Ok(new { message = $"User {(dto.IsSuspended ? "suspended" : "reactivated")} successfully.", user.Id, user.IsSuspended });
    }

    // 5. Payouts & Commission Reconciliation
    [HttpGet("payouts")]
    public async Task<IActionResult> GetPayoutRequests()
    {
        var payouts = await (
            from p in _db.TeacherPayouts
            join u in _db.Users on p.TeacherId equals u.Id
            join tp in _db.TeacherProfiles on u.Id equals tp.UserId into tpGroup
            from tp in tpGroup.DefaultIfEmpty()
            orderby p.RequestedAt descending
            select new
            {
                p.Id,
                p.TeacherId,
                teacherName = u.FullName,
                teacherMobile = u.MobileNumber,
                p.Amount,
                p.Status,
                p.SettlementReference,
                p.RequestedAt,
                p.ProcessedAt,
                walletBalance = tp != null ? tp.WalletBalance : 0
            }
        ).ToListAsync();

        return Ok(payouts);
    }

    [HttpPost("payouts/{payoutId}/settle")]
    public async Task<IActionResult> SettlePayout(ulong payoutId, [FromQuery] string settlementRef)
    {
        var payout = await _db.TeacherPayouts.FirstOrDefaultAsync(p => p.Id == payoutId);
        if (payout == null) return NotFound();

        payout.Status = "Settled";
        payout.SettlementReference = settlementRef;
        payout.ProcessedByAdminId = CurrentAdminId;
        payout.ProcessedAt = DateTime.UtcNow;

        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = "Payout_Settled",
            TargetEntity = "teacher_payouts",
            TargetId = payout.Id,
            DetailsJson = JsonSerializer.Serialize(new { payout.Amount, settlementRef })
        });

        await _db.SaveChangesAsync();
        return Ok(new { message = "Teacher payout settled.", payout.Id, payout.Status });
    }

    // 6. Complaints, Disputes & Replacement Guarantee Resolution
    [HttpGet("complaints")]
    public async Task<IActionResult> GetComplaints()
    {
        var list = await (
            from c in _db.ComplaintsDisputes
            join r in _db.Users on c.ReporterUserId equals r.Id
            join a in _db.Users on c.AgainstUserId equals a.Id
            orderby c.CreatedAt descending
            select new
            {
                c.Id,
                c.ReporterUserId,
                reporterName = r.FullName,
                reporterRole = r.Role,
                c.AgainstUserId,
                againstName = a.FullName,
                againstRole = a.Role,
                c.Category,
                c.Description,
                c.Status,
                c.ResolutionNotes,
                c.CreatedAt
            }
        ).ToListAsync();

        var replacements = await (
            from rep in _db.ReplacementRequests
            join s in _db.Users on rep.StudentId equals s.Id
            join t in _db.Users on rep.TeacherId equals t.Id
            orderby rep.CreatedAt descending
            select new
            {
                rep.Id,
                rep.ConnectionId,
                studentName = s.FullName,
                teacherName = t.FullName,
                rep.Reason,
                rep.RequestedNewSubject,
                rep.Status,
                rep.AdminNotes,
                rep.CreatedAt
            }
        ).ToListAsync();

        return Ok(new { complaints = list, replacements });
    }

    [HttpPost("complaints/{id}/resolve")]
    public async Task<IActionResult> ResolveComplaint(ulong id, [FromQuery] string resolutionNotes)
    {
        var complaint = await _db.ComplaintsDisputes.FirstOrDefaultAsync(c => c.Id == id);
        if (complaint == null) return NotFound();

        complaint.Status = "Resolved";
        complaint.ResolutionNotes = resolutionNotes;

        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = "Complaint_Resolved",
            TargetEntity = "complaints_disputes",
            TargetId = complaint.Id,
            DetailsJson = JsonSerializer.Serialize(new { complaint.Category, resolutionNotes })
        });

        await _db.SaveChangesAsync();
        return Ok(new { message = "Complaint marked as resolved.", complaint.Id, complaint.Status });
    }

    // 7. Promo Codes CRUD
    [HttpGet("promo-codes")]
    public async Task<IActionResult> GetPromoCodes()
    {
        var promos = await _db.PromoCodes.OrderByDescending(p => p.CreatedAt).ToListAsync();
        return Ok(promos);
    }

    [HttpPost("promo-codes")]
    public async Task<IActionResult> CreatePromoCode([FromBody] CreatePromoCodeRequest dto)
    {
        var exists = await _db.PromoCodes.AnyAsync(p => p.Code == dto.Code.Trim().ToUpper());
        if (exists) return BadRequest(new { message = "Promo code already exists." });

        var promo = new PromoCode
        {
            Code = dto.Code.Trim().ToUpper(),
            DiscountPct = dto.DiscountPct,
            MaxDiscountAmount = dto.MaxDiscountAmount,
            MinOrderAmount = dto.MinOrderAmount,
            ValidUntil = dto.ValidUntil,
            IsActive = true
        };
        _db.PromoCodes.Add(promo);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Promo code created successfully.", promo });
    }

    [HttpPut("promo-codes/{id}/toggle")]
    public async Task<IActionResult> TogglePromoCode(ulong id)
    {
        var promo = await _db.PromoCodes.FirstOrDefaultAsync(p => p.Id == id);
        if (promo == null) return NotFound();

        promo.IsActive = !promo.IsActive;
        await _db.SaveChangesAsync();
        return Ok(new { message = $"Promo code {(promo.IsActive ? "activated" : "deactivated")}.", promo.Id, promo.IsActive });
    }

    // 8. YouTube Live Batches Monitor (includes archived/soft-deleted for Admin transparency)
    [HttpGet("batches-monitor")]
    [HttpGet("batches")]
    public async Task<IActionResult> MonitorBatches()
    {
        var batches = await (
            from b in _db.CourseBatches.IgnoreQueryFilters().AsNoTracking()
            join t in _db.Users.AsNoTracking() on b.TeacherId equals t.Id into tJoin
            from t in tJoin.DefaultIfEmpty()
            orderby b.CreatedAt descending
            select new
            {
                b.Id,
                b.Title,
                b.Subject,
                b.ClassGrade,
                teacherName = t != null ? t.FullName : $"Tutor #{b.TeacherId}",
                b.MonthlyFee,
                b.ScheduleText,
                b.MaxStudents,
                b.IsActive,
                b.IsPremium,
                b.TargetAudience,
                b.IsDeleted,
                b.DeletedAt,
                b.DeletedByRole,
                b.CreatedAt,
                enrolledStudents = _db.BatchEnrollments.Count(e => e.BatchId == b.Id),
                liveSessions = _db.BatchLiveSessions.Where(s => s.BatchId == b.Id).OrderByDescending(s => s.ScheduledAt).ToList()
            }
        ).ToListAsync();

        return Ok(batches);
    }

    // 9. Audit Logs Viewer
    [HttpGet("audit-logs")]
    public async Task<IActionResult> GetAuditLogs()
    {
        var logs = await (
            from a in _db.AuditLogs
            join u in _db.Users on a.ActorAdminId equals u.Id into adminGroup
            from u in adminGroup.DefaultIfEmpty()
            orderby a.CreatedAt descending
            select new
            {
                a.Id,
                actorName = u != null ? u.FullName : "System",
                a.ActionType,
                a.TargetEntity,
                a.TargetId,
                a.DetailsJson,
                a.CreatedAt
            }
        ).Take(150).ToListAsync();

        return Ok(logs);
    }

    // 10. Platform Settings (Subjects, Classes, Cities, Commission %, Replacement Days)
    [HttpGet("settings")]
    public async Task<IActionResult> GetPlatformSettings()
    {
        var list = await _db.PlatformSettings.ToListAsync();
        var dict = list.ToDictionary(s => s.SettingKey, s => s.SettingValue);
        return Ok(dict);
    }

    [HttpPut("settings")]
    public async Task<IActionResult> UpdatePlatformSettings([FromBody] UpdatePlatformSettingsRequest dto)
    {
        foreach (var kv in dto.Settings)
        {
            var existing = await _db.PlatformSettings.FirstOrDefaultAsync(s => s.SettingKey == kv.Key);
            if (existing != null)
            {
                existing.SettingValue = kv.Value;
                existing.UpdatedAt = DateTime.UtcNow;
            }
            else
            {
                _db.PlatformSettings.Add(new PlatformSetting
                {
                    SettingKey = kv.Key,
                    SettingValue = kv.Value,
                    UpdatedAt = DateTime.UtcNow
                });
            }
        }

        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = "PLATFORM_SETTINGS_UPDATED",
            TargetEntity = "PlatformSettings",
            TargetId = 0,
            DetailsJson = JsonSerializer.Serialize(dto.Settings)
        });

        await _db.SaveChangesAsync();
        return Ok(new { message = "Platform settings updated successfully." });
    }

    // 11. Exam Categories & Sub-Categories Manager
    [HttpGet("categories")]
    [HttpGet("catalog-categories")]
    public async Task<IActionResult> GetCatalogCategories()
    {
        var list = await _db.CatalogCategories.OrderBy(c => c.SortOrder).ThenBy(c => c.Id).ToListAsync();
        return Ok(list);
    }

    [HttpPost("categories")]
    [HttpPost("catalog-categories")]
    public async Task<IActionResult> CreateCatalogCategory([FromBody] UpsertCatalogCategoryRequest dto)
    {
        var cat = new CatalogCategory
        {
            ParentName = dto.ParentName.Trim(),
            SubName = dto.SubName.Trim(),
            SubjectsCsv = dto.SubjectsCsv.Trim(),
            SortOrder = dto.SortOrder,
            IsActive = dto.IsActive
        };
        _db.CatalogCategories.Add(cat);
        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = "CATEGORY_CREATED",
            TargetEntity = "catalog_categories",
            TargetId = 0,
            DetailsJson = JsonSerializer.Serialize(new { cat.ParentName, cat.SubName })
        });
        await _db.SaveChangesAsync();
        return Ok(cat);
    }

    [HttpPut("categories/{id}")]
    [HttpPut("catalog-categories/{id}")]
    public async Task<IActionResult> UpdateCatalogCategory(ulong id, [FromBody] UpsertCatalogCategoryRequest dto)
    {
        var cat = await _db.CatalogCategories.FirstOrDefaultAsync(c => c.Id == id);
        if (cat == null) return NotFound();
        cat.ParentName = dto.ParentName.Trim();
        cat.SubName = dto.SubName.Trim();
        cat.SubjectsCsv = dto.SubjectsCsv.Trim();
        cat.SortOrder = dto.SortOrder;
        cat.IsActive = dto.IsActive;
        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = "CATEGORY_UPDATED",
            TargetEntity = "catalog_categories",
            TargetId = id,
            DetailsJson = JsonSerializer.Serialize(new { cat.ParentName, cat.SubName, cat.IsActive })
        });
        await _db.SaveChangesAsync();
        return Ok(cat);
    }

    [HttpDelete("categories/{id}")]
    [HttpDelete("catalog-categories/{id}")]
    public async Task<IActionResult> DeleteCatalogCategory(ulong id)
    {
        var cat = await _db.CatalogCategories.FirstOrDefaultAsync(c => c.Id == id);
        if (cat == null) return NotFound();
        _db.CatalogCategories.Remove(cat);
        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = "CATEGORY_DELETED",
            TargetEntity = "catalog_categories",
            TargetId = id,
            DetailsJson = JsonSerializer.Serialize(new { cat.ParentName, cat.SubName })
        });
        await _db.SaveChangesAsync();
        return Ok(new { message = "Category deleted." });
    }

    // 12. Student & Teacher Premium Plans Manager
    [HttpGet("premium-plans")]
    public async Task<IActionResult> GetPremiumPlans()
    {
        var plans = await _db.StudentPremiumPlans.OrderBy(p => p.TargetRole).ThenBy(p => p.Price).ToListAsync();
        return Ok(plans);
    }

    [HttpPost("premium-plans")]
    public async Task<IActionResult> CreatePremiumPlan([FromBody] UpsertPremiumPlanRequest dto)
    {
        var plan = new StudentPremiumPlan
        {
            PlanName = dto.PlanName.Trim(),
            TargetRole = string.IsNullOrWhiteSpace(dto.TargetRole) ? "Student" : dto.TargetRole.Trim(),
            DurationMonths = dto.DurationMonths,
            Price = dto.Price,
            AllowsUnlimitedTeacherChat = dto.AllowsUnlimitedTeacherChat,
            FeaturesSummary = dto.FeaturesSummary,
            IsActive = dto.IsActive
        };
        _db.StudentPremiumPlans.Add(plan);
        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = "PREMIUM_PLAN_CREATED",
            TargetEntity = "student_premium_plans",
            TargetId = 0,
            DetailsJson = JsonSerializer.Serialize(new { plan.PlanName, plan.TargetRole, plan.Price })
        });
        await _db.SaveChangesAsync();
        return Ok(plan);
    }

    [HttpPut("premium-plans/{id}")]
    public async Task<IActionResult> UpdatePremiumPlan(ulong id, [FromBody] UpsertPremiumPlanRequest dto)
    {
        var plan = await _db.StudentPremiumPlans.FirstOrDefaultAsync(p => p.Id == id);
        if (plan == null) return NotFound();
        plan.PlanName = dto.PlanName.Trim();
        plan.TargetRole = string.IsNullOrWhiteSpace(dto.TargetRole) ? plan.TargetRole : dto.TargetRole.Trim();
        plan.DurationMonths = dto.DurationMonths;
        plan.Price = dto.Price;
        plan.AllowsUnlimitedTeacherChat = dto.AllowsUnlimitedTeacherChat;
        plan.FeaturesSummary = dto.FeaturesSummary;
        plan.IsActive = dto.IsActive;
        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = "PREMIUM_PLAN_UPDATED",
            TargetEntity = "student_premium_plans",
            TargetId = id,
            DetailsJson = JsonSerializer.Serialize(new { plan.PlanName, plan.Price, plan.IsActive })
        });
        await _db.SaveChangesAsync();
        return Ok(plan);
    }

    [HttpDelete("premium-plans/{id}")]
    public async Task<IActionResult> DeletePremiumPlan(ulong id)
    {
        var plan = await _db.StudentPremiumPlans.FirstOrDefaultAsync(p => p.Id == id);
        if (plan == null) return NotFound();
        _db.StudentPremiumPlans.Remove(plan);
        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = "PREMIUM_PLAN_DELETED",
            TargetEntity = "student_premium_plans",
            TargetId = id,
            DetailsJson = JsonSerializer.Serialize(new { plan.PlanName })
        });
        await _db.SaveChangesAsync();
        return Ok(new { message = "Plan deleted." });
    }

    // 13. Content Moderation (Batches, Study Materials, Mock Tests, Comments — includes Deleted Archive)
    [HttpGet("content-moderation")]
    public async Task<IActionResult> GetContentModeration()
    {
        var batches = await (
            from b in _db.CourseBatches.IgnoreQueryFilters().AsNoTracking()
            join u in _db.Users.AsNoTracking() on b.TeacherId equals u.Id into tg
            from u in tg.DefaultIfEmpty()
            orderby b.CreatedAt descending
            select new
            {
                b.Id,
                b.Title,
                b.Subject,
                b.ClassGrade,
                b.MonthlyFee,
                b.IsActive,
                b.IsDeleted,
                b.DeletedAt,
                b.DeletedByRole,
                b.CreatedAt,
                teacherName = u != null ? u.FullName : "Tutor"
            }
        ).Take(80).ToListAsync();

        var studyMaterials = await _db.StudyMaterials.IgnoreQueryFilters().AsNoTracking()
            .OrderByDescending(m => m.CreatedAt)
            .Take(80)
            .ToListAsync();

        var mockTests = await _db.WeeklyMockTests.IgnoreQueryFilters().AsNoTracking()
            .OrderByDescending(t => t.CreatedAt)
            .Take(80)
            .ToListAsync();

        var comments = await _db.ContentComments.AsNoTracking()
            .OrderByDescending(c => c.CreatedAt)
            .Take(50)
            .ToListAsync();

        return Ok(new { batches, studyMaterials, mockTests, comments });
    }

    [HttpPost("content/{itemType}/{id}/toggle")]
    public async Task<IActionResult> ToggleContentModeration(string itemType, ulong id)
    {
        string actionTaken = "TOGGLED";
        bool newState = false;

        switch (itemType.ToLowerInvariant())
        {
            case "batch":
                var batch = await _db.CourseBatches.FirstOrDefaultAsync(b => b.Id == id);
                if (batch == null) return NotFound();
                batch.IsActive = !batch.IsActive;
                newState = batch.IsActive;
                actionTaken = newState ? "BATCH_ACTIVATED" : "BATCH_HIDDEN";
                break;
            case "studymaterial":
            case "notes":
                var mat = await _db.StudyMaterials.FirstOrDefaultAsync(m => m.Id == id);
                if (mat == null) return NotFound();
                mat.IsActive = !mat.IsActive;
                newState = mat.IsActive;
                actionTaken = newState ? "MATERIAL_ACTIVATED" : "MATERIAL_HIDDEN";
                break;
            case "mocktest":
            case "testseries":
                var test = await _db.WeeklyMockTests.FirstOrDefaultAsync(t => t.Id == id);
                if (test == null) return NotFound();
                test.IsActive = !test.IsActive;
                newState = test.IsActive;
                actionTaken = newState ? "MOCKTEST_ACTIVATED" : "MOCKTEST_HIDDEN";
                break;
            case "comment":
                var comment = await _db.ContentComments.FirstOrDefaultAsync(c => c.Id == id);
                if (comment == null) return NotFound();
                _db.ContentComments.Remove(comment);
                actionTaken = "SPAM_COMMENT_DELETED";
                break;
            default:
                return BadRequest(new { message = "Invalid itemType." });
        }

        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = actionTaken,
            TargetEntity = itemType,
            TargetId = id,
            DetailsJson = JsonSerializer.Serialize(new { itemType, id, newState })
        });
        await _db.SaveChangesAsync();
        return Ok(new { message = $"{itemType} #{id} updated ({actionTaken}).", isActive = newState });
    }

    // 14. Direct Teacher 4-Level Trust Badges Toggle
    [HttpPost("teachers/{teacherId}/verify-badges")]
    public async Task<IActionResult> VerifyTeacherBadges(ulong teacherId, [FromBody] VerifyTeacherBadgesRequest dto)
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == teacherId && u.Role == "Teacher");
        var tp = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == teacherId);
        if (user == null || tp == null) return NotFound(new { message = "Teacher not found." });

        user.IsMobileVerified = dto.MobileVerified;
        tp.IsIdVerified = dto.IdVerified;
        tp.IsQualificationVerified = dto.QualificationVerified;
        tp.IsBackgroundVerified = dto.BackgroundVerified;
        tp.VerificationStatus = (dto.IdVerified && dto.QualificationVerified) ? "Verified" : "Submitted";

        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = "TEACHER_BADGES_UPDATED",
            TargetEntity = "teacher_profiles",
            TargetId = teacherId,
            DetailsJson = JsonSerializer.Serialize(dto)
        });
        await _db.SaveChangesAsync();
        return Ok(new { message = "Teacher verification badges updated!", verificationStatus = tp.VerificationStatus });
    }

    // 15. Admin Payment QR / UPI / Message Settings & Manual Payment Proofs
    [Authorize(Roles = "Admin")]
    [HttpPut("payment-settings")]
    public async Task<IActionResult> UpdateAdminPaymentSettings([FromBody] UpdatePaymentSettingsRequest dto)
    {
        var pairs = new Dictionary<string, string>
        {
            ["admin_payment_qr_url"] = dto.PaymentQrUrl?.Trim() ?? "",
            ["admin_payment_upi_id"] = dto.PaymentUpiId?.Trim() ?? "",
            ["admin_payment_phone"] = dto.PaymentPhone?.Trim() ?? "",
            ["admin_payment_message"] = string.IsNullOrWhiteSpace(dto.PaymentApprovalMessage)
                ? "Payment karne ke baad apna screenshot aur UPI details submit karein. Verification ke baad kuchh hi samay mein aapka access approve ho jayega."
                : dto.PaymentApprovalMessage.Trim()
        };

        foreach (var kv in pairs)
        {
            var existing = await _db.PlatformSettings.FirstOrDefaultAsync(s => s.SettingKey == kv.Key);
            if (existing == null)
                _db.PlatformSettings.Add(new PlatformSetting { SettingKey = kv.Key, SettingValue = kv.Value });
            else
                existing.SettingValue = kv.Value;
        }

        _db.AuditLogs.Add(new AuditLog
        {
            ActorAdminId = CurrentAdminId,
            ActionType = "ADMIN_PAYMENT_SETTINGS_UPDATED",
            TargetEntity = "platform_settings",
            TargetId = 0,
            DetailsJson = JsonSerializer.Serialize(pairs)
        });
        await _db.SaveChangesAsync();
        return Ok(new { message = "Admin UPI / QR payment settings updated!", settings = pairs });
    }

    [HttpGet("payment-proofs")]
    public async Task<IActionResult> GetAllPaymentProofs()
    {
        var list = await (
            from p in _db.ManualPaymentProofs
            join payer in _db.Users on p.PayerUserId equals payer.Id into payerJoin
            from payer in payerJoin.DefaultIfEmpty()
            join teacher in _db.Users on p.PayeeTeacherId equals teacher.Id into teacherJoin
            from teacher in teacherJoin.DefaultIfEmpty()
            orderby p.CreatedAt descending
            select new
            {
                p.Id,
                p.PayerUserId,
                payerName = payer != null ? payer.FullName : $"User #{p.PayerUserId}",
                payerRole = payer != null ? payer.Role : "",
                p.PayeeType,
                p.PayeeTeacherId,
                teacherName = teacher != null ? teacher.FullName : null,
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

    [Authorize(Roles = "Admin")]
    [HttpPost("payment-proofs/{id}/review")]
    public async Task<IActionResult> ReviewPaymentProof(ulong id, [FromBody] ReviewPaymentProofRequest dto)
    {
        var proof = await _db.ManualPaymentProofs.FirstOrDefaultAsync(p => p.Id == id);
        if (proof == null) return NotFound(new { message = "Payment proof not found." });

        if (!string.Equals(proof.Status, "Pending", StringComparison.OrdinalIgnoreCase))
            return BadRequest(new { message = $"This payment proof has already been {proof.Status}." });

        var isApprove = string.Equals(dto.Decision, "Approve", StringComparison.OrdinalIgnoreCase)
            || string.Equals(dto.Decision, "Approved", StringComparison.OrdinalIgnoreCase);

        var strategy = _db.Database.CreateExecutionStrategy();
        await strategy.ExecuteAsync(async () =>
        {
            await using var tx = await _db.Database.BeginTransactionAsync();

            proof.Status = isApprove ? "Approved" : "Rejected";
            proof.ReviewNote = dto.ReviewNote;
            proof.ReviewedAt = DateTime.UtcNow;

            if (isApprove)
            {
                if (string.Equals(proof.PayeeType, "TeacherCommission", StringComparison.OrdinalIgnoreCase))
                {
                    var teacherId = proof.PayeeTeacherId ?? proof.PayerUserId;
                    var tp = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == teacherId);
                    if (tp != null)
                        tp.UdharKhataBalance = Math.Max(0m, tp.UdharKhataBalance - proof.Amount);

                    _db.PaymentTransactions.Add(new PaymentTransaction
                    {
                        PayerUserId = proof.PayerUserId,
                        PayeeTeacherId = teacherId,
                        PaymentType = "UdharKhata",
                        GrossAmount = proof.Amount,
                        PlatformCommission = proof.Amount,
                        NetTeacherAmount = 0m,
                        GatewayReference = proof.TransactionRef ?? $"UPI_KHT_{proof.Id}",
                        Status = "Paid"
                    });
                }
                else
                {
                    // Unlock item for buyer
                    if (string.Equals(proof.ItemType, "TeacherPlan", StringComparison.OrdinalIgnoreCase))
                    {
                        var tp = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == proof.PayerUserId);
                        if (tp != null) tp.SubscriptionTier = string.IsNullOrWhiteSpace(proof.ItemTitle) ? "Pro" : proof.ItemTitle;
                    }
                    else
                    {
                        DateTime? expiresAt = DateTime.UtcNow.AddMonths(1);
                        if ((proof.ItemType == "AppPremium" || proof.ItemType == "StudentPlan") && proof.ItemId.HasValue)
                        {
                            var plan = await _db.StudentPremiumPlans.FirstOrDefaultAsync(p => p.Id == proof.ItemId.Value);
                            if (plan != null) expiresAt = DateTime.UtcNow.AddMonths(plan.DurationMonths);
                        }
                        _db.StudentSubscriptions.Add(new StudentSubscription
                        {
                            StudentId = proof.PayerUserId,
                            ItemType = proof.ItemType,
                            ItemId = proof.ItemId ?? 0,
                            TeacherId = proof.PayeeTeacherId,
                            ItemTitle = proof.ItemTitle,
                            AmountPaid = proof.Amount,
                            PaymentReference = proof.TransactionRef ?? $"UPI_ADM_{proof.Id}",
                            SubscribedAt = DateTime.UtcNow,
                            ExpiresAt = expiresAt,
                            IsActive = true
                        });

                        if (string.Equals(proof.ItemType, "Batch", StringComparison.OrdinalIgnoreCase) && proof.ItemId.HasValue)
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
                    }

                    // Commission split & automatic Teacher Payout Queue entry
                    decimal? overridePct = null;
                    if (string.Equals(proof.ItemType, "Batch", StringComparison.OrdinalIgnoreCase) && proof.ItemId.HasValue)
                    {
                        var b = await _db.CourseBatches.AsNoTracking().FirstOrDefaultAsync(x => x.Id == proof.ItemId.Value);
                        overridePct = b?.CommissionPercent;
                    }
                    else if (string.Equals(proof.ItemType, "MockTest", StringComparison.OrdinalIgnoreCase) && proof.ItemId.HasValue)
                    {
                        var mt = await _db.WeeklyMockTests.AsNoTracking().FirstOrDefaultAsync(x => x.Id == proof.ItemId.Value);
                        overridePct = mt?.CommissionPercent;
                    }

                    var globalComm = await _db.PlatformSettings.AsNoTracking().FirstOrDefaultAsync(s => s.SettingKey == "default_commission_pct");
                    var defaultPct = decimal.TryParse(globalComm?.SettingValue, out var dp) ? dp : 10m;
                    var effectivePct = overridePct ?? defaultPct;

                    var adminCommission = proof.PayeeTeacherId.HasValue
                        ? Math.Round(proof.Amount * (effectivePct / 100m), 2)
                        : proof.Amount;
                    var teacherNet = proof.PayeeTeacherId.HasValue
                        ? Math.Max(0m, proof.Amount - adminCommission)
                        : 0m;

                    _db.PaymentTransactions.Add(new PaymentTransaction
                    {
                        PayerUserId = proof.PayerUserId,
                        PayeeTeacherId = proof.PayeeTeacherId,
                        BatchId = proof.ItemType == "Batch" ? proof.ItemId : null,
                        PaymentType = proof.ItemType,
                        GrossAmount = proof.Amount,
                        PlatformCommission = adminCommission,
                        NetTeacherAmount = teacherNet,
                        GatewayReference = proof.TransactionRef ?? $"UPI_ADM_{proof.Id}",
                        Status = "Paid"
                    });

                    if (proof.PayeeTeacherId.HasValue && teacherNet > 0m)
                    {
                        _db.TeacherPayouts.Add(new TeacherPayout
                        {
                            TeacherId = proof.PayeeTeacherId.Value,
                            Amount = teacherNet,
                            GrossAmount = proof.Amount,
                            CommissionAmount = adminCommission,
                            PaymentProofId = proof.Id,
                            ItemTitle = proof.ItemTitle,
                            Status = "Pending",
                            RequestedAt = DateTime.UtcNow
                        });
                    }

                    // Auto-send verified payment notification using editable Admin template
                    var payerUser = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == proof.PayerUserId);
                    var payTpl = await _db.AdminMessageTemplates.AsNoTracking()
                        .FirstOrDefaultAsync(t => t.TemplateKey == "payment_verified_student" && t.IsActive);
                    if (payTpl != null)
                    {
                        var notifMsg = payTpl.BodyTemplate
                            .Replace("{student_name}", payerUser?.FullName ?? "Learner")
                            .Replace("{item_title}", proof.ItemTitle)
                            .Replace("{amount}", proof.Amount.ToString("0.##"));
                        _db.Notifications.Add(new AppNotification
                        {
                            UserId = proof.PayerUserId,
                            TargetRole = string.Equals(proof.ItemType, "TeacherPlan", StringComparison.OrdinalIgnoreCase)
                                ? "teacher"
                                : (payerUser?.Role ?? "student").ToLowerInvariant(),
                            Title = payTpl.Title,
                            Message = notifMsg,
                            Type = "payment",
                            CreatedAt = DateTime.UtcNow
                        });
                    }
                }
            }

            _db.AuditLogs.Add(new AuditLog
            {
                ActorAdminId = CurrentAdminId,
                ActionType = $"PAYMENT_PROOF_{proof.Status.ToUpper()}",
                TargetEntity = "manual_payment_proofs",
                TargetId = proof.Id,
                DetailsJson = JsonSerializer.Serialize(new { proof.PayeeType, proof.ItemType, proof.Amount, dto.ReviewNote })
            });
            await _db.SaveChangesAsync();
            await tx.CommitAsync();
        });
        return Ok(new { message = $"Payment proof #{proof.Id} verified & unlocked ({proof.Status}).", proof });
    }

    // =========================================================================
    // 15. Admin Premium Catalog, Nested Folders & Teacher Content Promotion
    // =========================================================================
    [Authorize(Roles = "Admin")]
    [HttpGet("premium-catalog")]
    public async Task<IActionResult> GetPremiumCatalog()
    {
        var batches = await _db.CourseBatches.AsNoTracking()
            .OrderByDescending(b => b.IsPremium)
            .ThenByDescending(b => b.CreatedAt)
            .ToListAsync();
        var batchIds = batches.Select(b => b.Id).ToList();
        var folders = await _db.BatchSubjectFolders.AsNoTracking()
            .Where(f => batchIds.Contains(f.BatchId))
            .OrderBy(f => f.SortOrder)
            .ToListAsync();
        var folderIds = folders.Select(f => f.Id).ToList();
        var items = await _db.BatchPlaylistItems.AsNoTracking()
            .Where(i => folderIds.Contains(i.FolderId))
            .ToListAsync();

        var tests = await _db.WeeklyMockTests.AsNoTracking()
            .Where(t => t.TestSeriesId == null)
            .OrderByDescending(t => t.IsPremium)
            .ThenByDescending(t => t.CreatedAt)
            .ToListAsync();
        var seriesIds = tests.Select(t => t.Id).ToList();
        var tsFolders = seriesIds.Count > 0
            ? await _db.TestSeriesFolders.AsNoTracking().Where(f => seriesIds.Contains(f.TestSeriesId)).OrderBy(f => f.SortOrder).ThenBy(f => f.Id).ToListAsync()
            : new List<TestSeriesFolder>();
        var tsChildTests = seriesIds.Count > 0
            ? await _db.WeeklyMockTests.AsNoTracking().Where(c => c.TestSeriesId != null && seriesIds.Contains(c.TestSeriesId.Value)).OrderBy(c => c.Id).ToListAsync()
            : new List<WeeklyMockTest>();

        var allQIds = seriesIds.Concat(tsChildTests.Select(c => c.Id)).ToList();
        var qCounts = allQIds.Count > 0
            ? await _db.TestQuestions.AsNoTracking().Where(q => allQIds.Contains(q.TestId)).GroupBy(q => q.TestId).Select(g => new { id = g.Key, cnt = g.Count() }).ToDictionaryAsync(x => x.id, x => x.cnt)
            : new Dictionary<ulong, int>();

        var users = await _db.Users.AsNoTracking().ToDictionaryAsync(u => u.Id, u => u.FullName);

        var enrichedBatches = batches.Select(b => new
        {
            b.Id,
            b.TeacherId,
            teacherName = users.GetValueOrDefault(b.TeacherId, "Admin"),
            b.Title,
            b.Subject,
            b.ClassGrade,
            b.Description,
            b.MonthlyFee,
            b.OriginalPrice,
            isFree = b.IsFree || b.MonthlyFee <= 0,
            b.IsActive,
            b.ScheduleText,
            b.ThumbnailUrl,
            b.CategoryName,
            b.SubCategoryName,
            b.TaxonomyPath,
            b.IsPremium,
            b.TargetAudience,
            b.CommissionPercent,
            b.PromotedFromTeacherId,
            b.PromotionStatus,
            folders = folders.Where(f => f.BatchId == b.Id).Select(f => new
            {
                f.Id,
                f.FolderName,
                f.Description,
                f.SortOrder,
                f.ThumbnailUrl,
                f.ParentFolderId,
                items = items.Where(i => i.FolderId == f.Id).OrderBy(i => i.Id).ToList()
            }).ToList()
        }).ToList();

        var enrichedTests = tests.Select(t => new
        {
            t.Id,
            t.TeacherId,
            teacherName = t.TeacherId.HasValue ? users.GetValueOrDefault(t.TeacherId.Value, "Admin") : "Admin",
            t.Title,
            t.Subject,
            t.ClassGrade,
            t.CategoryName,
            t.SubCategoryName,
            t.TaxonomyPath,
            testType = CatalogTaxonomySeeder.NormalizeTestType(t.TestType),
            t.DurationMinutes,
            t.TotalMarks,
            t.ValidityDays,
            t.LanguageLabel,
            t.Price,
            t.OriginalPrice,
            isFree = t.IsFree || t.Price <= 0,
            t.IsActive,
            t.TestPdfUrl,
            t.ThumbnailUrl,
            questionCount = qCounts.GetValueOrDefault(t.Id, 0),
            folderCount = tsFolders.Count(f => f.TestSeriesId == t.Id),
            testCount = tsChildTests.Count(c => c.TestSeriesId == t.Id),
            t.IsPremium,
            t.TargetAudience,
            t.CommissionPercent,
            t.PromotedFromTeacherId,
            t.PromotionStatus,
            folders = tsFolders.Where(f => f.TestSeriesId == t.Id).Select(f => new
            {
                f.Id,
                f.FolderName,
                f.Description,
                f.SortOrder,
                f.ThumbnailUrl,
                tests = tsChildTests.Where(c => c.FolderId == f.Id).Select(c => new
                {
                    c.Id,
                    c.Title,
                    c.Subject,
                    c.DurationMinutes,
                    c.TotalMarks,
                    c.ThumbnailUrl,
                    c.TestPdfUrl,
                    testType = CatalogTaxonomySeeder.NormalizeTestType(c.TestType),
                    c.IsFree,
                    c.IsFreePreview,
                    c.IsActive,
                    questionCount = qCounts.GetValueOrDefault(c.Id, 0)
                }).ToList()
            }).ToList()
        }).ToList();

        var deletedBatches = await _db.CourseBatches.IgnoreQueryFilters().AsNoTracking()
            .Where(b => b.IsDeleted).OrderByDescending(b => b.DeletedAt).Take(50)
            .Select(b => new { b.Id, b.Title, b.Subject, b.MonthlyFee, b.IsFree, b.IsPremium, b.DeletedAt, b.DeletedByRole })
            .ToListAsync();
        var deletedTests = await _db.WeeklyMockTests.IgnoreQueryFilters().AsNoTracking()
            .Where(t => t.IsDeleted && t.TestSeriesId == null).OrderByDescending(t => t.DeletedAt).Take(50)
            .Select(t => new { t.Id, t.Title, t.Subject, t.Price, t.IsFree, t.IsPremium, t.DeletedAt, t.DeletedByRole })
            .ToListAsync();

        return Ok(new
        {
            premiumBatches = enrichedBatches.Where(b => b.IsPremium),
            teacherBatches = enrichedBatches.Where(b => !b.IsPremium),
            pendingBatches = enrichedBatches.Where(b => b.PromotionStatus == "pending"),
            premiumTests = enrichedTests.Where(t => t.IsPremium),
            teacherTests = enrichedTests.Where(t => !t.IsPremium),
            pendingTests = enrichedTests.Where(t => t.PromotionStatus == "pending"),
            deletedBatches,
            deletedTests
        });
    }

    public record AdminCreatePremiumBatchDto(
        string Title,
        string Subject,
        string ClassGrade,
        decimal MonthlyFee,
        string ScheduleText,
        string? ThumbnailUrl,
        string? CategoryName,
        string TargetAudience = "student",
        decimal? CommissionPercent = null,
        string? SubCategoryName = null,
        string? TaxonomyPath = null,
        bool? IsFree = null,
        decimal? OriginalPrice = null,
        bool IsActive = true
    );

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/batches")]
    public async Task<IActionResult> CreatePremiumBatch([FromBody] AdminCreatePremiumBatchDto dto)
    {
        var isFree = dto.IsFree == true || dto.MonthlyFee <= 0;
        var batch = new CourseBatch
        {
            TeacherId = CurrentAdminId,
            Title = dto.Title.Trim(),
            Subject = dto.Subject.Trim(),
            ClassGrade = dto.ClassGrade.Trim(),
            MonthlyFee = isFree ? 0m : Math.Max(0m, dto.MonthlyFee),
            OriginalPrice = dto.OriginalPrice,
            IsFree = isFree,
            ScheduleText = string.IsNullOrWhiteSpace(dto.ScheduleText) ? "Recorded + Live" : dto.ScheduleText.Trim(),
            ThumbnailUrl = dto.ThumbnailUrl,
            CategoryName = dto.CategoryName ?? "School Classes",
            SubCategoryName = dto.SubCategoryName,
            TaxonomyPath = dto.TaxonomyPath?.Trim(),
            IsPremium = true,
            TargetAudience = string.IsNullOrWhiteSpace(dto.TargetAudience) ? "student" : dto.TargetAudience.ToLowerInvariant(),
            CommissionPercent = dto.CommissionPercent,
            PromotionStatus = "approved",
            IsActive = dto.IsActive
        };
        _db.CourseBatches.Add(batch);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Premium Batch created!", batch });
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("premium-catalog/batches/{batchId}")]
    [HttpPost("premium-catalog/batches/{batchId}/update")]
    public async Task<IActionResult> UpdatePremiumBatch(ulong batchId, [FromBody] AdminCreatePremiumBatchDto dto)
    {
        var batch = await _db.CourseBatches.FirstOrDefaultAsync(b => b.Id == batchId);
        if (batch == null) return NotFound();
        var isFree = dto.IsFree == true || dto.MonthlyFee <= 0;
        batch.Title = dto.Title.Trim();
        batch.Subject = dto.Subject.Trim();
        batch.ClassGrade = dto.ClassGrade.Trim();
        batch.MonthlyFee = isFree ? 0m : Math.Max(0m, dto.MonthlyFee);
        batch.OriginalPrice = dto.OriginalPrice;
        batch.IsFree = isFree;
        batch.ScheduleText = string.IsNullOrWhiteSpace(dto.ScheduleText) ? batch.ScheduleText : dto.ScheduleText.Trim();
        if (dto.ThumbnailUrl != null) batch.ThumbnailUrl = string.IsNullOrWhiteSpace(dto.ThumbnailUrl) ? null : dto.ThumbnailUrl.Trim();
        batch.CategoryName = dto.CategoryName;
        batch.SubCategoryName = dto.SubCategoryName;
        if (!string.IsNullOrWhiteSpace(dto.TaxonomyPath)) batch.TaxonomyPath = dto.TaxonomyPath.Trim();
        batch.TargetAudience = string.IsNullOrWhiteSpace(dto.TargetAudience) ? batch.TargetAudience : dto.TargetAudience.ToLowerInvariant();
        batch.CommissionPercent = dto.CommissionPercent;
        batch.IsActive = dto.IsActive;
        await _db.SaveChangesAsync();
        return Ok(new { message = "Premium Batch updated!", batch });
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/batches/{batchId}/toggle-active")]
    public async Task<IActionResult> ToggleBatchActive(ulong batchId)
    {
        var batch = await _db.CourseBatches.FirstOrDefaultAsync(b => b.Id == batchId);
        if (batch == null) return NotFound();
        batch.IsActive = !batch.IsActive;
        await _db.SaveChangesAsync();
        return Ok(new { batchId, isActive = batch.IsActive, message = batch.IsActive ? "Batch published!" : "Batch hidden." });
    }

    [Authorize(Roles = "Admin")]
    [HttpDelete("premium-catalog/batches/{batchId}")]
    [HttpPost("premium-catalog/batches/{batchId}/delete")]
    public async Task<IActionResult> DeleteAdminBatch(ulong batchId)
    {
        var batch = await _db.CourseBatches.FirstOrDefaultAsync(b => b.Id == batchId);
        if (batch == null) return NotFound();
        batch.IsActive = false;
        batch.IsDeleted = true;
        batch.DeletedAt = DateTime.UtcNow;
        batch.DeletedByRole = "Admin";
        await _db.SaveChangesAsync();
        return Ok(new { deleted = true, message = "Batch moved to deleted archive." });
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/batches/{batchId}/restore")]
    public async Task<IActionResult> RestoreAdminBatch(ulong batchId)
    {
        var batch = await _db.CourseBatches.IgnoreQueryFilters().FirstOrDefaultAsync(b => b.Id == batchId);
        if (batch == null) return NotFound();
        batch.IsDeleted = false;
        batch.DeletedAt = null;
        batch.DeletedByRole = null;
        batch.IsActive = true;
        await _db.SaveChangesAsync();
        return Ok(new { restored = true, message = "Batch restored!" });
    }

    public record AdminFolderDto(string FolderName, string? Description, int SortOrder = 0, ulong? ParentFolderId = null, string? ThumbnailUrl = null);

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/batches/{batchId}/folders")]
    public async Task<IActionResult> AddPremiumFolder(ulong batchId, [FromBody] AdminFolderDto dto)
    {
        var folder = new BatchSubjectFolder
        {
            BatchId = batchId,
            FolderName = dto.FolderName.Trim(),
            Description = dto.Description?.Trim(),
            SortOrder = dto.SortOrder,
            ThumbnailUrl = dto.ThumbnailUrl?.Trim(),
            ParentFolderId = dto.ParentFolderId
        };
        _db.BatchSubjectFolders.Add(folder);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Folder created!", folder });
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("premium-catalog/batches/folders/{folderId}")]
    [HttpPost("premium-catalog/batches/folders/{folderId}/update")]
    public async Task<IActionResult> UpdateAdminBatchFolder(ulong folderId, [FromBody] AdminFolderDto dto)
    {
        var folder = await _db.BatchSubjectFolders.FirstOrDefaultAsync(f => f.Id == folderId);
        if (folder == null) return NotFound();
        folder.FolderName = dto.FolderName.Trim();
        folder.Description = dto.Description?.Trim();
        folder.SortOrder = dto.SortOrder;
        folder.ParentFolderId = dto.ParentFolderId;
        if (dto.ThumbnailUrl != null) folder.ThumbnailUrl = string.IsNullOrWhiteSpace(dto.ThumbnailUrl) ? null : dto.ThumbnailUrl.Trim();
        await _db.SaveChangesAsync();
        return Ok(new { message = "Batch folder updated!", folder });
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/batches/folders/reorder")]
    public async Task<IActionResult> ReorderAdminBatchFolders([FromBody] TaxonomyReorderRequest dto)
    {
        var ids = dto.Items.Select(x => x.Id).ToList();
        var folders = await _db.BatchSubjectFolders.Where(f => ids.Contains(f.Id)).ToListAsync();
        foreach (var item in dto.Items)
        {
            var f = folders.FirstOrDefault(x => x.Id == item.Id);
            if (f != null) f.SortOrder = item.SortOrder;
        }
        await _db.SaveChangesAsync();
        return Ok(new { message = "Folders reordered!" });
    }

    [Authorize(Roles = "Admin")]
    [HttpDelete("premium-catalog/batches/folders/{folderId}")]
    [HttpPost("premium-catalog/batches/folders/{folderId}/delete")]
    public async Task<IActionResult> DeleteAdminBatchFolder(ulong folderId)
    {
        var folder = await _db.BatchSubjectFolders.FirstOrDefaultAsync(f => f.Id == folderId);
        if (folder == null) return NotFound();
        var now = DateTime.UtcNow;
        folder.IsDeleted = true;
        folder.DeletedAt = now;
        folder.DeletedByRole = "Admin";
        var childItems = await _db.BatchPlaylistItems.Where(i => i.FolderId == folderId).ToListAsync();
        foreach (var ci in childItems)
        {
            ci.IsDeleted = true;
            ci.DeletedAt = now;
            ci.DeletedByRole = "Admin";
        }
        await _db.SaveChangesAsync();
        return Ok(new { deleted = true, message = "Batch folder deleted!" });
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/batches/folders/{folderId}/restore")]
    public async Task<IActionResult> RestoreAdminBatchFolder(ulong folderId)
    {
        var folder = await _db.BatchSubjectFolders.IgnoreQueryFilters().FirstOrDefaultAsync(f => f.Id == folderId);
        if (folder == null) return NotFound();
        folder.IsDeleted = false;
        folder.DeletedAt = null;
        folder.DeletedByRole = null;
        var childItems = await _db.BatchPlaylistItems.IgnoreQueryFilters().Where(i => i.FolderId == folderId && i.IsDeleted).ToListAsync();
        foreach (var ci in childItems)
        {
            ci.IsDeleted = false;
            ci.DeletedAt = null;
            ci.DeletedByRole = null;
        }
        await _db.SaveChangesAsync();
        return Ok(new { restored = true, message = "Batch folder restored!" });
    }

    public record AdminPlaylistItemDto(string Title, string ItemType, string? YoutubeUrl, string? FileUrl, ulong? MockTestId, int DurationMinutes = 45, bool IsFreePreview = false, string? ThumbnailUrl = null);

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/folders/{folderId}/items")]
    public async Task<IActionResult> AddPremiumPlaylistItem(ulong folderId, [FromBody] AdminPlaylistItemDto dto)
    {
        var item = new BatchPlaylistItem
        {
            FolderId = folderId,
            Title = dto.Title.Trim(),
            ItemType = string.IsNullOrWhiteSpace(dto.ItemType) ? "Video" : dto.ItemType,
            YoutubeUrl = dto.YoutubeUrl?.Trim(),
            FileUrl = dto.FileUrl?.Trim(),
            MockTestId = dto.MockTestId,
            DurationMinutes = dto.DurationMinutes > 0 ? dto.DurationMinutes : 45,
            IsFreePreview = dto.IsFreePreview,
            ThumbnailUrl = dto.ThumbnailUrl?.Trim()
        };
        _db.BatchPlaylistItems.Add(item);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Content item added!", item });
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("premium-catalog/items/{itemId}")]
    [HttpPost("premium-catalog/items/{itemId}/update")]
    public async Task<IActionResult> UpdateAdminPlaylistItem(ulong itemId, [FromBody] AdminPlaylistItemDto dto)
    {
        var item = await _db.BatchPlaylistItems.FirstOrDefaultAsync(i => i.Id == itemId);
        if (item == null) return NotFound();
        item.Title = dto.Title.Trim();
        item.ItemType = string.IsNullOrWhiteSpace(dto.ItemType) ? item.ItemType : dto.ItemType;
        item.YoutubeUrl = dto.YoutubeUrl?.Trim();
        item.FileUrl = dto.FileUrl?.Trim();
        item.MockTestId = dto.MockTestId;
        if (dto.DurationMinutes > 0) item.DurationMinutes = dto.DurationMinutes;
        item.IsFreePreview = dto.IsFreePreview;
        if (dto.ThumbnailUrl != null) item.ThumbnailUrl = string.IsNullOrWhiteSpace(dto.ThumbnailUrl) ? null : dto.ThumbnailUrl.Trim();
        await _db.SaveChangesAsync();
        return Ok(new { message = "Lecture/item updated!", item });
    }

    [Authorize(Roles = "Admin")]
    [HttpDelete("premium-catalog/items/{itemId}")]
    [HttpPost("premium-catalog/items/{itemId}/delete")]
    public async Task<IActionResult> DeleteAdminPlaylistItem(ulong itemId)
    {
        var item = await _db.BatchPlaylistItems.FirstOrDefaultAsync(i => i.Id == itemId);
        if (item == null) return NotFound();
        item.IsDeleted = true;
        item.DeletedAt = DateTime.UtcNow;
        item.DeletedByRole = "Admin";
        await _db.SaveChangesAsync();
        return Ok(new { deleted = true, message = "Lecture/item deleted!" });
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/items/{itemId}/restore")]
    public async Task<IActionResult> RestoreAdminPlaylistItem(ulong itemId)
    {
        var item = await _db.BatchPlaylistItems.IgnoreQueryFilters().FirstOrDefaultAsync(i => i.Id == itemId);
        if (item == null) return NotFound();
        item.IsDeleted = false;
        item.DeletedAt = null;
        item.DeletedByRole = null;
        await _db.SaveChangesAsync();
        return Ok(new { restored = true, message = "Lecture/item restored!" });
    }

    public record AdminCreatePremiumTestDto(
        string Title,
        string Subject,
        string ClassGrade,
        int DurationMinutes,
        decimal TotalMarks,
        decimal Price,
        bool IsFree,
        string TargetAudience = "student",
        decimal? CommissionPercent = null,
        string? TestPdfUrl = null,
        string? ThumbnailUrl = null,
        string? CategoryName = null,
        string? SubCategoryName = null,
        string? TaxonomyPath = null,
        int ValidityDays = 180,
        string? LanguageLabel = null,
        ulong? TestSeriesId = null,
        ulong? FolderId = null,
        bool IsFreePreview = false,
        decimal? OriginalPrice = null,
        bool IsActive = true,
        string? TestType = null
    );

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/mock-tests")]
    public async Task<IActionResult> CreatePremiumMockTest([FromBody] AdminCreatePremiumTestDto dto)
    {
        WeeklyMockTest? parent = null;
        if (dto.TestSeriesId.HasValue)
            parent = await _db.WeeklyMockTests.AsNoTracking().FirstOrDefaultAsync(x => x.Id == dto.TestSeriesId.Value);

        var isFree = dto.IsFree || dto.Price <= 0;
        var test = new WeeklyMockTest
        {
            TeacherId = parent?.TeacherId ?? CurrentAdminId,
            Title = dto.Title.Trim(),
            Subject = dto.Subject.Trim(),
            ClassGrade = string.IsNullOrWhiteSpace(dto.ClassGrade) ? (parent?.ClassGrade ?? "All") : dto.ClassGrade.Trim(),
            CategoryName = dto.CategoryName ?? parent?.CategoryName ?? "School Classes",
            SubCategoryName = dto.SubCategoryName ?? parent?.SubCategoryName,
            TaxonomyPath = string.IsNullOrWhiteSpace(dto.TaxonomyPath) ? parent?.TaxonomyPath : dto.TaxonomyPath.Trim(),
            ExamCategory = dto.CategoryName ?? parent?.ExamCategory ?? "K12",
            DurationMinutes = dto.DurationMinutes > 0 ? dto.DurationMinutes : 30,
            TotalMarks = dto.TotalMarks > 0 ? dto.TotalMarks : 50m,
            ValidityDays = dto.ValidityDays > 0 ? dto.ValidityDays : 180,
            LanguageLabel = string.IsNullOrWhiteSpace(dto.LanguageLabel) ? (parent?.LanguageLabel ?? "Bilingual (EN/HI)") : dto.LanguageLabel.Trim(),
            TestSeriesId = dto.TestSeriesId,
            FolderId = dto.FolderId,
            IsFreePreview = dto.IsFreePreview,
            Price = isFree ? 0m : Math.Max(0m, dto.Price),
            OriginalPrice = dto.OriginalPrice,
            IsFree = isFree,
            TestPdfUrl = dto.TestPdfUrl,
            ThumbnailUrl = dto.ThumbnailUrl,
            TestType = CatalogTaxonomySeeder.NormalizeTestType(dto.TestType),
            IsPremium = true,
            TargetAudience = string.IsNullOrWhiteSpace(dto.TargetAudience) ? (parent?.TargetAudience ?? "student") : dto.TargetAudience.ToLowerInvariant(),
            CommissionPercent = dto.CommissionPercent,
            PromotionStatus = "approved",
            IsActive = dto.IsActive
        };
        _db.WeeklyMockTests.Add(test);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Premium Test Series created!", test });
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("premium-catalog/mock-tests/{testId}")]
    [HttpPost("premium-catalog/mock-tests/{testId}/update")]
    public async Task<IActionResult> UpdatePremiumMockTest(ulong testId, [FromBody] AdminCreatePremiumTestDto dto)
    {
        var test = await _db.WeeklyMockTests.FirstOrDefaultAsync(t => t.Id == testId);
        if (test == null) return NotFound();
        var isFree = dto.IsFree || dto.Price <= 0;
        test.Title = dto.Title.Trim();
        test.Subject = dto.Subject.Trim();
        test.ClassGrade = dto.ClassGrade.Trim();
        test.CategoryName = dto.CategoryName;
        test.SubCategoryName = dto.SubCategoryName;
        if (!string.IsNullOrWhiteSpace(dto.TaxonomyPath)) test.TaxonomyPath = dto.TaxonomyPath.Trim();
        if (!string.IsNullOrWhiteSpace(dto.CategoryName)) test.ExamCategory = dto.CategoryName;
        test.DurationMinutes = dto.DurationMinutes > 0 ? dto.DurationMinutes : test.DurationMinutes;
        test.TotalMarks = dto.TotalMarks > 0 ? dto.TotalMarks : test.TotalMarks;
        if (dto.ValidityDays > 0) test.ValidityDays = dto.ValidityDays;
        if (!string.IsNullOrWhiteSpace(dto.LanguageLabel)) test.LanguageLabel = dto.LanguageLabel.Trim();
        test.IsFreePreview = dto.IsFreePreview;
        test.Price = isFree ? 0m : Math.Max(0m, dto.Price);
        test.OriginalPrice = dto.OriginalPrice;
        test.IsFree = isFree;
        test.IsActive = dto.IsActive;
        if (dto.ThumbnailUrl != null) test.ThumbnailUrl = string.IsNullOrWhiteSpace(dto.ThumbnailUrl) ? null : dto.ThumbnailUrl.Trim();
        if (dto.TestPdfUrl != null) test.TestPdfUrl = string.IsNullOrWhiteSpace(dto.TestPdfUrl) ? null : dto.TestPdfUrl.Trim();
        if (!string.IsNullOrWhiteSpace(dto.TestType)) test.TestType = CatalogTaxonomySeeder.NormalizeTestType(dto.TestType);
        test.TargetAudience = string.IsNullOrWhiteSpace(dto.TargetAudience) ? test.TargetAudience : dto.TargetAudience.ToLowerInvariant();
        test.CommissionPercent = dto.CommissionPercent;
        await _db.SaveChangesAsync();
        return Ok(new { message = "Premium Test Series updated!", test });
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/test-series/{seriesId}/folders")]
    public async Task<IActionResult> AddAdminTestSeriesFolder(ulong seriesId, [FromBody] CreateTestSeriesFolderRequest dto)
    {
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
        return Ok(new { message = "Test series folder created!", folder });
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("premium-catalog/test-series/folders/{folderId}")]
    [HttpPost("premium-catalog/test-series/folders/{folderId}/update")]
    public async Task<IActionResult> UpdateAdminTestSeriesFolder(ulong folderId, [FromBody] CreateTestSeriesFolderRequest dto)
    {
        var folder = await _db.TestSeriesFolders.FirstOrDefaultAsync(f => f.Id == folderId);
        if (folder == null) return NotFound();
        folder.FolderName = dto.FolderName.Trim();
        folder.Description = dto.Description?.Trim();
        folder.SortOrder = dto.SortOrder;
        if (dto.ThumbnailUrl != null) folder.ThumbnailUrl = string.IsNullOrWhiteSpace(dto.ThumbnailUrl) ? null : dto.ThumbnailUrl.Trim();
        await _db.SaveChangesAsync();
        return Ok(new { message = "Test series folder updated!", folder });
    }

    [Authorize(Roles = "Admin")]
    [HttpDelete("premium-catalog/test-series/folders/{folderId}")]
    [HttpPost("premium-catalog/test-series/folders/{folderId}/delete")]
    public async Task<IActionResult> DeleteAdminTestSeriesFolder(ulong folderId)
    {
        var folder = await _db.TestSeriesFolders.FirstOrDefaultAsync(f => f.Id == folderId);
        if (folder == null) return NotFound();
        var now = DateTime.UtcNow;
        folder.IsDeleted = true;
        folder.DeletedAt = now;
        folder.DeletedByRole = "Admin";
        var children = await _db.WeeklyMockTests.Where(c => c.FolderId == folderId).ToListAsync();
        foreach (var ct in children)
        {
            ct.IsActive = false;
            ct.IsDeleted = true;
            ct.DeletedAt = now;
            ct.DeletedByRole = "Admin";
        }
        await _db.SaveChangesAsync();
        return Ok(new { deleted = true, message = "Folder deleted!" });
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/mock-tests/{testId}/toggle-active")]
    public async Task<IActionResult> ToggleAdminMockTestActive(ulong testId)
    {
        var test = await _db.WeeklyMockTests.FirstOrDefaultAsync(t => t.Id == testId);
        if (test == null) return NotFound();
        test.IsActive = !test.IsActive;
        await _db.SaveChangesAsync();
        return Ok(new { testId, isActive = test.IsActive, message = test.IsActive ? "Test Series published!" : "Test Series hidden." });
    }

    [Authorize(Roles = "Admin")]
    [HttpDelete("premium-catalog/mock-tests/{testId}")]
    [HttpPost("premium-catalog/mock-tests/{testId}/delete")]
    public async Task<IActionResult> DeleteAdminMockTest(ulong testId)
    {
        var test = await _db.WeeklyMockTests.FirstOrDefaultAsync(t => t.Id == testId);
        if (test == null) return NotFound();
        var now = DateTime.UtcNow;
        test.IsActive = false;
        test.IsDeleted = true;
        test.DeletedAt = now;
        test.DeletedByRole = "Admin";
        await _db.SaveChangesAsync();
        return Ok(new { deleted = true, message = "Test / Test Series moved to deleted archive." });
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/mock-tests/{testId}/restore")]
    public async Task<IActionResult> RestoreAdminMockTest(ulong testId)
    {
        var test = await _db.WeeklyMockTests.IgnoreQueryFilters().FirstOrDefaultAsync(t => t.Id == testId);
        if (test == null) return NotFound();
        test.IsDeleted = false;
        test.DeletedAt = null;
        test.DeletedByRole = null;
        test.IsActive = true;
        await _db.SaveChangesAsync();
        return Ok(new { restored = true, message = "Test / Test Series restored!" });
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/test-series/folders/reorder")]
    public async Task<IActionResult> ReorderAdminTestSeriesFolders([FromBody] TaxonomyReorderRequest dto)
    {
        var ids = dto.Items.Select(x => x.Id).ToList();
        var folders = await _db.TestSeriesFolders.Where(f => ids.Contains(f.Id)).ToListAsync();
        foreach (var item in dto.Items)
        {
            var f = folders.FirstOrDefault(x => x.Id == item.Id);
            if (f != null) f.SortOrder = item.SortOrder;
        }
        await _db.SaveChangesAsync();
        return Ok(new { message = "Folders reordered!" });
    }

    // =========================================================================
    // Dynamic Catalog Taxonomy Tree CRUD (Unlimited Nesting, Batches & Tests)
    // =========================================================================
    [Authorize(Roles = "Admin")]
    [HttpGet("catalog/taxonomy-nodes")]
    public async Task<IActionResult> GetAdminTaxonomyNodes([FromQuery] bool includeDeleted = false)
    {
        var active = await _db.CatalogTaxonomyNodes.AsNoTracking()
            .OrderBy(n => n.SortOrder)
            .ThenBy(n => n.Id)
            .ToListAsync();

        var deleted = includeDeleted
            ? await _db.CatalogTaxonomyNodes.IgnoreQueryFilters().AsNoTracking()
                .Where(n => n.IsDeleted)
                .OrderByDescending(n => n.DeletedAt)
                .ToListAsync()
            : new List<CatalogTaxonomyNode>();

        var dtoMap = active.ToDictionary(
            n => n.Id,
            n => new CatalogController.TaxonomyTreeNodeDto
            {
                Id = n.Id,
                ParentId = n.ParentId,
                Name = n.Name,
                SlugPath = n.SlugPath,
                FullPath = n.FullPath,
                Scope = n.Scope,
                ThumbnailUrl = n.ThumbnailUrl,
                AccentColor = n.AccentColor,
                SortOrder = n.SortOrder,
                IsActive = n.IsActive
            });

        var roots = new List<CatalogController.TaxonomyTreeNodeDto>();
        foreach (var n in active)
        {
            var dto = dtoMap[n.Id];
            if (n.ParentId.HasValue && dtoMap.TryGetValue(n.ParentId.Value, out var parent))
                parent.Children.Add(dto);
            else if (!n.ParentId.HasValue)
                roots.Add(dto);
        }

        return Ok(new { nodes = active, tree = roots, deletedNodes = deleted });
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("catalog/taxonomy-nodes")]
    public async Task<IActionResult> CreateTaxonomyNode([FromBody] CatalogTaxonomyNodeUpsertRequest dto)
    {
        if (string.IsNullOrWhiteSpace(dto.Name))
            return BadRequest(new { message = "Folder name is required." });

        if (dto.ParentId.HasValue)
        {
            var parentExists = await _db.CatalogTaxonomyNodes.AnyAsync(n => n.Id == dto.ParentId.Value);
            if (!parentExists)
                return BadRequest(new { message = "Parent folder not found." });
        }

        var siblingMax = await _db.CatalogTaxonomyNodes
            .Where(n => n.ParentId == dto.ParentId)
            .Select(n => (int?)n.SortOrder)
            .MaxAsync() ?? 0;

        var node = new CatalogTaxonomyNode
        {
            ParentId = dto.ParentId,
            Name = dto.Name.Trim(),
            Scope = CatalogTaxonomySeeder.NormalizeScope(dto.Scope),
            ThumbnailUrl = string.IsNullOrWhiteSpace(dto.ThumbnailUrl) ? null : dto.ThumbnailUrl.Trim(),
            AccentColor = string.IsNullOrWhiteSpace(dto.AccentColor) ? null : dto.AccentColor.Trim(),
            SortOrder = dto.SortOrder > 0 ? dto.SortOrder : (siblingMax + 1),
            IsActive = dto.IsActive,
            CreatedAt = DateTime.UtcNow,
            UpdatedAt = DateTime.UtcNow
        };
        _db.CatalogTaxonomyNodes.Add(node);
        await _db.SaveChangesAsync();
        await CatalogTaxonomySeeder.RebuildPathsAsync(_db);

        return Ok(new { message = "Taxonomy folder created!", node });
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("catalog/taxonomy-nodes/{id}")]
    [HttpPost("catalog/taxonomy-nodes/{id}/update")]
    public async Task<IActionResult> UpdateTaxonomyNode(ulong id, [FromBody] CatalogTaxonomyNodeUpsertRequest dto)
    {
        var node = await _db.CatalogTaxonomyNodes.FirstOrDefaultAsync(n => n.Id == id);
        if (node == null) return NotFound(new { message = "Folder not found." });
        if (string.IsNullOrWhiteSpace(dto.Name)) return BadRequest(new { message = "Folder name is required." });

        if (dto.ParentId.HasValue)
        {
            if (dto.ParentId.Value == id)
                return BadRequest(new { message = "A folder cannot be its own parent." });
            var allNodes = await _db.CatalogTaxonomyNodes.AsNoTracking().ToDictionaryAsync(n => n.Id, n => n.ParentId);
            ulong? cur = dto.ParentId;
            var guard = 0;
            while (cur.HasValue && guard++ < 50)
            {
                if (cur.Value == id)
                    return BadRequest(new { message = "Cannot move a folder inside its own sub-folder." });
                cur = allNodes.TryGetValue(cur.Value, out var nextP) ? nextP : null;
            }
        }

        node.ParentId = dto.ParentId;
        node.Name = dto.Name.Trim();
        node.Scope = CatalogTaxonomySeeder.NormalizeScope(dto.Scope);
        if (dto.ThumbnailUrl != null) node.ThumbnailUrl = string.IsNullOrWhiteSpace(dto.ThumbnailUrl) ? null : dto.ThumbnailUrl.Trim();
        if (dto.AccentColor != null) node.AccentColor = string.IsNullOrWhiteSpace(dto.AccentColor) ? null : dto.AccentColor.Trim();
        node.SortOrder = dto.SortOrder;
        node.IsActive = dto.IsActive;
        node.UpdatedAt = DateTime.UtcNow;

        await _db.SaveChangesAsync();
        await CatalogTaxonomySeeder.RebuildPathsAsync(_db);
        return Ok(new { message = "Taxonomy folder updated!", node });
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("catalog/taxonomy-nodes/reorder")]
    public async Task<IActionResult> ReorderTaxonomyNodes([FromBody] TaxonomyReorderRequest dto)
    {
        var ids = dto.Items.Select(x => x.Id).ToList();
        var nodes = await _db.CatalogTaxonomyNodes.Where(n => ids.Contains(n.Id)).ToListAsync();
        foreach (var item in dto.Items)
        {
            var n = nodes.FirstOrDefault(x => x.Id == item.Id);
            if (n != null)
            {
                n.SortOrder = item.SortOrder;
                n.UpdatedAt = DateTime.UtcNow;
            }
        }
        await _db.SaveChangesAsync();
        return Ok(new { message = "Folder order updated!" });
    }

    [Authorize(Roles = "Admin")]
    [HttpDelete("catalog/taxonomy-nodes/{id}")]
    [HttpPost("catalog/taxonomy-nodes/{id}/delete")]
    public async Task<IActionResult> DeleteTaxonomyNode(ulong id, [FromQuery] bool cascade = false, [FromQuery] ulong? reassignParentId = null)
    {
        var node = await _db.CatalogTaxonomyNodes.FirstOrDefaultAsync(n => n.Id == id);
        if (node == null) return NotFound(new { message = "Folder not found." });

        var directChildren = await _db.CatalogTaxonomyNodes.Where(n => n.ParentId == id).ToListAsync();
        if (directChildren.Count > 0 && !cascade && !reassignParentId.HasValue)
        {
            return Conflict(new
            {
                requiresConfirmation = true,
                childCount = directChildren.Count,
                message = $"\"{node.Name}\" has {directChildren.Count} sub-folder(s). Confirm cascade delete to remove sub-folders too, or reassign them first."
            });
        }

        var now = DateTime.UtcNow;
        if (reassignParentId.HasValue)
        {
            var targetParentId = reassignParentId.Value == 0 ? (ulong?)null : reassignParentId.Value;
            foreach (var child in directChildren)
                child.ParentId = targetParentId;
        }
        else if (cascade)
        {
            var all = await _db.CatalogTaxonomyNodes.ToListAsync();
            var toDelete = new List<CatalogTaxonomyNode>();
            var queue = new Queue<ulong>();
            queue.Enqueue(id);
            while (queue.Count > 0)
            {
                var cur = queue.Dequeue();
                foreach (var ch in all.Where(n => n.ParentId == cur))
                {
                    toDelete.Add(ch);
                    queue.Enqueue(ch.Id);
                }
            }
            foreach (var ch in toDelete)
            {
                ch.IsDeleted = true;
                ch.IsActive = false;
                ch.DeletedAt = now;
                ch.DeletedByRole = "Admin";
            }
        }

        node.IsDeleted = true;
        node.IsActive = false;
        node.DeletedAt = now;
        node.DeletedByRole = "Admin";

        await _db.SaveChangesAsync();
        await CatalogTaxonomySeeder.RebuildPathsAsync(_db);
        return Ok(new { deleted = true, message = $"Deleted \"{node.Name}\"." });
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("catalog/taxonomy-nodes/{id}/restore")]
    public async Task<IActionResult> RestoreTaxonomyNode(ulong id)
    {
        var node = await _db.CatalogTaxonomyNodes.IgnoreQueryFilters().FirstOrDefaultAsync(n => n.Id == id);
        if (node == null) return NotFound(new { message = "Folder not found." });

        node.IsDeleted = false;
        node.IsActive = true;
        node.DeletedAt = null;
        node.DeletedByRole = null;
        node.UpdatedAt = DateTime.UtcNow;

        // If parent is missing/deleted, lift to root or restore cleanly
        if (node.ParentId.HasValue)
        {
            var parent = await _db.CatalogTaxonomyNodes.IgnoreQueryFilters().FirstOrDefaultAsync(p => p.Id == node.ParentId.Value);
            if (parent == null || parent.IsDeleted)
                node.ParentId = null;
        }

        await _db.SaveChangesAsync();
        await CatalogTaxonomySeeder.RebuildPathsAsync(_db);
        return Ok(new { restored = true, message = $"Restored \"{node.Name}\"!" });
    }

    public record PromoteContentDto(string Decision = "Approve", string TargetAudience = "student", decimal? CommissionPercent = null);

    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/promote/{itemType}/{id}")]
    public async Task<IActionResult> PromoteToPremium(string itemType, ulong id, [FromBody] PromoteContentDto dto)
    {
        var isApprove = string.Equals(dto.Decision, "Approve", StringComparison.OrdinalIgnoreCase);
        var aud = string.IsNullOrWhiteSpace(dto.TargetAudience) ? "student" : dto.TargetAudience.ToLowerInvariant();

        if (string.Equals(itemType, "batch", StringComparison.OrdinalIgnoreCase))
        {
            var b = await _db.CourseBatches.FirstOrDefaultAsync(x => x.Id == id);
            if (b == null) return NotFound();
            b.IsPremium = isApprove;
            b.PromotionStatus = isApprove ? "approved" : "rejected";
            b.TargetAudience = aud;
            b.CommissionPercent = dto.CommissionPercent;
            b.PromotedFromTeacherId ??= b.TeacherId;
        }
        else if (string.Equals(itemType, "mocktest", StringComparison.OrdinalIgnoreCase))
        {
            var t = await _db.WeeklyMockTests.FirstOrDefaultAsync(x => x.Id == id);
            if (t == null) return NotFound();
            t.IsPremium = isApprove;
            t.PromotionStatus = isApprove ? "approved" : "rejected";
            t.TargetAudience = aud;
            t.CommissionPercent = dto.CommissionPercent;
            t.PromotedFromTeacherId ??= t.TeacherId;
            var children = await _db.WeeklyMockTests.Where(c => c.TestSeriesId == id).ToListAsync();
            foreach (var c in children)
            {
                c.IsPremium = isApprove;
                c.PromotionStatus = isApprove ? "approved" : "rejected";
                c.TargetAudience = aud;
            }
        }
        else return BadRequest(new { message = "Invalid itemType" });

        await _db.SaveChangesAsync();
        return Ok(new { message = isApprove ? "Promoted to Premium Catalog!" : "Promotion request rejected." });
    }

    // =========================================================================
    // 16. Teacher Payouts Queue (From Centralized Admin UPI Sales)
    // =========================================================================
    [Authorize(Roles = "Admin")]
    [HttpGet("payouts-queue")]
    public async Task<IActionResult> GetPayoutsQueue()
    {
        var list = await (
            from p in _db.TeacherPayouts.AsNoTracking()
            join u in _db.Users.AsNoTracking() on p.TeacherId equals u.Id into uJoin
            from u in uJoin.DefaultIfEmpty()
            join tp in _db.TeacherProfiles.AsNoTracking() on p.TeacherId equals tp.UserId into tpJoin
            from tp in tpJoin.DefaultIfEmpty()
            orderby p.RequestedAt descending
            select new
            {
                p.Id,
                p.TeacherId,
                teacherName = u != null ? u.FullName : $"Teacher #{p.TeacherId}",
                teacherMobile = u != null ? u.MobileNumber : "",
                teacherUpiId = tp != null ? tp.PaymentUpiId : "",
                teacherQrUrl = tp != null ? tp.PaymentQrUrl : "",
                teacherPayPhone = tp != null ? tp.PaymentPhone : "",
                p.ItemTitle,
                p.GrossAmount,
                p.CommissionAmount,
                netAmount = p.Amount,
                p.Status,
                p.SettlementReference,
                p.RequestedAt,
                p.ProcessedAt
            }
        ).Take(150).ToListAsync();
        return Ok(list);
    }

    public record MarkPayoutPaidDto(string SettlementReference);

    [Authorize(Roles = "Admin")]
    [HttpPost("payouts/{payoutId}/mark-paid")]
    public async Task<IActionResult> MarkPayoutPaid(ulong payoutId, [FromBody] MarkPayoutPaidDto dto)
    {
        var payout = await _db.TeacherPayouts.FirstOrDefaultAsync(p => p.Id == payoutId);
        if (payout == null) return NotFound();
        if (string.IsNullOrWhiteSpace(dto.SettlementReference))
            return BadRequest(new { message = "Please enter Payout UTR / Reference." });

        payout.Status = "Paid";
        payout.SettlementReference = dto.SettlementReference.Trim();
        payout.ProcessedByAdminId = CurrentAdminId;
        payout.ProcessedAt = DateTime.UtcNow;

        await _db.SaveChangesAsync();
        return Ok(new { message = $"Payout #{payout.Id} marked as Paid!", payout });
    }

    // =========================================================================
    // 17. Admin PDF-to-200 Live Questions Extract (Bypasses Teacher Quota)
    // =========================================================================
    [Authorize(Roles = "Admin")]
    [HttpPost("premium-catalog/mock-tests/{testId}/extract-questions-from-pdf")]
    public async Task<IActionResult> AdminExtractQuestionsFromPdf(ulong testId, [FromForm] IFormFile? file, CancellationToken ct)
    {
        var test = await _db.WeeklyMockTests.IgnoreQueryFilters().FirstOrDefaultAsync(t => t.Id == testId, ct);
        if (test == null) return NotFound(new { message = "Mock test not found." });

        byte[]? pdfBytes = null;
        var webRoot = string.IsNullOrWhiteSpace(_env.WebRootPath)
            ? Path.Combine(Directory.GetCurrentDirectory(), "wwwroot")
            : _env.WebRootPath;

        if (file != null && file.Length > 0)
        {
            var ext = Path.GetExtension(file.FileName).ToLowerInvariant();
            if (ext != ".pdf") return BadRequest(new { message = "Only PDF files are supported." });
            using var ms = new MemoryStream();
            await file.CopyToAsync(ms, ct);
            pdfBytes = ms.ToArray();

            var dir = Path.Combine(webRoot, "uploads", "materials");
            Directory.CreateDirectory(dir);
            var safeName = $"{Guid.NewGuid():N}.pdf";
            await System.IO.File.WriteAllBytesAsync(Path.Combine(dir, safeName), pdfBytes, ct);
            test.TestPdfUrl = $"/uploads/materials/{safeName}";
        }
        else if (!string.IsNullOrWhiteSpace(test.TestPdfUrl))
        {
            var rawUrl = test.TestPdfUrl.Trim();
            var uploadsIdx = rawUrl.IndexOf("/uploads/", StringComparison.OrdinalIgnoreCase);
            if (uploadsIdx >= 0)
            {
                var rel = rawUrl[(uploadsIdx + 1)..].Split('?')[0].Replace('/', Path.DirectorySeparatorChar);
                var fullPath = Path.Combine(webRoot, rel);
                if (System.IO.File.Exists(fullPath))
                    pdfBytes = await System.IO.File.ReadAllBytesAsync(fullPath, ct);
            }
            if (pdfBytes == null && (rawUrl.StartsWith("http://", StringComparison.OrdinalIgnoreCase) || rawUrl.StartsWith("https://", StringComparison.OrdinalIgnoreCase)))
            {
                using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(45) };
                pdfBytes = await http.GetByteArrayAsync(rawUrl, ct);
            }
        }

        if (pdfBytes == null || pdfBytes.Length == 0)
            return BadRequest(new { message = "Please attach or upload a PDF file first." });

        var (ok, err, extracted) = await _ai.ExtractMcqsFromPdfAsync(pdfBytes, test.Subject, test.ClassGrade, ct);
        if (!ok) return BadRequest(new { message = err ?? "Failed to extract questions from PDF." });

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
            testPdfUrl = test.TestPdfUrl,
            message = $"Extracted {added.Count} live CBT questions from PDF!",
            questions = added
        });
    }

    // =========================================================================
    // 18. Teacher Full History & Deleted Archive Drawer Endpoint
    // =========================================================================
    [Authorize(Roles = "Admin")]
    [HttpGet("teachers/{teacherId}/full-history")]
    public async Task<IActionResult> GetTeacherFullHistory(ulong teacherId)
    {
        var user = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == teacherId);
        if (user == null) return NotFound(new { message = "Teacher not found." });

        var profile = await _db.TeacherProfiles.AsNoTracking().FirstOrDefaultAsync(tp => tp.UserId == teacherId);

        var batches = await _db.CourseBatches.IgnoreQueryFilters().AsNoTracking()
            .Where(b => b.TeacherId == teacherId)
            .OrderByDescending(b => b.CreatedAt)
            .ToListAsync();
        var batchIds = batches.Select(b => b.Id).ToList();

        var folders = await _db.BatchSubjectFolders.IgnoreQueryFilters().AsNoTracking()
            .Where(f => batchIds.Contains(f.BatchId))
            .OrderBy(f => f.SortOrder)
            .ToListAsync();
        var folderIds = folders.Select(f => f.Id).ToList();

        var playlistItems = await _db.BatchPlaylistItems.IgnoreQueryFilters().AsNoTracking()
            .Where(i => folderIds.Contains(i.FolderId))
            .ToListAsync();

        var materials = await _db.StudyMaterials.IgnoreQueryFilters().AsNoTracking()
            .Where(m => m.TeacherId == teacherId)
            .OrderByDescending(m => m.CreatedAt)
            .ToListAsync();

        var tests = await _db.WeeklyMockTests.IgnoreQueryFilters().AsNoTracking()
            .Where(t => t.TeacherId == teacherId)
            .OrderByDescending(t => t.CreatedAt)
            .ToListAsync();
        var testIds = tests.Select(t => t.Id).ToList();
        var qCounts = await _db.TestQuestions.AsNoTracking()
            .Where(q => testIds.Contains(q.TestId))
            .GroupBy(q => q.TestId)
            .Select(g => new { testId = g.Key, count = g.Count() })
            .ToDictionaryAsync(x => x.testId, x => x.count);

        var payouts = await _db.TeacherPayouts.AsNoTracking()
            .Where(p => p.TeacherId == teacherId)
            .OrderByDescending(p => p.RequestedAt)
            .ToListAsync();

        var transactions = await _db.PaymentTransactions.AsNoTracking()
            .Where(p => p.PayeeTeacherId == teacherId || p.PayerUserId == teacherId)
            .OrderByDescending(p => p.CreatedAt)
            .Take(100)
            .ToListAsync();

        var paymentProofs = await _db.ManualPaymentProofs.AsNoTracking()
            .Where(p => p.PayeeTeacherId == teacherId || p.PayerUserId == teacherId)
            .OrderByDescending(p => p.CreatedAt)
            .Take(100)
            .ToListAsync();

        var enrichedBatches = batches.Select(b => new
        {
            b.Id,
            b.Title,
            b.Subject,
            b.ClassGrade,
            b.MonthlyFee,
            b.ScheduleText,
            b.IsActive,
            b.IsPremium,
            b.IsDeleted,
            b.DeletedAt,
            b.DeletedByRole,
            b.CreatedAt,
            enrolledStudents = _db.BatchEnrollments.Count(e => e.BatchId == b.Id),
            folders = folders.Where(f => f.BatchId == b.Id).Select(f => new
            {
                f.Id,
                f.FolderName,
                f.IsDeleted,
                f.DeletedAt,
                f.DeletedByRole,
                items = playlistItems.Where(i => i.FolderId == f.Id).Select(i => new
                {
                    i.Id,
                    i.Title,
                    i.ItemType,
                    i.YoutubeUrl,
                    i.FileUrl,
                    i.IsDeleted,
                    i.DeletedAt,
                    i.DeletedByRole
                })
            })
        });

        var enrichedTests = tests.Select(t => new
        {
            t.Id,
            t.Title,
            t.Subject,
            t.ClassGrade,
            t.Price,
            t.IsFree,
            t.IsActive,
            t.IsPremium,
            t.IsDeleted,
            t.DeletedAt,
            t.DeletedByRole,
            t.CreatedAt,
            t.TestPdfUrl,
            questionCount = qCounts.GetValueOrDefault(t.Id, 0)
        });

        return Ok(new
        {
            user = new
            {
                user.Id,
                user.FullName,
                user.Email,
                user.MobileNumber,
                user.State,
                user.City,
                area = user.Locality,
                user.Pincode,
                user.IsActive,
                user.CreatedAt
            },
            profile,
            batches = enrichedBatches,
            materials,
            mockTests = enrichedTests,
            payouts,
            transactions,
            paymentProofs,
            summary = new
            {
                totalBatches = batches.Count,
                deletedBatches = batches.Count(b => b.IsDeleted),
                totalMaterials = materials.Count,
                deletedMaterials = materials.Count(m => m.IsDeleted),
                totalTests = tests.Count,
                deletedTests = tests.Count(t => t.IsDeleted),
                totalGrossRevenue = transactions.Where(t => t.PayeeTeacherId == teacherId && t.Status == "Paid").Sum(t => t.GrossAmount),
                totalNetEarned = transactions.Where(t => t.PayeeTeacherId == teacherId && t.Status == "Paid").Sum(t => t.NetTeacherAmount),
                pendingPayoutAmount = payouts.Where(p => p.Status != "Paid").Sum(p => p.Amount),
                paidOutAmount = payouts.Where(p => p.Status == "Paid").Sum(p => p.Amount)
            }
        });
    }
}
