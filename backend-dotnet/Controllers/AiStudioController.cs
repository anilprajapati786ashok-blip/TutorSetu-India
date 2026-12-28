using System.Security.Claims;
using System.Text.Json;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using TutorSetu.API.Data;
using TutorSetu.API.Models;
using TutorSetu.API.Services;

namespace TutorSetu.API.Controllers;

[ApiController]
public class AiStudioController : ControllerBase
{
    private readonly TutorSetuDbContext _db;
    private readonly AiStudioService _ai;

    public AiStudioController(TutorSetuDbContext db, AiStudioService ai)
    {
        _db = db;
        _ai = ai;
    }

    private ulong CurrentUserId => ulong.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    // =========================================================================
    // TEACHER ENDPOINTS (/api/ai-studio/...)
    // =========================================================================

    [Authorize(Roles = "Teacher,Admin")]
    [HttpGet("api/ai-studio/my-access")]
    public async Task<IActionResult> GetMyAccess()
    {
        var uid = CurrentUserId;
        var sub = await _db.AiStudioSubscriptions.AsNoTracking().FirstOrDefaultAsync(s => s.TeacherUserId == uid);
        var pendingReq = await _db.AiStudioRequests.AsNoTracking()
            .Where(r => r.TeacherUserId == uid && r.Status == "Pending")
            .OrderByDescending(r => r.CreatedAt)
            .FirstOrDefaultAsync();

        if (sub == null)
        {
            return Ok(new
            {
                isEnabled = false,
                freeTrialEligible = true,
                planName = "Not Activated",
                totalQuota = 0,
                usedQuota = 0,
                remainingQuota = 0,
                maxItemsPerJob = 150,
                expiresAt = (DateTime?)null,
                isExpired = false,
                canExportPdf = false,
                canExportImages = false,
                canPublishApp = false,
                pendingRequest = pendingReq
            });
        }

        var isExpired = sub.ExpiresAt.HasValue && sub.ExpiresAt.Value <= DateTime.UtcNow;
        var remaining = Math.Max(0, sub.TotalQuota - sub.UsedQuota);

        return Ok(new
        {
            isEnabled = sub.IsEnabled && !isExpired,
            freeTrialEligible = false,
            rawEnabled = sub.IsEnabled,
            isExpired,
            planName = sub.PlanName,
            totalQuota = sub.TotalQuota,
            usedQuota = sub.UsedQuota,
            remainingQuota = remaining,
            maxItemsPerJob = sub.MaxItemsPerJob <= 0 || sub.MaxItemsPerJob == 30 || sub.MaxItemsPerJob == 100 ? 150 : Math.Clamp(sub.MaxItemsPerJob, 1, 150),
            expiresAt = sub.ExpiresAt,
            canExportPdf = sub.CanExportPdf,
            canExportImages = sub.CanExportImages,
            canPublishApp = sub.CanPublishApp,
            pendingRequest = pendingReq
        });
    }

    [AllowAnonymous]
    [HttpGet("api/ai-studio/plans")]
    public async Task<IActionResult> GetPublicPlans()
    {
        var plans = await _db.AiStudioPlans
            .AsNoTracking()
            .Where(p => p.IsActive)
            .OrderBy(p => p.SortOrder)
            .ThenBy(p => p.Id)
            .ToListAsync();
        return Ok(plans);
    }

    [Authorize(Roles = "Teacher,Admin")]
    [HttpPost("api/ai-studio/activate-free-trial")]
    public async Task<IActionResult> ActivateFreeTrial()
    {
        var uid = CurrentUserId;
        var existing = await _db.AiStudioSubscriptions.FirstOrDefaultAsync(s => s.TeacherUserId == uid);
        if (existing != null)
        {
            return BadRequest(new { message = "Free Trial has already been used for this account. Please select a paid upgrade plan." });
        }

        var trialPlan = await _db.AiStudioPlans
            .AsNoTracking()
            .Where(p => p.IsActive && p.IsFreeTrial)
            .OrderBy(p => p.SortOrder)
            .FirstOrDefaultAsync();

        var credits = trialPlan != null && trialPlan.Credits > 0 ? trialPlan.Credits : 5;
        var days = trialPlan != null && trialPlan.ValidityDays > 0 ? trialPlan.ValidityDays : 7;
        var planName = trialPlan?.Name ?? "Free Trial";

        var sub = new AiStudioSubscription
        {
            TeacherUserId = uid,
            IsEnabled = true,
            PlanName = planName,
            TotalQuota = credits,
            UsedQuota = 0,
            MaxItemsPerJob = 150,
            ExpiresAt = DateTime.UtcNow.AddDays(days),
            CanExportPdf = true,
            CanExportImages = true,
            CanPublishApp = true,
            UpdatedAt = DateTime.UtcNow
        };
        _db.AiStudioSubscriptions.Add(sub);
        await _db.SaveChangesAsync();
        return Ok(new { message = $"{planName} activated! You now have {credits} AI Studio credits valid for {days} days.", subscription = sub });
    }

    public record RequestAiAccessDto(string RequestedPlan, int RequestedQuota, string? PaymentUtr, decimal AmountPaid, string? Note, string? ScreenshotUrl = null);

