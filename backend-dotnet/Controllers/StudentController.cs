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
public class StudentController : ControllerBase
{
    private readonly TutorSetuDbContext _db;
    private readonly MatchingService _matching;

    public StudentController(TutorSetuDbContext db, MatchingService matching)
    {
        _db = db;
        _matching = matching;
    }

    private ulong CurrentUserId => ulong.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : 5;

    // 1. Requirements & Smart Matching (30/20/20/10/10/10)
    [HttpPost("requirements")]
    public async Task<IActionResult> SubmitRequirement([FromBody] SubmitRequirementRequest dto)
    {
        var req = new TuitionRequirement
        {
            StudentId = CurrentUserId,
            Subject = dto.Subject,
            ClassGrade = dto.ClassGrade,
            TeachingMode = dto.TeachingMode,
            City = dto.City,
            Locality = dto.Locality,
            BudgetMin = dto.BudgetMin,
            BudgetMax = dto.BudgetMax,
            PreferredTiming = dto.PreferredTiming,
            Notes = dto.Notes,
            Status = "Open"
        };
        _db.TuitionRequirements.Add(req);
        await _db.SaveChangesAsync();

        var matches = await _matching.ComputeAndStoreMatchesAsync(req);
        return Ok(new { requirementId = req.Id, status = req.Status, bestMatches = matches });
    }

    [HttpGet("requirements")]
    public async Task<IActionResult> GetMyRequirements()
    {
        var reqs = await _db.TuitionRequirements
            .Where(r => r.StudentId == CurrentUserId)
            .OrderByDescending(r => r.CreatedAt)
            .ToListAsync();
        return Ok(reqs);
    }

    [HttpGet("matches/{requirementId}")]
    public async Task<IActionResult> GetMatchesForRequirement(ulong requirementId)
    {
        var matches = await (
            from m in _db.TutorMatches
            join tp in _db.TeacherProfiles on m.TeacherId equals tp.UserId
            join u in _db.Users on tp.UserId equals u.Id
            where m.RequirementId == requirementId
            orderby m.TotalScore descending
            select new
            {
                m.Id,
                m.TeacherId,
                teacherName = u.FullName,
                u.City,
                u.Locality,
                profilePhotoUrl = tp.ProfilePhotoUrl ?? u.ProfilePhotoUrl,
                tp.Qualification,
                tp.ExperienceYears,
                tp.SubjectsCsv,
                tp.ClassesCsv,
                tp.LanguagesCsv,
                tp.TeachingMode,
                tp.MonthlyFee,
                tp.RatingAvg,
                tp.TotalReviews,
                tp.DemoAvailable,
                m.TotalScore,
                m.SubjectScore,
                m.GradeScore,
                m.LocationScore,
                m.TimingScore,
                m.BudgetScore,
                m.RatingScore,
                m.LeadStatus,
                verificationBadges = new
                {
                    mobileVerified = u.IsMobileVerified,
                    idVerified = tp.IsIdVerified,
                    qualificationVerified = tp.IsQualificationVerified,
                    backgroundVerified = tp.IsBackgroundVerified
                }
            }
        ).ToListAsync();

        return Ok(matches);
    }

    // 2. Tutor Discovery & Search with Filters
    [HttpGet("tutors")]
    [HttpGet("tutors/search")]
    public async Task<IActionResult> SearchTutors(
        [FromQuery] string? subject,
        [FromQuery] string? classGrade,
        [FromQuery] string? city,
        [FromQuery] string? locality,
        [FromQuery] string? mode,
        [FromQuery] decimal? maxBudget,
        [FromQuery] decimal? minRating,
        [FromQuery] bool? verifiedOnly)
    {
        var query = from tp in _db.TeacherProfiles
                    join u in _db.Users on tp.UserId equals u.Id
                    where u.IsActive && !tp.IsPausedForLeads
                    select new { tp, u };

        if (verifiedOnly == true)
        {
            query = query.Where(x => x.tp.VerificationStatus == "Verified");
        }

        var list = await query.ToListAsync();
        var filtered = list.Where(x =>
            (string.IsNullOrWhiteSpace(subject) || x.tp.SubjectsCsv.Contains(subject, StringComparison.OrdinalIgnoreCase)) &&
            (string.IsNullOrWhiteSpace(classGrade) || x.tp.ClassesCsv.Contains(classGrade, StringComparison.OrdinalIgnoreCase)) &&
            (string.IsNullOrWhiteSpace(city) || (x.u.City ?? "").Equals(city, StringComparison.OrdinalIgnoreCase)) &&
            (string.IsNullOrWhiteSpace(locality) || (x.u.Locality ?? "").Contains(locality, StringComparison.OrdinalIgnoreCase)) &&
            (string.IsNullOrWhiteSpace(mode) || mode == "Both" || x.tp.TeachingMode == "Both" || x.tp.TeachingMode.Equals(mode, StringComparison.OrdinalIgnoreCase)) &&
            (!maxBudget.HasValue || x.tp.MonthlyFee <= maxBudget.Value) &&
            (!minRating.HasValue || x.tp.RatingAvg >= minRating.Value)
        ).OrderByDescending(x => x.tp.RatingAvg);

        return Ok(filtered.Select(x => new
        {
            teacherId = x.u.Id,
            fullName = x.u.FullName,
            city = x.u.City,
            locality = x.u.Locality,
            profilePhotoUrl = x.tp.ProfilePhotoUrl,
            qualification = x.tp.Qualification,
            experienceYears = x.tp.ExperienceYears,
            subjects = x.tp.SubjectsCsv,
            classes = x.tp.ClassesCsv,
            languages = x.tp.LanguagesCsv,
            teachingMode = x.tp.TeachingMode,
            monthlyFee = x.tp.MonthlyFee,
            perSessionFee = x.tp.PerSessionFee,
            ratingAvg = x.tp.RatingAvg,
            totalReviews = x.tp.TotalReviews,
            demoAvailable = x.tp.DemoAvailable,
            verificationBadges = new
            {
                mobileVerified = x.u.IsMobileVerified,
                idVerified = x.tp.IsIdVerified,
                qualificationVerified = x.tp.IsQualificationVerified,
                backgroundVerified = x.tp.IsBackgroundVerified
            }
        }));
    }

