using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using UglyToad.PdfPig;

namespace TutorSetu.API.Services;

public record AiStudioAttachment(string MimeType, byte[] Bytes, string FileName);

public record ExtractedMcqDto(
    string QuestionText,
    string OptionA,
    string OptionB,
    string OptionC,
    string OptionD,
    string CorrectOption,
    string? Explanation,
    decimal Marks = 1.0m
);

public record AiStudioGenerationInput(
    string DocType,
    string LanguageMode,
    string SourceType,
    string Prompt,
    string? RawText,
    string? Subject,
    string? ClassGrade,
    int RequestedItems,
    bool IncludeDiagrams,
    List<AiStudioAttachment> Attachments
);

public class AiStudioService
{
    private readonly HttpClient _http;
    private readonly IConfiguration _config;
    private readonly ILogger<AiStudioService> _logger;

    public AiStudioService(HttpClient http, IConfiguration config, ILogger<AiStudioService> logger)
    {
        _http = http;
        _http.Timeout = TimeSpan.FromSeconds(120);
        _config = config;
        _logger = logger;
    }

    public async Task<(bool Success, string? ErrorMessage, string? ContentJson, int ItemCount, string SuggestedTitle)> GenerateAsync(
        AiStudioGenerationInput input,
        CancellationToken ct = default)
    {
        var geminiKey = (_config["Gemini:ApiKey"] ?? Environment.GetEnvironmentVariable("GEMINI_API_KEY") ?? string.Empty).Trim();
        var groqKey = (_config["Groq:ApiKey"] ?? Environment.GetEnvironmentVariable("GROQ_API_KEY") ?? string.Empty).Trim();
        var hasGemini = !string.IsNullOrWhiteSpace(geminiKey) && !geminiKey.Contains("YOUR_GEMINI", StringComparison.OrdinalIgnoreCase);
        var hasGroq = !string.IsNullOrWhiteSpace(groqKey) && !groqKey.Contains("YOUR_GROQ", StringComparison.OrdinalIgnoreCase);

        if (!hasGemini && !hasGroq)
        {
            return (false, "Neither Gemini:ApiKey nor Groq:ApiKey is configured on the server.", null, 0, string.Empty);
        }

        var model = (_config["Gemini:Model"] ?? string.Empty).Trim();
        var targetTotal = Math.Clamp(input.RequestedItems, 1, 150);
        var isNotes = input.DocType is "chapter_notes" or "formula_sheet";

        async Task<(bool Ok, string? Err, JsonObject? Obj)> GenerateChunkAsync(int batchCount, string? continuationInstruction)
        {
            var chunkInput = input with { RequestedItems = batchCount };
            var systemPrompt = BuildPrompt(chunkInput, continuationInstruction);
            string? text = null;
            string? geminiErr = hasGemini ? null : "Gemini:ApiKey not configured";

            if (hasGemini)
            {
                var parts = new List<object> { new { text = systemPrompt } };
                foreach (var att in input.Attachments)
                {
                    parts.Add(new
                    {
                        inline_data = new
                        {
                            mime_type = att.MimeType,
                            data = Convert.ToBase64String(att.Bytes)
                        }
                    });
                }

                var payload = new
                {
                    contents = new[]
                    {
                        new { role = "user", parts }
                    },
                    generationConfig = new
                    {
                        temperature = 0.35,
                        responseMimeType = "application/json"
                    }
                };

                var (callOk, callErr, body) = await CallGeminiWithFallbackAsync(model, geminiKey, JsonSerializer.Serialize(payload), ct);
                if (callOk)
                {
                    try
                    {
                        using var outer = JsonDocument.Parse(body);
                        text = outer.RootElement
                            .GetProperty("candidates")[0]
                            .GetProperty("content")
                            .GetProperty("parts")[0]
                            .GetProperty("text")
                            .GetString() ?? string.Empty;
                    }
                    catch (Exception ex)
                    {
                        _logger.LogWarning(ex, "Unexpected Gemini JSON envelope; falling back if possible.");
                        geminiErr = "Gemini -> Unexpected response envelope";
                    }
                }
                else
                {
                    geminiErr = callErr ?? "Gemini generation failed.";
                }
            }

            if (string.IsNullOrWhiteSpace(text))
            {
                if (!hasGroq)
                    return (false, geminiErr ?? "AI generation failed.", null);

                var groqPrompt = new StringBuilder(systemPrompt);
                foreach (var att in input.Attachments.Where(a => a.MimeType.Equals("application/pdf", StringComparison.OrdinalIgnoreCase)))
                {
                    var pdfTxt = ExtractPdfTextWithPdfPig(att.Bytes);
                    if (!string.IsNullOrWhiteSpace(pdfTxt))
                    {
                        groqPrompt.AppendLine($"\n\n--- EXTRACTED PDF ({att.FileName}) ---\n{pdfTxt}");
                    }
                }

                var (groqOk, groqErr, groqText) = await CallGroqAsync(groqPrompt.ToString(), 0.35, true, ct, maxTokens: 8192);
                if (!groqOk)
                    return (false, $"{geminiErr} | Groq -> {groqErr}", null);

                text = groqText;
            }

            try
            {
                text = StripCodeFences(text).Trim();
                var node = JsonNode.Parse(text) as JsonObject;
                if (node == null)
                    return (false, "AI generated an unexpected JSON root format.", null);

                CleanJsonNodeLatex(node);
                return (true, null, node);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to parse AI JSON output.");
                return (false, "AI generated an unexpected format. Please try again with a clearer prompt or image.", null);
            }
        }

        // Single call path for <= 20 items
        if (targetTotal <= 20)
        {
            var (ok, err, singleObj) = await GenerateChunkAsync(targetTotal, null);
            if (!ok || singleObj == null)
                return (false, err ?? "AI generation failed.", null, 0, string.Empty);

            int count = 0;
            string title = input.Prompt.Length > 60 ? input.Prompt[..60] : input.Prompt;

            if (isNotes)
            {
                if (singleObj["sections"] is JsonArray secs) count = secs.Count;
                var tp = singleObj["cover"]?["title_primary"]?.GetValue<string>();
                if (!string.IsNullOrWhiteSpace(tp)) title = tp;
            }
            else
            {
                if (singleObj["questions"] is JsonArray qs) count = qs.Count;
                var tVal = singleObj["title"]?.GetValue<string>();
                if (!string.IsNullOrWhiteSpace(tVal)) title = tVal;
            }

            if (string.IsNullOrWhiteSpace(title))
                title = $"{input.Subject ?? "TutorSetu"} {input.DocType}";

            return (true, null, singleObj.ToJsonString(), Math.Max(1, count), title.Trim());
        }

        // Sequential chunked generation for > 20 items (chunks of up to 18 items, max 150)
        const int chunkSize = 18;
        JsonObject? mergedRoot = null;
        var seenKeys = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var recentSummaries = new List<string>();
        var mergedItems = new JsonArray();
        var mergedToc = new JsonArray();
        string resolvedTitle = input.Prompt.Length > 60 ? input.Prompt[..60] : input.Prompt;

        int maxRounds = (int)Math.Ceiling(targetTotal / (double)chunkSize) + 2;
        for (int round = 0; round < maxRounds && mergedItems.Count < targetTotal; round++)
        {
            int need = Math.Min(chunkSize, targetTotal - mergedItems.Count);
            string? contNote = null;
            if (round > 0 && recentSummaries.Count > 0)
            {
                var sampleRecent = recentSummaries.TakeLast(35);
                contNote = $"CONTINUATION PART {round + 1}: Generate the NEXT {need} BRAND-NEW, distinct items starting numbering at {mergedItems.Count + 1}. Do NOT repeat any of these previously generated items:\n- {string.Join("\n- ", sampleRecent)}";
            }

            var (ok, err, chunkObj) = await GenerateChunkAsync(need, contNote);
            if (!ok || chunkObj == null)
            {
                if (mergedItems.Count > 0) break;
                return (false, err ?? "AI chunked generation failed.", null, 0, string.Empty);
            }

            if (mergedRoot == null)
            {
                mergedRoot = JsonNode.Parse(chunkObj.ToJsonString()) as JsonObject;
                if (isNotes)
                {
                    var tp = mergedRoot?["cover"]?["title_primary"]?.GetValue<string>();
                    if (!string.IsNullOrWhiteSpace(tp)) resolvedTitle = tp;
                }
                else
                {
                    var tVal = mergedRoot?["title"]?.GetValue<string>();
                    if (!string.IsNullOrWhiteSpace(tVal)) resolvedTitle = tVal;
                }
            }

            int addedThisRound = 0;
            if (isNotes)
            {
                if (chunkObj["toc"] is JsonArray tocArr)
                {
                    foreach (var tNode in tocArr)
                    {
                        var ts = tNode?.GetValue<string>()?.Trim();
                        if (!string.IsNullOrWhiteSpace(ts)) mergedToc.Add(JsonValue.Create(ts));
                    }
                }
                if (chunkObj["sections"] is JsonArray secsArr)
                {
                    foreach (var sec in secsArr)
                    {
                        if (mergedItems.Count >= targetTotal) break;
                        if (sec is not JsonObject secObj) continue;
                        var heading = secObj["heading"]?.GetValue<string>()?.Trim() ?? "";
                        var key = Regex.Replace(heading.ToLowerInvariant(), @"\s+", " ");
                        if (string.IsNullOrWhiteSpace(key)) key = $"sec_{mergedItems.Count + 1}_{secObj.ToJsonString().GetHashCode()}";
                        if (!seenKeys.Add(key)) continue;

                        mergedItems.Add(JsonNode.Parse(secObj.ToJsonString()));
                        if (!string.IsNullOrWhiteSpace(heading)) recentSummaries.Add(heading);
                        addedThisRound++;
                    }
                }
            }
            else
            {
                if (chunkObj["questions"] is JsonArray qsArr)
                {
                    foreach (var q in qsArr)
                    {
                        if (mergedItems.Count >= targetTotal) break;
                        if (q is not JsonObject qObj) continue;
                        var pq = qObj["primary_question"]?.GetValue<string>()?.Trim() ?? "";
                        if (string.IsNullOrWhiteSpace(pq)) continue;
                        var key = Regex.Replace(pq.ToLowerInvariant(), @"\s+", " ");
                        if (!seenKeys.Add(key)) continue;

                        var cloned = JsonNode.Parse(qObj.ToJsonString())!.AsObject();
                        cloned["number"] = mergedItems.Count + 1;
                        mergedItems.Add(cloned);
                        recentSummaries.Add(pq.Length > 100 ? pq[..100] : pq);
                        addedThisRound++;
                    }
                }
            }

            if (addedThisRound == 0) break;
        }

        if (mergedRoot == null || mergedItems.Count == 0)
            return (false, "AI generated an empty result. Please try again.", null, 0, string.Empty);

        if (isNotes)
        {
            mergedRoot["toc"] = mergedToc;
            mergedRoot["sections"] = mergedItems;
        }
        else
        {
            mergedRoot["questions"] = mergedItems;
        }

        if (string.IsNullOrWhiteSpace(resolvedTitle))
            resolvedTitle = $"{input.Subject ?? "TutorSetu"} {input.DocType}";

        return (true, null, mergedRoot.ToJsonString(), mergedItems.Count, resolvedTitle.Trim());
    }