    [Authorize(Roles = "Teacher,Admin")]
    [HttpPost("api/ai-studio/request-access")]
    public async Task<IActionResult> RequestAccess([FromBody] RequestAiAccessDto dto)
    {
        var planName = string.IsNullOrWhiteSpace(dto.RequestedPlan) ? "Starter" : dto.RequestedPlan.Trim();
        var duplicate = await _db.AiStudioRequests.AnyAsync(r =>
            r.TeacherUserId == CurrentUserId &&
            r.Status == "Pending" &&
            r.RequestedPlan == planName);
        if (duplicate)
        {
            return BadRequest(new { message = $"You already have a pending request for {planName}. Please wait for Admin verification." });
        }

        var req = new AiStudioRequest
        {
            TeacherUserId = CurrentUserId,
            RequestedPlan = planName,
            RequestedQuota = dto.RequestedQuota <= 0 ? 25 : dto.RequestedQuota,
            PaymentUtr = dto.PaymentUtr?.Trim(),
            ScreenshotUrl = dto.ScreenshotUrl?.Trim(),
            AmountPaid = dto.AmountPaid < 0 ? 0 : dto.AmountPaid,
            Note = dto.Note?.Trim(),
            Status = "Pending",
            CreatedAt = DateTime.UtcNow
        };
        _db.AiStudioRequests.Add(req);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Payment verified hone par Admin aapka plan turant active kar dega.", request = req });
    }