    // 3. Full Tutor Profile Detail with Available Slots & Reviews
    [HttpGet("tutors/{id}")]
    public async Task<IActionResult> GetTutorDetail(ulong id)
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == id && u.Role == "Teacher");
        if (user == null) return NotFound(new { message = "Teacher not found." });

        var profile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == id);
        var slots = await _db.TeacherAvailabilitySlots.Where(s => s.TeacherId == id && s.IsAvailable).ToListAsync();
        var reviews = await (
            from r in _db.ReviewsRatings
            join s in _db.Users on r.StudentId equals s.Id
            where r.TeacherId == id
            orderby r.CreatedAt descending
            select new
            {
                r.Id,
                studentName = s.FullName,
                r.Rating,
                r.ReviewText,
                r.CreatedAt
            }
        ).Take(15).ToListAsync();

        var isStarred = await _db.StarredTeachers.AnyAsync(st => st.StudentId == CurrentUserId && st.TeacherId == id);
        var batches = await _db.CourseBatches.Where(b => b.TeacherId == id && b.IsActive).ToListAsync();
        var batchIds = batches.Select(b => b.Id).ToList();
        var folders = await _db.BatchSubjectFolders.Where(f => batchIds.Contains(f.BatchId)).OrderBy(f => f.SortOrder).ToListAsync();
        var folderIds = folders.Select(f => f.Id).ToList();
        var playlistItems = await _db.BatchPlaylistItems.Where(p => folderIds.Contains(p.FolderId)).ToListAsync();
        var liveSessions = await _db.BatchLiveSessions.Where(ls => batchIds.Contains(ls.BatchId)).OrderByDescending(ls => ls.ScheduledAt).ToListAsync();
        var mockTests = await _db.WeeklyMockTests.Where(mt => mt.IsActive && (mt.TeacherId == id || mt.TeacherId == null)).Take(10).ToListAsync();
        var studyMaterials = await _db.StudyMaterials.Where(sm => sm.TeacherId == id || sm.TeacherId == null).Take(10).ToListAsync();

        return Ok(new
        {
            teacherId = user.Id,
            fullName = user.FullName,
            city = user.City,
            locality = user.Locality,
            mobileNumber = (string?)null,
            email = (string?)null,
            offlineBatchAddress = profile?.OfflineBatchAddress ?? $"{user.Locality}, {user.City}",
            isStarred,
            freeChatMessageLimit = profile?.FreeChatMessageLimit ?? 5,
            profilePhotoUrl = profile?.ProfilePhotoUrl ?? user.ProfilePhotoUrl,
            photoUrl = profile?.ProfilePhotoUrl ?? user.ProfilePhotoUrl,
            qualification = profile?.Qualification ?? "Graduate",
            experienceYears = profile?.ExperienceYears ?? 0,
            subjects = profile?.SubjectsCsv ?? "",
            classes = profile?.ClassesCsv ?? "",
            languages = profile?.LanguagesCsv ?? "Hindi,English",
            teachingMode = profile?.TeachingMode ?? "Both",
            monthlyFee = profile?.MonthlyFee ?? 2000m,
            perSessionFee = profile?.PerSessionFee ?? 300m,
            travelRadiusKm = profile?.TravelRadiusKm ?? 5,
            bio = profile?.Bio ?? "",
            demoAvailable = profile?.DemoAvailable ?? true,
            paymentQrUrl = profile?.PaymentQrUrl ?? "",
            paymentUpiId = profile?.PaymentUpiId ?? "",
            paymentPhone = (string?)null,
            paymentApprovalMessage = string.IsNullOrWhiteSpace(profile?.PaymentApprovalMessage)
                ? "Payment karne ke baad apna screenshot aur UPI details submit karein. Verification ke baad kuchh hi samay mein aapka access approve ho jayega."
                : profile!.PaymentApprovalMessage,
            ratingAvg = profile?.RatingAvg ?? 0,
            totalReviews = profile?.TotalReviews ?? 0,
            verificationBadges = new
            {
                mobileVerified = user.IsMobileVerified,
                idVerified = profile?.IsIdVerified ?? false,
                qualificationVerified = profile?.IsQualificationVerified ?? false,
                backgroundVerified = profile?.IsBackgroundVerified ?? false
            },
            availableSlots = slots.Select(s => new { s.Id, s.DayOfWeek, s.TimeSlotLabel }),
            reviews,
            batches = batches.Select(b => new
            {
                b.Id,
                b.Title,
                b.Subject,
                b.ClassGrade,
                b.Description,
                b.MonthlyFee,
                b.ScheduleText,
                b.MaxStudents,
                folders = folders.Where(f => f.BatchId == b.Id).Select(f => new
                {
                    f.Id,
                    f.FolderName,
                    f.Description,
                    items = playlistItems.Where(p => p.FolderId == f.Id)
                })
            }),
            liveSessions,
            mockTests,
            studyMaterials
        });
    }

    // 4. Compare Tutors (3 to 5 Tutors Side-by-Side)
    [HttpGet("tutors/compare")]
    public async Task<IActionResult> CompareTutors([FromQuery] string teacherIds)
    {
        var ids = teacherIds.Split(',', StringSplitOptions.RemoveEmptyEntries)
            .Select(s => ulong.TryParse(s.Trim(), out var id) ? id : 0UL)
            .Where(id => id > 0)
            .Take(5)
            .ToList();

        var tutors = await (
            from tp in _db.TeacherProfiles
            join u in _db.Users on tp.UserId equals u.Id
            where ids.Contains(tp.UserId)
            select new
            {
                teacherId = u.Id,
                fullName = u.FullName,
                city = u.City,
                locality = u.Locality,
                profilePhotoUrl = tp.ProfilePhotoUrl,
                experienceYears = tp.ExperienceYears,
                monthlyFee = tp.MonthlyFee,
                perSessionFee = tp.PerSessionFee,
                ratingAvg = tp.RatingAvg,
                totalReviews = tp.TotalReviews,
                demoAvailable = tp.DemoAvailable,
                teachingMode = tp.TeachingMode,
                qualification = tp.Qualification,
                subjects = tp.SubjectsCsv,
                classes = tp.ClassesCsv,
                languages = tp.LanguagesCsv,
                isVerified = tp.VerificationStatus == "Verified",
                badges = new
                {
                    id = tp.IsIdVerified,
                    qualification = tp.IsQualificationVerified,
                    background = tp.IsBackgroundVerified
                }
            }
        ).ToListAsync();

        return Ok(tutors);
    }

    // 5. Free Demo Bookings
    [HttpPost("demos/book")]
    [HttpPost("demo-bookings")]
    public async Task<IActionResult> BookFreeDemo([FromBody] BookDemoRequest dto)
    {
        var demo = new DemoBooking
        {
            RequirementId = dto.RequirementId,
            StudentId = CurrentUserId,
            TeacherId = dto.TeacherId,
            ScheduledAt = dto.ScheduledAt,
            TeachingMode = dto.TeachingMode,
            MeetingLinkOrArea = dto.MeetingLinkOrArea,
            Status = "Requested"
        };
        _db.DemoBookings.Add(demo);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Free demo slot requested successfully!", demoId = demo.Id, status = demo.Status });
    }

    [HttpGet("demo-bookings")]
    public async Task<IActionResult> GetMyDemoBookings()
    {
        var demos = await (
            from d in _db.DemoBookings
            join t in _db.Users on d.TeacherId equals t.Id
            join tp in _db.TeacherProfiles on t.Id equals tp.UserId into tpGroup
            from tp in tpGroup.DefaultIfEmpty()
            where d.StudentId == CurrentUserId
            orderby d.ScheduledAt descending
            select new
            {
                d.Id,
                d.TeacherId,
                teacherName = t.FullName,
                d.ScheduledAt,
                d.TeachingMode,
                d.Status,
                d.MeetingLinkOrArea,
                d.CancellationReason,
                d.CreatedAt,
                ratingAvg = tp != null ? tp.RatingAvg : 0
            }
        ).ToListAsync();

        return Ok(demos);
    }

    [HttpPost("demo-bookings/{id}/cancel")]
    public async Task<IActionResult> CancelDemoBooking(ulong id, [FromQuery] string? reason)
    {
        var demo = await _db.DemoBookings.FirstOrDefaultAsync(d => d.Id == id && d.StudentId == CurrentUserId);
        if (demo == null) return NotFound();

        demo.Status = "Cancelled";
        demo.CancellationReason = reason ?? "Cancelled by student";
        await _db.SaveChangesAsync();
        return Ok(new { message = "Demo cancelled.", demoId = demo.Id, status = demo.Status });
    }

    // 6. Weekly Mock Tests & Test Series
    [HttpGet("mock-tests")]
    public async Task<IActionResult> GetMockTests([FromQuery] string? subject, [FromQuery] string? classGrade, [FromQuery] string? category, [FromQuery] string? subCategory, [FromQuery] string? taxonomyPath = null, [FromQuery] string? testType = null, [FromQuery] bool? isFree = null, [FromQuery] string? q = null, [FromQuery] bool? freeOnly = false)
    {
        var query = _db.WeeklyMockTests.Where(t => t.IsActive && t.TestSeriesId == null);
        if (freeOnly == true || isFree == true) query = query.Where(t => t.IsFree || t.Price <= 0);
        else if (isFree == false) query = query.Where(t => !t.IsFree && t.Price > 0);
        if (!string.IsNullOrWhiteSpace(subject)) query = query.Where(t => t.Subject.Contains(subject));
        if (!string.IsNullOrWhiteSpace(classGrade)) query = query.Where(t => t.ClassGrade.Contains(classGrade));

        var list = await query.OrderByDescending(t => t.CreatedAt).ToListAsync();
        var sid = CurrentUserId.ToString();
        bool MatchesTestCat(WeeklyMockTest t)
        {
            var hay = $"{t.CategoryName} {t.SubCategoryName} {t.TaxonomyPath} {t.ExamCategory} {t.ClassGrade} {t.Subject} {t.Title}".ToLowerInvariant();
            if (!string.IsNullOrWhiteSpace(taxonomyPath))
            {
                var tp = taxonomyPath.Trim().ToLowerInvariant();
                var itemTp = (t.TaxonomyPath ?? "").Trim().ToLowerInvariant();
                if (!string.IsNullOrWhiteSpace(itemTp))
                {
                    if (!(itemTp == tp || itemTp.StartsWith(tp + " > ") || tp.StartsWith(itemTp + " > ") || itemTp.Contains(tp)))
                        return false;
                }
                else
                {
                    var tokens = tp.Split('>', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
                    var leaf = tokens.LastOrDefault() ?? tp;
                    if (!hay.Contains(leaf)) return false;
                }
            }
            if (!string.IsNullOrWhiteSpace(testType))
            {
                var tt = CatalogTaxonomySeeder.NormalizeTestType(testType);
                var curType = CatalogTaxonomySeeder.NormalizeTestType(t.TestType);
                if (!curType.Equals(tt, StringComparison.OrdinalIgnoreCase)) return false;
            }
            if (!string.IsNullOrWhiteSpace(category))
            {
                var c = category.Trim().ToLowerInvariant();
                if (c is "school classes" or "class 1-12") { if (!(hay.Contains("school") || hay.Contains("class"))) return false; }
                else if (c is "one day exams" or "one-day exams") { if (!(hay.Contains("one day") || hay.Contains("one-day") || hay.Contains("ssc") || hay.Contains("police") || hay.Contains("railway") || hay.Contains("banking") || hay.Contains("pet") || hay.Contains("tet"))) return false; }
                else if (!hay.Contains(c)) return false;
            }
            if (!string.IsNullOrWhiteSpace(subCategory))
            {
                var sc = subCategory.Trim().ToLowerInvariant();
                if (!((t.SubCategoryName ?? "").Equals(subCategory.Trim(), StringComparison.OrdinalIgnoreCase)
                      || (t.ClassGrade ?? "").Equals(subCategory.Trim(), StringComparison.OrdinalIgnoreCase)
                      || hay.Contains(sc)))
                    return false;
            }
            if (!string.IsNullOrWhiteSpace(q))
            {
                var qt = q.Trim().ToLowerInvariant();
                if (!hay.Contains(qt)) return false;
            }
            return true;
        }
        var visible = list.Where(t =>
            (!t.IsPrivateHomeTuition || t.TeacherId == CurrentUserId || (!string.IsNullOrWhiteSpace(t.AssignedStudentIdsCsv) && t.AssignedStudentIdsCsv.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).Contains(sid))) &&
            MatchesTestCat(t)
        ).ToList();

        var ids = visible.Select(t => t.Id).ToList();
        var folders = ids.Count > 0 ? await _db.TestSeriesFolders.AsNoTracking().Where(f => ids.Contains(f.TestSeriesId)).ToListAsync() : new List<TestSeriesFolder>();
        var children = ids.Count > 0 ? await _db.WeeklyMockTests.AsNoTracking().Where(c => c.IsActive && c.TestSeriesId != null && ids.Contains(c.TestSeriesId.Value)).ToListAsync() : new List<WeeklyMockTest>();
        var allQTestIds = ids.Concat(children.Select(c => c.Id)).ToList();
        var qCounts = allQTestIds.Count > 0
            ? await _db.TestQuestions.AsNoTracking().Where(q2 => allQTestIds.Contains(q2.TestId)).GroupBy(q2 => q2.TestId).Select(g => new { id = g.Key, cnt = g.Count() }).ToDictionaryAsync(x => x.id, x => x.cnt)
            : new Dictionary<ulong, int>();
        var users = await _db.Users.AsNoTracking().ToDictionaryAsync(u => u.Id, u => new { u.FullName, u.ProfilePhotoUrl });

        var enriched = visible.Select(t => new
        {
            t.Id,
            t.Title,
            t.Subject,
            t.ClassGrade,
            t.ExamCategory,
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
            t.IsPremium,
            t.TargetAudience,
            t.ThumbnailUrl,
            t.TestPdfUrl,
            t.TeacherId,
            teacherName = t.TeacherId.HasValue && users.TryGetValue(t.TeacherId.Value, out var u1) ? u1.FullName : "TutorSetu Official",
            teacherPhotoUrl = t.TeacherId.HasValue && users.TryGetValue(t.TeacherId.Value, out var u2) ? u2.ProfilePhotoUrl : null,
            folderCount = folders.Count(f => f.TestSeriesId == t.Id),
            testCount = children.Count(c => c.TestSeriesId == t.Id),
            questionCount = qCounts.GetValueOrDefault(t.Id, 0)
        }).ToList();
        return Ok(enriched);
    }

    [HttpGet("mock-tests/{id}")]
    public async Task<IActionResult> GetMockTestDetail(ulong id)
    {
        var test = await _db.WeeklyMockTests.FirstOrDefaultAsync(t => t.Id == id && t.IsActive);
        if (test == null) return NotFound(new { message = "Mock test not found." });

        var questions = await _db.TestQuestions
            .Where(q => q.TestId == id)
            .Select(q => new
            {
                q.Id,
                q.QuestionText,
                q.QuestionImageUrl,
                q.OptionA,
                q.OptionB,
                q.OptionC,
                q.OptionD,
                q.Marks
            })
            .ToListAsync();

        return Ok(new { test, questions });
    }

    [HttpPost("mock-tests/{id}/submit")]
    public async Task<IActionResult> SubmitMockTest(ulong id, [FromBody] SubmitTestAttemptRequest dto)
    {
        var test = await _db.WeeklyMockTests.FirstOrDefaultAsync(t => t.Id == id);
        if (test == null) return NotFound();

        var questions = await _db.TestQuestions.Where(q => q.TestId == id).ToListAsync();
        int correct = 0;
        int wrong = 0;
        decimal score = 0m;

        foreach (var q in questions)
        {
            var key = q.Id.ToString();
            if (dto.Answers.TryGetValue(key, out var selectedOpt))
            {
                if (selectedOpt.Trim().Equals(q.CorrectOption.Trim(), StringComparison.OrdinalIgnoreCase))
                {
                    correct++;
                    score += q.Marks;
                }
                else
                {
                    wrong++;
                }
            }
        }

        var attempt = new TestAttempt
        {
            TestId = id,
            StudentId = CurrentUserId,
            ScoreObtained = score,
            TotalQuestions = questions.Count,
            CorrectAnswers = correct,
            WrongAnswers = wrong,
            AnswersJson = JsonSerializer.Serialize(dto.Answers),
            CompletedAt = DateTime.UtcNow
        };
        _db.TestAttempts.Add(attempt);

        // Update streak points
        var streak = await _db.StudentStreaks.FirstOrDefaultAsync(s => s.StudentId == CurrentUserId);
        if (streak != null)
        {
            streak.RewardPoints += (int)(score * 5);
            streak.LastActivityDate = DateTime.UtcNow.Date;
        }

        await _db.SaveChangesAsync();
        return Ok(new
        {
            attemptId = attempt.Id,
            scoreObtained = score,
            totalMarks = test.TotalMarks,
            totalQuestions = questions.Count,
            correctAnswers = correct,
            wrongAnswers = wrong,
            percentage = test.TotalMarks > 0 ? Math.Round((score / test.TotalMarks) * 100, 1) : 0m
        });
    }

    [HttpGet("mock-tests/attempts")]
    public async Task<IActionResult> GetMyTestAttempts()
    {
        var attempts = await (
            from a in _db.TestAttempts
            join t in _db.WeeklyMockTests on a.TestId equals t.Id
            where a.StudentId == CurrentUserId
            orderby a.CompletedAt descending
            select new
            {
                a.Id,
                a.TestId,
                testTitle = t.Title,
                t.Subject,
                t.ClassGrade,
                a.ScoreObtained,
                t.TotalMarks,
                a.TotalQuestions,
                a.CorrectAnswers,
                a.WrongAnswers,
                a.CompletedAt
            }
        ).ToListAsync();

        return Ok(attempts);
    }

    // 7. Study Materials Marketplace (Notes, Worksheets, PYQs)
    [HttpGet("study-materials")]
    public async Task<IActionResult> GetStudyMaterials([FromQuery] string? category, [FromQuery] string? subject, [FromQuery] string? classGrade, [FromQuery] string? examType)
    {
        var query = _db.StudyMaterials.AsQueryable();
        if (!string.IsNullOrWhiteSpace(category)) query = query.Where(m => m.Category.Contains(category));
        if (!string.IsNullOrWhiteSpace(subject)) query = query.Where(m => m.Subject.Contains(subject));
        if (!string.IsNullOrWhiteSpace(classGrade)) query = query.Where(m => m.ClassGrade.Contains(classGrade));
        if (!string.IsNullOrWhiteSpace(examType) && examType != "All")
        {
            if (examType.Equals("K-12", StringComparison.OrdinalIgnoreCase) || examType.Equals("K12", StringComparison.OrdinalIgnoreCase))
            {
                query = query.Where(m => m.ExamType == "K-12" || m.ExamType == "CBSE" || m.ExamType == "ICSE" || m.ClassGrade.Contains("Class"));
            }
            else
            {
                query = query.Where(m => m.ExamType.Contains(examType) || m.ClassGrade.Contains(examType) || m.Title.Contains(examType));
            }
        }

        var list = await query.OrderByDescending(m => m.CreatedAt).ToListAsync();
        var sid = CurrentUserId.ToString();
        var visible = list.Where(m => !m.IsPrivateHomeTuition || m.TeacherId == CurrentUserId || (!string.IsNullOrWhiteSpace(m.AssignedStudentIdsCsv) && m.AssignedStudentIdsCsv.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).Contains(sid))).ToList();
        return Ok(visible);
    }

    [HttpPost("study-materials/{id}/unlock")]
    public async Task<IActionResult> UnlockStudyMaterial(ulong id)
    {
        var mat = await _db.StudyMaterials.FirstOrDefaultAsync(m => m.Id == id);
        if (mat == null) return NotFound();

        mat.DownloadsCount += 1;
        await _db.SaveChangesAsync();
        return Ok(new { message = "Study material unlocked successfully!", fileUrl = mat.FileUrl });
    }

    // 8. Homework & Practice
    [HttpGet("homework")]
    public async Task<IActionResult> GetMyHomework()
    {
        var hw = await _db.HomeworkAssignments
            .Where(h => h.StudentId == CurrentUserId || h.StudentId == null)
            .OrderByDescending(h => h.DueDate)
            .ToListAsync();
        return Ok(hw);
    }

    [HttpPost("homework/{id}/submit")]
    public async Task<IActionResult> SubmitHomework(ulong id, [FromBody] SubmitHomeworkRequest dto)
    {
        var hw = await _db.HomeworkAssignments.FirstOrDefaultAsync(h => h.Id == id);
        if (hw == null) return NotFound();

        hw.SubmissionPhotoUrl = dto.SubmissionPhotoUrl;
        hw.SubmittedAt = DateTime.UtcNow;
        hw.Status = "Submitted";
        await _db.SaveChangesAsync();
        return Ok(new { message = "Homework submitted for tutor review.", homeworkId = hw.Id, status = hw.Status });
    }

    // 9. Doubt-Solving Tickets
    [HttpPost("doubts")]
    public async Task<IActionResult> SubmitDoubt([FromBody] SubmitDoubtRequest dto)
    {
        var doubt = new DoubtTicket
        {
            StudentId = CurrentUserId,
            TeacherId = dto.TeacherId,
            Subject = dto.Subject,
            QuestionText = dto.QuestionText,
            QuestionPhotoUrl = dto.QuestionPhotoUrl,
            Status = "Open"
        };
        _db.DoubtTickets.Add(doubt);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Doubt submitted to tutor successfully.", doubtId = doubt.Id });
    }

    [HttpGet("doubts")]
    public async Task<IActionResult> GetMyDoubts()
    {
        var doubts = await (
            from d in _db.DoubtTickets
            join t in _db.Users on d.TeacherId equals t.Id
            where d.StudentId == CurrentUserId
            orderby d.CreatedAt descending
            select new
            {
                d.Id,
                d.TeacherId,
                teacherName = t.FullName,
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

    // 10. Daily Study Streak & Rewards
    [HttpGet("streak")]
    public async Task<IActionResult> GetMyStreak()
    {
        var streak = await _db.StudentStreaks.FirstOrDefaultAsync(s => s.StudentId == CurrentUserId);
        if (streak == null)
        {
            streak = new StudentStreak
            {
                StudentId = CurrentUserId,
                CurrentStreakDays = 1,
                LongestStreakDays = 1,
                RewardPoints = 50,
                BadgesJson = JsonSerializer.Serialize(new[] { "Welcome to TutorSetu" }),
                LastActivityDate = DateTime.UtcNow.Date
            };
            _db.StudentStreaks.Add(streak);
            await _db.SaveChangesAsync();
        }
        return Ok(streak);
    }

    // 11. AI Study Plan
    [HttpGet("ai-study-plan")]
    public async Task<IActionResult> GetAiStudyPlan()
    {
        var plan = await _db.AiStudyPlans
            .Where(p => p.StudentId == CurrentUserId)
            .OrderByDescending(p => p.UpdatedAt)
            .FirstOrDefaultAsync();
        return Ok(plan);
    }

    [HttpPost("ai-study-plan/generate")]
    public async Task<IActionResult> GenerateAiStudyPlan([FromBody] GenerateStudyPlanRequest dto)
    {
        var daysLeft = (dto.TargetExamDate.Date - DateTime.UtcNow.Date).Days;
        if (daysLeft <= 0) daysLeft = 30;

        var sampleSchedule = new
        {
            exam = dto.TargetExamName,
            daysRemaining = daysLeft,
            daily_slots = new[]
            {
                new { slot = "Morning 6:30 AM - 8:00 AM", focus = "Difficult Concepts, Theory & Revision" },
                new { slot = "Afternoon 4:30 PM - 6:00 PM", focus = "NCERT Exemplar & Problem Practice" },
                new { slot = "Evening 8:00 PM - 9:30 PM", focus = "TutorSetu Class & Doubt Resolution" }
            },
            weekly_milestone = "Solve 2 Mock Tests and revise formula sheets every weekend.",
            ai_tips = "Prioritize high-weightage topics first. Spend at least 45 minutes on self-revision after tuition."
        };

        var plan = new AiStudyPlan
        {
            StudentId = CurrentUserId,
            Title = dto.Title,
            TargetExamName = dto.TargetExamName,
            TargetExamDate = dto.TargetExamDate,
            DailyStudyHours = dto.DailyStudyHours,
            ScheduleJson = JsonSerializer.Serialize(sampleSchedule),
            TeacherNotes = dto.Notes
        };
        _db.AiStudyPlans.Add(plan);
        await _db.SaveChangesAsync();

        return Ok(new { message = "AI Study Plan generated!", planId = plan.Id, plan });
    }

    // 12. Parent Dashboard & Progress Reports
    [HttpGet("parent-dashboard")]
    public async Task<IActionResult> GetParentDashboard()
    {
        var studentId = CurrentUserId;
        var connections = await (
            from c in _db.TuitionConnections
            join t in _db.Users on c.TeacherId equals t.Id
            where c.StudentId == studentId
            select new
            {
                c.Id,
                c.Subject,
                c.ClassGrade,
                teacherId = t.Id,
                teacherName = t.FullName,
                c.AgreedMonthlyFee,
                c.TeachingMode,
                c.ScheduleSummary,
                c.Status,
                c.StartDate,
                c.ReplacementGuaranteeUntil,
                isReplacementActive = c.ReplacementGuaranteeUntil.HasValue && c.ReplacementGuaranteeUntil.Value >= DateTime.UtcNow.Date
            }
        ).ToListAsync();

        var attendance = await _db.SessionAttendances.Where(a => a.StudentId == studentId).OrderByDescending(a => a.SessionDate).Take(15).ToListAsync();
        var homeworks = await _db.HomeworkAssignments.Where(h => h.StudentId == studentId).OrderByDescending(h => h.DueDate).Take(10).ToListAsync();
        var progressReports = await _db.MonthlyProgressReports.Where(p => p.StudentId == studentId).OrderByDescending(p => p.CreatedAt).ToListAsync();
        var streak = await _db.StudentStreaks.FirstOrDefaultAsync(s => s.StudentId == studentId);
        var profile = await _db.StudentProfiles.FirstOrDefaultAsync(sp => sp.UserId == studentId);

        var totalSessions = attendance.Count;
        var presentCount = attendance.Count(a => a.Status == "Present");
        var attendancePct = totalSessions > 0 ? Math.Round((double)presentCount / totalSessions * 100, 1) : 100.0;

        return Ok(new
        {
            connections,
            attendance,
            attendanceRate = attendancePct,
            classesCompleted = totalSessions,
            homeworks,
            progressReports,
            streak,
            profile
        });
    }

    // 13. Replacement Guarantee Request
    [HttpPost("replacement-guarantee")]
    [HttpPost("connections/{connectionId}/request-replacement")]
    public async Task<IActionResult> RequestReplacement([FromBody] RequestReplacementDto dto)
    {
        var conn = await _db.TuitionConnections.FirstOrDefaultAsync(c => c.Id == dto.ConnectionId && c.StudentId == CurrentUserId);
        if (conn == null) return NotFound(new { message = "Tuition connection not found." });

        if (conn.ReplacementGuaranteeUntil.HasValue && DateTime.UtcNow.Date > conn.ReplacementGuaranteeUntil.Value.Date)
            return BadRequest(new { message = "14-Day Replacement Guarantee window has expired for this connection." });

        conn.Status = "ReplacementRequested";
        var rep = new ReplacementRequest
        {
            ConnectionId = conn.Id,
            StudentId = CurrentUserId,
            TeacherId = conn.TeacherId,
            Reason = dto.Reason,
            RequestedNewSubject = dto.RequestedNewSubject ?? conn.Subject,
            Status = "Requested"
        };
        _db.ReplacementRequests.Add(rep);

        _db.ComplaintsDisputes.Add(new ComplaintDispute
        {
            ReporterUserId = CurrentUserId,
            AgainstUserId = conn.TeacherId,
            Category = "Replacement",
            Description = $"Replacement Guarantee claim for Connection #{conn.Id}: {dto.Reason}",
            Status = "Open"
        });

        await _db.SaveChangesAsync();
        return Ok(new { message = "Replacement request submitted under 14-Day Guarantee. Our operations team will assign a verified tutor." });
    }

    // 14. Reviews & Ratings
    [HttpPost("reviews")]
    public async Task<IActionResult> SubmitReview([FromBody] SubmitReviewRequest dto)
    {
        var conn = await _db.TuitionConnections.FirstOrDefaultAsync(c => c.Id == dto.ConnectionId && c.StudentId == CurrentUserId && c.TeacherId == dto.TeacherId);
        if (conn == null)
            return BadRequest(new { message = "Only verified students with an active tuition connection can review this tutor." });

        var review = new ReviewRating
        {
            ConnectionId = dto.ConnectionId,
            StudentId = CurrentUserId,
            TeacherId = dto.TeacherId,
            Rating = Math.Clamp(dto.Rating, 1, 5),
            ReviewText = dto.ReviewText,
            CreatedAt = DateTime.UtcNow
        };
        _db.ReviewsRatings.Add(review);

        // Auto-update teacher rating_avg & total_reviews
        var tp = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == dto.TeacherId);
        if (tp != null)
        {
            var existingReviews = await _db.ReviewsRatings.Where(r => r.TeacherId == dto.TeacherId).Select(r => r.Rating).ToListAsync();
            existingReviews.Add(review.Rating);
            tp.TotalReviews = existingReviews.Count;
            tp.RatingAvg = Math.Round((decimal)existingReviews.Average(), 2);
        }

        await _db.SaveChangesAsync();
        return Ok(new { message = "Thank you! Your verified review has been published.", ratingAvg = tp?.RatingAvg });
    }

    // 15. Parent–Teacher Secure Chat & Safety (with Free Chat Cap + App Premium Unlimited Unlock)
    private async Task<bool> HasActiveAppPremiumAsync(ulong studentId)
    {
        return await _db.StudentSubscriptions.AnyAsync(s =>
            s.StudentId == studentId &&
            s.ItemType == "AppPremium" &&
            s.IsActive &&
            (s.ExpiresAt == null || s.ExpiresAt > DateTime.UtcNow));
    }

    [HttpGet("chat/{teacherId}")]
    public async Task<IActionResult> GetChatMessages(ulong teacherId)
    {
        var isBlocked = await _db.UserBlocks.AnyAsync(b => (b.BlockerUserId == CurrentUserId && b.BlockedUserId == teacherId) || (b.BlockerUserId == teacherId && b.BlockedUserId == CurrentUserId));
        if (isBlocked)
            return Ok(new { isBlocked = true, messages = Array.Empty<object>(), hasUnlimitedChat = false, freeMessageLimit = 5, sentCount = 0 });

        var messages = await _db.ChatMessages
            .Where(m => (m.SenderId == CurrentUserId && m.ReceiverId == teacherId) || (m.SenderId == teacherId && m.ReceiverId == CurrentUserId))
            .OrderBy(m => m.CreatedAt)
            .Take(100)
            .ToListAsync();

        var teacherProfile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == teacherId);
        var limit = teacherProfile?.FreeChatMessageLimit ?? 5;
        var sentCount = messages.Count(m => m.SenderId == CurrentUserId);
        var hasUnlimitedChat = await HasActiveAppPremiumAsync(CurrentUserId);

        return Ok(new { isBlocked = false, messages, hasUnlimitedChat, freeMessageLimit = limit, sentCount });
    }

    [HttpPost("chat")]
    public async Task<IActionResult> SendChatMessage([FromBody] SendMessageRequest dto)
    {
        var isBlocked = await _db.UserBlocks.AnyAsync(b => (b.BlockerUserId == CurrentUserId && b.BlockedUserId == dto.ReceiverId) || (b.BlockerUserId == dto.ReceiverId && b.BlockedUserId == CurrentUserId));
        if (isBlocked) return BadRequest(new { message = "Messaging disabled due to user block." });

        var hasUnlimited = await HasActiveAppPremiumAsync(CurrentUserId);
        if (!hasUnlimited)
        {
            var teacherProfile = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == dto.ReceiverId);
            var limit = teacherProfile?.FreeChatMessageLimit ?? 5;
            var sentCount = await _db.ChatMessages.CountAsync(m => m.SenderId == CurrentUserId && m.ReceiverId == dto.ReceiverId);
            if (sentCount >= limit)
            {
                return StatusCode(402, new
                {
                    code = "CHAT_LIMIT_REACHED",
                    message = $"Free chat limit ({limit} messages) reached for this teacher. Upgrade to TutorSetu App Premium for unlimited chat with any teacher!",
                    freeMessageLimit = limit,
                    sentCount
                });
            }
        }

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

    // 16. Subscriptions & Referrals
    [HttpGet("subscription")]
    public async Task<IActionResult> GetSubscriptionStatus()
    {
        var sp = await _db.StudentProfiles.FirstOrDefaultAsync(s => s.UserId == CurrentUserId);
        return Ok(new
        {
            tier = sp?.SubscriptionTier ?? "Free",
            walletBalance = sp?.WalletBalance ?? 0m,
            tiers = new[]
            {
                new { name = "Free", price = 0, features = "Standard Matching, 1 Free Demo, Batch Browsing" },
                new { name = "Silver_99", price = 99, features = "3 Free Demos, WhatsApp Alerts, Doubt Tickets" },
                new { name = "Gold_199", price = 199, features = "Unlimited Demos, Weekly Mock Tests, AI Study Plan" },
                new { name = "Platinum_299", price = 299, features = "Priority Tutor Matching, Dedicated Academic Advisor, Study Materials" }
            }
        });
    }

    [HttpPost("subscription/upgrade")]
    public async Task<IActionResult> UpgradeSubscription([FromQuery] string tier)
    {
        var validTiers = new[] { "Silver_99", "Gold_199", "Platinum_299" };
        if (!validTiers.Contains(tier)) return BadRequest(new { message = "Invalid subscription tier." });

        var sp = await _db.StudentProfiles.FirstOrDefaultAsync(s => s.UserId == CurrentUserId);
        if (sp != null)
        {
            sp.SubscriptionTier = tier;
            await _db.SaveChangesAsync();
        }
        return Ok(new { message = $"Upgraded to {tier} successfully!", tier });
    }

    [HttpGet("referrals")]
    public async Task<IActionResult> GetReferrals()
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == CurrentUserId);
        var refCode = user?.ReferralCode ?? $"STU{CurrentUserId}SETU";
        var referrals = await _db.Referrals.Where(r => r.ReferrerUserId == CurrentUserId).ToListAsync();
        var totalEarned = referrals.Where(r => r.Status == "Credited").Sum(r => r.RewardAmount);

        return Ok(new
        {
            referralCode = refCode,
            shareMessage = $"Use my TutorSetu referral code {refCode} to get ₹50 wallet credit on your first tuition booking!",
            totalReferrals = referrals.Count,
            totalEarnedCredit = totalEarned,
            referrals
        });
    }

    // 17. Report User / Safety Complaint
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

    // 18. Weekly Class & Exam Reminder Calendar
    [HttpGet("calendar")]
    public async Task<IActionResult> GetCalendar()
    {
        var sid = CurrentUserId;
        var demos = await (
            from d in _db.DemoBookings
            join u in _db.Users on d.TeacherId equals u.Id
            where d.StudentId == sid && d.Status != "Cancelled"
            orderby d.ScheduledAt
            select new
            {
                id = d.Id,
                type = "FreeDemo",
                title = $"Free Demo with {u.FullName}",
                subtitle = $"{d.TeachingMode} • {d.Status}",
                scheduledAt = d.ScheduledAt,
                status = d.Status
            }
        ).ToListAsync();

        var connections = await (
            from c in _db.TuitionConnections
            join u in _db.Users on c.TeacherId equals u.Id
            where c.StudentId == sid && c.Status == "Active"
            select new
            {
                id = c.Id,
                type = "OneOnOne",
                title = $"{c.Subject} ({c.ClassGrade}) with {u.FullName}",
                subtitle = c.ScheduleSummary,
                scheduledAt = c.StartDate,
                status = c.Status
            }
        ).ToListAsync();

        var batchSessions = await (
            from e in _db.BatchEnrollments
            join b in _db.CourseBatches on e.BatchId equals b.Id
            join s in _db.BatchLiveSessions on b.Id equals s.BatchId
            where e.StudentId == sid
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

        var examPlans = await _db.AiStudyPlans
            .Where(p => p.StudentId == sid)
            .Select(p => new
            {
                id = p.Id,
                type = "ExamReminder",
                title = $"Exam Target: {p.TargetExamName}",
                subtitle = p.Title,
                scheduledAt = p.TargetExamDate,
                status = "Upcoming"
            })
            .ToListAsync();

        return Ok(new { demos, connections, batchSessions, examPlans });
    }

    // 19. Student Profile (View & Edit + DP Photo)
    [HttpGet("profile")]
    public async Task<IActionResult> GetStudentProfile()
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == CurrentUserId);
        if (user == null) return NotFound();
        var sp = await _db.StudentProfiles.FirstOrDefaultAsync(s => s.UserId == CurrentUserId);
        var hasPremium = await HasActiveAppPremiumAsync(CurrentUserId);

        return Ok(new
        {
            id = user.Id,
            fullName = user.FullName,
            mobileNumber = user.MobileNumber,
            email = user.Email ?? "",
            state = user.State ?? "",
            city = user.City ?? "Kanpur",
            locality = user.Locality ?? "",
            pincode = user.Pincode ?? "",
            profilePhotoUrl = user.ProfilePhotoUrl,
            referralCode = user.ReferralCode ?? $"TS{user.Id}SETU",
            classGrade = sp?.ClassGrade ?? "Class 10",
            isMinor = sp?.IsMinor ?? true,
            parentMobile = sp?.ParentMobile,
            hasUnlimitedChat = hasPremium,
            subscriptionTier = sp?.SubscriptionTier ?? "Free"
        });
    }

    [HttpPut("profile")]
    public async Task<IActionResult> UpdateStudentProfile([FromBody] UpdateStudentProfileRequest dto)
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == CurrentUserId);
        if (user == null) return NotFound();

        user.FullName = dto.FullName.Trim();
        user.MobileNumber = dto.MobileNumber.Trim();
        user.State = dto.State.Trim();
        user.City = dto.City.Trim();
        user.Locality = dto.Locality.Trim();
        user.Pincode = dto.Pincode.Trim();
        user.Email = dto.Email.Trim().ToLowerInvariant();
        if (!string.IsNullOrWhiteSpace(dto.ProfilePhotoUrl))
            user.ProfilePhotoUrl = dto.ProfilePhotoUrl;

        var sp = await _db.StudentProfiles.FirstOrDefaultAsync(s => s.UserId == CurrentUserId);
        if (sp != null) sp.ClassGrade = dto.ClassGrade.Trim();

        await _db.SaveChangesAsync();
        return Ok(new { message = "Profile updated successfully!" });
    }

    // 20. Admin-Controlled Catalog Categories & Premium Plans
    [HttpGet("catalog-categories")]
    public async Task<IActionResult> GetCatalogCategories()
    {
        var cats = await _db.CatalogCategories
            .Where(c => c.IsActive)
            .OrderBy(c => c.SortOrder)
            .ThenBy(c => c.Id)
            .ToListAsync();
        return Ok(cats);
    }

    [HttpGet("premium-plans")]
    public async Task<IActionResult> GetPremiumPlans()
    {
        var plans = await _db.StudentPremiumPlans
            .Where(p => p.IsActive)
            .OrderBy(p => p.Price)
            .ToListAsync();
        var hasPremium = await HasActiveAppPremiumAsync(CurrentUserId);
        return Ok(new { hasUnlimitedChat = hasPremium, plans });
    }

    // 21. Student Subscriptions (Batches, Subjects, Notes, MockTests, AppPremium)
    [HttpGet("subscriptions")]
    public async Task<IActionResult> GetMySubscriptions()
    {
        var subs = await _db.StudentSubscriptions
            .Where(s => s.StudentId == CurrentUserId && s.IsActive)
            .OrderByDescending(s => s.SubscribedAt)
            .ToListAsync();
        return Ok(subs);
    }

    [HttpPost("subscriptions/subscribe")]
    public async Task<IActionResult> SubscribeItem([FromBody] SubscribeItemRequest dto)
    {
        if (string.Equals(dto.ItemType, "MockTest", StringComparison.OrdinalIgnoreCase))
        {
            var test = await _db.WeeklyMockTests.AsNoTracking().FirstOrDefaultAsync(t => t.Id == dto.ItemId && t.IsActive);
            if (test == null) return NotFound(new { message = "Test series not found." });
            if (!test.IsFree && test.Price > 0 && dto.AmountPaid < test.Price)
                return BadRequest(new { message = $"Payment of ₹{test.Price:0.##} is required for this paid Test Series." });
        }
        else if (string.Equals(dto.ItemType, "Batch", StringComparison.OrdinalIgnoreCase))
        {
            var batch = await _db.CourseBatches.AsNoTracking().FirstOrDefaultAsync(b => b.Id == dto.ItemId && b.IsActive);
            if (batch == null) return NotFound(new { message = "Batch not found." });
            if (!batch.IsFree && batch.MonthlyFee > 0 && dto.AmountPaid < batch.MonthlyFee)
                return BadRequest(new { message = $"Payment of ₹{batch.MonthlyFee:0.##} is required for this paid Batch." });
        }

        DateTime? expiresAt = null;
        if (dto.ItemType == "AppPremium")
        {
            var plan = await _db.StudentPremiumPlans.FirstOrDefaultAsync(p => p.Id == dto.ItemId);
            expiresAt = DateTime.UtcNow.AddMonths(plan?.DurationMonths ?? 1);
        }

        var existing = await _db.StudentSubscriptions.FirstOrDefaultAsync(s =>
            s.StudentId == CurrentUserId && s.ItemType == dto.ItemType && s.ItemId == dto.ItemId && s.IsActive);
        if (existing != null)
            return Ok(new { message = $"Already subscribed to {existing.ItemTitle}!", subscription = existing });

        var sub = new StudentSubscription
        {
            StudentId = CurrentUserId,
            ItemType = dto.ItemType,
            ItemId = dto.ItemId,
            TeacherId = dto.TeacherId,
            ItemTitle = dto.ItemTitle ?? dto.ItemType,
            AmountPaid = dto.AmountPaid,
            PaymentReference = dto.AmountPaid <= 0
                ? $"FREE_TS_{DateTime.UtcNow:yyyyMMddHHmmss}"
                : $"RZP_TS_{DateTime.UtcNow:yyyyMMddHHmmss}_{Random.Shared.Next(100, 999)}",
            SubscribedAt = DateTime.UtcNow,
            ExpiresAt = expiresAt,
            IsActive = true
        };
        _db.StudentSubscriptions.Add(sub);
        await _db.SaveChangesAsync();
        return Ok(new { message = $"Subscribed to {sub.ItemTitle} successfully!", subscription = sub });
    }

    // 22. Starred Teachers
    [HttpGet("starred-teachers")]
    public async Task<IActionResult> GetStarredTeachers()
    {
        var list = await (
            from st in _db.StarredTeachers
            join u in _db.Users on st.TeacherId equals u.Id
            join tp in _db.TeacherProfiles on u.Id equals tp.UserId
            where st.StudentId == CurrentUserId
            orderby st.CreatedAt descending
            select new
            {
                teacherId = u.Id,
                fullName = u.FullName,
                u.City,
                u.Locality,
                profilePhotoUrl = tp.ProfilePhotoUrl ?? u.ProfilePhotoUrl,
                tp.Qualification,
                tp.SubjectsCsv,
                tp.MonthlyFee,
                tp.RatingAvg
            }
        ).ToListAsync();
        return Ok(list);
    }

    [HttpPost("starred-teachers/{teacherId}/toggle")]
    public async Task<IActionResult> ToggleStarredTeacher(ulong teacherId)
    {
        var existing = await _db.StarredTeachers.FirstOrDefaultAsync(st => st.StudentId == CurrentUserId && st.TeacherId == teacherId);
        if (existing != null)
        {
            _db.StarredTeachers.Remove(existing);
            await _db.SaveChangesAsync();
            return Ok(new { isStarred = false, message = "Removed from Starred Teachers." });
        }
        _db.StarredTeachers.Add(new StarredTeacher { StudentId = CurrentUserId, TeacherId = teacherId });
        await _db.SaveChangesAsync();
        return Ok(new { isStarred = true, message = "Added to Starred Teachers!" });
    }

    // 23. In-App Downloads (Saved strictly inside Student Profile)
    [HttpGet("downloads")]
    public async Task<IActionResult> GetInAppDownloads([FromQuery] string? category)
    {
        var q = _db.InAppDownloads.Where(d => d.StudentId == CurrentUserId);
        if (!string.IsNullOrWhiteSpace(category)) q = q.Where(d => d.Category == category);
        var list = await q.OrderByDescending(d => d.SavedAt).ToListAsync();
        return Ok(list);
    }

    [HttpPost("downloads")]
    public async Task<IActionResult> SaveInAppDownload([FromBody] SaveDownloadRequest dto)
    {
        var item = new InAppDownload
        {
            StudentId = CurrentUserId,
            Category = dto.Category,
            Title = dto.Title,
            FileUrl = dto.FileUrl,
            TeacherName = dto.TeacherName,
            SavedAt = DateTime.UtcNow
        };
        _db.InAppDownloads.Add(item);
        await _db.SaveChangesAsync();
        return Ok(new { message = $"Saved to In-App Downloads ({dto.Category}).", item });
    }

    // 24. Content Comments (Batch, LiveClass, DemoClass, Notes, TestSeries)
    [HttpGet("comments/{itemType}/{itemId}")]
    public async Task<IActionResult> GetComments(string itemType, ulong itemId)
    {
        var list = await _db.ContentComments
            .Where(c => c.ItemType == itemType && c.ItemId == itemId)
            .OrderByDescending(c => c.CreatedAt)
            .Take(50)
            .ToListAsync();
        return Ok(list);
    }

    [HttpPost("comments")]
    public async Task<IActionResult> PostComment([FromBody] PostCommentRequest dto)
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == CurrentUserId);
        var comment = new ContentComment
        {
            UserId = CurrentUserId,
            UserName = user?.FullName ?? "Student",
            ItemType = dto.ItemType,
            ItemId = dto.ItemId,
            CommentText = dto.CommentText.Trim(),
            CreatedAt = DateTime.UtcNow
        };
        _db.ContentComments.Add(comment);
        await _db.SaveChangesAsync();
        return Ok(comment);
    }

    // 25. Chat Contacts (Subscribed Teachers + All Teachers when AppPremium active)
    [HttpGet("chat-contacts")]
    public async Task<IActionResult> GetChatContacts([FromQuery] string? search)
    {
        var hasUnlimited = await HasActiveAppPremiumAsync(CurrentUserId);
        var subTeacherIds = await _db.StudentSubscriptions
            .Where(s => s.StudentId == CurrentUserId && s.IsActive && s.TeacherId != null)
            .Select(s => s.TeacherId!.Value)
            .Distinct()
            .ToListAsync();

        var connTeacherIds = await _db.TuitionConnections
            .Where(c => c.StudentId == CurrentUserId && c.Status == "Active")
            .Select(c => c.TeacherId)
            .ToListAsync();

        var allowedIds = subTeacherIds.Union(connTeacherIds).ToHashSet();

        var teachersQuery = from u in _db.Users
                            join tp in _db.TeacherProfiles on u.Id equals tp.UserId
                            where u.Role == "Teacher" && !u.IsSuspended
                            select new
                            {
                                teacherId = u.Id,
                                fullName = u.FullName,
                                u.City,
                                profilePhotoUrl = tp.ProfilePhotoUrl ?? u.ProfilePhotoUrl,
                                tp.SubjectsCsv,
                                tp.FreeChatMessageLimit,
                                isSubscribed = allowedIds.Contains(u.Id)
                            };

        var allTeachers = await teachersQuery.ToListAsync();
        var filtered = allTeachers.Where(t =>
            (hasUnlimited || t.isSubscribed) &&
            (string.IsNullOrWhiteSpace(search) ||
             t.fullName.Contains(search, StringComparison.OrdinalIgnoreCase) ||
             t.SubjectsCsv.Contains(search, StringComparison.OrdinalIgnoreCase))
        );

        return Ok(new { hasUnlimitedChat = hasUnlimited, teachers = filtered });
    }

    // 26. Live + Offline Student Doubts With Photo Upload & Classroom Attendance
    [HttpPost("photo-doubts")]
    public async Task<IActionResult> CreateStudentDoubt([FromBody] CreateStudentDoubtRequest dto)
    {
        if (string.IsNullOrWhiteSpace(dto.QuestionText))
            return BadRequest(new { message = "Please enter your doubt question." });

        var doubt = new StudentDoubt
        {
            StudentId = CurrentUserId,
            TeacherId = dto.TeacherId,
            BatchId = dto.BatchId,
            LiveSessionId = dto.LiveSessionId,
            QuestionText = dto.QuestionText.Trim(),
            PhotoUrl = dto.PhotoUrl?.Trim(),
            Status = "Open",
            CreatedAt = DateTime.UtcNow
        };
        _db.StudentDoubts.Add(doubt);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Doubt submitted to teacher!", doubt });
    }

    [HttpGet("photo-doubts")]
    public async Task<IActionResult> GetMyStudentDoubts([FromQuery] ulong? teacherId = null, [FromQuery] ulong? liveSessionId = null)
    {
        var query = _db.StudentDoubts.Where(d => d.StudentId == CurrentUserId);
        if (teacherId.HasValue) query = query.Where(d => d.TeacherId == teacherId.Value);
        if (liveSessionId.HasValue) query = query.Where(d => d.LiveSessionId == liveSessionId.Value);

        var list = await (
            from d in query
            join t in _db.Users on d.TeacherId equals t.Id into tJoin
            from t in tJoin.DefaultIfEmpty()
            orderby d.CreatedAt descending
            select new
            {
                d.Id,
                d.StudentId,
                d.TeacherId,
                teacherName = t != null ? t.FullName : "Teacher",
                d.BatchId,
                d.LiveSessionId,
                d.QuestionText,
                d.PhotoUrl,
                d.TeacherReply,
                d.ReplyPhotoUrl,
                d.Status,
                d.CreatedAt
            }
        ).Take(100).ToListAsync();

        return Ok(list);
    }

    [HttpPost("attendance")]
    public async Task<IActionResult> MarkStudentAttendance([FromBody] MarkStudentAttendanceRequest dto)
    {
        var today = DateTime.UtcNow.Date;
        var existing = await _db.SessionAttendances.FirstOrDefaultAsync(a =>
            a.StudentId == CurrentUserId &&
            a.BatchSessionId == dto.BatchSessionId &&
            a.SessionDate == today);

        if (existing != null)
            return Ok(new { message = "Attendance already marked for today.", attendanceId = existing.Id });

        var att = new SessionAttendance
        {
            StudentId = CurrentUserId,
            BatchSessionId = dto.BatchSessionId,
            ConnectionId = dto.ConnectionId,
            SessionDate = today,
            Status = string.IsNullOrWhiteSpace(dto.Status) ? "Present" : dto.Status
        };
        _db.SessionAttendances.Add(att);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Attendance marked!", attendanceId = att.Id });
    }

    [AllowAnonymous]
    [HttpGet("premium-mock-tests")]
    public async Task<IActionResult> GetPremiumMockTests([FromQuery] string audience = "student", [FromQuery] string? category = null, [FromQuery] string? subCategory = null, [FromQuery] string? testType = null, [FromQuery] string? q = null)
    {
        var aud = string.IsNullOrWhiteSpace(audience) ? "student" : audience.Trim().ToLowerInvariant();
        var allTests = await _db.WeeklyMockTests.AsNoTracking()
            .Where(t => t.IsActive && t.IsPremium && t.PromotionStatus == "approved" && t.TestSeriesId == null && (t.TargetAudience == "both" || t.TargetAudience == aud))
            .OrderByDescending(t => t.CreatedAt)
            .ToListAsync();

        var tests = allTests.Where(t =>
        {
            if (!string.IsNullOrWhiteSpace(testType))
            {
                if (!CatalogTaxonomySeeder.NormalizeTestType(t.TestType).Equals(CatalogTaxonomySeeder.NormalizeTestType(testType), StringComparison.OrdinalIgnoreCase))
                    return false;
            }
            var hay = $"{t.CategoryName} {t.SubCategoryName} {t.TaxonomyPath} {t.ExamCategory} {t.ClassGrade} {t.Subject} {t.Title}".ToLowerInvariant();
            if (!string.IsNullOrWhiteSpace(category))
            {
                var c = category.Trim().ToLowerInvariant();
                if (c is "school classes" or "class 1-12") { if (!(hay.Contains("school") || hay.Contains("class"))) return false; }
                else if (c is "one day exams" or "one-day exams") { if (!(hay.Contains("one day") || hay.Contains("one-day") || hay.Contains("ssc") || hay.Contains("police") || hay.Contains("railway") || hay.Contains("banking") || hay.Contains("pet") || hay.Contains("tet"))) return false; }
                else if (!hay.Contains(c)) return false;
            }
            if (!string.IsNullOrWhiteSpace(subCategory))
            {
                var sc = subCategory.Trim().ToLowerInvariant();
                if (!((t.SubCategoryName ?? "").Equals(subCategory.Trim(), StringComparison.OrdinalIgnoreCase)
                      || (t.ClassGrade ?? "").Equals(subCategory.Trim(), StringComparison.OrdinalIgnoreCase)
                      || hay.Contains(sc)))
                    return false;
            }
            if (!string.IsNullOrWhiteSpace(q))
            {
                var qt = q.Trim().ToLowerInvariant();
                if (!hay.Contains(qt)) return false;
            }
            return true;
        }).ToList();

        var sIds = tests.Select(t => t.Id).ToList();
        var folders = sIds.Count > 0 ? await _db.TestSeriesFolders.AsNoTracking().Where(f => sIds.Contains(f.TestSeriesId)).OrderBy(f => f.SortOrder).ToListAsync() : new List<TestSeriesFolder>();
        var children = sIds.Count > 0 ? await _db.WeeklyMockTests.AsNoTracking().Where(c => c.IsActive && c.TestSeriesId != null && sIds.Contains(c.TestSeriesId.Value)).ToListAsync() : new List<WeeklyMockTest>();
        var allQTestIds = sIds.Concat(children.Select(c => c.Id)).ToList();
        var qCounts = allQTestIds.Count > 0
            ? await _db.TestQuestions.AsNoTracking().Where(q2 => allQTestIds.Contains(q2.TestId)).GroupBy(q2 => q2.TestId).Select(g => new { id = g.Key, cnt = g.Count() }).ToDictionaryAsync(x => x.id, x => x.cnt)
            : new Dictionary<ulong, int>();
        var users = await _db.Users.AsNoTracking().ToDictionaryAsync(u => u.Id, u => new { u.FullName, u.ProfilePhotoUrl });

        var result = tests.Select(t => new
        {
            t.Id,
            t.Title,
            t.Subject,
            t.ClassGrade,
            t.ExamCategory,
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
            t.IsPremium,
            t.TargetAudience,
            t.ThumbnailUrl,
            t.TestPdfUrl,
            t.TeacherId,
            teacherName = t.TeacherId.HasValue && users.TryGetValue(t.TeacherId.Value, out var u1) ? u1.FullName : "TutorSetu Official",
            teacherPhotoUrl = t.TeacherId.HasValue && users.TryGetValue(t.TeacherId.Value, out var u2) ? u2.ProfilePhotoUrl : null,
            questionCount = qCounts.GetValueOrDefault(t.Id, 0),
            folderCount = folders.Count(f => f.TestSeriesId == t.Id),
            testCount = children.Count(c => c.TestSeriesId == t.Id),
            folders = folders.Where(f => f.TestSeriesId == t.Id).Select(f => new
            {
                f.Id,
                f.FolderName,
                f.Description,
                f.SortOrder,
                f.ThumbnailUrl,
                tests = children.Where(c => c.FolderId == f.Id).Select(c => new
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
                    questionCount = qCounts.GetValueOrDefault(c.Id, 0)
                }).ToList()
            }).ToList()
        }).ToList();
        return Ok(result);
    }

    [AllowAnonymous]
    [HttpGet("test-series/{seriesId}/detail")]
    public async Task<IActionResult> GetTestSeriesDetail(ulong seriesId)
    {
        var series = await _db.WeeklyMockTests.AsNoTracking()
            .FirstOrDefaultAsync(t => t.Id == seriesId && t.IsActive);
        if (series == null) return NotFound(new { message = "Test series not found." });

        var teacher = series.TeacherId.HasValue
            ? await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == series.TeacherId.Value)
            : null;

        var hasAuth = ulong.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var uid);
        var isSubscribed = hasAuth && (series.IsFree || series.Price <= 0 || series.TeacherId == uid ||
            await _db.StudentSubscriptions.AnyAsync(s => s.StudentId == uid && s.ItemType == "MockTest" && s.ItemId == seriesId && s.IsActive));
        if (!hasAuth && (series.IsFree || series.Price <= 0)) isSubscribed = true;

        var folders = await _db.TestSeriesFolders.AsNoTracking()
            .Where(f => f.TestSeriesId == seriesId)
            .OrderBy(f => f.SortOrder)
            .ThenBy(f => f.Id)
            .ToListAsync();
        var childTests = await _db.WeeklyMockTests.AsNoTracking()
            .Where(c => c.IsActive && c.TestSeriesId == seriesId)
            .OrderBy(c => c.Id)
            .ToListAsync();
        var allIds = childTests.Select(c => c.Id).Append(series.Id).ToList();
        var qCounts = await _db.TestQuestions.AsNoTracking()
            .Where(q => allIds.Contains(q.TestId))
            .GroupBy(q => q.TestId)
            .Select(g => new { id = g.Key, cnt = g.Count() })
            .ToDictionaryAsync(x => x.id, x => x.cnt);

        return Ok(new
        {
            series = new
            {
                series.Id,
                series.Title,
                series.Subject,
                series.ClassGrade,
                series.CategoryName,
                series.SubCategoryName,
                series.TaxonomyPath,
                testType = CatalogTaxonomySeeder.NormalizeTestType(series.TestType),
                series.DurationMinutes,
                series.TotalMarks,
                series.ValidityDays,
                series.LanguageLabel,
                series.Price,
                series.OriginalPrice,
                isFree = series.IsFree || series.Price <= 0,
                series.IsPremium,
                series.ThumbnailUrl,
                series.TestPdfUrl,
                series.SyllabusSummary,
                series.TeacherId,
                teacherName = teacher?.FullName ?? "TutorSetu Official",
                teacherPhotoUrl = teacher?.ProfilePhotoUrl,
                questionCount = qCounts.GetValueOrDefault(series.Id, 0)
            },
            isSubscribed,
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
                    c.DurationMinutes,
                    c.TotalMarks,
                    c.ThumbnailUrl,
                    c.TestPdfUrl,
                    testType = CatalogTaxonomySeeder.NormalizeTestType(c.TestType),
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
                c.DurationMinutes,
                c.TotalMarks,
                c.ThumbnailUrl,
                c.TestPdfUrl,
                c.IsFree,
                c.IsFreePreview,
                c.Price,
                questionCount = qCounts.GetValueOrDefault(c.Id, 0)
            })
        });
    }
}
