using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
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
public class AuthController : ControllerBase
{
    private readonly TutorSetuDbContext _db;
    private readonly JwtService _jwt;
    private readonly BrevoEmailService _brevo;
    private readonly ISmsOtpService _smsOtp;
    private readonly ILogger<AuthController> _logger;

    public AuthController(
        TutorSetuDbContext db,
        JwtService jwt,
        BrevoEmailService brevo,
        ISmsOtpService smsOtp,
        ILogger<AuthController> logger)
    {
        _db = db;
        _jwt = jwt;
        _brevo = brevo;
        _smsOtp = smsOtp;
        _logger = logger;
    }

    [HttpPost("send-otp")]
    public async Task<IActionResult> SendOtp([FromBody] SendOtpRequest req)
    {
        // In production, integrate SMS/WhatsApp provider (e.g., MSG91 / Twilio / Meta WhatsApp API)
        var otp = "123456"; // Demo OTP for quick local/staging testing; replace with Random.Shared.Next(100000, 999999)
        _db.OtpVerifications.Add(new OtpVerification
        {
            MobileNumber = req.MobileNumber.Trim(),
            OtpCode = otp,
            ExpiresAt = DateTime.UtcNow.AddMinutes(10),
            IsUsed = false
        });
        await _db.SaveChangesAsync();

        return Ok(new { message = "OTP sent successfully", mobileNumber = req.MobileNumber, demoOtpHint = "123456" });
    }

    [HttpPost("verify-otp")]
    public async Task<IActionResult> VerifyOtp([FromBody] VerifyOtpRequest req)
    {
        var mobile = req.MobileNumber.Trim();
        var record = await _db.OtpVerifications
            .Where(o => o.MobileNumber == mobile && o.OtpCode == req.OtpCode && !o.IsUsed && o.ExpiresAt > DateTime.UtcNow)
            .OrderByDescending(o => o.Id)
            .FirstOrDefaultAsync();

        if (record == null)
            return Unauthorized(new { message = "Invalid or expired OTP." });

        record.IsUsed = true;

        var role = NormalizeRole(req.Role, "Student");
        var user = await _db.Users.FirstOrDefaultAsync(u =>
            u.MobileNumber == mobile &&
            (role == "Student" ? (u.Role == "Student" || u.Role == "Parent") : u.Role == role));
        if (user == null)
        {
            user = new User
            {
                FullName = string.IsNullOrWhiteSpace(req.FullName) ? "TutorSetu User" : req.FullName,
                MobileNumber = mobile,
                Role = role,
                City = req.City ?? "Kanpur",
                Locality = req.Locality ?? "",
                IsMobileVerified = true,
                ReferralCode = $"TS{Random.Shared.Next(10000, 99999)}"
            };
            _db.Users.Add(user);
            await _db.SaveChangesAsync();

            if (role == "Student" || role == "Parent")
            {
                _db.StudentProfiles.Add(new StudentProfile
                {
                    UserId = user.Id,
                    ClassGrade = "Class 10",
                    IsMinor = req.IsMinor ?? true,
                    ParentMobile = req.ParentMobile,
                    ParentConsentGiven = req.ParentConsentGiven ?? false
                });
                _db.StudentStreaks.Add(new StudentStreak { StudentId = user.Id, CurrentStreakDays = 1, RewardPoints = 20 });
            }
            else if (role == "Teacher")
            {
                _db.TeacherProfiles.Add(new TeacherProfile { UserId = user.Id, Qualification = "Graduate", VerificationStatus = "Pending" });
            }
        }
        else
        {
            user.IsMobileVerified = true;
            await EnsureTeacherProfileAsync(user);
        }

        await _db.SaveChangesAsync();
        var token = _jwt.GenerateToken(user);

        return Ok(new
        {
            token,
            user = new { user.Id, user.FullName, user.MobileNumber, user.Email, user.Role, user.State, user.City, user.Locality, user.Pincode, user.ProfilePhotoUrl, user.ReferralCode }
        });
    }

    private static string HashPassword(string password)
    {
        var salt = RandomNumberGenerator.GetBytes(16);
        var hash = Rfc2898DeriveBytes.Pbkdf2(password, salt, 100_000, HashAlgorithmName.SHA256, 32);
        return $"pbkdf2${Convert.ToBase64String(salt)}${Convert.ToBase64String(hash)}";
    }