    public async Task<(bool Success, string? ErrorMessage, List<ExtractedMcqDto> Questions)> ExtractMcqsFromPdfAsync(
        byte[] pdfBytes,
        string subject,
        string classGrade,
        CancellationToken ct = default)
    {
        var geminiKey = (_config["Gemini:ApiKey"] ?? Environment.GetEnvironmentVariable("GEMINI_API_KEY") ?? string.Empty).Trim();
        var groqKey = (_config["Groq:ApiKey"] ?? Environment.GetEnvironmentVariable("GROQ_API_KEY") ?? string.Empty).Trim();
        var hasGemini = !string.IsNullOrWhiteSpace(geminiKey) && !geminiKey.Contains("YOUR_GEMINI", StringComparison.OrdinalIgnoreCase);
        var hasGroq = !string.IsNullOrWhiteSpace(groqKey) && !groqKey.Contains("YOUR_GROQ", StringComparison.OrdinalIgnoreCase);

        if (!hasGemini && !hasGroq)
        {
            return (false, "Neither Gemini:ApiKey nor Groq:ApiKey is configured on the server.", new List<ExtractedMcqDto>());
        }

        var model = (_config["Gemini:Model"] ?? string.Empty).Trim();
        const int maxTotalQuestions = 200;

        string BuildChunkPrompt(string? chunkText, int chunkIdx, int totalChunks)
        {
            var chunkHeader = totalChunks > 1
                ? $"[Chunk {chunkIdx + 1} of {totalChunks}] "
                : string.Empty;
            var basePrompt = $@"{chunkHeader}Extract ALL questions from this {subject} ({classGrade}) question paper / study PDF and output ONLY valid JSON with this exact schema:
{{
  ""questions"": [
    {{
      ""questionText"": ""Full question text preserving math/science symbols"",
      ""optionA"": ""Option A text without (A) prefix"",
      ""optionB"": ""Option B text without (B) prefix"",
      ""optionC"": ""Option C text without (C) prefix"",
      ""optionD"": ""Option D text without (D) prefix"",
      ""correctOption"": ""A"",
      ""explanation"": ""Concise step-by-step solution"",
      ""marks"": 1
    }}
  ]
}}
Rules:
1. Extract EVERY MCQ verbatim with its exact options and answer key (or solve accurately if answer key is absent).
2. AUTOMATICALLY CONVERT any Subjective / Short-Answer / Long-Answer / Numerical question in the PDF into a clean live CBT MCQ by creating 4 realistic, non-trivial options (A, B, C, D) with 1 strictly correct option and a concise explanation — DO NOT skip subjective questions!
3. correctOption MUST be strictly one uppercase letter: A, B, C, or D.
4. NEVER output raw LaTeX syntax or dollar delimiters like $\pi/3$ or $\sin^{-1}$. Always write clean Unicode math symbols (π, θ, α, β, √, ∫, ∑, ×, ÷, ≤, ≥, ≠, ±, °, ², ³, ⁻¹, ⁰–⁹).
5. Extract every distinct question in this section (up to 200 questions total across the document).";

            return string.IsNullOrWhiteSpace(chunkText)
                ? basePrompt
                : $"{basePrompt}\n\nQUESTION PAPER TEXT:\n{chunkText}";
        }

        var pdfText = ExtractPdfTextWithPdfPig(pdfBytes, 200000);
        var collected = new List<ExtractedMcqDto>();
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var chunkErrors = new List<string>();

        void MergeExtractedJson(string rawJson)
        {
            var clean = StripCodeFences(rawJson).Trim();
            using var parsed = JsonDocument.Parse(clean);
            if (!parsed.RootElement.TryGetProperty("questions", out var qs) || qs.ValueKind != JsonValueKind.Array)
                return;

            foreach (var q in qs.EnumerateArray())
            {
                if (collected.Count >= maxTotalQuestions) break;
                var qt = CleanLatexToUnicode(q.TryGetProperty("questionText", out var qtEl) ? qtEl.GetString() : "");
                var oa = CleanLatexToUnicode(q.TryGetProperty("optionA", out var oaEl) ? oaEl.GetString() : "");
                var ob = CleanLatexToUnicode(q.TryGetProperty("optionB", out var obEl) ? obEl.GetString() : "");
                var oc = CleanLatexToUnicode(q.TryGetProperty("optionC", out var ocEl) ? ocEl.GetString() : "");
                var od = CleanLatexToUnicode(q.TryGetProperty("optionD", out var odEl) ? odEl.GetString() : "");
                var corr = (q.TryGetProperty("correctOption", out var cEl) ? cEl.GetString() ?? "A" : "A").Trim().ToUpperInvariant();
                if (corr is not ("A" or "B" or "C" or "D")) corr = "A";
                var exp = q.TryGetProperty("explanation", out var eEl) ? CleanLatexToUnicode(eEl.GetString()) : null;
                decimal marks = 1.0m;
                if (q.TryGetProperty("marks", out var mEl) && mEl.TryGetDecimal(out var mv) && mv > 0) marks = mv;

                var trimmedQt = qt.Trim();
                if (string.IsNullOrWhiteSpace(trimmedQt)) continue;
                var normKey = Regex.Replace(trimmedQt.ToLowerInvariant(), @"\s+", " ");
                if (!seen.Add(normKey)) continue;

                collected.Add(new ExtractedMcqDto(trimmedQt, oa.Trim(), ob.Trim(), oc.Trim(), od.Trim(), corr, exp?.Trim(), marks));
            }
        }

        if (!string.IsNullOrWhiteSpace(pdfText) && pdfText.Length >= 80)
        {
            var chunks = SplitTextIntoChunks(pdfText, 12000, 800);
            for (int i = 0; i < chunks.Count && collected.Count < maxTotalQuestions; i++)
            {
                var chunkPrompt = BuildChunkPrompt(chunks[i], i, chunks.Count);
                string? chunkJson = null;
                string? geminiErr = hasGemini ? null : "Gemini:ApiKey not configured";

                if (hasGemini)
                {
                    var payload = new
                    {
                        contents = new[] { new { role = "user", parts = new object[] { new { text = chunkPrompt } } } },
                        generationConfig = new { temperature = 0.2, responseMimeType = "application/json" }
                    };
                    var (callOk, callErr, body) = await CallGeminiWithFallbackAsync(model, geminiKey, JsonSerializer.Serialize(payload), ct);
                    if (callOk)
                    {
                        try
                        {
                            using var outer = JsonDocument.Parse(body);
                            chunkJson = outer.RootElement
                                .GetProperty("candidates")[0]
                                .GetProperty("content")
                                .GetProperty("parts")[0]
                                .GetProperty("text")
                                .GetString() ?? string.Empty;
                        }
                        catch (Exception ex)
                        {
                            _logger.LogWarning(ex, "Unexpected Gemini JSON envelope in chunk {Chunk}.", i + 1);
                            geminiErr = "Gemini -> Unexpected response envelope";
                        }
                    }
                    else
                    {
                        geminiErr = callErr ?? "Gemini failed";
                    }
                }

                if (string.IsNullOrWhiteSpace(chunkJson) && hasGroq)
                {
                    var (groqOk, groqErr, groqText) = await CallGroqAsync(chunkPrompt, 0.2, true, ct, maxTokens: 8192);
                    if (groqOk) chunkJson = groqText;
                    else chunkErrors.Add($"Chunk {i + 1}: {geminiErr} | Groq -> {groqErr}");
                }
                else if (string.IsNullOrWhiteSpace(chunkJson))
                {
                    chunkErrors.Add($"Chunk {i + 1}: {geminiErr}");
                }

                if (!string.IsNullOrWhiteSpace(chunkJson))
                {
                    try { MergeExtractedJson(chunkJson); }
                    catch (Exception ex)
                    {
                        _logger.LogWarning(ex, "Failed to parse JSON for PDF chunk {Chunk}.", i + 1);
                        chunkErrors.Add($"Chunk {i + 1}: Invalid JSON returned by AI");
                    }
                }
            }
        }
        else
        {
            // Scanned/image-only PDF path via Gemini Vision inline_data
            if (!hasGemini)
            {
                return (false, "PDF has no selectable text (scanned PDF) and Gemini:ApiKey is not configured for Vision OCR.", new List<ExtractedMcqDto>());
            }

            var visionPrompt = BuildChunkPrompt(null, 0, 1);
            var parts = new List<object>
            {
                new { text = visionPrompt },
                new { inline_data = new { mime_type = "application/pdf", data = Convert.ToBase64String(pdfBytes) } }
            };
            var payload = new
            {
                contents = new[] { new { role = "user", parts } },
                generationConfig = new { temperature = 0.2, responseMimeType = "application/json" }
            };

            var (callOk, callErr, body) = await CallGeminiWithFallbackAsync(model, geminiKey, JsonSerializer.Serialize(payload), ct);
            if (!callOk)
                return (false, callErr ?? "AI PDF extraction failed.", new List<ExtractedMcqDto>());

            try
            {
                using var outer = JsonDocument.Parse(body);
                var text = outer.RootElement
                    .GetProperty("candidates")[0]
                    .GetProperty("content")
                    .GetProperty("parts")[0]
                    .GetProperty("text")
                    .GetString() ?? string.Empty;
                MergeExtractedJson(text);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Failed to parse Gemini Vision PDF extraction output.");
                return (false, "Could not parse questions from the scanned PDF.", new List<ExtractedMcqDto>());
            }
        }

        if (collected.Count == 0)
        {
            var errMsg = chunkErrors.Count > 0
                ? string.Join(" | ", chunkErrors.Take(3))
                : "No MCQ or subjective questions could be detected in this PDF.";
            return (false, errMsg, collected);
        }

        return (true, null, collected);
    }

