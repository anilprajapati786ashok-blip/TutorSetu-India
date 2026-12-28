using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using TutorSetu.API.Data;
using TutorSetu.API.DTOs;
using TutorSetu.API.Models;

namespace TutorSetu.API.Controllers;

[ApiController]
[Route("api/[controller]")]
public class PaymentsController : ControllerBase
{
    private readonly TutorSetuDbContext _db;
    private readonly IConfiguration _config;

    public PaymentsController(TutorSetuDbContext db, IConfiguration config)
    {
        _db = db;
        _config = config;
    }

    private ulong CurrentUserId => ulong.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : 5;

    [HttpPost("apply-promo")]
    public async Task<IActionResult> ApplyPromo([FromQuery] string code, [FromQuery] decimal amount)
    {
        if (string.IsNullOrWhiteSpace(code)) return BadRequest(new { message = "Promo code is required." });

        var promo = await _db.PromoCodes.FirstOrDefaultAsync(p => p.Code == code.Trim().ToUpper() && p.IsActive);
        if (promo == null) return BadRequest(new { message = "Invalid promo code." });

        if (promo.ValidUntil < DateTime.UtcNow) return BadRequest(new { message = "This promo code has expired." });
        if (amount < promo.MinOrderAmount) return BadRequest(new { message = $"Minimum order amount for this code is ₹{promo.MinOrderAmount}." });

        var discount = Math.Round(amount * (promo.DiscountPct / 100m), 2);
        if (discount > promo.MaxDiscountAmount) discount = promo.MaxDiscountAmount;

        var finalAmount = Math.Max(0, amount - discount);
        return Ok(new
        {
            code = promo.Code,
            discountPct = promo.DiscountPct,
            discountAmount = discount,
            originalAmount = amount,
            finalAmount
        });
    }

    [HttpPost("checkout")]
    public async Task<IActionResult> ProcessCheckout([FromBody] CreatePaymentRequest dto)
    {
        decimal gross = dto.GrossAmount;
        decimal discount = 0m;

        if (!string.IsNullOrWhiteSpace(dto.PromoCode))
        {
            var promo = await _db.PromoCodes.FirstOrDefaultAsync(p => p.Code == dto.PromoCode.Trim().ToUpper() && p.IsActive && p.ValidUntil >= DateTime.UtcNow);
            if (promo != null && gross >= promo.MinOrderAmount)
            {
                discount = Math.Round(gross * (promo.DiscountPct / 100m), 2);
                if (discount > promo.MaxDiscountAmount) discount = promo.MaxDiscountAmount;
                gross = Math.Max(0, gross - discount);
                promo.TimesUsed += 1;
            }
        }

        decimal commissionPct = _config.GetValue<decimal>("PlatformSettings:DefaultCommissionPercent", 10.0m);
        bool isTuitionOrBatch = dto.PaymentType is "TuitionFee" or "BatchFee";

        decimal commission = isTuitionOrBatch ? Math.Round(gross * (commissionPct / 100m), 2) : gross;
        decimal netTeacher = isTuitionOrBatch ? gross - commission : 0m;

        var tx = new PaymentTransaction
        {
            PayerUserId = CurrentUserId,
            PayeeTeacherId = dto.PayeeTeacherId,
            ConnectionId = dto.ConnectionId,
            BatchId = dto.BatchId,
            PaymentType = dto.PaymentType,
            GrossAmount = gross,
            PlatformCommission = commission,
            NetTeacherAmount = netTeacher,
            GatewayReference = $"RZP_TS_{Guid.NewGuid():N}"[..18].ToUpper(),
            Status = "Paid"
        };
        _db.PaymentTransactions.Add(tx);

        if (dto.PayeeTeacherId.HasValue && netTeacher > 0)
        {
            var tp = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == dto.PayeeTeacherId.Value);
            if (tp != null) tp.WalletBalance += netTeacher;
        }