    private static bool VerifyPassword(string password, string? storedHash)
    {
        if (string.IsNullOrWhiteSpace(storedHash)) return false;
        if (storedHash.StartsWith("pbkdf2$", StringComparison.Ordinal))
        {
            var parts = storedHash.Split('$');
            if (parts.Length != 3) return false;
            var salt = Convert.FromBase64String(parts[1]);
            var expected = Convert.FromBase64String(parts[2]);
            var actual = Rfc2898DeriveBytes.Pbkdf2(password, salt, 100_000, HashAlgorithmName.SHA256, 32);
            return CryptographicOperations.FixedTimeEquals(actual, expected);
        }
        // Backward compatibility with legacy SHA256 hashes
        var legacyBytes = SHA256.HashData(Encoding.UTF8.GetBytes($"TutorSetuSalt::{password}"));
        return storedHash == Convert.ToBase64String(legacyBytes);
    }

    [HttpPost("register")]
    public async Task<IActionResult> Register([FromBody] RegisterStudentRequest req)
    {
        var email = req.Email.Trim().ToLowerInvariant();
        var mobile = req.MobileNumber.Trim();
        if (string.IsNullOrWhiteSpace(email) || string.IsNullOrWhiteSpace(req.Password))
            return BadRequest(new { message = "Email and password are required." });

        var role = NormalizeRole(req.Role, "Student");
        var existingEmail = await FindUserByEmailAndRoleAsync(email, role) != null;
        if (existingEmail)
            return Conflict(new { message = $"A {role} account with this email already exists." });

        if (string.IsNullOrWhiteSpace(mobile))
            mobile = $"N/A-{Random.Shared.Next(100000, 999999)}";

        var user = new User
        {
            FullName = req.FullName.Trim(),
            MobileNumber = mobile,
            Email = email,
            PasswordHash = HashPassword(req.Password),
            Role = role,
            State = req.State.Trim(),
            City = req.City.Trim(),
            Locality = req.Locality.Trim(),
            Pincode = req.Pincode.Trim(),
            IsMobileVerified = true,
            ReferralCode = $"TS{Random.Shared.Next(10000, 99999)}"
        };
        _db.Users.Add(user);
        await _db.SaveChangesAsync();

        if (role == "Student" || role == "Parent")
        {
            _db.StudentProfiles.Add(new StudentProfile
            {
                UserId = user.Id,
                ClassGrade = "Class 10",
                IsMinor = req.IsMinor,
                ParentMobile = req.ParentMobile,
                ParentConsentGiven = req.ParentConsentGiven
            });
            _db.StudentStreaks.Add(new StudentStreak { StudentId = user.Id, CurrentStreakDays = 1, RewardPoints = 20 });
            await _db.SaveChangesAsync();
        }
        else if (role == "Teacher")
        {
            _db.TeacherProfiles.Add(new TeacherProfile
            {
                UserId = user.Id,
                Qualification = "Graduate",
                OfflineBatchAddress = $"{req.Locality}, {req.City}",
                VerificationStatus = "Pending",
                FreeChatMessageLimit = 5,
                DemoAvailable = true,
                DemoIsFree = true
            });
            await _db.SaveChangesAsync();
        }

        var token = _jwt.GenerateToken(user);
        return Ok(new
        {
            token,
            user = new { user.Id, user.FullName, user.MobileNumber, user.Email, user.Role, user.State, user.City, user.Locality, user.Pincode, user.ProfilePhotoUrl, user.ReferralCode }
        });
    }