    private string ExtractPdfTextWithPdfPig(byte[] pdfBytes, int maxChars = 200000)
    {
        try
        {
            using var doc = PdfDocument.Open(pdfBytes);
            var sb = new StringBuilder();
            foreach (var page in doc.GetPages())
            {
                if (!string.IsNullOrWhiteSpace(page.Text))
                {
                    sb.AppendLine(page.Text);
                    sb.AppendLine();
                }
                if (sb.Length >= maxChars) break;
            }
            var res = sb.ToString().Trim();
            return res.Length > maxChars ? res[..maxChars] : res;
        }
        catch (Exception ex)
        {
            _logger.LogWarning(ex, "PdfPig failed to extract text from PDF bytes.");
            return string.Empty;
        }
    }

    private static List<string> SplitTextIntoChunks(string text, int chunkSize = 12000, int overlap = 800)
    {
        var chunks = new List<string>();
        if (string.IsNullOrWhiteSpace(text)) return chunks;
        if (text.Length <= chunkSize)
        {
            chunks.Add(text);
            return chunks;
        }

        int start = 0;
        while (start < text.Length)
        {
            int end = Math.Min(start + chunkSize, text.Length);
            if (end < text.Length)
            {
                int breakAt = text.LastIndexOf('\n', end - 1, Math.Min(1500, end - start));
                if (breakAt > start + (chunkSize / 2))
                    end = breakAt + 1;
            }
            var slice = text[start..end].Trim();
            if (!string.IsNullOrEmpty(slice)) chunks.Add(slice);
            if (end >= text.Length) break;
            start = Math.Max(start + 1, end - overlap);
        }
        return chunks;
    }