    [Authorize(Roles = "Teacher,Admin")]
    [RequestSizeLimit(40_000_000)]
    [HttpPost("api/ai-studio/generate")]
    public async Task<IActionResult> Generate(CancellationToken ct)
    {
        var uid = CurrentUserId;

        // Parse either JSON or multipart/form-data
        string docType = "mcq_slide";
        string languageMode = "bilingual_hi_top";
        string themePreset = "manthan_classic";
        string sourceType = "prompt";
        string prompt = string.Empty;
        string? rawText = null;
        string? subject = null;
        string? classGrade = null;
        string configJson = "{}";
        int requestedItems = 5;
        bool includeDiagrams = true;
        var attachments = new List<AiStudioAttachment>();

        if (Request.HasFormContentType)
        {
            var form = await Request.ReadFormAsync(ct);
            docType = form["docType"].FirstOrDefault() ?? docType;
            languageMode = form["languageMode"].FirstOrDefault() ?? languageMode;
            themePreset = form["themePreset"].FirstOrDefault() ?? themePreset;
            sourceType = form["sourceType"].FirstOrDefault() ?? sourceType;
            prompt = form["prompt"].FirstOrDefault() ?? string.Empty;
            rawText = form["rawText"].FirstOrDefault();
            subject = form["subject"].FirstOrDefault();
            classGrade = form["classGrade"].FirstOrDefault();
            configJson = form["configJson"].FirstOrDefault() ?? "{}";
            if (int.TryParse(form["itemCount"].FirstOrDefault(), out var ic)) requestedItems = ic;
            if (bool.TryParse(form["includeDiagrams"].FirstOrDefault(), out var diag)) includeDiagrams = diag;

            foreach (var file in form.Files)
            {
                if (file.Length == 0) continue;
                if (file.Length > 15 * 1024 * 1024)
                    return BadRequest(new { message = $"File '{file.FileName}' exceeds 15 MB limit." });

                var ext = Path.GetExtension(file.FileName).ToLowerInvariant();
                var mime = ext switch
                {
                    ".jpg" or ".jpeg" => "image/jpeg",
                    ".png" => "image/png",
                    ".webp" => "image/webp",
                    ".pdf" => "application/pdf",
                    _ => file.ContentType
                };
                if (string.IsNullOrWhiteSpace(mime) || (!mime.StartsWith("image/") && mime != "application/pdf"))
                    return BadRequest(new { message = $"Unsupported file type '{ext}'. Upload JPG, PNG, WEBP, or PDF." });

                using var ms = new MemoryStream();
                await file.CopyToAsync(ms, ct);
                attachments.Add(new AiStudioAttachment(mime, ms.ToArray(), file.FileName));
            }
        }
        else
        {
            using var doc = await JsonDocument.ParseAsync(Request.Body, cancellationToken: ct);
            var root = doc.RootElement;
            docType = root.TryGetProperty("docType", out var dt) ? (dt.GetString() ?? docType) : docType;
            languageMode = root.TryGetProperty("languageMode", out var lm) ? (lm.GetString() ?? languageMode) : languageMode;
            themePreset = root.TryGetProperty("themePreset", out var tp) ? (tp.GetString() ?? themePreset) : themePreset;
            sourceType = root.TryGetProperty("sourceType", out var st) ? (st.GetString() ?? sourceType) : sourceType;
            prompt = root.TryGetProperty("prompt", out var pr) ? (pr.GetString() ?? string.Empty) : string.Empty;
            rawText = root.TryGetProperty("rawText", out var rt) ? rt.GetString() : null;
            subject = root.TryGetProperty("subject", out var sb) ? sb.GetString() : null;
            classGrade = root.TryGetProperty("classGrade", out var cg) ? cg.GetString() : null;
            configJson = root.TryGetProperty("configJson", out var cj) ? (cj.ValueKind == JsonValueKind.String ? (cj.GetString() ?? "{}") : cj.GetRawText()) : "{}";
            if (root.TryGetProperty("itemCount", out var icEl) && icEl.TryGetInt32(out var ic)) requestedItems = ic;
            if (root.TryGetProperty("includeDiagrams", out var dgEl) && (dgEl.ValueKind == JsonValueKind.True || dgEl.ValueKind == JsonValueKind.False))
                includeDiagrams = dgEl.GetBoolean();
        }

        if (string.IsNullOrWhiteSpace(prompt) && string.IsNullOrWhiteSpace(rawText) && attachments.Count == 0)
            return BadRequest(new { message = "Please provide a topic prompt, pasted text, or upload a photo/PDF." });

        // Pre-check subscription before calling Gemini
        var preSub = await _db.AiStudioSubscriptions.AsNoTracking().FirstOrDefaultAsync(s => s.TeacherUserId == uid, ct);
        if (preSub == null || !preSub.IsEnabled)
            return StatusCode(403, new { code = "AI_STUDIO_DISABLED", message = "AI Studio is not enabled for your account. Request access from Admin." });
        if (preSub.ExpiresAt.HasValue && preSub.ExpiresAt.Value <= DateTime.UtcNow)
            return StatusCode(403, new { code = "AI_STUDIO_EXPIRED", message = "Your AI Studio plan has expired. Please request renewal from Admin." });
        if (preSub.UsedQuota >= preSub.TotalQuota)
            return StatusCode(403, new { code = "AI_STUDIO_QUOTA_EXCEEDED", message = "Your AI Studio quota is exhausted. Please request an upgrade from Admin." });

        var maxAllowed = preSub.MaxItemsPerJob <= 0 || preSub.MaxItemsPerJob == 30 || preSub.MaxItemsPerJob == 100
            ? 150
            : Math.Clamp(preSub.MaxItemsPerJob, 1, 150);
        requestedItems = Math.Clamp(requestedItems, 1, maxAllowed);

        var genResult = await _ai.GenerateAsync(new AiStudioGenerationInput(
            docType, languageMode, sourceType, prompt, rawText, subject, classGrade, requestedItems, includeDiagrams, attachments
        ), ct);

        if (!genResult.Success || string.IsNullOrWhiteSpace(genResult.ContentJson))
            return BadRequest(new { message = genResult.ErrorMessage ?? "AI generation failed." });

        AiStudioDocument? savedDoc = null;
        AiStudioSubscription? updatedSub = null;
        string? txError = null;

        var strategy = _db.Database.CreateExecutionStrategy();
        await strategy.ExecuteAsync(async () =>
        {
            await using var tx = await _db.Database.BeginTransactionAsync(ct);

            var sub = await _db.AiStudioSubscriptions.FirstOrDefaultAsync(s => s.TeacherUserId == uid, ct);
            if (sub == null || !sub.IsEnabled || (sub.ExpiresAt.HasValue && sub.ExpiresAt.Value <= DateTime.UtcNow) || sub.UsedQuota >= sub.TotalQuota)
            {
                txError = "AI Studio quota or subscription is no longer valid.";
                await tx.RollbackAsync(ct);
                return;
            }

            sub.UsedQuota += 1;
            sub.UpdatedAt = DateTime.UtcNow;
            updatedSub = sub;

            savedDoc = new AiStudioDocument
            {
                TeacherUserId = uid,
                Title = genResult.SuggestedTitle,
                DocType = docType,
                LanguageMode = languageMode,
                ThemePreset = themePreset,
                ConfigJson = configJson,
                ContentJson = genResult.ContentJson,
                SourceType = sourceType,
                ItemCount = genResult.ItemCount,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            _db.AiStudioDocuments.Add(savedDoc);
            await _db.SaveChangesAsync(ct);

            _db.AiStudioUsageLogs.Add(new AiStudioUsageLog
            {
                TeacherUserId = uid,
                DocumentId = savedDoc.Id,
                ActionType = attachments.Count > 0 ? "ocr" : "generate",
                CreditsUsed = 1,
                CreatedAt = DateTime.UtcNow
            });

            await _db.SaveChangesAsync(ct);
            await tx.CommitAsync(ct);
        });

        if (txError != null || savedDoc == null)
            return StatusCode(403, new { message = txError ?? "Could not complete generation transaction." });

        return Ok(new
        {
            message = "Generated successfully!",
            document = savedDoc,
            remainingQuota = Math.Max(0, (updatedSub?.TotalQuota ?? 0) - (updatedSub?.UsedQuota ?? 0)),
            usedQuota = updatedSub?.UsedQuota ?? 0,
            totalQuota = updatedSub?.TotalQuota ?? 0
        });
    }

    [Authorize(Roles = "Teacher,Admin")]
    [HttpGet("api/ai-studio/documents")]
    public async Task<IActionResult> ListDocuments()
    {
        var uid = CurrentUserId;
        var list = await _db.AiStudioDocuments.AsNoTracking()
            .Where(d => d.TeacherUserId == uid)
            .OrderByDescending(d => d.UpdatedAt)
            .Select(d => new
            {
                d.Id,
                d.Title,
                d.DocType,
                d.LanguageMode,
                d.ThemePreset,
                d.SourceType,
                d.ItemCount,
                d.CreatedAt,
                d.UpdatedAt
            })
            .ToListAsync();
        return Ok(list);
    }

    [Authorize(Roles = "Teacher,Admin")]
    [HttpGet("api/ai-studio/documents/{id}")]
    public async Task<IActionResult> GetDocument(ulong id)
    {
        var doc = await _db.AiStudioDocuments.AsNoTracking()
            .FirstOrDefaultAsync(d => d.Id == id && d.TeacherUserId == CurrentUserId);
        if (doc == null) return NotFound(new { message = "Document not found." });
        return Ok(doc);
    }

    public record UpdateAiDocumentDto(string? Title, string? ThemePreset, string? LanguageMode, string? ConfigJson, string? ContentJson, int? ItemCount);

    [Authorize(Roles = "Teacher,Admin")]
    [HttpPut("api/ai-studio/documents/{id}")]
    public async Task<IActionResult> UpdateDocument(ulong id, [FromBody] UpdateAiDocumentDto dto)
    {
        var doc = await _db.AiStudioDocuments.FirstOrDefaultAsync(d => d.Id == id && d.TeacherUserId == CurrentUserId);
        if (doc == null) return NotFound(new { message = "Document not found." });

        if (!string.IsNullOrWhiteSpace(dto.Title)) doc.Title = dto.Title.Trim();
        if (!string.IsNullOrWhiteSpace(dto.ThemePreset)) doc.ThemePreset = dto.ThemePreset.Trim();
        if (!string.IsNullOrWhiteSpace(dto.LanguageMode)) doc.LanguageMode = dto.LanguageMode.Trim();
        if (!string.IsNullOrWhiteSpace(dto.ConfigJson)) doc.ConfigJson = dto.ConfigJson;
        if (!string.IsNullOrWhiteSpace(dto.ContentJson)) doc.ContentJson = dto.ContentJson;
        if (dto.ItemCount.HasValue && dto.ItemCount.Value > 0) doc.ItemCount = dto.ItemCount.Value;
        doc.UpdatedAt = DateTime.UtcNow;

        await _db.SaveChangesAsync();
        return Ok(new { message = "Document saved!", document = doc });
    }

    [Authorize(Roles = "Teacher,Admin")]
    [HttpDelete("api/ai-studio/documents/{id}")]
    public async Task<IActionResult> DeleteDocument(ulong id)
    {
        var doc = await _db.AiStudioDocuments.FirstOrDefaultAsync(d => d.Id == id && d.TeacherUserId == CurrentUserId);
        if (doc == null) return NotFound(new { message = "Document not found." });
        _db.AiStudioDocuments.Remove(doc);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Studio document deleted." });
    }

    public record PublishMockTestFromStudioDto(
        string? Title,
        string? Subject,
        string? ClassGrade,
        string? CategoryName,
        int DurationMinutes = 30,
        bool IsFree = true,
        decimal Price = 0m
    );

    [Authorize(Roles = "Teacher,Admin")]
    [HttpPost("api/ai-studio/documents/{id}/publish-mock-test")]
    public async Task<IActionResult> PublishMockTest(ulong id, [FromBody] PublishMockTestFromStudioDto dto)
    {
        var uid = CurrentUserId;
        var sub = await _db.AiStudioSubscriptions.AsNoTracking().FirstOrDefaultAsync(s => s.TeacherUserId == uid);
        if (sub != null && !sub.CanPublishApp)
            return StatusCode(403, new { message = "Publishing to Student App is disabled for your AI Studio plan." });

        var doc = await _db.AiStudioDocuments.AsNoTracking().FirstOrDefaultAsync(d => d.Id == id && d.TeacherUserId == uid);
        if (doc == null) return NotFound(new { message = "Studio document not found." });

        using var parsed = JsonDocument.Parse(doc.ContentJson);
        if (!parsed.RootElement.TryGetProperty("questions", out var qArr) || qArr.ValueKind != JsonValueKind.Array || qArr.GetArrayLength() == 0)
            return BadRequest(new { message = "This document has no MCQ questions to publish." });

        var qCount = qArr.GetArrayLength();
        var test = new WeeklyMockTest
        {
            TeacherId = uid,
            Title = string.IsNullOrWhiteSpace(dto.Title) ? doc.Title : dto.Title.Trim(),
            Subject = string.IsNullOrWhiteSpace(dto.Subject) ? "General" : dto.Subject.Trim(),
            ClassGrade = string.IsNullOrWhiteSpace(dto.ClassGrade) ? "All" : dto.ClassGrade.Trim(),
            ExamCategory = dto.CategoryName ?? "K12",
            CategoryName = dto.CategoryName ?? "Class 1-12",
            DurationMinutes = dto.DurationMinutes > 0 ? dto.DurationMinutes : 30,
            TotalMarks = qCount,
            IsFree = dto.IsFree,
            Price = dto.IsFree ? 0m : dto.Price,
            IsActive = true,
            SyllabusSummary = $"Created via AI Studio ({doc.LanguageMode})"
        };
        _db.WeeklyMockTests.Add(test);
        await _db.SaveChangesAsync();

        foreach (var q in qArr.EnumerateArray())
        {
            var pq = q.TryGetProperty("primary_question", out var pqEl) ? pqEl.GetString() ?? "" : "";
            var sq = q.TryGetProperty("secondary_question", out var sqEl) ? sqEl.GetString() ?? "" : "";
            var fullQ = string.IsNullOrWhiteSpace(sq) ? pq : $"{pq}\n{sq}";

            var optMap = new Dictionary<string, string>();
            if (q.TryGetProperty("options", out var opts) && opts.ValueKind == JsonValueKind.Array)
            {
                foreach (var o in opts.EnumerateArray())
                {
                    var lbl = (o.TryGetProperty("label", out var lEl) ? lEl.GetString() : "A") ?? "A";
                    var po = o.TryGetProperty("primary", out var poEl) ? poEl.GetString() ?? "" : "";
                    var so = o.TryGetProperty("secondary", out var soEl) ? soEl.GetString() ?? "" : "";
                    optMap[lbl.ToUpperInvariant()] = string.IsNullOrWhiteSpace(so) ? po : $"{po} ({so})";
                }
            }

            var corr = (q.TryGetProperty("correct_option", out var cEl) ? cEl.GetString() : "A") ?? "A";
            var exp1 = q.TryGetProperty("explanation_primary", out var e1) ? e1.GetString() ?? "" : "";
            var exp2 = q.TryGetProperty("explanation_secondary", out var e2) ? e2.GetString() ?? "" : "";

            _db.TestQuestions.Add(new TestQuestion
            {
                TestId = test.Id,
                QuestionText = fullQ,
                OptionA = optMap.GetValueOrDefault("A", "Option A"),
                OptionB = optMap.GetValueOrDefault("B", "Option B"),
                OptionC = optMap.GetValueOrDefault("C", "Option C"),
                OptionD = optMap.GetValueOrDefault("D", "Option D"),
                CorrectOption = corr.Trim().ToUpperInvariant(),
                Explanation = string.IsNullOrWhiteSpace(exp2) ? exp1 : $"{exp1}\n{exp2}",
                Marks = 1m
            });
        }
        await _db.SaveChangesAsync();

        return Ok(new { message = $"Published Mock Test '{test.Title}' with {qCount} MCQs!", testId = test.Id });
    }

    public record PublishMaterialFromStudioDto(
        string? Title,
        string? Subject,
        string? ClassGrade,
        string? CategoryName,
        string? FileUrl,
        bool IsFree = true,
        decimal Price = 0m
    );

    [Authorize(Roles = "Teacher,Admin")]
    [HttpPost("api/ai-studio/documents/{id}/publish-material")]
    public async Task<IActionResult> PublishMaterial(ulong id, [FromBody] PublishMaterialFromStudioDto dto)
    {
        var uid = CurrentUserId;
        var sub = await _db.AiStudioSubscriptions.AsNoTracking().FirstOrDefaultAsync(s => s.TeacherUserId == uid);
        if (sub != null && !sub.CanPublishApp)
            return StatusCode(403, new { message = "Publishing to Student App is disabled for your AI Studio plan." });

        var doc = await _db.AiStudioDocuments.AsNoTracking().FirstOrDefaultAsync(d => d.Id == id && d.TeacherUserId == uid);
        if (doc == null) return NotFound(new { message = "Studio document not found." });

        var mat = new StudyMaterial
        {
            TeacherId = uid,
            Title = string.IsNullOrWhiteSpace(dto.Title) ? doc.Title : dto.Title.Trim(),
            Subject = string.IsNullOrWhiteSpace(dto.Subject) ? "General" : dto.Subject.Trim(),
            ClassGrade = string.IsNullOrWhiteSpace(dto.ClassGrade) ? "All" : dto.ClassGrade.Trim(),
            Category = "Notes",
            ExamType = dto.CategoryName ?? "K-12",
            CategoryName = dto.CategoryName ?? "Class 1-12",
            FileUrl = string.IsNullOrWhiteSpace(dto.FileUrl) ? $"/api/ai-studio/documents/{doc.Id}" : dto.FileUrl.Trim(),
            Price = dto.IsFree ? 0m : dto.Price,
            IsFreeTier = dto.IsFree,
            SyllabusSummary = $"AI Studio {doc.DocType} ({doc.ItemCount} items)"
        };
        _db.StudyMaterials.Add(mat);
        await _db.SaveChangesAsync();

        return Ok(new { message = $"Published '{mat.Title}' to Study Materials!", material = mat });
    }

    // =========================================================================
    // ADMIN ENDPOINTS (/api/admin/ai-studio/...)
    // =========================================================================

    [Authorize(Roles = "Admin")]
    [HttpGet("api/admin/ai-studio/overview")]
    public async Task<IActionResult> AdminOverview()
    {
        var teachers = await (
            from u in _db.Users.AsNoTracking()
            where u.Role == "Teacher"
            join tp in _db.TeacherProfiles.AsNoTracking() on u.Id equals tp.UserId into tpJoin
            from tp in tpJoin.DefaultIfEmpty()
            join sub in _db.AiStudioSubscriptions.AsNoTracking() on u.Id equals sub.TeacherUserId into subJoin
            from sub in subJoin.DefaultIfEmpty()
            orderby u.FullName
            select new
            {
                teacherUserId = u.Id,
                fullName = u.FullName,
                email = u.Email,
                mobileNumber = u.MobileNumber,
                city = u.City,
                isEnabled = sub != null && sub.IsEnabled,
                planName = sub != null ? sub.PlanName : "None",
                totalQuota = sub != null ? sub.TotalQuota : 0,
                usedQuota = sub != null ? sub.UsedQuota : 0,
                remainingQuota = sub != null ? Math.Max(0, sub.TotalQuota - sub.UsedQuota) : 0,
                maxItemsPerJob = sub != null ? (sub.MaxItemsPerJob <= 0 || sub.MaxItemsPerJob == 30 || sub.MaxItemsPerJob == 100 ? 150 : Math.Clamp(sub.MaxItemsPerJob, 1, 150)) : 150,
                expiresAt = sub != null ? sub.ExpiresAt : null,
                canExportPdf = sub == null || sub.CanExportPdf,
                canExportImages = sub == null || sub.CanExportImages,
                canPublishApp = sub == null || sub.CanPublishApp,
                updatedAt = sub != null ? sub.UpdatedAt : (DateTime?)null
            }
        ).ToListAsync();

        var requests = await (
            from r in _db.AiStudioRequests.AsNoTracking()
            join u in _db.Users.AsNoTracking() on r.TeacherUserId equals u.Id into uJoin
            from u in uJoin.DefaultIfEmpty()
            orderby r.CreatedAt descending
            select new
            {
                r.Id,
                r.TeacherUserId,
                teacherName = u != null ? u.FullName : $"Teacher #{r.TeacherUserId}",
                teacherEmail = u != null ? u.Email : null,
                r.RequestedPlan,
                r.RequestedQuota,
                r.PaymentUtr,
                r.ScreenshotUrl,
                r.AmountPaid,
                r.Note,
                r.Status,
                r.AdminNote,
                r.CreatedAt,
                r.ResolvedAt
            }
        ).Take(100).ToListAsync();

        var logs = await (
            from l in _db.AiStudioUsageLogs.AsNoTracking()
            join u in _db.Users.AsNoTracking() on l.TeacherUserId equals u.Id into uJoin
            from u in uJoin.DefaultIfEmpty()
            join d in _db.AiStudioDocuments.AsNoTracking() on l.DocumentId equals d.Id into dJoin
            from d in dJoin.DefaultIfEmpty()
            orderby l.CreatedAt descending
            select new
            {
                l.Id,
                l.TeacherUserId,
                teacherName = u != null ? u.FullName : $"Teacher #{l.TeacherUserId}",
                documentTitle = d != null ? d.Title : "-",
                docType = d != null ? d.DocType : "-",
                sourceType = d != null ? d.SourceType : "-",
                itemCount = d != null ? d.ItemCount : 0,
                l.ActionType,
                l.CreditsUsed,
                l.CreatedAt
            }
        ).Take(100).ToListAsync();

        var plans = await _db.AiStudioPlans
            .AsNoTracking()
            .OrderBy(p => p.SortOrder)
            .ThenBy(p => p.Id)
            .ToListAsync();

        var now = DateTime.UtcNow;
        var soon = now.AddDays(7);

        return Ok(new
        {
            kpis = new
            {
                activeTeachers = teachers.Count(t => t.isEnabled && (!t.expiresAt.HasValue || t.expiresAt > now)),
                totalGenerations = logs.Count,
                pendingRequests = requests.Count(r => r.Status == "Pending"),
                expiringSoon = teachers.Count(t => t.isEnabled && t.expiresAt.HasValue && t.expiresAt > now && t.expiresAt <= soon)
            },
            teachers,
            requests,
            logs,
            plans
        });
    }

    public record UpdateAiSubscriptionDto(
        bool IsEnabled,
        string PlanName,
        int TotalQuota,
        bool ResetUsedQuota,
        int MaxItemsPerJob,
        DateTime? ExpiresAt,
        bool CanExportPdf = true,
        bool CanExportImages = true,
        bool CanPublishApp = true
    );

    [Authorize(Roles = "Admin")]
    [HttpPut("api/admin/ai-studio/teachers/{teacherId}/subscription")]
    public async Task<IActionResult> UpdateTeacherSubscription(ulong teacherId, [FromBody] UpdateAiSubscriptionDto dto)
    {
        var sub = await _db.AiStudioSubscriptions.FirstOrDefaultAsync(s => s.TeacherUserId == teacherId);
        if (sub == null)
        {
            sub = new AiStudioSubscription { TeacherUserId = teacherId };
            _db.AiStudioSubscriptions.Add(sub);
        }

        sub.IsEnabled = dto.IsEnabled;
        sub.PlanName = string.IsNullOrWhiteSpace(dto.PlanName) ? "Starter" : dto.PlanName.Trim();
        sub.TotalQuota = Math.Max(0, dto.TotalQuota);
        if (dto.ResetUsedQuota) sub.UsedQuota = 0;
        sub.MaxItemsPerJob = dto.MaxItemsPerJob > 0 ? Math.Clamp(dto.MaxItemsPerJob, 1, 150) : 150;
        sub.ExpiresAt = dto.ExpiresAt;
        sub.CanExportPdf = dto.CanExportPdf;
        sub.CanExportImages = dto.CanExportImages;
        sub.CanPublishApp = dto.CanPublishApp;
        sub.UpdatedByAdminId = CurrentUserId;
        sub.UpdatedAt = DateTime.UtcNow;

        var tpl = sub.IsEnabled
            ? await _db.AdminMessageTemplates.AsNoTracking()
                .FirstOrDefaultAsync(t => t.TemplateKey == "ai_plan_approved_teacher" && t.IsActive)
            : null;
        if (tpl != null)
        {
            var teacherUser = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == teacherId);
            var msg = tpl.BodyTemplate
                .Replace("{teacher_name}", teacherUser?.FullName ?? "Teacher")
                .Replace("{item_title}", sub.PlanName);
            _db.Notifications.Add(new AppNotification
            {
                UserId = teacherId,
                TargetRole = "teacher",
                Title = tpl.Title,
                Message = msg,
                Type = "system",
                CreatedAt = DateTime.UtcNow
            });
        }

        await _db.SaveChangesAsync();
        return Ok(new { message = "AI Studio subscription updated!", subscription = sub });
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("api/admin/ai-studio/requests")]
    public async Task<IActionResult> ListRequests()
    {
        var list = await _db.AiStudioRequests.AsNoTracking().OrderByDescending(r => r.CreatedAt).Take(100).ToListAsync();
        return Ok(list);
    }

