using Microsoft.EntityFrameworkCore;
using TutorSetu.API.Data;
using TutorSetu.API.Models;

namespace TutorSetu.API.Services;

/// <summary>
/// Weighted Smart Tutor Matching Engine:
/// Hard eligibility filters first, then 30/20/20/10/10/10 weighted scoring.
/// </summary>
public class MatchingService
{
    private readonly TutorSetuDbContext _db;

    public MatchingService(TutorSetuDbContext db) => _db = db;

    public async Task<List<object>> ComputeAndStoreMatchesAsync(TuitionRequirement req)
    {
        var eligibleTeachers = await (
            from tp in _db.TeacherProfiles
            join u in _db.Users on tp.UserId equals u.Id
            where tp.VerificationStatus == "Verified"
                  && !tp.IsPausedForLeads
                  && u.IsActive && !u.IsSuspended
            select new { Teacher = tp, User = u }
        ).ToListAsync();

        var slotsByTeacher = await _db.TeacherAvailabilitySlots
            .Where(s => s.IsAvailable)
            .GroupBy(s => s.TeacherId)
            .ToDictionaryAsync(g => g.Key, g => g.ToList());

        var results = new List<(TutorMatch Match, TeacherProfile Teacher, User User)>();

        foreach (var item in eligibleTeachers)
        {
            var tp = item.Teacher;
            var u = item.User;

            // Hard filter 1: Teaching mode compatibility
            if (req.TeachingMode != "Both" && tp.TeachingMode != "Both" && tp.TeachingMode != req.TeachingMode)
                continue;

            // Hard filter 2: Subject match
            var subjects = tp.SubjectsCsv.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
            bool hasExactSubject = subjects.Any(s => s.Equals(req.Subject, StringComparison.OrdinalIgnoreCase));
            bool hasPartialSubject = subjects.Any(s => s.Contains(req.Subject, StringComparison.OrdinalIgnoreCase));
            if (!hasExactSubject && !hasPartialSubject)
                continue;

            // Hard filter 3: Class/grade match
            var classes = tp.ClassesCsv.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
            bool hasGrade = classes.Any(c => c.Equals(req.ClassGrade, StringComparison.OrdinalIgnoreCase));
            if (!hasGrade)
                continue;

            // Weighted Scoring (100 points total)
            decimal subjectScore = hasExactSubject ? 30m : 20m; // 30%
            decimal gradeScore = 20m; // 20%

            // Location fit (20%)
            decimal locationScore = 0m;
            if (req.TeachingMode == "Online" || tp.TeachingMode == "Online")
            {
                locationScore = 20m;
            }
            else if (string.Equals(u.City, req.City, StringComparison.OrdinalIgnoreCase))
            {
                locationScore = string.Equals(u.Locality, req.Locality, StringComparison.OrdinalIgnoreCase) ? 20m : 14m;
            }

            // Timing fit (10%)
            decimal timingScore = 5m;
            if (slotsByTeacher.TryGetValue(tp.UserId, out var slots) && slots.Count > 0)
            {
                bool exactTime = slots.Any(s => s.TimeSlotLabel.Contains(req.PreferredTiming.Split(' ')[0], StringComparison.OrdinalIgnoreCase));
                timingScore = exactTime ? 10m : 7m;
            }

            // Budget fit (10%)
            decimal budgetScore = 0m;
            if (tp.MonthlyFee <= req.BudgetMax && tp.MonthlyFee >= req.BudgetMin)
                budgetScore = 10m;
            else if (tp.MonthlyFee <= req.BudgetMax * 1.15m)
                budgetScore = 6m;

            // Rating & Experience (10%)
            decimal ratingScore = Math.Min(10m, (tp.RatingAvg / 5.0m) * 7m + Math.Min(3m, tp.ExperienceYears * 0.5m));

            decimal total = Math.Round(subjectScore + gradeScore + locationScore + timingScore + budgetScore + ratingScore, 2);

            var match = new TutorMatch
            {
                RequirementId = req.Id,
                TeacherId = tp.UserId,
                TotalScore = total,
                SubjectScore = subjectScore,
                GradeScore = gradeScore,
                LocationScore = locationScore,
                TimingScore = timingScore,
                BudgetScore = budgetScore,
                RatingScore = Math.Round(ratingScore, 2),
                AlgorithmVersion = "v1.0",
                LeadStatus = "Suggested"
            };

            results.Add((match, tp, u));
        }

        var ordered = results.OrderByDescending(r => r.Match.TotalScore).Take(10).ToList();
        if (ordered.Count > 0)
        {
            _db.TutorMatches.AddRange(ordered.Select(o => o.Match));
            req.Status = "Matched";
        }
        else
        {
            req.Status = "Unmatched";
        }

        await _db.SaveChangesAsync();

        return ordered.Select(o => (object)new
        {
            teacherId = o.User.Id,
            fullName = o.User.FullName,
            city = o.User.City,
            locality = o.User.Locality,
            qualification = o.Teacher.Qualification,
            experienceYears = o.Teacher.ExperienceYears,
            subjects = o.Teacher.SubjectsCsv,
            classes = o.Teacher.ClassesCsv,
            monthlyFee = o.Teacher.MonthlyFee,
            teachingMode = o.Teacher.TeachingMode,
            ratingAvg = o.Teacher.RatingAvg,
            totalReviews = o.Teacher.TotalReviews,
            demoAvailable = o.Teacher.DemoAvailable,
            verificationBadges = new
            {
                mobileVerified = o.User.IsMobileVerified,
                idVerified = o.Teacher.IsIdVerified,
                qualificationVerified = o.Teacher.IsQualificationVerified,
                backgroundVerified = o.Teacher.IsBackgroundVerified
            },
            matchScore = o.Match.TotalScore,
            scoreBreakdown = new
            {
                subject = o.Match.SubjectScore,
                grade = o.Match.GradeScore,
                location = o.Match.LocationScore,
                timing = o.Match.TimingScore,
                budget = o.Match.BudgetScore,
                rating = o.Match.RatingScore
            }
        }).ToList();
    }
}