    private async Task<(bool Ok, string? ErrorMessage, string TextContent)> CallGroqAsync(
        string userPrompt,
        double temperature,
        bool expectJson,
        CancellationToken ct,
        int maxTokens = 8192)
    {
        var groqKey = (_config["Groq:ApiKey"] ?? Environment.GetEnvironmentVariable("GROQ_API_KEY") ?? string.Empty).Trim();
        if (string.IsNullOrWhiteSpace(groqKey))
            return (false, "Groq:ApiKey not configured", string.Empty);

        var groqModel = (_config["Groq:Model"] ?? string.Empty).Trim();
        if (string.IsNullOrWhiteSpace(groqModel)) groqModel = "llama-3.3-70b-versatile";

        object payloadObj = expectJson
            ? new
            {
                model = groqModel,
                messages = new[] { new { role = "user", content = userPrompt } },
                temperature,
                max_tokens = maxTokens,
                response_format = new { type = "json_object" }
            }
            : new
            {
                model = groqModel,
                messages = new[] { new { role = "user", content = userPrompt } },
                temperature,
                max_tokens = maxTokens
            };

        using var req = new HttpRequestMessage(HttpMethod.Post, "https://api.groq.com/openai/v1/chat/completions")
        {
            Content = new StringContent(JsonSerializer.Serialize(payloadObj), Encoding.UTF8, "application/json")
        };
        req.Headers.TryAddWithoutValidation("Authorization", $"Bearer {groqKey}");

        using var attemptCts = CancellationTokenSource.CreateLinkedTokenSource(ct);
        attemptCts.CancelAfter(TimeSpan.FromSeconds(30));

        HttpResponseMessage res;
        string body;
        try
        {
            res = await _http.SendAsync(req, attemptCts.Token);
            body = await res.Content.ReadAsStringAsync(attemptCts.Token);
        }
        catch (OperationCanceledException) when (!ct.IsCancellationRequested)
        {
            _logger.LogWarning("Groq model {Model} timed out after 30s.", groqModel);
            return (false, $"{groqModel} -> Timeout after 30s", string.Empty);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Groq HTTP call failed for model {Model}.", groqModel);
            return (false, $"{groqModel} -> Network error: {ex.Message}", string.Empty);
        }

        if (!res.IsSuccessStatusCode)
        {
            string reason = string.Empty;
            try
            {
                using var errDoc = JsonDocument.Parse(body);
                if (errDoc.RootElement.TryGetProperty("error", out var errObj) && errObj.TryGetProperty("message", out var msgEl))
                    reason = msgEl.GetString() ?? string.Empty;
            }
            catch { }
            if (string.IsNullOrWhiteSpace(reason))
                reason = body.Length > 140 ? body[..140] : body;

            _logger.LogWarning("Groq model {Model} returned {Status}: {Reason}", groqModel, (int)res.StatusCode, reason);
            return (false, $"{groqModel} -> HTTP {(int)res.StatusCode}: {reason}", string.Empty);
        }

        try
        {
            using var outer = JsonDocument.Parse(body);
            var content = outer.RootElement
                .GetProperty("choices")[0]
                .GetProperty("message")
                .GetProperty("content")
                .GetString() ?? string.Empty;
            if (string.IsNullOrWhiteSpace(content))
                return (false, $"{groqModel} -> Empty response content", string.Empty);
            return (true, null, content);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Failed to parse Groq response envelope.");
            return (false, $"{groqModel} -> Unexpected response envelope", string.Empty);
        }
    }

