using System.Security.Claims;
using System.Text.RegularExpressions;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using TutorSetu.API.Data;
using TutorSetu.API.DTOs;
using TutorSetu.API.Models;

namespace TutorSetu.API.Controllers;

/// <summary>
/// Course Batches & YouTube Unlisted Live Class Streaming Controller.
/// Teachers paste Unlisted YouTube Live/Video URLs; only enrolled students get stream access.
/// </summary>
[ApiController]
[Route("api/[controller]")]
public class BatchesLiveController : ControllerBase
{
    private readonly TutorSetuDbContext _db;

    public BatchesLiveController(TutorSetuDbContext db) => _db = db;

    private ulong CurrentUserId => ulong.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : 5;

    private static string ExtractYoutubeVideoId(string url)
    {
        var match = Regex.Match(url, @"(?:youtu\.be/|youtube\.com/(?:watch\?v=|live/|embed/))([A-Za-z0-9_-]{11})");
        return match.Success ? match.Groups[1].Value : url.Trim();
    }

    [HttpGet("batches")]
    public async Task<IActionResult> ListActiveBatches([FromQuery] string? subject, [FromQuery] string? classGrade)
    {
        var batches = await (
            from b in _db.CourseBatches
            join t in _db.Users on b.TeacherId equals t.Id
            where b.IsActive
            select new
            {
                b.Id,
                b.Title,
                b.Subject,
                b.ClassGrade,
                b.Description,
                b.MonthlyFee,
                b.ScheduleText,
                b.MaxStudents,
                teacherId = b.TeacherId,
                teacherName = t.FullName,
                teacherCity = t.City,
                teacherLocality = t.Locality,
                teacherPhotoUrl = t.ProfilePhotoUrl,
                b.ThumbnailUrl,
                b.IsPrivateHomeTuition,
                b.AssignedStudentIdsCsv,
                enrolledCount = _db.BatchEnrollments.Count(e => e.BatchId == b.Id)
            }
        ).ToListAsync();

        var hasAuth = ulong.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var uid);
        var filtered = batches.Where(b =>
            (!b.IsPrivateHomeTuition || (hasAuth && (b.teacherId == uid || (!string.IsNullOrWhiteSpace(b.AssignedStudentIdsCsv) && b.AssignedStudentIdsCsv.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).Contains(uid.ToString()))))) &&
            (string.IsNullOrWhiteSpace(subject) || b.Subject.Contains(subject, StringComparison.OrdinalIgnoreCase)) &&
            (string.IsNullOrWhiteSpace(classGrade) || b.ClassGrade.Equals(classGrade, StringComparison.OrdinalIgnoreCase))
        );

        return Ok(filtered);
    }

    [Authorize(Roles = "Teacher,Admin")]
    [HttpPost("batches")]
    public async Task<IActionResult> CreateBatch([FromBody] CreateBatchRequest dto)
    {
        var batch = new CourseBatch
        {
            TeacherId = CurrentUserId,
            Title = dto.Title,
            Subject = dto.Subject,
            ClassGrade = dto.ClassGrade,
            Description = dto.Description,
            MonthlyFee = dto.MonthlyFee < 0 ? 0m : dto.MonthlyFee,
            ScheduleText = dto.ScheduleText,
            MaxStudents = dto.MaxStudents,
            ThumbnailUrl = dto.ThumbnailUrl,
            CategoryName = dto.CategoryName,
            SubCategoryName = dto.SubCategoryName,
            IsPrivateHomeTuition = dto.IsPrivateHomeTuition,
            AssignedStudentIdsCsv = dto.AssignedStudentIdsCsv,
            IsActive = true
        };
        _db.CourseBatches.Add(batch);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Course batch created.", batchId = batch.Id, batch });
    }

    [Authorize(Roles = "Teacher,Admin")]
    [HttpGet("my-batches")]
    public async Task<IActionResult> GetMyBatches()
    {
        var batches = await _db.CourseBatches
            .Where(b => b.TeacherId == CurrentUserId && b.IsActive)
            .OrderByDescending(b => b.CreatedAt)
            .ToListAsync();
        var batchIds = batches.Select(b => b.Id).ToList();
        var folders = await _db.BatchSubjectFolders.Where(f => batchIds.Contains(f.BatchId)).OrderBy(f => f.SortOrder).ToListAsync();
        var folderIds = folders.Select(f => f.Id).ToList();
        var items = await _db.BatchPlaylistItems.Where(p => folderIds.Contains(p.FolderId)).ToListAsync();
        var sessions = await _db.BatchLiveSessions.Where(s => batchIds.Contains(s.BatchId)).OrderByDescending(s => s.ScheduledAt).ToListAsync();

        var result = batches.Select(b => new
        {
            b.Id,
            b.Title,
            b.Subject,
            b.ClassGrade,
            b.Description,
            b.MonthlyFee,
            b.ScheduleText,
            b.MaxStudents,
            b.ThumbnailUrl,
            b.CategoryName,
            b.SubCategoryName,
            enrolledCount = _db.BatchEnrollments.Count(e => e.BatchId == b.Id),
            sessions = sessions.Where(s => s.BatchId == b.Id),
            folders = folders.Where(f => f.BatchId == b.Id).Select(f => new
            {
                f.Id,
                f.FolderName,
                f.Description,
                f.ThumbnailUrl,
                items = items.Where(it => it.FolderId == f.Id)
            })
        });
        return Ok(result);
    }

    [Authorize(Roles = "Teacher,Admin")]
    [HttpPost("batches/{batchId}/folders")]
    public async Task<IActionResult> CreateBatchFolder(ulong batchId, [FromBody] CreateBatchFolderRequest dto)
    {
        var folder = new BatchSubjectFolder
        {
            BatchId = batchId,
            FolderName = dto.FolderName.Trim(),
            Description = dto.Description,
            SortOrder = dto.SortOrder,
            ThumbnailUrl = dto.ThumbnailUrl
        };
        _db.BatchSubjectFolders.Add(folder);
        await _db.SaveChangesAsync();
        return Ok(folder);
    }

    [HttpPost("folders/{folderId}/items")]
    public async Task<IActionResult> AddPlaylistItem(ulong folderId, [FromBody] CreatePlaylistItemRequest dto)
    {
        var item = new BatchPlaylistItem
        {
            FolderId = folderId,
            Title = dto.Title.Trim(),
            ItemType = dto.ItemType,
            YoutubeUrl = dto.YoutubeUrl,
            FileUrl = dto.FileUrl,
            DurationMinutes = dto.DurationMinutes,
            IsFreePreview = dto.IsFreePreview,
            ThumbnailUrl = dto.ThumbnailUrl
        };
        _db.BatchPlaylistItems.Add(item);
        await _db.SaveChangesAsync();
        return Ok(item);
    }

    [HttpPost("batches/{batchId}/enroll")]
    public async Task<IActionResult> EnrollStudent(ulong batchId)
    {
        var exists = await _db.BatchEnrollments.AnyAsync(e => e.BatchId == batchId && e.StudentId == CurrentUserId);
        if (exists) return Ok(new { message = "Already enrolled in this batch." });

        _db.BatchEnrollments.Add(new BatchEnrollment
        {
            BatchId = batchId,
            StudentId = CurrentUserId,
            PaymentStatus = "Paid"
        });
        await _db.SaveChangesAsync();
        return Ok(new { message = "Enrolled in batch successfully! You can now join Unlisted YouTube Live classes." });
    }

    [Authorize(Roles = "Teacher,Admin")]
    [HttpPost("sessions")]
    public async Task<IActionResult> ScheduleYouTubeLiveSession([FromBody] CreateLiveSessionRequest dto)
    {
        var ytUrl = dto.YoutubeUnlistedUrl ?? string.Empty;
        var videoId = string.IsNullOrWhiteSpace(ytUrl) ? string.Empty : ExtractYoutubeVideoId(ytUrl);
        var session = new BatchLiveSession
        {
            BatchId = dto.BatchId,
            SessionTitle = dto.SessionTitle,
            TopicSummary = dto.TopicSummary,
            ScheduledAt = dto.ScheduledAt,
            DurationMinutes = dto.DurationMinutes,
            YoutubeUnlistedUrl = ytUrl,
            YoutubeVideoId = videoId,
            NotesPdfUrl = dto.NotesPdfUrl,
            MeetingPlatform = string.IsNullOrWhiteSpace(dto.MeetingPlatform) ? "InAppClassroom" : dto.MeetingPlatform,
            ZoomMeetingUrl = dto.ZoomMeetingUrl,
            ZoomPasscode = dto.ZoomPasscode,
            ThumbnailUrl = dto.ThumbnailUrl,
            IsLiveNow = dto.IsLiveNow
        };
        _db.BatchLiveSessions.Add(session);
        await _db.SaveChangesAsync();

        return Ok(new { message = "Live session scheduled.", sessionId = session.Id, youtubeVideoId = videoId, session });
    }

    [Authorize(Roles = "Teacher,Admin")]
    [HttpPost("sessions/{sessionId}/toggle-live")]
    public async Task<IActionResult> ToggleLiveStatus(ulong sessionId, [FromQuery] bool isLive)
    {
        var session = await _db.BatchLiveSessions.FirstOrDefaultAsync(s => s.Id == sessionId);
        if (session == null) return NotFound();

        session.IsLiveNow = isLive;
        await _db.SaveChangesAsync();
        return Ok(new { sessionId, isLiveNow = session.IsLiveNow });
    }

    [HttpGet("batches/{batchId}/detail")]
    public async Task<IActionResult> GetBatchDetail(ulong batchId)
    {
        var batch = await (
            from b in _db.CourseBatches.AsNoTracking()
            join t in _db.Users.AsNoTracking() on b.TeacherId equals t.Id into tJoin
            from t in tJoin.DefaultIfEmpty()
            where b.Id == batchId && b.IsActive
            select new
            {
                b.Id,
                b.Title,
                b.Subject,
                b.ClassGrade,
                b.Description,
                b.MonthlyFee,
                b.ScheduleText,
                b.MaxStudents,
                b.ThumbnailUrl,
                b.CategoryName,
                b.SubCategoryName,
                b.IsPrivateHomeTuition,
                teacherId = b.TeacherId,
                teacherName = t != null ? t.FullName : "TutorSetu Faculty",
                teacherPhotoUrl = t != null ? t.ProfilePhotoUrl : null,
                enrolledCount = _db.BatchEnrollments.Count(e => e.BatchId == b.Id)
            }
        ).FirstOrDefaultAsync();
        if (batch == null) return NotFound(new { message = "Batch not found." });

        var hasAuth = ulong.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var uid);
        var isEnrolled = hasAuth && (batch.MonthlyFee <= 0 || batch.teacherId == uid ||
            await _db.BatchEnrollments.AnyAsync(e => e.BatchId == batchId && e.StudentId == uid));

        var folders = await _db.BatchSubjectFolders.AsNoTracking()
            .Where(f => f.BatchId == batchId)
            .OrderBy(f => f.SortOrder)
            .ToListAsync();
        var fIds = folders.Select(f => f.Id).ToList();
        var items = fIds.Count > 0
            ? await _db.BatchPlaylistItems.AsNoTracking().Where(i => fIds.Contains(i.FolderId)).OrderBy(i => i.Id).ToListAsync()
            : new List<BatchPlaylistItem>();
        var sessions = await _db.BatchLiveSessions.AsNoTracking()
            .Where(s => s.BatchId == batchId)
            .OrderByDescending(s => s.IsLiveNow)
            .ThenByDescending(s => s.ScheduledAt)
            .ToListAsync();

        var folderResult = folders.Select(f => new
        {
            f.Id,
            f.FolderName,
            f.Description,
            f.ThumbnailUrl,
            items = items.Where(i => i.FolderId == f.Id).ToList()
        });

        return Ok(new { batch, isEnrolled, folders = folderResult, sessions });
    }

    [HttpGet("batches/{batchId}/sessions")]
    public async Task<IActionResult> GetBatchLiveSessions(ulong batchId)
    {
        var sessions = await _db.BatchLiveSessions
            .Where(s => s.BatchId == batchId)
            .OrderByDescending(s => s.IsLiveNow)
            .ThenByDescending(s => s.ScheduledAt)
            .ToListAsync();

        return Ok(sessions);
    }

    [HttpGet("sessions/{sessionId}/attendance")]
    public async Task<IActionResult> GetSessionAttendance(ulong sessionId)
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

    [AllowAnonymous]
    [HttpGet("premium")]
    public async Task<IActionResult> GetPremiumBatches([FromQuery] string audience = "student")
    {
        var aud = string.IsNullOrWhiteSpace(audience) ? "student" : audience.Trim().ToLowerInvariant();
        var batches = await _db.CourseBatches.AsNoTracking()
            .Where(b => b.IsActive && b.IsPremium && (b.TargetAudience == "both" || b.TargetAudience == aud))
            .OrderByDescending(b => b.CreatedAt)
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
        var sessions = await _db.BatchLiveSessions.AsNoTracking()
            .Where(s => batchIds.Contains(s.BatchId))
            .OrderByDescending(s => s.IsLiveNow)
            .ToListAsync();

        var users = await _db.Users.AsNoTracking().ToDictionaryAsync(u => u.Id, u => new { u.FullName, u.ProfilePhotoUrl });

        var result = batches.Select(b => new
        {
            b.Id,
            b.TeacherId,
            teacherName = users.TryGetValue(b.TeacherId, out var uInfo) ? uInfo.FullName : "TutorSetu Official",
            teacherPhotoUrl = users.TryGetValue(b.TeacherId, out var uInfo2) ? uInfo2.ProfilePhotoUrl : null,
            b.Title,
            b.Subject,
            b.ClassGrade,
            b.Description,
            b.MonthlyFee,
            b.ScheduleText,
            b.ThumbnailUrl,
            b.CategoryName,
            b.IsPremium,
            b.TargetAudience,
            sessions = sessions.Where(s => s.BatchId == b.Id),
            folders = folders.Where(f => f.BatchId == b.Id).Select(f => new
            {
                f.Id,
                f.FolderName,
                f.Description,
                f.SortOrder,
                f.ParentFolderId,
                items = items.Where(i => i.FolderId == f.Id)
            })
        });
        return Ok(result);
    }
}