    [HttpPost("login")]
    public async Task<IActionResult> Login([FromBody] EmailLoginRequest req)
    {
        var email = req.Email.Trim().ToLowerInvariant();
        var requestedRole = string.IsNullOrWhiteSpace(req.Role) ? req.ExpectedRole : req.Role;
        var user = await FindUserByEmailAndRoleAsync(email, requestedRole);
        if (user == null)
            return Unauthorized(new { message = "Invalid email or password." });
        if (string.IsNullOrWhiteSpace(user.PasswordHash))
            return StatusCode(403, new { code = "PASSWORD_NOT_SET", message = "Password not set yet. Use 'Forgot Password (via Email OTP)' to set your password." });
        if (!VerifyPassword(req.Password, user.PasswordHash))
            return Unauthorized(new { message = "Invalid email or password." });
        if (user.IsSuspended)
            return StatusCode(403, new { message = "Your account has been suspended. Please contact TutorSetu Support." });

        if (!string.IsNullOrWhiteSpace(req.ExpectedRole))
        {
            var expected = req.ExpectedRole.Trim();
            var roleMatches = string.Equals(user.Role, expected, StringComparison.OrdinalIgnoreCase)
                || (string.Equals(expected, "Student", StringComparison.OrdinalIgnoreCase)
                    && string.Equals(user.Role, "Parent", StringComparison.OrdinalIgnoreCase));
            if (!roleMatches)
            {
                return StatusCode(403, new
                {
                    code = "ROLE_MISMATCH",
                    message = $"This account is registered as {user.Role}. Please use the {user.Role} app, or register a separate {expected} account."
                });
            }
        }

        // Transparently upgrade legacy SHA256 hashes to PBKDF2 on successful login
        if (!user.PasswordHash.StartsWith("pbkdf2$", StringComparison.Ordinal))
        {
            user.PasswordHash = HashPassword(req.Password);
            await _db.SaveChangesAsync();
        }

        await EnsureTeacherProfileAsync(user);

        var requiresEmailReverification = !user.IsEmailVerified
            || user.EmailVerifiedAt == null
            || (DateTime.UtcNow - user.EmailVerifiedAt.Value).TotalDays >= 90;

        var token = _jwt.GenerateToken(user);
        return Ok(new
        {
            token,
            requiresEmailReverification,
            user = new { user.Id, user.FullName, user.MobileNumber, user.Email, user.Role, user.State, user.City, user.Locality, user.Pincode, user.ProfilePhotoUrl, user.IsEmailVerified, user.EmailVerifiedAt, user.ReferralCode }
        });
    }

    private static string NormalizeRole(string? role, string fallback = "Student")
    {
        if (string.IsNullOrWhiteSpace(role)) return fallback;
        var r = role.Trim();
        if (r.Equals("teacher", StringComparison.OrdinalIgnoreCase)) return "Teacher";
        if (r.Equals("admin", StringComparison.OrdinalIgnoreCase) || r.Equals("superadmin", StringComparison.OrdinalIgnoreCase)) return "Admin";
        if (r.Equals("parent", StringComparison.OrdinalIgnoreCase)) return "Parent";
        return "Student";
    }

    private async Task<User?> FindUserByEmailAndRoleAsync(string email, string? requestedRole)
    {
        var role = NormalizeRole(requestedRole, "");
        if (string.IsNullOrEmpty(role))
            return await _db.Users.FirstOrDefaultAsync(u => u.Email == email);
        if (role == "Admin")
            return await _db.Users.FirstOrDefaultAsync(u => u.Email == email && (u.Role == "Admin" || u.Role == "SuperAdmin"));
        if (role == "Student")
            return await _db.Users.FirstOrDefaultAsync(u => u.Email == email && (u.Role == "Student" || u.Role == "Parent"));
        return await _db.Users.FirstOrDefaultAsync(u => u.Email == email && u.Role == role);
    }

    private async Task EnsureTeacherProfileAsync(User user)
    {
        if (!string.Equals(user.Role, "Teacher", StringComparison.OrdinalIgnoreCase)) return;
        var exists = await _db.TeacherProfiles.AnyAsync(t => t.UserId == user.Id);
        if (!exists)
        {
            _db.TeacherProfiles.Add(new TeacherProfile
            {
                UserId = user.Id,
                Qualification = "Graduate",
                OfflineBatchAddress = $"{user.Locality}, {user.City}",
                VerificationStatus = "Pending",
                FreeChatMessageLimit = 5,
                DemoAvailable = true,
                DemoIsFree = true
            });
            await _db.SaveChangesAsync();
        }
    }

    [Authorize(Roles = "Admin")]
    [HttpPost("change-password")]
    public async Task<IActionResult> ChangePassword([FromBody] ChangePasswordRequest req)
    {
        if (string.IsNullOrWhiteSpace(req.NewPassword) || req.NewPassword.Length < 6)
            return BadRequest(new { message = "New password must be at least 6 characters." });

        var uidStr = User.FindFirstValue(ClaimTypes.NameIdentifier);
        if (!ulong.TryParse(uidStr, out var uid)) return Unauthorized();
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == uid && u.Role == "Admin");
        if (user == null) return Unauthorized();