    private static string? _cachedModel;
    private static DateTime _cachedModelExpiryUtc = DateTime.MinValue;
    private static readonly SemaphoreSlim _modelLock = new(1, 1);

    private static bool IsRetiredModel(string? model)
    {
        if (string.IsNullOrWhiteSpace(model)) return false;
        var m = model.Trim();
        return m.Equals("gemini-1.5-flash", StringComparison.OrdinalIgnoreCase)
            || m.Equals("gemini-2.0-flash", StringComparison.OrdinalIgnoreCase)
            || m.Equals("gemini-2.5-flash", StringComparison.OrdinalIgnoreCase)
            || m.Equals("gemini-2.5-flash-lite", StringComparison.OrdinalIgnoreCase)
            || m.Contains("1.5-flash", StringComparison.OrdinalIgnoreCase)
            || m.Contains("2.0-flash", StringComparison.OrdinalIgnoreCase)
            || m.Contains("2.5-flash", StringComparison.OrdinalIgnoreCase);
    }

    private async Task<(bool Ok, string? ErrorMessage, string Model)> ResolveWorkingGeminiModelAsync(
        string apiKey,
        string? preferredModel,
        CancellationToken ct)
    {
        if (!string.IsNullOrWhiteSpace(_cachedModel) && !IsRetiredModel(_cachedModel) && DateTime.UtcNow < _cachedModelExpiryUtc)
            return (true, null, _cachedModel);

        if (IsRetiredModel(_cachedModel))
            _cachedModel = null;

        await _modelLock.WaitAsync(ct);
        try
        {
            if (!string.IsNullOrWhiteSpace(_cachedModel) && !IsRetiredModel(_cachedModel) && DateTime.UtcNow < _cachedModelExpiryUtc)
                return (true, null, _cachedModel);

            _cachedModel = null;
            const string listUrl = "https://generativelanguage.googleapis.com/v1beta/models";
            using var listReq = new HttpRequestMessage(HttpMethod.Get, listUrl);
            listReq.Headers.TryAddWithoutValidation("x-goog-api-key", apiKey);

            using var listCts = CancellationTokenSource.CreateLinkedTokenSource(ct);
            listCts.CancelAfter(TimeSpan.FromSeconds(15));

            HttpResponseMessage res;
            string body;
            try
            {
                res = await _http.SendAsync(listReq, listCts.Token);
                body = await res.Content.ReadAsStringAsync(listCts.Token);
            }
            catch (OperationCanceledException) when (!ct.IsCancellationRequested)
            {
                _logger.LogWarning("Gemini ListModels timed out after 15s.");
                return (false, "ListModels -> Timeout after 15s", string.Empty);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Gemini ListModels HTTP call failed.");
                return (false, $"ListModels -> HTTP Error: {ex.Message}", string.Empty);
            }

            if (!res.IsSuccessStatusCode)
            {
                var snippet = body.Length > 200 ? body[..200] : body;
                _logger.LogWarning("Gemini ListModels returned {Status}: {Body}", (int)res.StatusCode, snippet);
                return (false, $"ListModels -> HTTP {(int)res.StatusCode}: {snippet}", string.Empty);
            }

            var available = new List<string>();
            using var doc = JsonDocument.Parse(body);
            if (doc.RootElement.TryGetProperty("models", out var modelsEl) && modelsEl.ValueKind == JsonValueKind.Array)
            {
                foreach (var m in modelsEl.EnumerateArray())
                {
                    var name = (m.TryGetProperty("name", out var nEl) ? nEl.GetString() : null) ?? string.Empty;
                    if (name.StartsWith("models/", StringComparison.OrdinalIgnoreCase))
                        name = name["models/".Length..];

                    bool supportsGen = false;
                    if (m.TryGetProperty("supportedGenerationMethods", out var methEl) && methEl.ValueKind == JsonValueKind.Array)
                    {
                        foreach (var meth in methEl.EnumerateArray())
                        {
                            if (string.Equals(meth.GetString(), "generateContent", StringComparison.OrdinalIgnoreCase))
                            {
                                supportsGen = true;
                                break;
                            }
                        }
                    }

                    if (supportsGen && !string.IsNullOrWhiteSpace(name) && !IsRetiredModel(name))
                        available.Add(name);
                }
            }

            if (available.Count == 0)
                return (false, "ListModels -> No active Gemini models supporting generateContent found.", string.Empty);

            var picked = (!string.IsNullOrWhiteSpace(preferredModel) && !IsRetiredModel(preferredModel)
                ? available.FirstOrDefault(x => string.Equals(x, preferredModel, StringComparison.OrdinalIgnoreCase))
                : null)
                ?? available.FirstOrDefault(x => string.Equals(x, "gemini-3.5-flash-lite", StringComparison.OrdinalIgnoreCase))
                ?? available.FirstOrDefault(x => string.Equals(x, "gemini-3.8-flash", StringComparison.OrdinalIgnoreCase))
                ?? available.FirstOrDefault(x => x.Contains("3.5-flash", StringComparison.OrdinalIgnoreCase))
                ?? available.FirstOrDefault(x => x.Contains("3.8-flash", StringComparison.OrdinalIgnoreCase))
                ?? available.FirstOrDefault(x => x.Contains("flash", StringComparison.OrdinalIgnoreCase))
                ?? available.First();

            _cachedModel = picked;
            _cachedModelExpiryUtc = DateTime.UtcNow.AddHours(6);
            return (true, null, picked);
        }
        finally
        {
            _modelLock.Release();
        }
    }

