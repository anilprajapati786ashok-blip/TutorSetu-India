# TutorSetu India — Complete Multi-App Tutoring Platform

**Tagline:** Right Tutor. Better Learning. Brighter Future.  
**Brand Palette:** Deep Navy Blue (`#0A1F5C`) • Saffron Orange (`#FF6B00`) • Clean White (`#FFFFFF`) • Ice Surface (`#F4F7FC`)

## Folder Structure (Separate Apps & Services)
1. `database/` — Plesk-ready MySQL 8.0 / MariaDB schema (`01_schema_mysql.sql`) & sample Indian seed data (`02_seed_data.sql`).
2. `backend-dotnet/` — ASP.NET Core 8 Web API (`TutorSetu.API`) with Pomelo EF Core MySQL, JWT Auth, 30/20/20/10/10/10 Smart Matching Engine, YouTube Unlisted Live Batches API, Payments & Commission API, and Audit-Logged Admin API.
3. `student-app-flutter/` — Separate Flutter app for Students & Parents (Smart Tutor Matching, Verified Profiles, Compare 3–5 Tutors, Free Demo Booking, YouTube Unlisted Live Class Player, Parent Dashboard, Study Streaks, Doubt Tickets, 14-Day Replacement Guarantee).
4. `teacher-app-flutter/` — Separate Flutter app for Teachers (Dashboard, Pause Leads Toggle, Genuine Lead Inbox, Availability & Verification Docs, Course Batch & YouTube Unlisted Live Publisher, Transparent Earnings & Payouts, Pro/Premium Plans, Referral Program).
5. `admin-panel-web/` — Separate React + Vite Admin Operations Console (Overview KPIs, Unmatched Requirements Dashboard, Document Verification Queue, Payouts & Commission Reconciliation, Live Batch Monitor).
6. `DEPLOYMENT_PLESK_GUIDE.md` — Step-by-step Plesk MySQL, .NET 8 API, Admin Web, and Flutter APK/AAB deployment guide.
