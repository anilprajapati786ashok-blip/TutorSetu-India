using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using TutorSetu.API.Data;
using TutorSetu.API.Models;

namespace TutorSetu.API.Controllers;

[ApiController]
public class NotificationsController : ControllerBase
{
    private readonly TutorSetuDbContext _db;

    public NotificationsController(TutorSetuDbContext db) => _db = db;

    private ulong CurrentUserId => ulong.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);
    private string CurrentUserRole => (User.FindFirstValue(ClaimTypes.Role) ?? "Student").Trim();

    [Authorize]
    [HttpGet("api/notifications")]
    public async Task<IActionResult> GetMyNotifications()
    {
        var uid = CurrentUserId;
        var roleLower = CurrentUserRole.ToLowerInvariant();
        if (roleLower == "parent") roleLower = "student";

        var seenSetting = await _db.PlatformSettings.AsNoTracking()
            .FirstOrDefaultAsync(s => s.SettingKey == $"notif_seen_{uid}");
        DateTime lastSeenBroadcast = DateTime.MinValue;
        if (seenSetting != null && DateTime.TryParse(seenSetting.SettingValue, null, System.Globalization.DateTimeStyles.RoundtripKind, out var parsed))
            lastSeenBroadcast = parsed;

        var rows = await _db.Notifications.AsNoTracking()
            .Where(n => n.UserId == uid || (n.UserId == null && (n.TargetRole == "all" || n.TargetRole == roleLower)))
            .OrderByDescending(n => n.CreatedAt)
            .Take(60)
            .ToListAsync();

        var items = rows.Select(n => new
        {
            n.Id,
            n.UserId,
            n.TargetRole,
            n.Title,
            n.Message,
            n.Type,
            isRead = n.UserId == uid ? n.IsRead : (n.CreatedAt <= lastSeenBroadcast),
            n.CreatedAt
        }).ToList();

        var unreadCount = items.Count(i => !i.isRead);
        return Ok(new { unreadCount, items });
    }

    [Authorize]
    [HttpPost("api/notifications/mark-read")]
    public async Task<IActionResult> MarkAllRead()
    {
        var uid = CurrentUserId;
        var personalUnread = await _db.Notifications
            .Where(n => n.UserId == uid && !n.IsRead)
            .ToListAsync();

        foreach (var n in personalUnread)
            n.IsRead = true;

        var key = $"notif_seen_{uid}";
        var seen = await _db.PlatformSettings.FirstOrDefaultAsync(s => s.SettingKey == key);
        var nowStr = DateTime.UtcNow.ToString("O");
        if (seen == null)
        {
            _db.PlatformSettings.Add(new PlatformSetting
            {
                SettingKey = key,
                SettingValue = nowStr,
                UpdatedAt = DateTime.UtcNow
            });
        }
        else
        {
            seen.SettingValue = nowStr;
            seen.UpdatedAt = DateTime.UtcNow;
        }

        await _db.SaveChangesAsync();
        return Ok(new { ok = true, markedCount = personalUnread.Count });
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("api/admin/notifications/templates")]
    public async Task<IActionResult> GetTemplates()
    {
        var list = await _db.AdminMessageTemplates.AsNoTracking()
            .OrderBy(t => t.Id)
            .ToListAsync();
        return Ok(list);
    }

    public record UpdateTemplateDto(string Title, string BodyTemplate, bool IsActive);

    [Authorize(Roles = "Admin")]
    [HttpPut("api/admin/notifications/templates/{id}")]
    [HttpPost("api/admin/notifications/templates/{id}/update")]
    public async Task<IActionResult> UpdateTemplate(ulong id, [FromBody] UpdateTemplateDto dto)
    {
        var tpl = await _db.AdminMessageTemplates.FirstOrDefaultAsync(t => t.Id == id);
        if (tpl == null) return NotFound(new { message = "Template not found." });

        tpl.Title = string.IsNullOrWhiteSpace(dto.Title) ? tpl.Title : dto.Title.Trim();
        tpl.BodyTemplate = string.IsNullOrWhiteSpace(dto.BodyTemplate) ? tpl.BodyTemplate : dto.BodyTemplate.Trim();
        tpl.IsActive = dto.IsActive;
        tpl.UpdatedAt = DateTime.UtcNow;

        await _db.SaveChangesAsync();
        return Ok(new { message = "Message template updated!", template = tpl });
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("api/admin/notifications/sent")]
    public async Task<IActionResult> GetSentHistory()
    {
        var list = await (
            from n in _db.Notifications.AsNoTracking()
            join u in _db.Users.AsNoTracking() on n.UserId equals u.Id into uJoin
            from u in uJoin.DefaultIfEmpty()
            orderby n.CreatedAt descending
            select new
            {
                n.Id,
                n.UserId,
                recipientName = u != null ? $"{u.FullName} ({u.Role})" : null,
                recipientEmail = u != null ? u.Email : null,
                n.TargetRole,
                n.Title,
                n.Message,
                n.Type,
                n.IsRead,
                n.CreatedAt
            }
        ).Take(120).ToListAsync();

        return Ok(list);
    }

    public record SendAdminNotificationDto(
        string TargetRole,
        ulong? UserId,
        string Title,
        string Message,
        string Type = "announcement"
    );

    [Authorize(Roles = "Admin")]
    [HttpPost("api/admin/notifications/send")]
    public async Task<IActionResult> SendAdminNotification([FromBody] SendAdminNotificationDto dto)
    {
        if (string.IsNullOrWhiteSpace(dto.Title) || string.IsNullOrWhiteSpace(dto.Message))
            return BadRequest(new { message = "Title and message are required." });

        var target = (dto.TargetRole ?? "all").Trim().ToLowerInvariant();
        if (target == "user")
        {
            if (!dto.UserId.HasValue || dto.UserId.Value == 0)
                return BadRequest(new { message = "Please specify User ID for direct notification." });
            var u = await _db.Users.AsNoTracking().FirstOrDefaultAsync(x => x.Id == dto.UserId.Value);
            if (u == null) return NotFound(new { message = "Target user not found." });
            target = u.Role.ToLowerInvariant();
        }
        else if (target != "student" && target != "teacher" && target != "all")
        {
            target = "all";
        }

        var notif = new AppNotification
        {
            UserId = dto.TargetRole?.Trim().Equals("user", StringComparison.OrdinalIgnoreCase) == true ? dto.UserId : null,
            TargetRole = target,
            Title = dto.Title.Trim(),
            Message = dto.Message.Trim(),
            Type = string.IsNullOrWhiteSpace(dto.Type) ? "announcement" : dto.Type.Trim().ToLowerInvariant(),
            IsRead = false,
            CreatedAt = DateTime.UtcNow
        };

        _db.Notifications.Add(notif);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Notification sent!", notification = notif });
    }
}