        bool verified = false;
        if (!string.IsNullOrWhiteSpace(req.CurrentPassword))
        {
            verified = VerifyPassword(req.CurrentPassword, user.PasswordHash);
        }
        else if (!string.IsNullOrWhiteSpace(req.OtpCode) && !string.IsNullOrWhiteSpace(user.Email))
        {
            var email = user.Email.Trim().ToLowerInvariant();
            var record = await _db.OtpVerifications
                .Where(o => o.Email == email && o.Purpose == "ChangePassword" && o.OtpCode == req.OtpCode.Trim() && !o.IsUsed && o.ExpiresAt > DateTime.UtcNow)
                .OrderByDescending(o => o.Id)
                .FirstOrDefaultAsync();
            if (record != null)
            {
                record.IsUsed = true;
                verified = true;
            }
        }

        if (!verified)
            return Unauthorized(new { message = "Current password or Email OTP is invalid or expired." });

        user.PasswordHash = HashPassword(req.NewPassword);
        user.IsEmailVerified = true;
        user.EmailVerifiedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync();

        return Ok(new { message = "Admin password updated successfully!" });
    }

    [HttpPost("send-email-otp")]
    public async Task<IActionResult> SendEmailOtp([FromBody] SendEmailOtpRequest req)
    {
        var email = req.Email.Trim().ToLowerInvariant();
        if (string.IsNullOrWhiteSpace(email) || !email.Contains('@'))
            return BadRequest(new { message = "Please enter a valid email address." });

        var purpose = string.IsNullOrWhiteSpace(req.Purpose) ? "Signup" : req.Purpose.Trim();
        var otp = Random.Shared.Next(100000, 999999).ToString();

        var (sent, demoFallback, error) = await _brevo.SendOtpEmailAsync(email, otp, purpose);
        if (!sent)
            return StatusCode(502, new { message = error ?? "Failed to send OTP email." });

        if (demoFallback) otp = "123456";

        _db.OtpVerifications.Add(new OtpVerification
        {
            MobileNumber = string.Empty,
            Email = email,
            Purpose = purpose,
            OtpCode = otp,
            ExpiresAt = DateTime.UtcNow.AddMinutes(10),
            IsUsed = false
        });
        await _db.SaveChangesAsync();

        return Ok(new
        {
            message = demoFallback
                ? "Brevo API key not configured — Demo Email OTP ready (Use 123456)."
                : $"Verification OTP sent to {email} via Brevo.",
            email,
            purpose,
            demoFallback
        });
    }

    [HttpPost("verify-email-otp")]
    public async Task<IActionResult> VerifyEmailOtp([FromBody] VerifyEmailOtpRequest req)
    {
        var email = req.Email.Trim().ToLowerInvariant();
        var purpose = string.IsNullOrWhiteSpace(req.Purpose) ? "Signup" : req.Purpose.Trim();

        var record = await _db.OtpVerifications
            .Where(o => o.Email == email && o.Purpose == purpose && o.OtpCode == req.OtpCode.Trim() && !o.IsUsed && o.ExpiresAt > DateTime.UtcNow)
            .OrderByDescending(o => o.Id)
            .FirstOrDefaultAsync();

        if (record == null)
            return Unauthorized(new { message = "Invalid or expired Email OTP." });

        record.IsUsed = true;
        var user = await FindUserByEmailAndRoleAsync(email, req.Role);
        if (user != null)
        {
            user.IsEmailVerified = true;
            user.EmailVerifiedAt = DateTime.UtcNow;
            await _db.SaveChangesAsync();
            await EnsureTeacherProfileAsync(user);
        }
        else
        {
            await _db.SaveChangesAsync();
        }

        var token = user != null ? _jwt.GenerateToken(user) : null;
        return Ok(new
        {
            verified = true,
            requiresEmailReverification = false,
            message = "Email verified successfully!",
            token,
            user = user == null ? null : new { user.Id, user.FullName, user.MobileNumber, user.Email, user.Role, user.State, user.City, user.Locality, user.Pincode, user.ProfilePhotoUrl, user.IsEmailVerified, user.EmailVerifiedAt, user.ReferralCode }
        });
    }

    [HttpPost("reset-password-otp")]
    public async Task<IActionResult> ResetPasswordWithOtp([FromBody] ResetPasswordWithOtpRequest req)
    {
        var email = req.Email.Trim().ToLowerInvariant();
        var record = await _db.OtpVerifications
            .Where(o => o.Email == email && o.Purpose == "ForgotPassword" && o.OtpCode == req.OtpCode.Trim() && !o.IsUsed && o.ExpiresAt > DateTime.UtcNow)
            .OrderByDescending(o => o.Id)
            .FirstOrDefaultAsync();

        if (record == null)
            return Unauthorized(new { message = "Invalid or expired Password Reset OTP." });

        var user = await FindUserByEmailAndRoleAsync(email, req.Role);
        if (user == null)
            return NotFound(new { message = "No account found with this email address." });

        record.IsUsed = true;
        user.PasswordHash = HashPassword(req.NewPassword);
        user.IsEmailVerified = true;
        user.EmailVerifiedAt = DateTime.UtcNow;
        await _db.SaveChangesAsync();

        return Ok(new { message = "Password reset successfully! You can now sign in." });
    }

    [HttpPost("forgot-password")]
    public async Task<IActionResult> ForgotPassword([FromBody] ForgotPasswordRequest req)
    {
        var email = req.Email.Trim().ToLowerInvariant();
        var user = await FindUserByEmailAndRoleAsync(email, req.Role);
        if (user == null)
            return NotFound(new { message = "No account found with this email address." });

        user.PasswordHash = HashPassword(req.NewPassword);
        await _db.SaveChangesAsync();
        return Ok(new { message = "Password updated successfully. You can now sign in with your new password." });
    }

    [HttpPost("send-mobile-otp")]
    public async Task<IActionResult> SendMobileOtp([FromBody] SendMobileOtpRequest req)
    {
        var (isValid, mobile10, e164) = SmsOtpService.NormalizeIndianMobile(req.MobileNumber);
        if (!isValid)
            return BadRequest(new { message = "Please enter a valid 10-digit Indian mobile number." });

        var role = NormalizeRole(req.Role, "Student");
        if (role != "Student" && role != "Teacher")
            return BadRequest(new { message = "Mobile OTP login is available for Student and Teacher accounts only." });

        var now = DateTime.UtcNow;

        // 60-second resend cooldown per mobile number + role
        var recentOtp = await _db.OtpVerifications
            .Where(o => (o.MobileNumber == e164 || o.MobileNumber == mobile10) && o.Purpose == "Login" && (o.Role == role || o.Role == null))
            .OrderByDescending(o => o.Id)
            .FirstOrDefaultAsync();

        if (recentOtp != null)
        {
            var elapsedSeconds = (now - recentOtp.CreatedAt).TotalSeconds;
            if (elapsedSeconds >= 0 && elapsedSeconds < 60)
            {
                var waitSeconds = (int)Math.Ceiling(60 - elapsedSeconds);
                return StatusCode(429, new
                {
                    message = $"Please wait {waitSeconds} seconds before requesting another OTP.",
                    retryAfterSeconds = waitSeconds
                });
            }
        }

        // Balance protection: max 5 SMS OTP requests per mobile number in 15 minutes
        var recentCount = await _db.OtpVerifications
            .CountAsync(o => (o.MobileNumber == e164 || o.MobileNumber == mobile10)
                             && o.Purpose == "Login"
                             && o.CreatedAt >= now.AddMinutes(-15));
        if (recentCount >= 5)
        {
            return StatusCode(429, new
            {
                message = "Too many OTP requests for this mobile number. Please wait 15 minutes or sign in with Email.",
                retryAfterSeconds = 60
            });
        }

        var (sent, verificationId, error) = await _smsOtp.SendOtpAsync(mobile10);
        if (!sent || string.IsNullOrWhiteSpace(verificationId))
            return StatusCode(502, new { message = error ?? "Failed to send SMS OTP. Please try again." });

        // Invalidate previous active mobile login OTP records for this number & role
        var staleRecords = await _db.OtpVerifications
            .Where(o => (o.MobileNumber == e164 || o.MobileNumber == mobile10) && o.Purpose == "Login" && (o.Role == role || o.Role == null) && !o.IsUsed)
            .ToListAsync();
        foreach (var stale in staleRecords)
            stale.IsUsed = true;

        _db.OtpVerifications.Add(new OtpVerification
        {
            MobileNumber = e164,
            Purpose = "Login",
            Role = role,
            VerificationId = verificationId,
            OtpCode = "MC_OTP",
            ExpiresAt = now.AddMinutes(5),
            IsUsed = false,
            CreatedAt = now
        });
        await _db.SaveChangesAsync();

        _logger.LogInformation("Mobile login OTP initiated for {Mobile} ({Role}).", SmsOtpService.MaskMobile(mobile10), role);
        return Ok(new
        {
            message = $"OTP sent to {e164}",
            mobileNumber = e164,
            verificationId,
            cooldownSeconds = 60
        });
    }

    [HttpPost("verify-mobile-otp")]
    public async Task<IActionResult> VerifyMobileOtp([FromBody] VerifyMobileOtpRequest req)
    {
        var (isValid, mobile10, e164) = SmsOtpService.NormalizeIndianMobile(req.MobileNumber);
        if (!isValid)
            return BadRequest(new { message = "Please enter a valid 10-digit Indian mobile number." });

        var otp = (req.Otp ?? req.OtpCode ?? string.Empty).Trim();
        var verificationId = (req.VerificationId ?? string.Empty).Trim();
        if (string.IsNullOrWhiteSpace(otp) || otp.Length < 4 || otp.Length > 8 || !otp.All(char.IsDigit))
            return BadRequest(new { message = "Please enter the valid numeric OTP." });

        if (string.IsNullOrWhiteSpace(verificationId))
            return BadRequest(new { message = "Missing verification session. Please request a new OTP." });

        var role = NormalizeRole(req.Role, "Student");
        if (role != "Student" && role != "Teacher")
            return BadRequest(new { message = "Mobile OTP login is available for Student and Teacher accounts only." });

        var record = await _db.OtpVerifications
            .Where(o => (o.MobileNumber == e164 || o.MobileNumber == mobile10)
                        && o.Purpose == "Login"
                        && (o.Role == role || o.Role == null)
                        && o.VerificationId == verificationId
                        && !o.IsUsed
                        && o.ExpiresAt > DateTime.UtcNow)
            .OrderByDescending(o => o.Id)
            .FirstOrDefaultAsync();

        if (record == null)
            return Unauthorized(new { message = "Invalid or expired OTP session. Please request a new OTP." });

        var (verified, error) = await _smsOtp.VerifyOtpAsync(verificationId, otp);
        if (!verified)
            return Unauthorized(new { message = error ?? "Invalid or expired OTP." });

        record.IsUsed = true;

        var mobileWith91 = $"91{mobile10}";
        var user = await _db.Users.FirstOrDefaultAsync(u =>
            (u.MobileNumber == mobile10 || u.MobileNumber == e164 || u.MobileNumber == mobileWith91)
            && (role == "Student" ? (u.Role == "Student" || u.Role == "Parent") : u.Role == role));

        if (user == null)
        {
            user = new User
            {
                FullName = role == "Teacher" ? "TutorSetu Teacher" : "TutorSetu Student",
                MobileNumber = mobile10,
                Role = role,
                City = string.Empty,
                Locality = string.Empty,
                IsMobileVerified = true,
                ReferralCode = $"TS{Random.Shared.Next(10000, 99999)}"
            };
            _db.Users.Add(user);
            await _db.SaveChangesAsync();

            if (role == "Student")
            {
                _db.StudentProfiles.Add(new StudentProfile
                {
                    UserId = user.Id,
                    ClassGrade = "Class 10",
                    IsMinor = false,
                    ParentConsentGiven = true
                });
                _db.StudentStreaks.Add(new StudentStreak { StudentId = user.Id, CurrentStreakDays = 1, RewardPoints = 20 });
                await _db.SaveChangesAsync();
            }
            else if (role == "Teacher")
            {
                await EnsureTeacherProfileAsync(user);
            }
        }
        else
        {
            if (user.IsSuspended)
                return StatusCode(403, new { message = "Your account has been suspended. Please contact TutorSetu Support." });

            user.IsMobileVerified = true;
            await _db.SaveChangesAsync();
            await EnsureTeacherProfileAsync(user);
        }

        var token = _jwt.GenerateToken(user);
        return Ok(new
        {
            verified = true,
            requiresEmailReverification = false,
            message = "Mobile number verified successfully!",
            token,
            user = new
            {
                user.Id,
                user.FullName,
                user.MobileNumber,
                user.Email,
                user.Role,
                user.State,
                user.City,
                user.Locality,
                user.Pincode,
                user.ProfilePhotoUrl,
                user.IsMobileVerified,
                user.IsEmailVerified,
                user.EmailVerifiedAt,
                user.ReferralCode
            }
        });
    }
}