    private async Task<(bool Ok, string? ErrorMessage, string Body)> CallGeminiWithFallbackAsync(
        string primaryModel,
        string apiKey,
        string payloadJson,
        CancellationToken ct)
    {
        var errors = new List<string>();
        var configuredModel = (_config["Gemini:Model"] ?? primaryModel ?? string.Empty).Trim();

        var (resolvedOk, resolvedErr, resolvedModel) = await ResolveWorkingGeminiModelAsync(apiKey, configuredModel, ct);
        if (!resolvedOk && !string.IsNullOrWhiteSpace(resolvedErr))
            errors.Add(resolvedErr);

        var rawCandidates = new[]
        {
            configuredModel,
            "gemini-3.5-flash-lite",
            "gemini-3.8-flash",
            resolvedOk ? resolvedModel : null
        };

        var candidates = rawCandidates
            .Where(m => !string.IsNullOrWhiteSpace(m) && !IsRetiredModel(m))
            .Select(m => m!.Trim())
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToList();

        foreach (var m in candidates)
        {
            var url = $"https://generativelanguage.googleapis.com/v1beta/models/{m}:generateContent";
            using var req = new HttpRequestMessage(HttpMethod.Post, url)
            {
                Content = new StringContent(payloadJson, Encoding.UTF8, "application/json")
            };
            req.Headers.TryAddWithoutValidation("x-goog-api-key", apiKey);

            using var attemptCts = CancellationTokenSource.CreateLinkedTokenSource(ct);
            attemptCts.CancelAfter(TimeSpan.FromSeconds(15));

            HttpResponseMessage res;
            string body;
            try
            {
                res = await _http.SendAsync(req, attemptCts.Token);
                body = await res.Content.ReadAsStringAsync(attemptCts.Token);
            }
            catch (OperationCanceledException) when (!ct.IsCancellationRequested)
            {
                _logger.LogWarning("Gemini model {Model} timed out after 15s.", m);
                errors.Add($"{m} -> Timeout after 15s");
                continue;
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Gemini HTTP call failed for model {Model}.", m);
                errors.Add($"{m} -> Network error: {ex.Message}");
                continue;
            }

            if (res.IsSuccessStatusCode)
                return (true, null, body);

            string reason = string.Empty;
            try
            {
                using var errDoc = JsonDocument.Parse(body);
                if (errDoc.RootElement.TryGetProperty("error", out var errObj) && errObj.TryGetProperty("message", out var msgEl))
                    reason = msgEl.GetString() ?? string.Empty;
            }
            catch { }
            if (string.IsNullOrWhiteSpace(reason))
                reason = body.Length > 140 ? body[..140] : body;

            _logger.LogWarning("Gemini model {Model} returned {Status}: {Reason}", m, (int)res.StatusCode, reason);
            errors.Add($"{m} -> HTTP {(int)res.StatusCode}: {reason}");

            if ((int)res.StatusCode == 404 && string.Equals(_cachedModel, m, StringComparison.OrdinalIgnoreCase))
                _cachedModel = null;
        }

        var combinedErr = errors.Count > 0
            ? string.Join(" | ", errors)
            : "All Gemini models failed with no response.";
        return (false, combinedErr, string.Empty);
    }

    private static string StripCodeFences(string raw)
    {
        var s = raw.Trim();
        if (s.StartsWith("```json", StringComparison.OrdinalIgnoreCase)) s = s[7..];
        else if (s.StartsWith("```")) s = s[3..];
        if (s.EndsWith("```")) s = s[..^3];
        return s.Trim();
    }

