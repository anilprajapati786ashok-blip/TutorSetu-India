using System.Net.Http.Json;

namespace TutorSetu.API.Services;

public class BrevoEmailService
{
    private readonly HttpClient _http;
    private readonly IConfiguration _config;
    private readonly ILogger<BrevoEmailService> _logger;

    public BrevoEmailService(HttpClient http, IConfiguration config, ILogger<BrevoEmailService> logger)
    {
        _http = http;
        _config = config;
        _logger = logger;
    }

    public async Task<(bool Sent, bool DemoFallback, string? Error)> SendOtpEmailAsync(string toEmail, string otpCode, string purpose)
    {
        var apiKey = _config["Brevo:ApiKey"];
        var senderEmail = _config["Brevo:SenderEmail"] ?? "noreply@DiziGrow.com";
        var senderName = _config["Brevo:SenderName"] ?? "TutorSetu India";

        if (string.IsNullOrWhiteSpace(apiKey) || apiKey.Contains("YOUR_BREVO_API_KEY", StringComparison.OrdinalIgnoreCase))
        {
            _logger.LogWarning("Brevo ApiKey is not configured; using demo OTP fallback for {Email} ({Purpose}).", toEmail, purpose);
            return (true, true, null);
        }

        var subject = purpose switch
        {
            "ForgotPassword" => "TutorSetu India — Password Reset OTP",
            "ChangePassword" => "TutorSetu India — Password Change Verification OTP",
            "Reverify90Days" => "TutorSetu India — 90-Day Security Email Verification OTP",
            "Login" => "TutorSetu India — Sign-In Verification OTP",
            _ => "TutorSetu India — Verify Your Email Address"
        };

        var htmlContent = $@"
<div style=""font-family:Segoe UI,Arial,sans-serif;max-width:520px;margin:0 auto;border:1px solid #e2e8f0;border-radius:12px;overflow:hidden;"">
  <div style=""background:#0A1F5C;color:#ffffff;padding:20px 24px;"">
    <h2 style=""margin:0;font-size:20px;"">TutorSetu India</h2>
    <p style=""margin:4px 0 0;color:#FF6B00;font-size:12px;font-weight:bold;"">VERIFIED HOME &amp; ONLINE TUTORS</p>
  </div>
  <div style=""padding:24px;background:#ffffff;color:#141B2D;"">
    <p style=""margin-top:0;"">Hello,</p>
    <p>Use the following 6-digit One-Time Password (OTP) for <strong>{purpose}</strong>:</p>
    <div style=""background:#F4F7FC;border:2px dashed #0A1F5C;border-radius:10px;padding:14px;text-align:center;margin:18px 0;"">
      <span style=""font-size:28px;font-weight:800;letter-spacing:6px;color:#0A1F5C;"">{otpCode}</span>
    </div>
    <p style=""font-size:13px;color:#5A657D;"">This OTP is valid for <strong>10 minutes</strong>. Do not share this code with anyone.</p>
  </div>
</div>";

        try
        {
            using var req = new HttpRequestMessage(HttpMethod.Post, "https://api.brevo.com/v3/smtp/email");
            req.Headers.Add("api-key", apiKey);
            req.Content = JsonContent.Create(new
            {
                sender = new { name = senderName, email = senderEmail },
                to = new[] { new { email = toEmail } },
                subject,
                htmlContent
            });

            var res = await _http.SendAsync(req);
            if (res.IsSuccessStatusCode)
                return (true, false, null);

            var errBody = await res.Content.ReadAsStringAsync();
            _logger.LogError("Brevo API error {Status}: {Body}", res.StatusCode, errBody);
            return (false, false, $"Email delivery failed ({res.StatusCode}).");
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Brevo API exception sending OTP to {Email}", toEmail);
            return (false, false, "Unable to reach Brevo email service.");
        }
    }
}
