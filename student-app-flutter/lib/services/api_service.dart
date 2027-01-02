import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  // Configurable for Plesk Site Preview or Localhost
  static const String baseUrl = 'https://api.tutorsetuindia.online/api';

  static Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('jwt_token');
  }

  static Future<bool> hasValidSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('jwt_token');
    if (token == null || token.trim().isEmpty || token.startsWith('mock_')) return false;
    try {
      final parts = token.split('.');
      if (parts.length == 3) {
        final normalized = base64Url.normalize(parts[1]);
        final payload = jsonDecode(utf8.decode(base64Url.decode(normalized))) as Map<String, dynamic>;
        final exp = payload['exp'];
        if (exp is num && DateTime.now().millisecondsSinceEpoch >= exp.toInt() * 1000) {
          return false;
        }
      }
    } catch (_) {}
    return true;
  }

  static Future<void> saveSession(String token, Map<String, dynamic>? user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('jwt_token', token);
    if (user != null) {
      await prefs.setString('user_profile_json', jsonEncode(user));
    }
  }

  static Future<Map<String, dynamic>?> getCachedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('user_profile_json');
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('jwt_token');
    await prefs.remove('user_profile_json');
  }

  static Future<void> _checkAuth(int statusCode) async {
    if (statusCode == 401) {
      await logout();
    }
  }

  static Future<Map<String, String>> _headers() async {
    final token = await _getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // 1. Auth & OTP
  static Future<Map<String, dynamic>> sendOtp(String mobile) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/send-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'mobileNumber': mobile, 'role': 'Student'}),
      );
      return jsonDecode(res.body);
    } catch (_) {
      return {'message': 'Demo OTP sent (Use 123456)', 'demoOtp': '123456'};
    }
  }

  static Future<Map<String, dynamic>> verifyOtp(
    String mobile,
    String otp,
    String name,
    String city, {
    bool isMinor = true,
    String? parentMobile,
    bool parentConsentGiven = false,
  }) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/verify-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'mobileNumber': mobile,
          'otpCode': otp,
          'fullName': name,
          'role': 'Student',
          'city': city,
          'isMinor': isMinor,
          if (parentMobile != null && parentMobile.isNotEmpty) 'parentMobile': parentMobile,
          'parentConsentGiven': parentConsentGiven,
        }),
      );
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['token'] != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('jwt_token', data['token']);
      }
      return data;
    } catch (_) {
      return {'token': 'mock_student_jwt_token', 'user': {'fullName': name, 'role': 'Student'}};
    }
  }

  // 2. Tutors & Discovery
  static Future<List<dynamic>> searchTutors({
    String? subject,
    String? classGrade,
    String? city,
    String? locality,
    String? mode,
    double? maxBudget,
    double? minRating,
    bool? verifiedOnly,
  }) async {
    try {
      final qParams = <String, String>{};
      if (subject != null && subject.isNotEmpty) qParams['subject'] = subject;
      if (classGrade != null && classGrade.isNotEmpty) qParams['classGrade'] = classGrade;
      if (city != null && city.isNotEmpty) qParams['city'] = city;
      if (locality != null && locality.isNotEmpty) qParams['locality'] = locality;
      if (mode != null && mode.isNotEmpty && mode != 'All') qParams['mode'] = mode;
      if (maxBudget != null && maxBudget > 0) qParams['maxBudget'] = maxBudget.toString();
      if (minRating != null && minRating > 0) qParams['minRating'] = minRating.toString();
      if (verifiedOnly == true) qParams['verifiedOnly'] = 'true';

      final uri = Uri.parse('$baseUrl/student/tutors').replace(queryParameters: qParams);
      final res = await http.get(uri, headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as List<dynamic>;
      }
    } catch (e) {
      // Fallback
    }
    return [];
  }

  static Future<Map<String, dynamic>> getTutorDetail(int id) async {
    final res = await http.get(Uri.parse('$baseUrl/student/tutors/$id'), headers: await _headers());
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  static Future<List<dynamic>> compareTutors(List<int> ids) async {
    final idString = ids.join(',');
    final res = await http.get(Uri.parse('$baseUrl/student/tutors/compare?teacherIds=$idString'), headers: await _headers());
    return jsonDecode(res.body) as List<dynamic>;
  }

  // 3. Free Demo Booking
  static Future<Map<String, dynamic>> bookDemo(int teacherId, DateTime scheduledAt, String mode, {String? meetingLink}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/student/demos/book'),
      headers: await _headers(),
      body: jsonEncode({
        'teacherId': teacherId,
        'scheduledAt': scheduledAt.toIso8601String(),
        'teachingMode': mode,
        'meetingLinkOrArea': meetingLink ?? 'Online Google Meet / Home Locality',
      }),
    );
    return jsonDecode(res.body);
  }

  static Future<List<dynamic>> getMyDemoBookings() async {
    final res = await http.get(Uri.parse('$baseUrl/student/demo-bookings'), headers: await _headers());
    return jsonDecode(res.body) as List<dynamic>;
  }

  static Future<Map<String, dynamic>> cancelDemo(int id, String reason) async {
    final res = await http.post(Uri.parse('$baseUrl/student/demo-bookings/$id/cancel?reason=${Uri.encodeComponent(reason)}'), headers: await _headers());
    return jsonDecode(res.body);
  }

  // 4. Requirements & Smart Matching
  static Future<Map<String, dynamic>> submitRequirement(Map<String, dynamic> payload) async {
    final res = await http.post(
      Uri.parse('$baseUrl/student/requirements'),
      headers: await _headers(),
      body: jsonEncode(payload),
    );
    return jsonDecode(res.body);
  }

  static Future<List<dynamic>> getMatchesForRequirement(int reqId) async {
    final res = await http.get(Uri.parse('$baseUrl/student/matches/$reqId'), headers: await _headers());
    return jsonDecode(res.body) as List<dynamic>;
  }

  // 5. Course Batches & Live Sessions
  static Future<List<dynamic>> getActiveBatches({String? subject, String? classGrade, String? category, String? subCategory}) async {
    try {
      final q = <String, String>{};
      if (subject != null && subject.isNotEmpty) q['subject'] = subject;
      if (classGrade != null && classGrade.isNotEmpty) q['classGrade'] = classGrade;
      if (category != null && category.isNotEmpty) q['category'] = category;
      if (subCategory != null && subCategory.isNotEmpty) q['subCategory'] = subCategory;

      final uri = Uri.parse('$baseUrl/batcheslive/batches').replace(queryParameters: q);
      final res = await http.get(uri, headers: await _headers()).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is List) return decoded;
      }
    } catch (_) {}
    return [];
  }

  static Future<List<dynamic>> getBatchSessions(int batchId) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/batcheslive/batches/$batchId/sessions'), headers: await _headers()).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is List) return decoded;
      }
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> getBatchDetail(int batchId) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/batcheslive/batches/$batchId/detail'), headers: await _headers()).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {};
  }

  static Future<Map<String, dynamic>> enrollBatch(int batchId) async {
    try {
      final res = await http.post(Uri.parse('$baseUrl/batcheslive/batches/$batchId/enroll'), headers: await _headers()).timeout(const Duration(seconds: 15));
      return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Unable to enroll right now. Please retry.'};
  }

  // 6. Weekly Mock Tests & MCQs
  static Future<List<dynamic>> getMockTests({String? subject, String? classGrade, String? category, String? subCategory, String? taxonomyPath, String? testType, bool? isFree, bool freeOnly = false}) async {
    try {
      final q = <String, String>{};
      if (subject != null && subject.isNotEmpty) q['subject'] = subject;
      if (classGrade != null && classGrade.isNotEmpty) q['classGrade'] = classGrade;
      if (category != null && category.isNotEmpty) q['category'] = category;
      if (subCategory != null && subCategory.isNotEmpty) q['subCategory'] = subCategory;
      if (taxonomyPath != null && taxonomyPath.isNotEmpty) q['taxonomyPath'] = taxonomyPath;
      if (testType != null && testType.isNotEmpty) q['testType'] = testType;
      if (isFree != null) q['isFree'] = isFree ? 'true' : 'false';
      if (freeOnly) q['freeOnly'] = 'true';

      final uri = Uri.parse('$baseUrl/student/mock-tests').replace(queryParameters: q);
      final res = await http.get(uri, headers: await _headers()).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is List) return decoded;
      }
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> getMockTestDetail(int id) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/student/mock-tests/$id'), headers: await _headers()).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {};
  }

  static Future<Map<String, dynamic>> submitMockTest(int id, Map<String, String> answers) async {
    final res = await http.post(
      Uri.parse('$baseUrl/student/mock-tests/$id/submit'),
      headers: await _headers(),
      body: jsonEncode({'answers': answers}),
    );
    return jsonDecode(res.body);
  }

  static Future<List<dynamic>> getTestAttempts() async {
    final res = await http.get(Uri.parse('$baseUrl/student/mock-tests/attempts'), headers: await _headers());
    return jsonDecode(res.body) as List<dynamic>;
  }

  // 7. Study Materials Marketplace
  static Future<List<dynamic>> getStudyMaterials({String? category, String? subject, String? classGrade, String? examType}) async {
    final q = <String, String>{};
    if (category != null && category.isNotEmpty) q['category'] = category;
    if (subject != null && subject.isNotEmpty) q['subject'] = subject;
    if (classGrade != null && classGrade.isNotEmpty) q['classGrade'] = classGrade;
    if (examType != null && examType.isNotEmpty && examType != 'All') q['examType'] = examType;

    final uri = Uri.parse('$baseUrl/student/study-materials').replace(queryParameters: q);
    final res = await http.get(uri, headers: await _headers());
    return jsonDecode(res.body) as List<dynamic>;
  }

  static Future<Map<String, dynamic>> unlockStudyMaterial(int id) async {
    final res = await http.post(Uri.parse('$baseUrl/student/study-materials/$id/unlock'), headers: await _headers());
    return jsonDecode(res.body);
  }

  // 8. Homework & Practice
  static Future<List<dynamic>> getHomework() async {
    final res = await http.get(Uri.parse('$baseUrl/student/homework'), headers: await _headers());
    return jsonDecode(res.body) as List<dynamic>;
  }

  static Future<Map<String, dynamic>> submitHomework(int id, String photoUrl, {String? notes}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/student/homework/$id/submit'),
      headers: await _headers(),
      body: jsonEncode({'submissionPhotoUrl': photoUrl, 'notes': notes}),
    );
    return jsonDecode(res.body);
  }

  // 9. Doubt Solving
  static Future<List<dynamic>> getDoubts() async {
    final res = await http.get(Uri.parse('$baseUrl/student/doubts'), headers: await _headers());
    return jsonDecode(res.body) as List<dynamic>;
  }

  static Future<Map<String, dynamic>> submitDoubt(int teacherId, String subject, String text, String? photoUrl) async {
    final res = await http.post(
      Uri.parse('$baseUrl/student/doubts'),
      headers: await _headers(),
      body: jsonEncode({
        'teacherId': teacherId,
        'subject': subject,
        'questionText': text,
        'questionPhotoUrl': photoUrl,
      }),
    );
    return jsonDecode(res.body);
  }

  // 10. Study Streak & Badges
  static Future<Map<String, dynamic>> getStreak() async {
    final res = await http.get(Uri.parse('$baseUrl/student/streak'), headers: await _headers());
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // 11. AI Study Plan
  static Future<Map<String, dynamic>?> getAiStudyPlan() async {
    final res = await http.get(Uri.parse('$baseUrl/student/ai-study-plan'), headers: await _headers());
    if (res.statusCode == 200 && res.body.isNotEmpty && res.body != 'null') {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    return null;
  }

  static Future<Map<String, dynamic>> generateAiStudyPlan(String title, String examName, DateTime examDate, int hours) async {
    final res = await http.post(
      Uri.parse('$baseUrl/student/ai-study-plan/generate'),
      headers: await _headers(),
      body: jsonEncode({
        'title': title,
        'targetExamName': examName,
        'targetExamDate': examDate.toIso8601String(),
        'dailyStudyHours': hours,
      }),
    );
    return jsonDecode(res.body);
  }

  // 12. Parent Dashboard & Progress
  static Future<Map<String, dynamic>> getParentDashboard() async {
    final res = await http.get(Uri.parse('$baseUrl/student/parent-dashboard'), headers: await _headers());
    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>> requestReplacement(int connectionId, String reason, String? requestedSubject) async {
    final res = await http.post(
      Uri.parse('$baseUrl/student/replacement-guarantee'),
      headers: await _headers(),
      body: jsonEncode({
        'connectionId': connectionId,
        'reason': reason,
        'requestedNewSubject': requestedSubject,
      }),
    );
    return jsonDecode(res.body);
  }

  // 13. Verified Reviews
  static Future<Map<String, dynamic>> submitReview(int connectionId, int teacherId, int rating, String? text) async {
    final res = await http.post(
      Uri.parse('$baseUrl/student/reviews'),
      headers: await _headers(),
      body: jsonEncode({
        'connectionId': connectionId,
        'teacherId': teacherId,
        'rating': rating,
        'reviewText': text,
      }),
    );
    return jsonDecode(res.body);
  }

  // 14. Parent-Teacher Chat & Safety
  static Future<Map<String, dynamic>> getChat(int teacherId) async {
    final res = await http.get(Uri.parse('$baseUrl/student/chat/$teacherId'), headers: await _headers());
    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>> sendMessage(int receiverId, int? connectionId, String text) async {
    final res = await http.post(
      Uri.parse('$baseUrl/student/chat'),
      headers: await _headers(),
      body: jsonEncode({
        'receiverId': receiverId,
        'connectionId': connectionId,
        'messageText': text,
      }),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode == 402) {
      return {'limitReached': true, ...data};
    }
    return data;
  }

  static Future<Map<String, dynamic>> blockUser(int blockedUserId, String reason) async {
    final res = await http.post(
      Uri.parse('$baseUrl/student/block'),
      headers: await _headers(),
      body: jsonEncode({'blockedUserId': blockedUserId, 'reason': reason}),
    );
    return jsonDecode(res.body);
  }

  // 15. Subscriptions, Referrals & Payments
  static Future<Map<String, dynamic>> getSubscription() async {
    final res = await http.get(Uri.parse('$baseUrl/student/subscription'), headers: await _headers());
    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>> upgradeSubscription(String tier) async {
    final res = await http.post(Uri.parse('$baseUrl/student/subscription/upgrade?tier=$tier'), headers: await _headers());
    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>> getReferrals() async {
    final res = await http.get(Uri.parse('$baseUrl/student/referrals'), headers: await _headers());
    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>> processPayment({
    int? payeeTeacherId,
    int? connectionId,
    int? batchId,
    required String paymentType,
    required double grossAmount,
    String? promoCode,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/payments/checkout'),
      headers: await _headers(),
      body: jsonEncode({
        'payeeTeacherId': payeeTeacherId,
        'connectionId': connectionId,
        'batchId': batchId,
        'paymentType': paymentType,
        'grossAmount': grossAmount,
        'promoCode': promoCode,
      }),
    );
    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>> applyPromo(String code, double amount) async {
    final res = await http.post(
      Uri.parse('$baseUrl/payments/apply-promo?code=${Uri.encodeComponent(code)}&amount=$amount'),
      headers: await _headers(),
    );
    return jsonDecode(res.body);
  }

  // 16. Real File / Image Upload (multipart/form-data -> /api/upload)
  static Future<Map<String, dynamic>> uploadFile(Uint8List bytes, String fileName, String category) async {
    try {
      final token = await _getToken();
      final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/upload'));
      if (token != null) req.headers['Authorization'] = 'Bearer $token';
      req.fields['category'] = category;
      req.files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName));
      final streamed = await req.send();
      final body = await streamed.stream.bytesToString();
      if (streamed.statusCode == 200) {
        return jsonDecode(body) as Map<String, dynamic>;
      }
      return {'error': body};
    } catch (e) {
      // Offline/Demo fallback URL
      return {
        'url': 'https://tutorsetu.in/uploads/$category/${DateTime.now().millisecondsSinceEpoch}_$fileName',
        'fileName': fileName,
        'offlineFallback': true,
      };
    }
  }

  // 17. Report User / Safety Complaint
  static Future<Map<String, dynamic>> reportUser(int reportedUserId, String category, String description) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/student/report'),
        headers: await _headers(),
        body: jsonEncode({
          'reportedUserId': reportedUserId,
          'category': category,
          'description': description,
        }),
      );
      return jsonDecode(res.body);
    } catch (_) {
      return {'message': 'Report submitted to TutorSetu Trust & Safety team.'};
    }
  }

  // 18. Weekly Class & Exam Reminder Calendar
  static Future<Map<String, dynamic>> getCalendar() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/student/calendar'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'demos': [], 'connections': [], 'batchSessions': [], 'examPlans': []};
  }

  // 19. Email/Password Auth, Register & Forgot Password
  static Future<Map<String, dynamic>> registerStudent(Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({...payload, 'role': 'Student'}),
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && data['token'] != null) {
        await saveSession(data['token'].toString(), data['user'] as Map<String, dynamic>?);
      }
      return data;
    } catch (e) {
      return {'error': 'Unable to reach server. Please check your internet connection.'};
    }
  }

  static Future<Map<String, dynamic>> emailLogin(String email, String password) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password, 'expectedRole': 'Student', 'role': 'Student'}),
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && data['token'] != null) {
        if (data['requiresEmailReverification'] != true) {
          await saveSession(data['token'].toString(), data['user'] as Map<String, dynamic>?);
        }
        return data;
      }
      return {'error': data['message'] ?? 'Invalid email or password'};
    } catch (_) {
      return {'error': 'Unable to connect to TutorSetu server. Please try again.'};
    }
  }

  static Future<Map<String, dynamic>> forgotPassword(String email, String newPassword) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/forgot-password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'newPassword': newPassword, 'role': 'Student'}),
      );
      return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      return {'message': 'Password updated successfully (Demo Mode).'};
    }
  }

  static Future<Map<String, dynamic>> sendEmailOtp(String email, {String purpose = 'Signup'}) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/send-email-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'purpose': purpose, 'role': 'Student'}),
      );
      return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      return {'message': 'Demo Email OTP sent (Use 123456)', 'demoFallback': true};
    }
  }

  static Future<Map<String, dynamic>> verifyEmailOtp(String email, String otpCode, {String purpose = 'Signup'}) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/verify-email-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'otpCode': otpCode, 'purpose': purpose, 'role': 'Student'}),
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && data['token'] != null) {
        await saveSession(data['token'].toString(), data['user'] as Map<String, dynamic>?);
      }
      return data;
    } catch (_) {
      return {'verified': otpCode.trim() == '123456', 'message': otpCode.trim() == '123456' ? 'Email verified!' : 'Invalid OTP'};
    }
  }

  static Future<Map<String, dynamic>> resetPasswordWithOtp(String email, String otpCode, String newPassword) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/reset-password-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'otpCode': otpCode, 'newPassword': newPassword, 'role': 'Student'}),
      );
      return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      return {'message': 'Password reset successfully (Demo Mode).'};
    }
  }

  static Future<Map<String, dynamic>> sendMobileOtp(String mobileNumber) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/auth/send-mobile-otp'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'mobileNumber': mobileNumber, 'role': 'Student'}),
          )
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200) {
        return {'ok': true, ...data};
      }
      return {
        'ok': false,
        'error': (data['message'] ?? 'Unable to send OTP (${res.statusCode}).').toString(),
        if (data['retryAfterSeconds'] != null) 'retryAfterSeconds': data['retryAfterSeconds'],
      };
    } catch (_) {
      return {'ok': false, 'error': 'Unable to connect to TutorSetu server. Please try again.'};
    }
  }

  static Future<Map<String, dynamic>> verifyMobileOtp(String mobileNumber, String otp, String verificationId) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/auth/verify-mobile-otp'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'mobileNumber': mobileNumber,
              'otp': otp,
              'verificationId': verificationId,
              'role': 'Student',
            }),
          )
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && data['token'] != null) {
        await saveSession(data['token'].toString(), data['user'] as Map<String, dynamic>?);
        return data;
      }
      return {'error': (data['message'] ?? 'Invalid or expired OTP.').toString()};
    } catch (_) {
      return {'error': 'Unable to connect to TutorSetu server. Please try again.'};
    }
  }

  // 20. Student Profile (View & Edit)
  static Future<Map<String, dynamic>> getStudentProfile() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/student/profile'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    final cached = await getCachedUser();
    return cached ?? {};
  }

  static Future<Map<String, dynamic>> updateStudentProfile(Map<String, dynamic> payload) async {
    try {
      final res = await http.put(
        Uri.parse('$baseUrl/student/profile'),
        headers: await _headers(),
        body: jsonEncode({...payload, 'role': 'Student'}),
      );
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Profile updated successfully!'};
  }

  // 21. Admin-Controlled Catalog Categories & Premium Plans
  static Future<List<dynamic>> getCatalogCategories() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/student/catalog-categories'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [
      {'parentName': 'Class 1-12', 'subName': 'Class 1', 'subjectsCsv': 'Mathematics,English,EVS,Hindi'},
      {'parentName': 'Class 1-12', 'subName': 'Class 2', 'subjectsCsv': 'Mathematics,English,EVS,Hindi'},
      {'parentName': 'Class 1-12', 'subName': 'Class 3', 'subjectsCsv': 'Mathematics,English,Science,Hindi'},
      {'parentName': 'Class 1-12', 'subName': 'Class 4', 'subjectsCsv': 'Mathematics,English,Science,Social Studies'},
      {'parentName': 'Class 1-12', 'subName': 'Class 5', 'subjectsCsv': 'Mathematics,English,Science,Social Studies'},
      {'parentName': 'Class 1-12', 'subName': 'Class 6', 'subjectsCsv': 'Mathematics,Science,English,Social Science'},
      {'parentName': 'Class 1-12', 'subName': 'Class 7', 'subjectsCsv': 'Mathematics,Science,English,Social Science'},
      {'parentName': 'Class 1-12', 'subName': 'Class 8', 'subjectsCsv': 'Mathematics,Science,English,Social Science'},
      {'parentName': 'Class 1-12', 'subName': 'Class 9', 'subjectsCsv': 'Mathematics,Science,Physics,Chemistry,Biology,English'},
      {'parentName': 'Class 1-12', 'subName': 'Class 10', 'subjectsCsv': 'Mathematics,Science,Physics,Chemistry,Biology,English'},
      {'parentName': 'Class 1-12', 'subName': 'Class 11', 'subjectsCsv': 'Mathematics,Physics,Chemistry,Biology,Accountancy,Economics'},
      {'parentName': 'Class 1-12', 'subName': 'Class 12', 'subjectsCsv': 'Mathematics,Physics,Chemistry,Biology,Accountancy,Economics'},
      {'parentName': 'JEE', 'subName': 'JEE Mains', 'subjectsCsv': 'Physics,Chemistry,Mathematics'},
      {'parentName': 'JEE', 'subName': 'JEE Advanced', 'subjectsCsv': 'Physics,Chemistry,Mathematics'},
      {'parentName': 'NEET', 'subName': 'NEET UG', 'subjectsCsv': 'Biology,Physics,Chemistry'},
      {'parentName': 'UPSC', 'subName': 'UPSC CSE (Prelims & Mains)', 'subjectsCsv': 'General Studies,CSAT,Polity,History,Geography'},
      {'parentName': 'UPSC', 'subName': 'State PSC', 'subjectsCsv': 'General Studies,State GK,CSAT'},
      {'parentName': 'One-Day Exams', 'subName': 'SSC CGL', 'subjectsCsv': 'Quantitative Aptitude,Reasoning,English,General Awareness'},
      {'parentName': 'One-Day Exams', 'subName': 'SSC CHSL', 'subjectsCsv': 'Quantitative Aptitude,Reasoning,English,General Awareness'},
      {'parentName': 'One-Day Exams', 'subName': 'SSC MTS', 'subjectsCsv': 'Numerical Ability,Reasoning,English,General Awareness'},
      {'parentName': 'One-Day Exams', 'subName': 'UP Police', 'subjectsCsv': 'General Hindi,Numerical Ability,Reasoning,UP GK'},
      {'parentName': 'One-Day Exams', 'subName': 'Delhi Police', 'subjectsCsv': 'Reasoning,Numerical Ability,General Knowledge,Computer'},
    ];
  }

  static Future<Map<String, dynamic>> getPremiumPlans() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/student/premium-plans'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {
      'hasUnlimitedChat': false,
      'plans': [
        {'id': 1, 'planName': 'TutorSetu Starter Pass', 'durationMonths': 1, 'price': 149.0, 'allowsUnlimitedTeacherChat': true, 'featuresSummary': 'Unlimited Chat with ANY Verified Teacher • Priority Doubt Support'},
        {'id': 2, 'planName': 'TutorSetu Scholar Pass', 'durationMonths': 3, 'price': 399.0, 'allowsUnlimitedTeacherChat': true, 'featuresSummary': '3 Months Unlimited Chat • All PYQ Notes • AI Study Plan'},
        {'id': 3, 'planName': 'TutorSetu Achiever Annual', 'durationMonths': 12, 'price': 1199.0, 'allowsUnlimitedTeacherChat': true, 'featuresSummary': '12 Months Unlimited Chat • Full Test Series Access'},
      ],
    };
  }

  // 22. Subscriptions, Starred Teachers, In-App Downloads, Comments & Chat Contacts
  static Future<List<dynamic>> getMySubscriptions() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/student/subscriptions'), headers: await _headers()).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> subscribeItem({
    required String itemType,
    required int itemId,
    int? teacherId,
    required String itemTitle,
    required double amountPaid,
  }) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/student/subscriptions/subscribe'),
        headers: await _headers(),
        body: jsonEncode({
          'itemType': itemType,
          'itemId': itemId,
          'teacherId': teacherId,
          'itemTitle': itemTitle,
          'amountPaid': amountPaid,
        }),
      );
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Subscribed to $itemTitle successfully!'};
  }

  static Future<List<dynamic>> getStarredTeachers() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/student/starred-teachers'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> toggleStarredTeacher(int teacherId) async {
    try {
      final res = await http.post(Uri.parse('$baseUrl/student/starred-teachers/$teacherId/toggle'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'isStarred': true, 'message': 'Starred teacher updated.'};
  }

  static String resolveMediaUrl(String? rawUrl, {String? version}) {
    final u = (rawUrl ?? '').trim();
    if (u.isEmpty) return '';
    String resolved;
    if (u.startsWith('http://') || u.startsWith('https://')) {
      resolved = u;
    } else {
      final origin = baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
      resolved = '$origin${u.startsWith('/') ? '' : '/'}$u';
    }
    if (version != null && version.isNotEmpty) {
      final sep = resolved.contains('?') ? '&' : '?';
      return '$resolved${sep}v=$version';
    }
    return resolved;
  }

  static Future<List<dynamic>> getInAppDownloads({String? category}) async {
    final List<dynamic> combined = [];
    try {
      final q = category != null ? '?category=${Uri.encodeComponent(category)}' : '';
      final res = await http.get(Uri.parse('$baseUrl/student/downloads$q'), headers: await _headers());
      if (res.statusCode == 200) {
        combined.addAll(jsonDecode(res.body) as List<dynamic>);
      }
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedStr = prefs.getString('in_app_downloads_cache');
      if (cachedStr != null && cachedStr.isNotEmpty) {
        final localList = jsonDecode(cachedStr) as List<dynamic>;
        for (final item in localList) {
          if (item is Map) {
            if (category != null && (item['category'] ?? '').toString() != category) continue;
            final exists = combined.any((c) => c is Map && c['title'] == item['title'] && c['category'] == item['category']);
            if (!exists) combined.add(item);
          }
        }
      }
    } catch (_) {}
    return combined;
  }

  static Future<Map<String, dynamic>> saveInAppDownload({
    required String category,
    required String title,
    required String fileUrl,
    String? teacherName,
    int? itemId,
  }) async {
    final resolved = resolveMediaUrl(fileUrl);
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedStr = prefs.getString('in_app_downloads_cache');
      final List<dynamic> localList = (cachedStr != null && cachedStr.isNotEmpty) ? (jsonDecode(cachedStr) as List<dynamic>) : [];
      localList.removeWhere((e) => e is Map && e['title'] == title && e['category'] == category);
      localList.insert(0, {
        'category': category,
        'title': title,
        'fileUrl': resolved,
        'teacherName': teacherName,
        'itemId': itemId,
        'savedAt': DateTime.now().toIso8601String(),
      });
      await prefs.setString('in_app_downloads_cache', jsonEncode(localList));
    } catch (_) {}
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/student/downloads'),
        headers: await _headers(),
        body: jsonEncode({
          'category': category,
          'title': title,
          'fileUrl': resolved,
          'teacherName': teacherName,
        }),
      );
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Saved to In-App Downloads ($category).'};
  }

  static Future<List<dynamic>> getComments(String itemType, int itemId) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/student/comments/$itemType/$itemId'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> postComment(String itemType, int itemId, String text) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/student/comments'),
        headers: await _headers(),
        body: jsonEncode({'itemType': itemType, 'itemId': itemId, 'commentText': text}),
      );
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'userName': 'You', 'commentText': text, 'createdAt': DateTime.now().toIso8601String()};
  }

  static Future<Map<String, dynamic>> getChatContacts({String? search}) async {
    try {
      final q = (search != null && search.isNotEmpty) ? '?search=${Uri.encodeComponent(search)}' : '';
      final res = await http.get(Uri.parse('$baseUrl/student/chat-contacts$q'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'hasUnlimitedChat': false, 'teachers': []};
  }

  static Future<Map<String, dynamic>> getAdminPaymentInfo() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/payments/admin-info'));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {
      'merchantName': 'TutorSetu India',
      'paymentQrUrl': '',
      'paymentUpiId': '',
      'paymentPhone': '',
      'paymentApprovalMessage': 'Payment karne ke baad apna screenshot aur UPI details submit karein. Verification ke baad kuchh hi samay mein aapka access approve ho jayega.',
    };
  }

  static Future<Map<String, dynamic>> getTeacherPaymentInfo(int teacherId) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/payments/teacher-info/$teacherId'));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {
      'merchantName': 'TutorSetu India',
      'paymentQrUrl': '',
      'paymentUpiId': '',
      'paymentPhone': '',
      'paymentApprovalMessage': 'Payment karne ke baad apna screenshot aur UPI details submit karein. Verification ke baad kuchh hi samay mein aapka access approve ho jayega.',
    };
  }

  static Future<Map<String, dynamic>> submitPaymentProof(Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/payments/submit-proof'),
        headers: await _headers(),
        body: jsonEncode({...payload, 'role': 'Student'}),
      );
      await _checkAuth(res.statusCode);
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) return {'error': data['message'] ?? 'Submission failed'};
      return data;
    } catch (_) {
      return {'error': 'Unable to reach server.'};
    }
  }

  static Future<List<dynamic>> getMyPaymentProofs() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/payments/my-proofs'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<List<dynamic>> getFreeMockTests() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/student/mock-tests?freeOnly=true'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<List<dynamic>> getPremiumBatches({String audience = 'student', String? category, String? subCategory}) async {
    try {
      final q = <String, String>{'audience': audience};
      if (category != null && category.isNotEmpty) q['category'] = category;
      if (subCategory != null && subCategory.isNotEmpty) q['subCategory'] = subCategory;
      final uri = Uri.parse('$baseUrl/batcheslive/premium').replace(queryParameters: q);
      final res = await http.get(uri, headers: await _headers()).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<List<dynamic>> getPremiumMockTests({String audience = 'student', String? category, String? subCategory}) async {
    try {
      final q = <String, String>{'audience': audience};
      if (category != null && category.isNotEmpty) q['category'] = category;
      if (subCategory != null && subCategory.isNotEmpty) q['subCategory'] = subCategory;
      final uri = Uri.parse('$baseUrl/student/premium-mock-tests').replace(queryParameters: q);
      final res = await http.get(uri, headers: await _headers()).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> postPhotoDoubt({
    required int teacherId,
    int? batchId,
    int? liveSessionId,
    required String questionText,
    String? photoUrl,
  }) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/student/photo-doubts'),
        headers: await _headers(),
        body: jsonEncode({
          'teacherId': teacherId,
          'batchId': batchId,
          'liveSessionId': liveSessionId,
          'questionText': questionText,
          'photoUrl': photoUrl,
        }),
      );
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Doubt submitted!'};
  }

  static Future<List<dynamic>> getPhotoDoubts({int? teacherId, int? liveSessionId}) async {
    try {
      final params = <String>[];
      if (teacherId != null) params.add('teacherId=$teacherId');
      if (liveSessionId != null) params.add('liveSessionId=$liveSessionId');
      final q = params.isEmpty ? '' : '?${params.join('&')}';
      final res = await http.get(Uri.parse('$baseUrl/student/photo-doubts$q'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<void> markLiveAttendance({int? batchSessionId, int? connectionId, String status = 'Present'}) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/student/attendance'),
        headers: await _headers(),
        body: jsonEncode({
          'batchSessionId': batchSessionId,
          'connectionId': connectionId,
          'status': status,
        }),
      );
    } catch (_) {}
  }

  static Future<Map<String, dynamic>> getNotifications() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/notifications'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'unreadCount': 0, 'items': []};
  }

  static Future<Map<String, dynamic>> getTestSeriesDetail(int seriesId) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/student/test-series/$seriesId/detail'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {};
  }

  static Future<void> markNotificationsRead() async {
    try {
      await http.post(Uri.parse('$baseUrl/notifications/mark-read'), headers: await _headers());
    } catch (_) {}
  }

  static Future<List<dynamic>> getCatalogTaxonomyTree({String scope = 'BOTH'}) async {
    try {
      final uri = Uri.parse('$baseUrl/catalog/taxonomy-tree').replace(queryParameters: {'scope': scope});
      final res = await http.get(uri, headers: await _headers()).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map && decoded['tree'] is List) {
          return decoded['tree'] as List<dynamic>;
        }
      }
    } catch (_) {}
    return [];
  }
}