    private static string CleanLatexToUnicode(string? input)
    {
        if (string.IsNullOrEmpty(input)) return string.Empty;
        var s = input;

        // Strip inline/block LaTeX delimiters while keeping inner math
        s = Regex.Replace(s, @"\$\$(.+?)\$\$|\$([^$]+?)\$|\\\((.+?)\\\)|\\\[(.+?)\\\]", m =>
        {
            for (int g = 1; g < m.Groups.Count; g++)
                if (m.Groups[g].Success) return m.Groups[g].Value;
            return m.Value;
        }, RegexOptions.Singleline);

        // Fractions & roots
        s = Regex.Replace(s, @"\\(?:d|t)?frac\{([^{}]+)\}\{([^{}]+)\}", "$1/$2");
        s = Regex.Replace(s, @"\\sqrt\{([^{}]+)\}", "√($1)");
        s = Regex.Replace(s, @"\\(?:text|mathrm|mathbf|mathit|operatorname)\{([^{}]*)\}", "$1");

        // Common LaTeX inverse trig & powers before generic replacements
        s = s.Replace(@"\sin^{-1}", "sin⁻¹")
             .Replace(@"\cos^{-1}", "cos⁻¹")
             .Replace(@"\tan^{-1}", "tan⁻¹")
             .Replace(@"\cot^{-1}", "cot⁻¹")
             .Replace(@"\sec^{-1}", "sec⁻¹")
             .Replace(@"\csc^{-1}", "csc⁻¹")
             .Replace(@"\cosec^{-1}", "cosec⁻¹");

        var replacements = new (string Token, string Unicode)[]
        {
            (@"\sin", "sin"), (@"\cos", "cos"), (@"\tan", "tan"), (@"\cot", "cot"), (@"\sec", "sec"), (@"\csc", "csc"),
            (@"\log", "log"), (@"\ln", "ln"), (@"\lim", "lim"),
            (@"\pi", "π"), (@"\theta", "θ"), (@"\alpha", "α"), (@"\beta", "β"), (@"\gamma", "γ"),
            (@"\delta", "δ"), (@"\Delta", "Δ"), (@"\lambda", "λ"), (@"\mu", "μ"), (@"\sigma", "σ"),
            (@"\Sigma", "∑"), (@"\omega", "ω"), (@"\Omega", "Ω"), (@"\phi", "φ"), (@"\Phi", "Φ"),
            (@"\psi", "ψ"), (@"\rho", "ρ"), (@"\epsilon", "ε"), (@"\varepsilon", "ε"),
            (@"\sqrt", "√"), (@"\int", "∫"), (@"\sum", "∑"), (@"\prod", "∏"), (@"\infty", "∞"),
            (@"\times", "×"), (@"\cdot", "·"), (@"\div", "÷"), (@"\pm", "±"), (@"\mp", "∓"),
            (@"\leq", "≤"), (@"\le", "≤"), (@"\geq", "≥"), (@"\ge", "≥"), (@"\neq", "≠"), (@"\ne", "≠"),
            (@"\approx", "≈"), (@"\equiv", "≡"), (@"\propto", "∝"),
            (@"\circ", "°"), (@"\degree", "°"), (@"\rightarrow", "→"), (@"\to", "→"),
            (@"\leftarrow", "←"), (@"\Rightarrow", "⇒"), (@"\Leftarrow", "⇐"), (@"\leftrightarrow", "↔"),
            (@"\in", "∈"), (@"\notin", "∉"), (@"\subset", "⊂"), (@"\subseteq", "⊆"),
            (@"\cup", "∪"), (@"\cap", "∩"), (@"\forall", "∀"), (@"\exists", "∃"),
            (@"\partial", "∂"), (@"\nabla", "∇"), (@"\angle", "∠"), (@"\triangle", "△"),
            (@"\perp", "⊥"), (@"\parallel", "∥"), (@"\therefore", "∴"), (@"\because", "∵"),
            (@"\%", "%"), (@"\,", " "), (@"\;", " "), (@"\quad", " "), (@"\!", "")
        };
        foreach (var (token, uni) in replacements)
            s = s.Replace(token, uni, StringComparison.Ordinal);

        // Superscripts ^{...} / ^x and Subscripts _{...} / _x
        static string ToSup(string val)
        {
            const string mapKeys = "0123456789+-=()n";
            const string mapVals = "⁰¹²³⁴⁵⁶⁷⁸⁹⁺⁻⁼⁽⁾ⁿ";
            var sb = new StringBuilder(val.Length);
            foreach (var ch in val)
            {
                var idx = mapKeys.IndexOf(ch);
                if (idx < 0) return "^" + val;
                sb.Append(mapVals[idx]);
            }
            return sb.ToString();
        }
        static string ToSub(string val)
        {
            const string mapKeys = "0123456789+-=()";
            const string mapVals = "₀₁₂₃₄₅₆₇₈₉₊₋₌₍₎";
            var sb = new StringBuilder(val.Length);
            foreach (var ch in val)
            {
                var idx = mapKeys.IndexOf(ch);
                if (idx < 0) return "_" + val;
                sb.Append(mapVals[idx]);
            }
            return sb.ToString();
        }

        s = Regex.Replace(s, @"\^\{([^{}]+)\}|\^([0-9n])", m => ToSup(m.Groups[1].Success ? m.Groups[1].Value : m.Groups[2].Value));
        s = Regex.Replace(s, @"_\{([^{}]+)\}|_([0-9])", m => ToSub(m.Groups[1].Success ? m.Groups[1].Value : m.Groups[2].Value));
        s = s.Replace(@"\left", "").Replace(@"\right", "");
        s = Regex.Replace(s, @"\{([^{}]*)\}", "$1");
        return s.Replace("$", "");
    }

