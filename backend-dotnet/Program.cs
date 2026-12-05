using System.Collections.Concurrent;
using System.Text;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi.Models;
using TutorSetu.API.Data;
using TutorSetu.API.Services;

var builder = WebApplication.CreateBuilder(args);

// MySQL Database (Plesk-compatible via Pomelo EF Core MySQL)
var connStr = builder.Configuration.GetConnectionString("DefaultConnection")
    ?? throw new InvalidOperationException("DefaultConnection is missing.");

builder.Services.AddDbContext<TutorSetuDbContext>(options =>
    options.UseMySql(connStr, ServerVersion.AutoDetect(connStr), mySqlOpts =>
    {
        mySqlOpts.EnableRetryOnFailure(3);
    }));

// JWT Authentication
var jwtKey = builder.Configuration["Jwt:Key"]!;
builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuer = true,
            ValidateAudience = true,
            ValidateLifetime = true,
            ValidateIssuerSigningKey = true,
            ValidIssuer = builder.Configuration["Jwt:Issuer"],
            ValidAudience = builder.Configuration["Jwt:Audience"],
            IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtKey))
        };
    });

builder.Services.AddAuthorization();
builder.Services.AddScoped<JwtService>();
builder.Services.AddScoped<MatchingService>();
builder.Services.AddHttpClient<BrevoEmailService>();

builder.Services.AddCors(options =>
{
    options.AddPolicy("TutorSetuCors", policy =>
        policy.AllowAnyOrigin().AllowAnyMethod().AllowAnyHeader());
});

builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(c =>
{
    c.CustomSchemaIds(t => t.FullName?.Replace("+", "."));
    c.SwaggerDoc("v1", new OpenApiInfo
    {
        Title = "TutorSetu India API",
        Version = "v1.0",
        Description = "Two-sided Tutoring Marketplace, Smart Matching, YouTube Unlisted Live Batches & Admin API"
    });
    c.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
    {
        Description = "JWT Authorization header using Bearer scheme. Example: 'Bearer {token}'",
        Name = "Authorization",
        In = ParameterLocation.Header,
        Type = SecuritySchemeType.ApiKey,
        Scheme = "Bearer"
    });
    c.AddSecurityRequirement(new OpenApiSecurityRequirement
    {
        {
            new OpenApiSecurityScheme
            {
                Reference = new OpenApiReference { Type = ReferenceType.SecurityScheme, Id = "Bearer" }
            },
            Array.Empty<string>()
        }
    });
});

var app = builder.Build();

try
{
    using var scope = app.Services.CreateScope();
    var db = scope.ServiceProvider.GetRequiredService<TutorSetuDbContext>();
    await db.Database.ExecuteSqlRawAsync(
        "ALTER TABLE weekly_mock_tests ADD COLUMN IF NOT EXISTS test_pdf_url VARCHAR(500) NULL;");
}
catch (Exception ex)
{
    app.Logger.LogWarning(ex, "Startup schema check for weekly_mock_tests.test_pdf_url skipped.");
}

var webRoot = app.Environment.WebRootPath ?? Path.Combine(Directory.GetCurrentDirectory(), "wwwroot");
Directory.CreateDirectory(Path.Combine(webRoot, "uploads"));

app.UseSwagger();
app.UseSwaggerUI();

app.UseStaticFiles();

// Production Security Headers & Auth Rate Limiting
var authRateLimiter = new ConcurrentDictionary<string, (int Count, DateTime WindowStart)>();
app.Use(async (ctx, next) =>
{
    ctx.Response.Headers["X-Content-Type-Options"] = "nosniff";
    ctx.Response.Headers["X-Frame-Options"] = "SAMEORIGIN";
    ctx.Response.Headers["Referrer-Policy"] = "strict-origin-when-cross-origin";
    ctx.Response.Headers["X-XSS-Protection"] = "1; mode=block";

    if (ctx.Request.Path.StartsWithSegments("/api/auth"))
    {
        var ip = ctx.Connection.RemoteIpAddress?.ToString() ?? "unknown";
        var now = DateTime.UtcNow;
        var entry = authRateLimiter.AddOrUpdate(
            ip,
            _ => (1, now),
            (_, existing) => (now - existing.WindowStart).TotalMinutes >= 1 ? (1, now) : (existing.Count + 1, existing.WindowStart)
        );
        if (entry.Count > 25)
        {
            ctx.Response.StatusCode = StatusCodes.Status429TooManyRequests;
            await ctx.Response.WriteAsJsonAsync(new { message = "Too many authentication requests. Please wait 1 minute." });
            return;
        }
    }
    await next();
});

app.UseCors("TutorSetuCors");
app.UseAuthentication();
app.UseAuthorization();
app.MapControllers();

app.Run();