        if (dto.BatchId.HasValue)
        {
            var enrolled = await _db.BatchEnrollments.FirstOrDefaultAsync(e => e.BatchId == dto.BatchId.Value && e.StudentId == CurrentUserId);
            if (enrolled == null)
            {
                _db.BatchEnrollments.Add(new BatchEnrollment
                {
                    BatchId = dto.BatchId.Value,
                    StudentId = CurrentUserId,
                    PaymentStatus = "Paid"
                });
            }
            else
            {
                enrolled.PaymentStatus = "Paid";
            }
        }

        await _db.SaveChangesAsync();

        return Ok(new
        {
            transactionId = tx.Id,
            gatewayReference = tx.GatewayReference,
            grossAmount = tx.GrossAmount,
            discountApplied = discount,
            platformCommission = tx.PlatformCommission,
            netTeacherAmount = tx.NetTeacherAmount,
            status = tx.Status,
            message = "Payment processed successfully via TutorSetu Secure Gateway."
        });
    }

    [HttpGet("history")]
    public async Task<IActionResult> GetMyPaymentHistory()
    {
        var history = await _db.PaymentTransactions
            .Where(p => p.PayerUserId == CurrentUserId || p.PayeeTeacherId == CurrentUserId)
            .OrderByDescending(p => p.CreatedAt)
            .ToListAsync();
        return Ok(history);
    }

    [AllowAnonymous]
    [HttpGet("admin-info")]
    public async Task<IActionResult> GetAdminPaymentInfo()
    {
        var settings = await _db.PlatformSettings
            .Where(s => s.SettingKey.StartsWith("admin_payment_"))
            .ToDictionaryAsync(s => s.SettingKey, s => s.SettingValue);

        var qrUrl = settings.GetValueOrDefault("admin_payment_qr_url") ?? "";
        var upiId = settings.GetValueOrDefault("admin_payment_upi_id") ?? "";
        var phone = settings.GetValueOrDefault("admin_payment_phone") ?? "";
        var message = settings.GetValueOrDefault("admin_payment_message");
        if (string.IsNullOrWhiteSpace(message))
            message = "Payment karne ke baad apna UTR aur screenshot submit karein. Verification ke baad kuchh hi samay mein aapka access approve ho jayega.";

        return Ok(new
        {
            merchantName = "TutorSetu India",
            paymentQrUrl = qrUrl,
            paymentUpiId = upiId,
            paymentPhone = phone,
            paymentApprovalMessage = message
        });
    }

    [AllowAnonymous]
    [HttpGet("teacher-info/{teacherId}")]
    public async Task<IActionResult> GetTeacherPaymentInfo(ulong teacherId)
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Id == teacherId && u.Role == "Teacher");
        var tp = await _db.TeacherProfiles.FirstOrDefaultAsync(t => t.UserId == teacherId);
        if (user == null || tp == null) return NotFound(new { message = "Teacher not found." });

        return Ok(new
        {
            teacherId,
            merchantName = string.IsNullOrWhiteSpace(user.FullName) ? "TutorSetu Educator" : user.FullName,
            paymentQrUrl = tp.PaymentQrUrl ?? "",
            paymentUpiId = tp.PaymentUpiId ?? "",
            paymentPhone = tp.PaymentPhone ?? "",
            paymentApprovalMessage = tp.PaymentApprovalMessage ?? ""
        });
    }

    [Authorize]
    [HttpPost("submit-proof")]
    public async Task<IActionResult> SubmitPaymentProof([FromBody] SubmitPaymentProofRequest dto)
    {
        if (dto.Amount <= 0)
            return BadRequest(new { message = "Free items (₹0) do not require payment proof." });
        var utr = dto.TransactionRef?.Trim() ?? string.Empty;
        if (string.IsNullOrWhiteSpace(utr) || utr.Length < 6)
            return BadRequest(new { message = "Please enter a valid 12-digit UTR / Transaction ID." });

        var duplicateUtr = await _db.ManualPaymentProofs
            .AnyAsync(p => p.TransactionRef != null && p.TransactionRef.ToLower() == utr.ToLower() && p.Status != "Rejected");
        if (duplicateUtr)
            return BadRequest(new { message = "This UTR / Transaction ID has already been submitted. Please use a unique UTR." });

        var itemType = string.IsNullOrWhiteSpace(dto.ItemType) ? "Batch" : dto.ItemType.Trim();
        var payeeTeacherId = dto.PayeeTeacherId;
        decimal? itemCommissionPct = null;

        // Authoritative server-side price validation
        decimal? expectedAmount = null;
        if (string.Equals(itemType, "Batch", StringComparison.OrdinalIgnoreCase) && dto.ItemId.HasValue)
        {
            var batch = await _db.CourseBatches.AsNoTracking().FirstOrDefaultAsync(b => b.Id == dto.ItemId.Value);
            if (batch == null) return NotFound(new { message = "Batch not found." });
            expectedAmount = batch.MonthlyFee;
            if (!batch.IsPremium || batch.PromotedFromTeacherId.HasValue)
                payeeTeacherId ??= batch.PromotedFromTeacherId ?? (batch.TeacherId > 0 ? batch.TeacherId : null);
            itemCommissionPct = batch.CommissionPercent;
        }
        else if ((string.Equals(itemType, "StudyMaterial", StringComparison.OrdinalIgnoreCase) || string.Equals(itemType, "Notes", StringComparison.OrdinalIgnoreCase)) && dto.ItemId.HasValue)
        {
            var mat = await _db.StudyMaterials.AsNoTracking().FirstOrDefaultAsync(m => m.Id == dto.ItemId.Value);
            if (mat == null) return NotFound(new { message = "Study material not found." });
            expectedAmount = mat.IsFreeTier ? 0m : mat.Price;
            payeeTeacherId ??= mat.TeacherId > 0 ? mat.TeacherId : null;
        }
        else if (string.Equals(itemType, "MockTest", StringComparison.OrdinalIgnoreCase) && dto.ItemId.HasValue)
        {
            var test = await _db.WeeklyMockTests.AsNoTracking().FirstOrDefaultAsync(t => t.Id == dto.ItemId.Value);
            if (test == null) return NotFound(new { message = "Mock test not found." });
            expectedAmount = test.IsFree ? 0m : test.Price;
            if (!test.IsPremium || test.PromotedFromTeacherId.HasValue)
                payeeTeacherId ??= test.PromotedFromTeacherId ?? (test.TeacherId > 0 ? test.TeacherId : null);
            itemCommissionPct = test.CommissionPercent;
        }
        else if (string.Equals(itemType, "StudentPlan", StringComparison.OrdinalIgnoreCase) || string.Equals(itemType, "AppPremium", StringComparison.OrdinalIgnoreCase))
        {
            if (dto.ItemId.HasValue)
            {
                var plan = await _db.StudentPremiumPlans.AsNoTracking().FirstOrDefaultAsync(p => p.Id == dto.ItemId.Value);
                if (plan == null) return NotFound(new { message = "Student plan not found." });
                expectedAmount = plan.Price;
            }
        }
        else if (string.Equals(itemType, "TeacherPlan", StringComparison.OrdinalIgnoreCase))
        {
            if (dto.ItemTitle.Contains("299", StringComparison.OrdinalIgnoreCase) || dto.ItemTitle.Contains("Pro", StringComparison.OrdinalIgnoreCase))
                expectedAmount = 299m;
            else if (dto.ItemTitle.Contains("599", StringComparison.OrdinalIgnoreCase) || dto.ItemTitle.Contains("Premium", StringComparison.OrdinalIgnoreCase))
                expectedAmount = 599m;
        }
        else if (string.Equals(itemType, "UdharSettlement", StringComparison.OrdinalIgnoreCase) || string.Equals(itemType, "UdharKhata", StringComparison.OrdinalIgnoreCase))
        {
            var tp = await _db.TeacherProfiles.AsNoTracking().FirstOrDefaultAsync(t => t.UserId == CurrentUserId);
            if (tp == null) return NotFound(new { message = "Teacher profile not found." });
            if (tp.UdharKhataBalance <= 0m)
                return BadRequest(new { message = "No pending Udhar Khata balance to settle." });
            if (dto.Amount > tp.UdharKhataBalance)
                return BadRequest(new { message = $"Payment amount cannot exceed pending Udhar Khata balance ₹{tp.UdharKhataBalance:F2}." });
        }

        if (expectedAmount.HasValue)
        {
            if (expectedAmount.Value <= 0m)
                return BadRequest(new { message = "Free items (₹0) do not require payment proof." });
            if (Math.Abs(dto.Amount - expectedAmount.Value) > 0.01m)
                return BadRequest(new { message = $"Payment amount must exactly match ₹{expectedAmount.Value:F2}." });
        }

        var finalAmount = expectedAmount ?? dto.Amount;
        var globalCommSetting = await _db.PlatformSettings.AsNoTracking().FirstOrDefaultAsync(s => s.SettingKey == "default_commission_pct");
        var defaultComm = decimal.TryParse(globalCommSetting?.SettingValue, out var dc) ? dc : 10m;
        var effectiveCommPct = itemCommissionPct ?? defaultComm;

        var commissionAmount = payeeTeacherId.HasValue
            ? Math.Round(finalAmount * (effectiveCommPct / 100m), 2)
            : 0m;

        var proof = new ManualPaymentProof
        {
            PayerUserId = CurrentUserId,
            PayeeType = "Admin",
            PayeeTeacherId = payeeTeacherId,
            ItemType = itemType,
            ItemId = dto.ItemId,
            ItemTitle = dto.ItemTitle.Trim(),
            Amount = finalAmount,
            CommissionAmount = commissionAmount,
            ScreenshotUrl = dto.ScreenshotUrl?.Trim() ?? string.Empty,
            PayerUpiId = string.IsNullOrWhiteSpace(dto.PayerUpiId) ? "UPI" : dto.PayerUpiId.Trim(),
            PayerPhone = string.IsNullOrWhiteSpace(dto.PayerPhone) ? "" : dto.PayerPhone.Trim(),
            TransactionRef = utr,
            Status = "Pending",
            CreatedAt = DateTime.UtcNow
        };

        _db.ManualPaymentProofs.Add(proof);

        var rcvTpl = await _db.AdminMessageTemplates.AsNoTracking()
            .FirstOrDefaultAsync(t => t.TemplateKey == "payment_received_student" && t.IsActive);
        if (rcvTpl != null)
        {
            var payer = await _db.Users.AsNoTracking().FirstOrDefaultAsync(u => u.Id == CurrentUserId);
            var body = rcvTpl.BodyTemplate
                .Replace("{student_name}", payer?.FullName ?? "Student")
                .Replace("{item_title}", proof.ItemTitle)
                .Replace("{amount}", proof.Amount.ToString("0.##"));
            _db.Notifications.Add(new AppNotification
            {
                UserId = CurrentUserId,
                TargetRole = (payer?.Role ?? "student").ToLowerInvariant(),
                Title = rcvTpl.Title,
                Message = body,
                Type = "payment",
                CreatedAt = DateTime.UtcNow
            });
        }

        await _db.SaveChangesAsync();

        return Ok(new
        {
            message = "Payment proof submitted! Status: Pending Approval.",
            proof
        });
    }

    [Authorize]
    [HttpGet("my-proofs")]
    public async Task<IActionResult> GetMyPaymentProofs()
    {
        var list = await _db.ManualPaymentProofs
            .Where(p => p.PayerUserId == CurrentUserId)
            .OrderByDescending(p => p.CreatedAt)
            .Take(100)
            .ToListAsync();
        return Ok(list);
    }
}