    private static void CleanJsonNodeLatex(JsonNode? node)
    {
        if (node is JsonObject obj)
        {
            var keys = obj.Select(kv => kv.Key).ToList();
            foreach (var k in keys)
            {
                if (string.Equals(k, "svg_diagram", StringComparison.OrdinalIgnoreCase)) continue;
                var child = obj[k];
                if (child is JsonValue jv && jv.TryGetValue<string>(out var str))
                    obj[k] = CleanLatexToUnicode(str);
                else
                    CleanJsonNodeLatex(child);
            }
        }
        else if (node is JsonArray arr)
        {
            for (int i = 0; i < arr.Count; i++)
            {
                var item = arr[i];
                if (item is JsonValue jv && jv.TryGetValue<string>(out var str))
                    arr[i] = CleanLatexToUnicode(str);
                else
                    CleanJsonNodeLatex(item);
            }
        }
    }

    private static string BuildPrompt(AiStudioGenerationInput input, string? continuationInstruction = null)
    {
        var langRule = input.LanguageMode switch
        {
            "hi_only" => "Use pure, natural Hindi (Devanagari script) ONLY in primary fields; leave secondary fields empty string \"\".",
            "en_only" => "Use clear academic English ONLY in primary fields; leave secondary fields empty string \"\".",
            "bilingual_hi_top" => "BILINGUAL (Hindi Top + English Bottom): primary_* fields MUST be in Hindi (Devanagari), secondary_* fields MUST be accurate English translations.",
            "bilingual_en_top" => "BILINGUAL (English Top + Hindi Bottom): primary_* fields MUST be in English, secondary_* fields MUST be accurate Hindi (Devanagari) translations.",
            "hinglish_mix" => "Use natural Hinglish (conversational Hindi + English technical terms in Roman/Devanagari as appropriate) in primary fields; leave secondary fields empty \"\".",
            _ => "BILINGUAL (Hindi Top + English Bottom): primary_* in Hindi, secondary_* in English."
        };

        var diagramRule = input.IncludeDiagrams
            ? "When a question or section benefits from a visual (Cartesian plane, geometry figure, bar/pie chart, circuit, or flowchart), include a clean, valid, self-contained inline SVG string (<svg viewBox=\"0 0 320 200\" xmlns=\"http://www.w3.org/2000/svg\">...</svg>) in svg_diagram with crisp strokes and readable text labels; otherwise set svg_diagram to \"\"."
            : "Set svg_diagram to \"\" for all items.";

        var isNotes = input.DocType is "chapter_notes" or "formula_sheet";
        var schema = isNotes
            ? """
Return STRICT JSON matching:
{
  "cover": {
    "title_primary": "string",
    "title_secondary": "string",
    "subtitle": "string",
    "topics_strip": "string",
    "level": "string",
    "practice_count": "string",
    "approach": "string"
  },
  "toc": ["Section 1 Title", "Section 2 Title"],
  "sections": [
    {
      "heading": "string",
      "body_primary": "string",
      "body_secondary": "string",
      "bullets": ["string"],
      "formula_box": "string",
      "callout": "string",
      "table": { "headers": ["Col 1", "Col 2"], "rows": [["v1", "v2"]] },
      "svg_diagram": "",
      "solved_examples": [
        { "title": "Example 1", "question": "string", "steps": ["step 1", "step 2"], "boxed_answer": "string" }
      ],
      "practice_questions": [
        { "number": 1, "question": "string", "answer": "string" }
      ]
    }
  ]
}
"""
            : """
Return STRICT JSON matching:
{
  "title": "string",
  "subtitle": "string",
  "questions": [
    {
      "number": 1,
      "primary_question": "string",
      "secondary_question": "string",
      "options": [
        { "label": "A", "primary": "string", "secondary": "string" },
        { "label": "B", "primary": "string", "secondary": "string" },
        { "label": "C", "primary": "string", "secondary": "string" },
        { "label": "D", "primary": "string", "secondary": "string" }
      ],
      "correct_option": "A",
      "exam_tag": "e.g. SSC CGL / JEE / Class 10",
      "explanation_primary": "string",
      "explanation_secondary": "string",
      "svg_diagram": ""
    }
  ]
}
""";

        var sourceContext = new StringBuilder();
        sourceContext.AppendLine($"You are an expert Indian EdTech academic author & OCR specialist for TutorSetu India.");
        sourceContext.AppendLine($"Document Type: {input.DocType}");
        if (!string.IsNullOrWhiteSpace(input.Subject)) sourceContext.AppendLine($"Subject: {input.Subject}");
        if (!string.IsNullOrWhiteSpace(input.ClassGrade)) sourceContext.AppendLine($"Class / Exam: {input.ClassGrade}");
        sourceContext.AppendLine($"Target Item Count: {input.RequestedItems} (if OCR from attached photo/PDF, extract all visible questions/content accurately up to {input.RequestedItems} items, preserving exact math/chemistry subscripts & superscripts like C₄, CO₂, ΔH, H₂SO₄, x², √, →, and exam tags).");
        sourceContext.AppendLine($"Language Rule: {langRule}");
        sourceContext.AppendLine("Math Formatting Rule: NEVER output raw LaTeX syntax or dollar delimiters like $\\pi/3$ or $\\sin^{-1}$. Always write clean Unicode math symbols (π, θ, α, β, √, ∫, ∑, ×, ÷, ≤, ≥, ≠, ±, °, ², ³, ⁻¹, ⁰–⁹).");
        sourceContext.AppendLine($"Diagrams Rule: {diagramRule}");
        if (!string.IsNullOrWhiteSpace(continuationInstruction))
        {
            sourceContext.AppendLine();
            sourceContext.AppendLine(continuationInstruction);
        }
        sourceContext.AppendLine();
        sourceContext.AppendLine(schema);
        sourceContext.AppendLine();
        if (!string.IsNullOrWhiteSpace(input.Prompt))
            sourceContext.AppendLine($"Teacher Instructions / Topic:\n{input.Prompt}");
        if (!string.IsNullOrWhiteSpace(input.RawText))
            sourceContext.AppendLine($"Raw Source Text:\n{input.RawText}");

        return sourceContext.ToString();
    }
}
