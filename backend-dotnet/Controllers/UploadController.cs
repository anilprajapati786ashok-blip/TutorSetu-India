using Microsoft.AspNetCore.Mvc;

namespace TutorSetu.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public class UploadController : ControllerBase
{
    private static readonly HashSet<string> AllowedCategories = new(StringComparer.OrdinalIgnoreCase)
    {
        "profiles", "documents", "homework", "doubts", "materials"
    };

    private static readonly HashSet<string> AllowedExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".jpg", ".jpeg", ".png", ".pdf"
    };

    private const long MaxFileSizeBytes = 5 * 1024 * 1024; // 5 MB

    private readonly IWebHostEnvironment _env;

    public UploadController(IWebHostEnvironment env)
    {
        _env = env;
    }

    [HttpPost]
    [HttpPost("file")]
    [Consumes("multipart/form-data")]
    [RequestSizeLimit(MaxFileSizeBytes)]
    public async Task<IActionResult> UploadFile([FromForm] IFormFile? file, [FromForm] string? category = "documents", [FromQuery] string? categoryQuery = null)
    {
        if (file == null || file.Length == 0)
            return BadRequest(new { message = "Please select a valid file to upload." });

        if (file.Length > MaxFileSizeBytes)
            return BadRequest(new { message = "File size must not exceed 5 MB." });

        var resolvedCategory = (categoryQuery ?? category ?? "documents").Trim().ToLowerInvariant();
        if (!AllowedCategories.Contains(resolvedCategory))
            return BadRequest(new { message = "Invalid category. Allowed: profiles, documents, homework, doubts, materials." });

        var ext = Path.GetExtension(file.FileName).ToLowerInvariant();
        if (string.IsNullOrEmpty(ext) || !AllowedExtensions.Contains(ext))
            return BadRequest(new { message = "Invalid file type. Only .jpg, .jpeg, .png, and .pdf files are allowed." });

        var webRoot = _env.WebRootPath ?? Path.Combine(Directory.GetCurrentDirectory(), "wwwroot");
        var uploadDir = Path.Combine(webRoot, "uploads", resolvedCategory);
        Directory.CreateDirectory(uploadDir);

        var safeFileName = $"{DateTime.UtcNow:yyyyMMddHHmmss}_{Guid.NewGuid():N}{ext}";
        var fullPath = Path.Combine(uploadDir, safeFileName);

        await using (var stream = new FileStream(fullPath, FileMode.Create))
        {
            await file.CopyToAsync(stream);
        }

        var relativeUrl = $"/uploads/{resolvedCategory}/{safeFileName}";
        var baseUrl = $"{Request.Scheme}://{Request.Host}{Request.PathBase}";
        var absoluteUrl = $"{baseUrl}{relativeUrl}";

        return Ok(new
        {
            url = absoluteUrl,
            relativeUrl,
            fileName = safeFileName,
            originalName = file.FileName,
            category = resolvedCategory,
            sizeBytes = file.Length
        });
    }
}