    public record ResolveAiRequestDto(string Decision, int? ApprovedQuota, int? ValidDays, string? PlanName, string? AdminNote);

    [Authorize(Roles = "Admin")]
    [HttpPost("api/admin/ai-studio/requests/{id}/resolve")]
    public async Task<IActionResult> ResolveRequest(ulong id, [FromBody] ResolveAiRequestDto dto)
    {
        var req = await _db.AiStudioRequests.FirstOrDefaultAsync(r => r.Id == id);
        if (req == null) return NotFound(new { message = "Request not found." });
        if (!string.Equals(req.Status, "Pending", StringComparison.OrdinalIgnoreCase))
            return BadRequest(new { message = $"Request already {req.Status}." });

        var isApprove = string.Equals(dto.Decision, "Approve", StringComparison.OrdinalIgnoreCase)
            || string.Equals(dto.Decision, "Approved", StringComparison.OrdinalIgnoreCase);

        AiStudioSubscription? updatedSub = null;
        await _db.Database.CreateExecutionStrategy().ExecuteAsync(async () =>
        {
            await using var tx = await _db.Database.BeginTransactionAsync();
            req.Status = isApprove ? "Approved" : "Rejected";
            req.AdminNote = dto.AdminNote?.Trim();
            req.ResolvedAt = DateTime.UtcNow;

            if (isApprove)
            {
                var sub = await _db.AiStudioSubscriptions.FirstOrDefaultAsync(s => s.TeacherUserId == req.TeacherUserId);
                if (sub == null)
                {
                    sub = new AiStudioSubscription { TeacherUserId = req.TeacherUserId };
                    _db.AiStudioSubscriptions.Add(sub);
                }
                sub.IsEnabled = true;
                sub.PlanName = string.IsNullOrWhiteSpace(dto.PlanName) ? req.RequestedPlan : dto.PlanName.Trim();
                var addQuota = dto.ApprovedQuota ?? req.RequestedQuota;
                sub.TotalQuota = Math.Max(sub.TotalQuota, 0) + Math.Max(1, addQuota);
                var days = dto.ValidDays ?? 30;
                sub.ExpiresAt = DateTime.UtcNow.AddDays(days > 0 ? days : 30);
                sub.CanExportPdf = true;
                sub.CanExportImages = true;
                sub.CanPublishApp = true;
                sub.UpdatedByAdminId = CurrentUserId;
                sub.UpdatedAt = DateTime.UtcNow;
                updatedSub = sub;

                var tpl = await _db.AdminMessageTemplates.AsNoTracking()
                    .FirstOrDefaultAsync(t => t.TemplateKey == "ai_plan_approved_teacher" && t.IsActive);
                if (tpl != null)
                {
                    var teacherUser = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == req.TeacherUserId);
                    var msg = tpl.BodyTemplate
                        .Replace("{teacher_name}", teacherUser?.FullName ?? "Teacher")
                        .Replace("{item_title}", sub.PlanName);
                    _db.Notifications.Add(new AppNotification
                    {
                        UserId = req.TeacherUserId,
                        TargetRole = "teacher",
                        Title = tpl.Title,
                        Message = msg,
                        Type = "system",
                        CreatedAt = DateTime.UtcNow
                    });
                }
            }

            await _db.SaveChangesAsync();
            await tx.CommitAsync();
        });

