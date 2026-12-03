# TutorSetu India — Plesk & Production Deployment Guide

## 1. MySQL Database Setup on Plesk
1. Log in to **Plesk** → **Databases** → **Add Database** (e.g., `plesk_tutorsetu_db`).
2. Create a database user and note the username/password.
3. Open **phpMyAdmin** inside Plesk → **Import** → upload `database/01_schema_mysql.sql`, then `database/02_seed_data.sql`.

## 2. .NET 8 Web API Deployment on Plesk
1. On your local machine (with .NET 8 SDK installed):
   ```bash
   cd backend-dotnet
   dotnet restore
   dotnet publish -c Release -o ./publish
   ```
2. Update `appsettings.Production.json` with your Plesk MySQL connection string and a strong 64-character `Jwt:Key`.
3. Upload the `./publish` folder to your Plesk domain/subdomain (e.g., `api.tutorsetuindia.in`) via Plesk File Manager or Git/FTP.
4. Enable **.NET Core** in Plesk (or run `dotnet TutorSetu.API.dll` behind IIS/Nginx reverse proxy) and verify Swagger at `https://api.tutorsetuindia.in/swagger`.

## 3. Admin Web Panel Deployment on Plesk
1. Build the React Admin Panel:
   ```bash
   cd admin-panel-web
   npm install
   npm run build
   ```
2. Upload the generated `dist/` folder to your Admin subdomain (e.g., `admin.tutorsetuindia.in`) `httpdocs/` in Plesk.

## 4. Flutter Student App & Teacher App Builds (Separate APKs/AABs)
Update `baseUrl` in `lib/services/api_service.dart` in both apps to `https://api.tutorsetuindia.in/api`.
- **Student App:**
  ```bash
  cd student-app-flutter
  flutter pub get
  flutter build apk --release
  ```
- **Teacher App:**
  ```bash
  cd teacher-app-flutter
  flutter pub get
  flutter build apk --release
  ```

## 5. How YouTube Unlisted Live Classes Work
1. Teacher starts an **Unlisted** YouTube Live stream (or uploads an Unlisted class video) from their YouTube channel.
2. Teacher pastes the Unlisted YouTube URL into the Teacher App (`Live Batches` tab).
3. The .NET API extracts the 11-character Video ID and stores it in `batch_live_sessions`.
4. Only students enrolled in that `course_batch` see the session and can watch it directly inside the Student App's embedded `youtube_player_flutter` player.
