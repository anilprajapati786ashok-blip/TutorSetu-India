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
        var upiId = settings.GetValueOrDefault("admin_payment_upi_id");
        if (string.IsNullOrWhiteSpace(upiId)) upiId = "punee98395@barodampay";
        var phone = settings.GetValueOrDefault("admin_payment_phone");
        if (string.IsNullOrWhiteSpace(phone)) phone = "9005719111";
        var message = settings.GetValueOrDefault("admin_payment_message");
        if (string.IsNullOrWhiteSpace(message))
            message = "Payment karne ke baad apna screenshot aur UPI details submit karein. Verification ke baad kuchh hi samay mein aapka access approve ho jayega.";

        return Ok(new
        {
            merchantName = "MR PUNEET OJHA",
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
            merchantName = string.IsNullOrWhiteSpace(user.FullName) ? "MR PUNEET OJHA" : user.FullName,
            paymentQrUrl = tp.PaymentQrUrl ?? "",
            paymentUpiId = string.IsNullOrWhiteSpace(tp.PaymentUpiId) ? "punee98395@barodampay" : tp.PaymentUpiId,
            paymentPhone = string.IsNullOrWhiteSpace(tp.PaymentPhone) ? "9005719111" : tp.PaymentPhone,
            paymentApprovalMessage = string.IsNullOrWhiteSpace(tp.PaymentApprovalMessage)
                ? "Payment karne ke baad apna screenshot aur UPI details submit karein. Verification ke baad kuchh hi samay mein aapka access approve ho jayega."
                : tp.PaymentApprovalMessage
        });
    }

    [Authorize]
    [HttpPost("submit-proof")]
    public async Task<IActionResult> SubmitPaymentProof([FromBody] SubmitPaymentProofRequest dto)
    {
        if (string.IsNullOrWhiteSpace(dto.ScreenshotUrl))
            return BadRequest(new { message = "Please upload payment screenshot." });
        if (string.IsNullOrWhiteSpace(dto.PayerUpiId) || string.IsNullOrWhiteSpace(dto.PayerPhone))
            return BadRequest(new { message = "Please enter your UPI ID and Phone Number." });

        var payeeType = string.IsNullOrWhiteSpace(dto.PayeeType) ? "Admin" : dto.PayeeType.Trim();
        var commissionAmount = string.Equals(payeeType, "Teacher", StringComparison.OrdinalIgnoreCase)
            ? Math.Round(dto.Amount * 0.10m, 2)
            : 0m;

        var proof = new ManualPaymentProof
        {
            PayerUserId = CurrentUserId,
            PayeeType = payeeType,
            PayeeTeacherId = dto.PayeeTeacherId,
            ItemType = string.IsNullOrWhiteSpace(dto.ItemType) ? "Batch" : dto.ItemType.Trim(),
            ItemId = dto.ItemId,
            ItemTitle = dto.ItemTitle.Trim(),
            Amount = dto.Amount,
            CommissionAmount = commissionAmount,
            ScreenshotUrl = dto.ScreenshotUrl.Trim(),
            PayerUpiId = dto.PayerUpiId.Trim(),
            PayerPhone = dto.PayerPhone.Trim(),
            TransactionRef = dto.TransactionRef?.Trim(),
            Status = "Pending",
            CreatedAt = DateTime.UtcNow
        };

        _db.ManualPaymentProofs.Add(proof);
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