        return Ok(new { message = $"Request #{req.Id} marked {req.Status}.", request = req, subscription = updatedSub });
    }

    public record UpsertAiPlanDto(string Name, decimal PriceInr, int Credits, int ValidityDays, bool IsFreeTrial, bool IsActive = true, int SortOrder = 0);

    [Authorize(Roles = "Admin")]
    [HttpGet("api/admin/ai-studio/plans")]
    public async Task<IActionResult> AdminListPlans()
    {
        var plans = await _db.AiStudioPlans.AsNoTracking().OrderBy(p => p.SortOrder).ThenBy(p => p.Id).ToListAsync();
        return Ok(plans);
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("api/admin/ai-studio/plans")]
    public async Task<IActionResult> AdminCreatePlan([FromBody] UpsertAiPlanDto dto)
    {
        var plan = new AiStudioPlan
        {
            Name = dto.Name.Trim(),
            PriceInr = dto.IsFreeTrial ? 0 : Math.Max(0, dto.PriceInr),
            Credits = Math.Max(1, dto.Credits),
            ValidityDays = Math.Max(1, dto.ValidityDays),
            IsFreeTrial = dto.IsFreeTrial,
            IsActive = dto.IsActive,
            SortOrder = dto.SortOrder,
            UpdatedAt = DateTime.UtcNow
        };
        _db.AiStudioPlans.Add(plan);
        await _db.SaveChangesAsync();
        return Ok(new { message = "AI Studio plan created.", plan });
    }

    [Authorize(Roles = "Admin")]
    [HttpPut("api/admin/ai-studio/plans/{id}")]
    [HttpPost("api/admin/ai-studio/plans/{id}/update")]
    public async Task<IActionResult> AdminUpdatePlan(ulong id, [FromBody] UpsertAiPlanDto dto)
    {
        var plan = await _db.AiStudioPlans.FirstOrDefaultAsync(p => p.Id == id);
        if (plan == null) return NotFound(new { message = "Plan not found." });
        plan.Name = dto.Name.Trim();
        plan.PriceInr = dto.IsFreeTrial ? 0 : Math.Max(0, dto.PriceInr);
        plan.Credits = Math.Max(1, dto.Credits);
        plan.ValidityDays = Math.Max(1, dto.ValidityDays);
        plan.IsFreeTrial = dto.IsFreeTrial;
        plan.IsActive = dto.IsActive;
        plan.SortOrder = dto.SortOrder;
        plan.UpdatedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync();
        return Ok(new { message = "AI Studio plan updated.", plan });
    }

    [Authorize(Roles = "Admin")]
    [HttpDelete("api/admin/ai-studio/plans/{id}")]
    [HttpPost("api/admin/ai-studio/plans/{id}/delete")]
    public async Task<IActionResult> AdminDeletePlan(ulong id)
    {
        var plan = await _db.AiStudioPlans.FirstOrDefaultAsync(p => p.Id == id);
        if (plan == null) return NotFound(new { message = "Plan not found." });
        _db.AiStudioPlans.Remove(plan);
        await _db.SaveChangesAsync();
        return Ok(new { deleted = true, message = "AI Studio plan deleted." });
    }

    public record AssignAiPlanDto(ulong PlanId, bool ResetUsedQuota = false, bool ReplaceQuota = false);

    [Authorize(Roles = "Admin")]
    [HttpPost("api/admin/ai-studio/teachers/{teacherId}/assign-plan")]
    public async Task<IActionResult> AssignPlanToTeacher(ulong teacherId, [FromBody] AssignAiPlanDto dto)
    {
        var plan = await _db.AiStudioPlans.FirstOrDefaultAsync(p => p.Id == dto.PlanId);
        if (plan == null) return NotFound(new { message = "Selected AI Studio plan not found." });

        var teacherExists = await _db.Users.AnyAsync(u => u.Id == teacherId && u.Role == "Teacher");
        if (!teacherExists) return NotFound(new { message = "Teacher account not found." });

        var sub = await _db.AiStudioSubscriptions.FirstOrDefaultAsync(s => s.TeacherUserId == teacherId);
        if (sub == null)
        {
            sub = new AiStudioSubscription { TeacherUserId = teacherId };
            _db.AiStudioSubscriptions.Add(sub);
        }

        sub.IsEnabled = true;
        sub.PlanName = plan.Name;
        if (dto.ResetUsedQuota) sub.UsedQuota = 0;
        sub.TotalQuota = dto.ReplaceQuota
            ? Math.Max(1, plan.Credits)
            : Math.Max(sub.TotalQuota, 0) + Math.Max(1, plan.Credits);
        sub.ExpiresAt = DateTime.UtcNow.AddDays(plan.ValidityDays > 0 ? plan.ValidityDays : 30);
        sub.CanExportPdf = true;
        sub.CanExportImages = true;
        sub.CanPublishApp = true;
        sub.UpdatedByAdminId = CurrentUserId;
        sub.UpdatedAt = DateTime.UtcNow;

        var tpl = sub.IsEnabled
            ? await _db.AdminMessageTemplates.AsNoTracking()
                .FirstOrDefaultAsync(t => t.TemplateKey == "ai_plan_approved_teacher" && t.IsActive)
            : null;
        if (tpl != null)
        {
            var teacherUser = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == teacherId);
            var msg = tpl.BodyTemplate
                .Replace("{teacher_name}", teacherUser?.FullName ?? "Teacher")
                .Replace("{item_title}", sub.PlanName);
            _db.Notifications.Add(new AppNotification
            {
                UserId = teacherId,
                TargetRole = "teacher",
                Title = tpl.Title,
                Message = msg,
                Type = "system",
                CreatedAt = DateTime.UtcNow
            });
        }

        await _db.SaveChangesAsync();
        return Ok(new { message = $"Assigned '{plan.Name}' ({plan.Credits} credits, {plan.ValidityDays} days)!", subscription = sub });
    }

    [Authorize(Roles = "Admin")]
    [HttpGet("api/admin/ai-studio/usage-logs")]
    public async Task<IActionResult> UsageLogs()
    {
        var logs = await _db.AiStudioUsageLogs.AsNoTracking().OrderByDescending(l => l.CreatedAt).Take(150).ToListAsync();
        return Ok(logs);
    }
}
