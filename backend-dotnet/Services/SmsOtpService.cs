using System.Collections.Concurrent;
using System.Text.Json;

namespace TutorSetu.API.Services;

public interface ISmsOtpService
{
    Task<(bool Sent, string? VerificationId, string? Error)> SendOtpAsync(string mobile10);
    Task<(bool Verified, string? Error)> VerifyOtpAsync(string verificationId, string otpCode);
}

public class SmsOtpService : ISmsOtpService
{
    private const string BaseUrl = "https://cpaas.messagecentral.com";
    private readonly HttpClient _http;
    private readonly IConfiguration _config;
    private readonly ILogger<SmsOtpService> _logger;

    private static readonly ConcurrentDictionary<string, (string Token, DateTime ExpiresAtUtc)> TokenCache = new();
    private static readonly SemaphoreSlim TokenLock = new(1, 1);

    public SmsOtpService(HttpClient http, IConfiguration config, ILogger<SmsOtpService> logger)
    {
        _http = http;
        _config = config;
        _logger = logger;
    }

    public static (bool IsValid, string Mobile10, string E164) NormalizeIndianMobile(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw))
            return (false, string.Empty, string.Empty);

        var digits = new string(raw.Where(char.IsDigit).ToArray());
        if (digits.Length == 12 && digits.StartsWith("91", StringComparison.Ordinal))
            digits = digits[2..];
        else if (digits.Length == 11 && digits.StartsWith("0", StringComparison.Ordinal))
            digits = digits[1..];

        if (digits.Length != 10 || digits[0] is not ('6' or '7' or '8' or '9'))
            return (false, string.Empty, string.Empty);

        return (true, digits, $"+91{digits}");
    }

    public static string MaskMobile(string mobile10)
    {
        if (string.IsNullOrEmpty(mobile10) || mobile10.Length < 4) return "******";
        return $"******{mobile10[^4..]}";
    }

    private (bool Enabled, string Provider, string CustomerId, string AuthKey, string Email, int OtpLength) ReadSettings()
    {
        var enabled = _config.GetValue<bool?>("SmsOtp:Enabled") ?? true;
        var provider = (_config["SmsOtp:Provider"] ?? "MessageCentral").Trim();
        var customerId = (_config["SmsOtp:CustomerId"]
            ?? Environment.GetEnvironmentVariable("SmsOtp__CustomerId")
            ?? Environment.GetEnvironmentVariable("MESSAGE_CENTRAL_CUSTOMER_ID")
            ?? string.Empty).Trim();
        var authKey = (_config["SmsOtp:AuthKey"]
            ?? Environment.GetEnvironmentVariable("SmsOtp__AuthKey")
            ?? Environment.GetEnvironmentVariable("MESSAGE_CENTRAL_AUTH_KEY")
            ?? string.Empty).Trim();
        var email = (_config["SmsOtp:Email"] ?? string.Empty).Trim();
        var otpLength = Math.Clamp(_config.GetValue<int?>("SmsOtp:OtpLength") ?? 6, 4, 8);
        return (enabled, provider, customerId, authKey, email, otpLength);
    }

    private async Task<(string? Token, string? Error)> GetAuthTokenAsync(string customerId, string authKey, string email, bool forceRefresh = false)
    {
        var cleanKey = authKey.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)
            ? authKey[7..].Trim()
            : authKey;

        // Support dashboards where a generated JWT authToken is configured directly
        if (cleanKey.StartsWith("eyJ", StringComparison.Ordinal) && cleanKey.Count(c => c == '.') == 2)
            return (cleanKey, null);

        var cacheKey = $"{customerId}:{cleanKey.Length}";
        if (!forceRefresh && TokenCache.TryGetValue(cacheKey, out var cached) && cached.ExpiresAtUtc > DateTime.UtcNow)
            return (cached.Token, null);

        await TokenLock.WaitAsync();
        try
        {
            if (!forceRefresh && TokenCache.TryGetValue(cacheKey, out cached) && cached.ExpiresAtUtc > DateTime.UtcNow)
                return (cached.Token, null);

            var url = $"{BaseUrl}/auth/v1/authentication/token?customerId={Uri.EscapeDataString(customerId)}&key={Uri.EscapeDataString(cleanKey)}&scope=NEW&country=91";
            if (!string.IsNullOrWhiteSpace(email))
                url += $"&email={Uri.EscapeDataString(email)}";

            using var cts = new CancellationTokenSource(TimeSpan.FromSeconds(15));
            using var req = new HttpRequestMessage(HttpMethod.Get, url);
            req.Headers.TryAddWithoutValidation("accept", "*/*");

            var res = await _http.SendAsync(req, cts.Token);
            var body = await res.Content.ReadAsStringAsync(cts.Token);

            if (!res.IsSuccessStatusCode)
            {
                _logger.LogError("Message Central token request failed with HTTP {Status}.", (int)res.StatusCode);
                return (null, "SMS OTP service authentication failed.");
            }

            using var doc = JsonDocument.Parse(body);
            var root = doc.RootElement;
            var token = TryGetString(root, "token");
            if (string.IsNullOrWhiteSpace(token) && root.TryGetProperty("data", out var dataEl))
                token = TryGetString(dataEl, "token");

            if (string.IsNullOrWhiteSpace(token))
            {
                _logger.LogError("Message Central token response did not include a token.");
                return (null, "SMS OTP service returned an invalid authentication response.");
            }

            TokenCache[cacheKey] = (token, DateTime.UtcNow.AddHours(6));
            return (token, null);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Message Central token request exception.");
            return (null, "Unable to reach SMS OTP service.");
        }
        finally
        {
            TokenLock.Release();
        }
    }

    public async Task<(bool Sent, string? VerificationId, string? Error)> SendOtpAsync(string mobile10)
    {
        var (enabled, provider, customerId, authKey, email, otpLength) = ReadSettings();
        if (!enabled)
            return (false, null, "Mobile SMS OTP login is currently disabled. Please use Email OTP.");

        if (!string.Equals(provider, "MessageCentral", StringComparison.OrdinalIgnoreCase))
            return (false, null, $"Unsupported SMS OTP provider: {provider}");

        if (string.IsNullOrWhiteSpace(customerId) || string.IsNullOrWhiteSpace(authKey))
        {
            _logger.LogWarning("SmsOtp MessageCentral credentials are not configured.");
            return (false, null, "Mobile SMS OTP is not configured yet. Please use Email OTP login.");
        }

        for (var attempt = 0; attempt < 2; attempt++)
        {
            var (authToken, tokenErr) = await GetAuthTokenAsync(customerId, authKey, email, forceRefresh: attempt > 0);
            if (string.IsNullOrWhiteSpace(authToken))
                return (false, null, tokenErr ?? "SMS OTP authentication failed.");

            try
            {
                var url = $"{BaseUrl}/verification/v3/send?countryCode=91&flowType=SMS&mobileNumber={Uri.EscapeDataString(mobile10)}&otpLength={otpLength}";
                using var cts = new CancellationTokenSource(TimeSpan.FromSeconds(15));
                using var req = new HttpRequestMessage(HttpMethod.Post, url);
                req.Headers.TryAddWithoutValidation("authToken", authToken);

                var res = await _http.SendAsync(req, cts.Token);
                var body = await res.Content.ReadAsStringAsync(cts.Token);

                if (res.StatusCode == System.Net.HttpStatusCode.Unauthorized && attempt == 0 && !authKey.StartsWith("eyJ", StringComparison.Ordinal))
                {
                    _logger.LogWarning("Message Central send returned 401; refreshing authToken and retrying once.");
                    continue;
                }

                if (string.IsNullOrWhiteSpace(body))
                    return (false, null, $"SMS OTP gateway error ({(int)res.StatusCode}).");

                using var doc = JsonDocument.Parse(body);
                var root = doc.RootElement;
                var responseCode = TryGetInt(root, "responseCode") ?? (res.IsSuccessStatusCode ? 200 : (int)res.StatusCode);
                var message = TryGetString(root, "message");
                string? verificationId = null;

                if (root.TryGetProperty("data", out var dataEl) && dataEl.ValueKind == JsonValueKind.Object)
                {
                    verificationId = TryGetString(dataEl, "verificationId");
                    var dataCode = TryGetInt(dataEl, "responseCode");
                    if (dataCode.HasValue && dataCode.Value != 200)
                        responseCode = dataCode.Value;
                }

                if (res.IsSuccessStatusCode && responseCode == 200 && !string.IsNullOrWhiteSpace(verificationId))
                {
                    _logger.LogInformation("SMS OTP dispatched via MessageCentral for {Mobile}.", MaskMobile(mobile10));
                    return (true, verificationId, null);
                }

                if (responseCode == 506)
                    return (false, null, "An OTP was recently sent to this number. Please wait 60 seconds and try again.");

                _logger.LogWarning("MessageCentral send failed for {Mobile}: responseCode={Code}, message={Message}", MaskMobile(mobile10), responseCode, message);
                return (false, null, !string.IsNullOrWhiteSpace(message) ? message : "Unable to send SMS OTP. Please try again.");
            }
            catch (TaskCanceledException)
            {
                return (false, null, "SMS OTP gateway timed out. Please try again.");
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "MessageCentral send exception for {Mobile}.", MaskMobile(mobile10));
                return (false, null, "Unable to send SMS OTP right now.");
            }
        }

        return (false, null, "SMS OTP authentication expired. Please try again.");
    }

    public async Task<(bool Verified, string? Error)> VerifyOtpAsync(string verificationId, string otpCode)
    {
        var (enabled, provider, customerId, authKey, email, _) = ReadSettings();
        if (!enabled)
            return (false, "Mobile SMS OTP login is currently disabled.");

        if (!string.Equals(provider, "MessageCentral", StringComparison.OrdinalIgnoreCase))
            return (false, $"Unsupported SMS OTP provider: {provider}");

        if (string.IsNullOrWhiteSpace(customerId) || string.IsNullOrWhiteSpace(authKey))
            return (false, "Mobile SMS OTP is not configured yet.");

        for (var attempt = 0; attempt < 2; attempt++)
        {
            var (authToken, tokenErr) = await GetAuthTokenAsync(customerId, authKey, email, forceRefresh: attempt > 0);
            if (string.IsNullOrWhiteSpace(authToken))
                return (false, tokenErr ?? "SMS OTP authentication failed.");

            try
            {
                var url = $"{BaseUrl}/verification/v3/validateOtp?verificationId={Uri.EscapeDataString(verificationId.Trim())}&code={Uri.EscapeDataString(otpCode.Trim())}";
                using var cts = new CancellationTokenSource(TimeSpan.FromSeconds(15));
                using var req = new HttpRequestMessage(HttpMethod.Get, url);
                req.Headers.TryAddWithoutValidation("authToken", authToken);

                var res = await _http.SendAsync(req, cts.Token);
                var body = await res.Content.ReadAsStringAsync(cts.Token);

                if (res.StatusCode == System.Net.HttpStatusCode.Unauthorized && attempt == 0 && !authKey.StartsWith("eyJ", StringComparison.Ordinal))
                {
                    _logger.LogWarning("Message Central validateOtp returned 401; refreshing authToken and retrying once.");
                    continue;
                }

                if (string.IsNullOrWhiteSpace(body))
                    return (false, $"OTP verification failed ({(int)res.StatusCode}).");

                using var doc = JsonDocument.Parse(body);
                var root = doc.RootElement;
                var responseCode = TryGetInt(root, "responseCode") ?? (res.IsSuccessStatusCode ? 200 : (int)res.StatusCode);
                var message = TryGetString(root, "message");
                var verificationStatus = string.Empty;

                if (root.TryGetProperty("data", out var dataEl) && dataEl.ValueKind == JsonValueKind.Object)
                {
                    verificationStatus = TryGetString(dataEl, "verificationStatus") ?? string.Empty;
                    var dataCode = TryGetInt(dataEl, "responseCode");
                    if (dataCode.HasValue && dataCode.Value != 200)
                        responseCode = dataCode.Value;
                }

                if (responseCode == 702 || string.Equals(verificationStatus, "WRONG_OTP_PROVIDED", StringComparison.OrdinalIgnoreCase))
                    return (false, "Incorrect OTP. Please check and try again.");
                if (responseCode == 705 || string.Equals(verificationStatus, "VERIFICATION_EXPIRED", StringComparison.OrdinalIgnoreCase))
                    return (false, "OTP has expired. Please request a new OTP.");
                if (responseCode == 703 || string.Equals(verificationStatus, "ALREADY_VERIFIED", StringComparison.OrdinalIgnoreCase))
                    return (false, "This OTP has already been used. Please request a new OTP.");

                if (res.IsSuccessStatusCode && responseCode == 200 &&
                    (string.Equals(verificationStatus, "VERIFICATION_COMPLETED", StringComparison.OrdinalIgnoreCase)
                     || (string.IsNullOrEmpty(verificationStatus) && string.Equals(message, "SUCCESS", StringComparison.OrdinalIgnoreCase))))
                {
                    return (true, null);
                }

                _logger.LogWarning("MessageCentral validateOtp failed: responseCode={Code}, status={Status}", responseCode, verificationStatus);
                return (false, !string.IsNullOrWhiteSpace(message) && !string.Equals(message, "SUCCESS", StringComparison.OrdinalIgnoreCase)
                    ? message
                    : "Invalid or expired OTP.");
            }
            catch (TaskCanceledException)
            {
                return (false, "OTP verification timed out. Please try again.");
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "MessageCentral validateOtp exception.");
                return (false, "Unable to verify OTP right now.");
            }
        }

        return (false, "SMS OTP verification failed. Please request a new OTP.");
    }

    private static string? TryGetString(JsonElement el, string propertyName)
    {
        if (!el.TryGetProperty(propertyName, out var prop)) return null;
        return prop.ValueKind switch
        {
            JsonValueKind.String => prop.GetString(),
            JsonValueKind.Number => prop.GetRawText(),
            _ => null
        };
    }

    private static int? TryGetInt(JsonElement el, string propertyName)
    {
        if (!el.TryGetProperty(propertyName, out var prop)) return null;
        if (prop.ValueKind == JsonValueKind.Number && prop.TryGetInt32(out var val)) return val;
        if (prop.ValueKind == JsonValueKind.String && int.TryParse(prop.GetString(), out var parsed)) return parsed;
        return null;
    }
}
