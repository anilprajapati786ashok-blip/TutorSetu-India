using Microsoft.EntityFrameworkCore;
using TutorSetu.API.Models;

namespace TutorSetu.API.Data;

public class TutorSetuDbContext : DbContext
{
    public TutorSetuDbContext(DbContextOptions<TutorSetuDbContext> options) : base(options) { }

    public DbSet<User> Users => Set<User>();
    public DbSet<OtpVerification> OtpVerifications => Set<OtpVerification>();
    public DbSet<StudentProfile> StudentProfiles => Set<StudentProfile>();
    public DbSet<TeacherProfile> TeacherProfiles => Set<TeacherProfile>();
    public DbSet<TeacherDocument> TeacherDocuments => Set<TeacherDocument>();
    public DbSet<TeacherAvailabilitySlot> TeacherAvailabilitySlots => Set<TeacherAvailabilitySlot>();
    public DbSet<TuitionRequirement> TuitionRequirements => Set<TuitionRequirement>();
    public DbSet<TutorMatch> TutorMatches => Set<TutorMatch>();
    public DbSet<DemoBooking> DemoBookings => Set<DemoBooking>();
    public DbSet<TuitionConnection> TuitionConnections => Set<TuitionConnection>();
    public DbSet<CourseBatch> CourseBatches => Set<CourseBatch>();
    public DbSet<BatchEnrollment> BatchEnrollments => Set<BatchEnrollment>();
    public DbSet<BatchLiveSession> BatchLiveSessions => Set<BatchLiveSession>();
    public DbSet<SessionAttendance> SessionAttendances => Set<SessionAttendance>();
    public DbSet<HomeworkAssignment> HomeworkAssignments => Set<HomeworkAssignment>();
    public DbSet<DoubtTicket> DoubtTickets => Set<DoubtTicket>();
    public DbSet<StudentStreak> StudentStreaks => Set<StudentStreak>();
    public DbSet<PaymentTransaction> PaymentTransactions => Set<PaymentTransaction>();
    public DbSet<TeacherPayout> TeacherPayouts => Set<TeacherPayout>();
    public DbSet<ComplaintDispute> ComplaintsDisputes => Set<ComplaintDispute>();
    public DbSet<AuditLog> AuditLogs => Set<AuditLog>();
    public DbSet<ReviewRating> ReviewsRatings => Set<ReviewRating>();
    public DbSet<Referral> Referrals => Set<Referral>();
    public DbSet<WeeklyMockTest> WeeklyMockTests => Set<WeeklyMockTest>();
    public DbSet<TestQuestion> TestQuestions => Set<TestQuestion>();
    public DbSet<TestAttempt> TestAttempts => Set<TestAttempt>();
    public DbSet<StudyMaterial> StudyMaterials => Set<StudyMaterial>();
    public DbSet<MonthlyProgressReport> MonthlyProgressReports => Set<MonthlyProgressReport>();
    public DbSet<AiStudyPlan> AiStudyPlans => Set<AiStudyPlan>();
    public DbSet<ChatMessage> ChatMessages => Set<ChatMessage>();
    public DbSet<UserBlock> UserBlocks => Set<UserBlock>();
    public DbSet<PromoCode> PromoCodes => Set<PromoCode>();
    public DbSet<ReplacementRequest> ReplacementRequests => Set<ReplacementRequest>();
    public DbSet<TeacherGrowthResource> TeacherGrowthResources => Set<TeacherGrowthResource>();
    public DbSet<PlatformSetting> PlatformSettings => Set<PlatformSetting>();
    public DbSet<CatalogCategory> CatalogCategories => Set<CatalogCategory>();
    public DbSet<StudentPremiumPlan> StudentPremiumPlans => Set<StudentPremiumPlan>();
    public DbSet<BatchSubjectFolder> BatchSubjectFolders => Set<BatchSubjectFolder>();
    public DbSet<BatchPlaylistItem> BatchPlaylistItems => Set<BatchPlaylistItem>();
    public DbSet<StudentSubscription> StudentSubscriptions => Set<StudentSubscription>();
    public DbSet<StarredTeacher> StarredTeachers => Set<StarredTeacher>();
    public DbSet<InAppDownload> InAppDownloads => Set<InAppDownload>();
    public DbSet<ContentComment> ContentComments => Set<ContentComment>();
    public DbSet<ManualPaymentProof> ManualPaymentProofs => Set<ManualPaymentProof>();
    public DbSet<StudentDoubt> StudentDoubts => Set<StudentDoubt>();
    public DbSet<AiStudioSubscription> AiStudioSubscriptions => Set<AiStudioSubscription>();
    public DbSet<AiStudioPlan> AiStudioPlans => Set<AiStudioPlan>();
    public DbSet<AiStudioRequest> AiStudioRequests => Set<AiStudioRequest>();
    public DbSet<AiStudioDocument> AiStudioDocuments => Set<AiStudioDocument>();
    public DbSet<AiStudioUsageLog> AiStudioUsageLogs => Set<AiStudioUsageLog>();
    public DbSet<AdminMessageTemplate> AdminMessageTemplates => Set<AdminMessageTemplate>();
    public DbSet<AppNotification> Notifications => Set<AppNotification>();
    public DbSet<TestSeriesFolder> TestSeriesFolders => Set<TestSeriesFolder>();
    public DbSet<CatalogTaxonomyNode> CatalogTaxonomyNodes => Set<CatalogTaxonomyNode>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);
        modelBuilder.Entity<User>()
            .HasIndex(u => new { u.Email, u.Role })
            .IsUnique();
        modelBuilder.Entity<CourseBatch>().HasQueryFilter(b => !b.IsDeleted);
        modelBuilder.Entity<BatchSubjectFolder>().HasQueryFilter(f => !f.IsDeleted);
        modelBuilder.Entity<BatchPlaylistItem>().HasQueryFilter(i => !i.IsDeleted);
        modelBuilder.Entity<StudyMaterial>().HasQueryFilter(m => !m.IsDeleted);
        modelBuilder.Entity<WeeklyMockTest>().HasQueryFilter(t => !t.IsDeleted);
        modelBuilder.Entity<TestSeriesFolder>().HasQueryFilter(f => !f.IsDeleted);
        modelBuilder.Entity<CatalogTaxonomyNode>().HasQueryFilter(n => !n.IsDeleted);
    }
}
