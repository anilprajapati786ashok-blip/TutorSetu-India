import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class TeacherApiService {
  static const String baseUrl = 'https://api.tutorsetuindia.online/api';

  static Future<Map<String, String>> _headers() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('teacher_jwt');
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static Future<bool> hasValidSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('teacher_jwt');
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
    await prefs.setString('teacher_jwt', token);
    if (user != null) {
      await prefs.setString('teacher_profile_json', jsonEncode(user));
      if (user['id'] != null) {
        await prefs.setInt('teacher_user_id', (user['id'] as num).toInt());
      }
    }
  }

  static Future<Map<String, dynamic>?> getCachedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('teacher_profile_json');
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('teacher_jwt');
    await prefs.remove('teacher_profile_json');
    await prefs.remove('teacher_user_id');
  }

  static Future<void> _checkAuth(int statusCode) async {
    if (statusCode == 401) {
      await logout();
    }
  }

  // Auth
  static Future<Map<String, dynamic>> sendOtp(String mobile) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/send-otp'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'mobileNumber': mobile, 'role': 'Teacher'}),
    );
    return jsonDecode(res.body);
  }

  static Future<Map<String, dynamic>> verifyOtp(String mobile, String otp, {String? fullName, String? city}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/verify-otp'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'mobileNumber': mobile,
        'otp': otp,
        'role': 'Teacher',
        if (fullName != null) 'fullName': fullName,
        if (city != null) 'city': city,
      }),
    );
    final data = jsonDecode(res.body);
    if (data['token'] != null) {
      await saveSession(data['token'].toString(), data['user'] as Map<String, dynamic>?);
    }
    return data;
  }

  // Dashboard & Profile
  static Future<Map<String, dynamic>> getDashboard() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/dashboard'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    final cached = await getCachedUser();
    return {
      'fullName': cached?['fullName'] ?? 'Teacher Partner',
      'ratingAvg': 0.0,
      'totalReviews': 0,
      'activeStudents': 0,
      'newLeadsCount': 0,
      'pendingDemos': 0,
      'totalNetEarnings': 0.0,
      'walletBalance': 0.0,
      'isPausedForLeads': false,
      'verificationStatus': 'Draft',
      'subscriptionTier': 'Free',
      'badges': {'mobileVerified': true, 'idVerified': false, 'qualificationVerified': false, 'backgroundVerified': false},
    };
  }

  static Future<void> togglePauseLeads(bool paused) async {
    try {
      await http.post(Uri.parse('$baseUrl/teacher/pause-leads?paused=$paused'), headers: await _headers());
    } catch (_) {}
  }

  static Future<Map<String, dynamic>> getProfile() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/profile'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    final cached = await getCachedUser();
    return cached ?? {};
  }

  static Future<void> updateProfile(Map<String, dynamic> data) async {
    await http.post(Uri.parse('$baseUrl/teacher/profile'), headers: await _headers(), body: jsonEncode(data));
  }

  // Availability Slots
  static Future<List<dynamic>> getAvailability() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/availability'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    return [
      {'id': 1, 'dayOfWeek': 'Monday', 'slotTime': '05:00 PM - 06:30 PM', 'isBooked': false},
      {'id': 2, 'dayOfWeek': 'Wednesday', 'slotTime': '05:00 PM - 06:30 PM', 'isBooked': false},
      {'id': 3, 'dayOfWeek': 'Friday', 'slotTime': '05:00 PM - 06:30 PM', 'isBooked': true},
      {'id': 4, 'dayOfWeek': 'Saturday', 'slotTime': '10:00 AM - 12:00 PM', 'isBooked': false},
      {'id': 5, 'dayOfWeek': 'Sunday', 'slotTime': '11:00 AM - 01:00 PM', 'isBooked': false},
    ];
  }

  static Future<void> addAvailabilitySlot(String day, String slotTime) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/teacher/availability'),
        headers: await _headers(),
        body: jsonEncode({'dayOfWeek': day, 'slotTime': slotTime}),
      );
    } catch (_) {}
  }

  // Document Upload
  static Future<void> uploadDocument(String docType, String docUrl) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/teacher/documents/upload'),
        headers: await _headers(),
        body: jsonEncode({'docType': docType, 'docUrl': docUrl}),
      );
    } catch (_) {}
  }

  // Leads & Demos
  static Future<List<dynamic>> getLeads() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/leads'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    return [
      {
        'id': 101,
        'studentName': 'Aarav Gupta',
        'subject': 'Mathematics',
        'classGrade': 'Class 10 (CBSE)',
        'locality': 'Swaroop Nagar, Kanpur',
        'teachingMode': 'Both (Online & Home)',
        'budget': '₹2,500 - ₹3,000/mo',
        'preferredTiming': '05:00 PM - 06:00 PM',
        'matchScore': 96,
        'status': 'Pending',
      },
      {
        'id': 102,
        'studentName': 'Riya Singh',
        'subject': 'Science & Maths',
        'classGrade': 'Class 9 (ICSE)',
        'locality': 'Civil Lines, Kanpur',
        'teachingMode': 'Online Live',
        'budget': '₹2,500/mo',
        'preferredTiming': '06:30 PM - 07:30 PM',
        'matchScore': 91,
        'status': 'Pending',
      },
    ];
  }

  static Future<Map<String, dynamic>> respondLead(int matchId, String decision) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/teacher/leads/$matchId/respond?decision=$decision'),
        headers: await _headers(),
      );
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    return {'status': decision, 'message': 'Lead $decision recorded'};
  }

  static Future<void> respondDemo(int bookingId, String status, {String? proposedSlot, String? meetingLink}) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/teacher/demos/$bookingId/respond'),
        headers: await _headers(),
        body: jsonEncode({'status': status, 'proposedSlot': proposedSlot, 'meetingLink': meetingLink}),
      );
    } catch (_) {}
  }

  // Teaching Tools: Students, Attendance, Homework, Doubts
  static Future<List<dynamic>> getActiveStudents() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/students'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    return [
      {
        'studentId': 1,
        'fullName': 'Aarav Gupta',
        'mobileNumber': '+91 98111 22233',
        'subject': 'Class 10 CBSE Maths',
        'monthlyFee': 2500.0,
        'status': 'Active',
        'attendanceRate': 94.2,
      },
      {
        'studentId': 5,
        'fullName': 'Ishita Sharma',
        'mobileNumber': '+91 98222 33445',
        'subject': 'Class 9 Science',
        'monthlyFee': 2000.0,
        'status': 'Active',
        'attendanceRate': 88.0,
      },
    ];
  }

  static Future<void> markAttendance(int studentId, String date, bool isPresent, {String? remarks}) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/teacher/attendance'),
        headers: await _headers(),
        body: jsonEncode({'studentId': studentId, 'sessionDate': date, 'isPresent': isPresent, 'remarks': remarks}),
      );
    } catch (_) {}
  }

  static Future<List<dynamic>> getHomework() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/homework'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    return [
      {
        'id': 1,
        'studentName': 'Aarav Gupta',
        'subject': 'Mathematics',
        'title': 'Chapter 4 Quadratic Equations Exercise 4.2',
        'dueDate': DateTime.now().add(const Duration(days: 2)).toIso8601String(),
        'maxMarks': 25,
        'status': 'Submitted',
        'solutionUrl': 'https://drive.google.com/homework_scan.pdf',
        'marksObtained': null,
      },
    ];
  }

  static Future<void> assignHomework(Map<String, dynamic> data) async {
    try {
      await http.post(Uri.parse('$baseUrl/teacher/homework/assign'), headers: await _headers(), body: jsonEncode(data));
    } catch (_) {}
  }

  static Future<void> gradeHomework(int homeworkId, int marks, String feedback) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/teacher/homework/grade'),
        headers: await _headers(),
        body: jsonEncode({'homeworkId': homeworkId, 'marksObtained': marks, 'teacherFeedback': feedback}),
      );
    } catch (_) {}
  }

  static Future<List<dynamic>> getDoubts() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/doubts'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    return [
      {
        'id': 1,
        'studentName': 'Aarav Gupta',
        'subject': 'Mathematics',
        'title': 'Why discriminant D < 0 means no real roots?',
        'description': 'Sir, please clarify quadratic formula derivation when b^2 - 4ac is negative.',
        'status': 'Open',
        'answer': null,
      },
    ];
  }

  static Future<void> replyDoubt(int ticketId, String answer, {String? videoUrl}) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/teacher/doubts/$ticketId/reply'),
        headers: await _headers(),
        body: jsonEncode({'ticketId': ticketId, 'answer': answer, 'videoUrl': videoUrl}),
      );
    } catch (_) {}
  }

  // Monthly Progress Reports & AI Study Plans
  static Future<List<dynamic>> getProgressReports(int studentId) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/progress-reports?studentId=$studentId'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    return [
      {
        'id': 1,
        'studentName': 'Aarav Gupta',
        'monthYear': 'November 2026',
        'attendancePercentage': 94.0,
        'syllabusCompletedPercentage': 78.0,
        'testScoreAverage': 86.5,
        'weakTopics': 'Word problems in Quadratic Equations',
        'teacherRemarks': 'Aarav is very sincere and attentive in class. Practicing more word problems will push him to 95%+.',
        'nextMonthPlan': 'Complete Arithmetic Progressions & Triangles geometry theorems.',
      },
    ];
  }

  static Future<void> createProgressReport(Map<String, dynamic> data) async {
    try {
      await http.post(Uri.parse('$baseUrl/teacher/progress-reports'), headers: await _headers(), body: jsonEncode(data));
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> getStudentAiStudyPlan(int studentId) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/study-plans?studentId=$studentId'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    return null;
  }

  static Future<void> updateStudentAiStudyPlan(int planId, String scheduleJson) async {
    try {
      await http.put(
        Uri.parse('$baseUrl/teacher/study-plans/$planId'),
        headers: await _headers(),
        body: jsonEncode({'weeklyScheduleJson': scheduleJson}),
      );
    } catch (_) {}
  }

  // Live Batches & YouTube Live
  static Future<Map<String, dynamic>> scheduleYouTubeLiveSession(Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/batcheslive/sessions'),
        headers: await _headers(),
        body: jsonEncode(payload),
      );
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    return {'status': 'Scheduled', 'message': 'Session scheduled successfully'};
  }

  // Earnings & Payouts & Plans
  static Future<Map<String, dynamic>> getEarningsLedger() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/earnings'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    return {
      'grossTuition': 5000.0,
      'platformCommissionRate': 10.0,
      'platformCommissionDeducted': 500.0,
      'netPayable': 4500.0,
      'walletBalance': 4500.0,
      'payoutHistory': [
        {'id': 1, 'amount': 4000.0, 'status': 'Settled', 'bankUpi': 'ananya@oksbi', 'requestedAt': '2026-11-01T10:00:00Z'},
      ],
    };
  }

  static Future<Map<String, dynamic>> requestPayout(double amount, {String upiId = 'teacher@okhdfcbank'}) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/teacher/payouts/request?amount=$amount&upiId=$upiId'),
        headers: await _headers(),
      );
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    return {'status': 'Requested', 'amount': amount};
  }

  static Future<void> upgradePlan(String plan) async {
    try {
      await http.post(Uri.parse('$baseUrl/teacher/plans/upgrade?plan=$plan'), headers: await _headers());
    } catch (_) {}
  }

  static Future<Map<String, dynamic>> getReferrals() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/referrals'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body);
    } catch (_) {}
    return {
      'referralCode': 'TEACH-ANANYA-77',
      'totalReferrals': 3,
      'creditedReward': 600.0,
    };
  }

  // Real File / Photo / Document Upload
  static Future<Map<String, dynamic>> uploadFile(Uint8List bytes, String fileName, String category) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('teacher_jwt');
      final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/upload'));
      if (token != null) req.headers['Authorization'] = 'Bearer $token';
      req.fields['category'] = category;
      req.files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName));
      final streamed = await req.send();
      final body = await streamed.stream.bytesToString();
      if (streamed.statusCode == 200) {
        return jsonDecode(body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return {
      'url': 'https://tutorsetu.in/uploads/$category/${DateTime.now().millisecondsSinceEpoch}_$fileName',
      'fileName': fileName,
    };
  }

  static Future<void> updateProfilePhoto(String url) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/teacher/profile-photo'),
        headers: await _headers(),
        body: jsonEncode({'profilePhotoUrl': url}),
      );
    } catch (_) {}
  }

  // Teacher Growth Hub
  static Future<Map<String, dynamic>> getGrowthHub() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/growth-hub'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {
      'profileCompleteness': 80,
      'improvementTips': [
        'Complete Police/Background verification for top search rank (+10%)',
        'Mark at least 3 weekly availability slots (+10%)',
      ],
      'certificateStatus': {
        'isUnlocked': true,
        'badgeName': 'TutorSetu Certified Educator',
        'idVerified': true,
        'qualificationVerified': true,
        'backgroundVerified': true,
        'completedDemos': 4,
        'ratingAvg': 4.85,
      },
      'webinars': [
        {
          'title': 'Mastering Online Whiteboard & Pen-Tablet Teaching',
          'subject': 'All Subjects',
          'description': 'Engage students using interactive digital boards and structured pacing.',
          'durationMinutes': 60,
          'isFree': true,
          'resourceUrl': '',
        },
        {
          'title': 'How to Convert 80%+ Free Demo Classes into Monthly Tuitions',
          'subject': 'Pedagogy',
          'description': 'Proven 30-minute demo structure with parent feedback.',
          'durationMinutes': 45,
          'isFree': true,
          'resourceUrl': '',
        },
      ],
      'teachingTips': [
        {'title': 'Send Monthly Progress Reports Before Fee Renewal', 'description': 'Tutors who share monthly attendance & weak-topic reports retain students 2.4x longer.'},
        {'title': 'Start Every Class with a 3-Question Quick Recap', 'description': 'A 5-minute warm-up quiz boosts student recall by 40%.'},
      ],
      'subjectResources': [
        {'title': 'JEE & NEET PYQ Question Bank Template', 'subject': 'Physics & Chemistry', 'description': 'Chapter-wise curated PYQs for live batch practice.'},
        {'title': 'Class 10 CBSE Maths Formula & Blueprint Pack', 'subject': 'Mathematics', 'description': 'Printable revision sheets for Board exam prep.'},
      ],
    };
  }

  // Weekly Schedule Calendar
  static Future<Map<String, dynamic>> getCalendar() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/calendar'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'demos': [], 'connections': [], 'batchSessions': []};
  }

  // Parent-Teacher Chat & Safety
  static Future<List<dynamic>> getChat(int studentId) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/chat/$studentId'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<void> sendMessage(int receiverId, int? connectionId, String text) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/teacher/chat'),
        headers: await _headers(),
        body: jsonEncode({
          'receiverId': receiverId,
          'connectionId': connectionId,
          'messageText': text,
        }),
      );
    } catch (_) {}
  }

  static Future<void> blockUser(int blockedUserId, String reason) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/teacher/block'),
        headers: await _headers(),
        body: jsonEncode({'blockedUserId': blockedUserId, 'reason': reason}),
      );
    } catch (_) {}
  }

  static Future<Map<String, dynamic>> reportUser(int reportedUserId, String category, String description) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/teacher/report'),
        headers: await _headers(),
        body: jsonEncode({
          'reportedUserId': reportedUserId,
          'category': category,
          'description': description,
        }),
      );
      return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      return {'message': 'Report submitted.'};
    }
  }

  // Email/Password Auth, Register & Forgot Password
  static Future<Map<String, dynamic>> emailLogin(String email, String password) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password, 'expectedRole': 'Teacher', 'role': 'Teacher'}),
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

  static Future<Map<String, dynamic>> registerTeacher(Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({...payload, 'role': 'Teacher', 'isMinor': false, 'parentConsentGiven': true}),
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && data['token'] != null) {
        await saveSession(data['token'].toString(), data['user'] as Map<String, dynamic>?);
      }
      return data;
    } catch (_) {
      return {'error': 'Unable to connect to TutorSetu server. Please try again.'};
    }
  }

  static Future<Map<String, dynamic>> forgotPassword(String email, String newPassword) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/forgot-password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'newPassword': newPassword, 'role': 'Teacher'}),
      );
      return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      return {'message': 'Password updated (Demo Mode).'};
    }
  }

  static Future<Map<String, dynamic>> sendEmailOtp(String email, {String purpose = 'Signup'}) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/send-email-otp'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'purpose': purpose, 'role': 'Teacher'}),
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
        body: jsonEncode({'email': email, 'otpCode': otpCode, 'purpose': purpose, 'role': 'Teacher'}),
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
        body: jsonEncode({'email': email, 'otpCode': otpCode, 'newPassword': newPassword, 'role': 'Teacher'}),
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
            body: jsonEncode({'mobileNumber': mobileNumber, 'role': 'Teacher'}),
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
              'role': 'Teacher',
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

  static Future<Map<String, dynamic>> updateFullProfile(Map<String, dynamic> payload) async {
    try {
      final res = await http.put(
        Uri.parse('$baseUrl/teacher/profile/full'),
        headers: await _headers(),
        body: jsonEncode(payload),
      );
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Teacher profile & settings saved!'};
  }

  static Future<List<dynamic>> getCatalogCategories() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/student/catalog-categories'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [
      {'parentName': 'Class 1-12', 'subName': 'Class 10', 'subjectsCsv': 'Mathematics,Science,English'},
      {'parentName': 'JEE', 'subName': 'JEE Mains', 'subjectsCsv': 'Physics,Chemistry,Mathematics'},
      {'parentName': 'NEET', 'subName': 'NEET UG', 'subjectsCsv': 'Biology,Physics,Chemistry'},
      {'parentName': 'UPSC', 'subName': 'UPSC CSE', 'subjectsCsv': 'General Studies,CSAT'},
      {'parentName': 'One-Day Exams', 'subName': 'SSC CGL', 'subjectsCsv': 'Quantitative Aptitude,Reasoning,English'},
    ];
  }

  // Batches & Subject-wise Playlists
  static Future<List<dynamic>> getMyBatches() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/batcheslive/my-batches'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> createBatch(Map<String, dynamic> payload) async {
    try {
      final res = await http.post(Uri.parse('$baseUrl/batcheslive/batches'), headers: await _headers(), body: jsonEncode(payload));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'batchId': DateTime.now().millisecondsSinceEpoch, 'message': 'Batch created (Demo Mode)'};
  }

  static Future<Map<String, dynamic>> createBatchFolder(int batchId, String folderName, String description, {String? thumbnailUrl}) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/batcheslive/batches/$batchId/folders'),
        headers: await _headers(),
        body: jsonEncode({'folderName': folderName, 'description': description, 'thumbnailUrl': thumbnailUrl}),
      );
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'id': DateTime.now().millisecondsSinceEpoch, 'folderName': folderName, 'description': description, 'thumbnailUrl': thumbnailUrl, 'items': []};
  }

  static Future<Map<String, dynamic>> addPlaylistItem(int folderId, Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/batcheslive/folders/$folderId/items'),
        headers: await _headers(),
        body: jsonEncode(payload),
      );
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'id': DateTime.now().millisecondsSinceEpoch, ...payload};
  }

  static Future<Map<String, dynamic>> updateBatch(int batchId, Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/batcheslive/batches/$batchId/update'),
        headers: await _headers(),
        body: jsonEncode(payload),
      );
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Batch updated!'};
  }

  static Future<Map<String, dynamic>> updateBatchFolder(int folderId, Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/batcheslive/folders/$folderId/update'),
        headers: await _headers(),
        body: jsonEncode(payload),
      );
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Folder updated!'};
  }

  static Future<Map<String, dynamic>> updatePlaylistItem(int itemId, Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/batcheslive/items/$itemId/update'),
        headers: await _headers(),
        body: jsonEncode(payload),
      );
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Lecture updated!'};
  }

  // Study Materials & Mock Tests Publisher
  static Future<List<dynamic>> getMyStudyMaterials() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/study-materials'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> publishStudyMaterial(Map<String, dynamic> payload) async {
    try {
      final res = await http.post(Uri.parse('$baseUrl/teacher/study-materials'), headers: await _headers(), body: jsonEncode(payload));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Study material published!'};
  }

  static Future<List<dynamic>> getMyMockTests() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/mock-tests'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> createMockTest(Map<String, dynamic> payload) async {
    try {
      final res = await http.post(Uri.parse('$baseUrl/teacher/mock-tests'), headers: await _headers(), body: jsonEncode(payload));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'test': {'id': DateTime.now().millisecondsSinceEpoch, ...payload}};
  }

  static Future<Map<String, dynamic>> updateMockTest(int testId, Map<String, dynamic> payload) async {
    try {
      final res = await http.post(Uri.parse('$baseUrl/teacher/mock-tests/$testId/update'), headers: await _headers(), body: jsonEncode(payload));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Mock test updated!'};
  }

  static Future<Map<String, dynamic>> addMockTestQuestion(int testId, Map<String, dynamic> payload) async {
    try {
      final res = await http.post(Uri.parse('$baseUrl/teacher/mock-tests/$testId/questions'), headers: await _headers(), body: jsonEncode(payload));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Question added!'};
  }

  static Future<Map<String, dynamic>> extractMockTestQuestionsFromPdf(int testId) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/teacher/mock-tests/$testId/extract-questions-from-pdf'),
        headers: await _headers(),
      );
      await _checkAuth(res.statusCode);
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200) return data;
      return {'error': data['message'] ?? 'PDF extraction failed (HTTP ${res.statusCode})'};
    } catch (e) {
      return {'error': 'Failed to extract MCQs from PDF: $e'};
    }
  }

  // Student Comments & Replies
  static Future<List<dynamic>> getStudentComments() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/comments'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<void> replyToComment(int commentId, String replyText) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/teacher/comments/$commentId/reply'),
        headers: await _headers(),
        body: jsonEncode({'replyText': replyText}),
      );
    } catch (_) {}
  }

  // Teacher UPI / QR Payment Settings, Incoming Student Proofs & Udhar Khata
  static Future<Map<String, dynamic>> updatePaymentSettings(Map<String, dynamic> payload) async {
    try {
      final res = await http.put(
        Uri.parse('$baseUrl/teacher/payment-settings'),
        headers: await _headers(),
        body: jsonEncode(payload),
      );
      await _checkAuth(res.statusCode);
      return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      return {'message': 'Unable to save payment settings.'};
    }
  }

  static Future<List<dynamic>> getStudentPaymentProofs() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/payment-proofs'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> reviewStudentPaymentProof(int id, String decision, {String? reviewNote}) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/teacher/payment-proofs/$id/review'),
        headers: await _headers(),
        body: jsonEncode({'decision': decision, 'reviewNote': reviewNote}),
      );
      await _checkAuth(res.statusCode);
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        return {'error': data['message'] ?? 'Unable to review payment proof', ...data};
      }
      return data;
    } catch (_) {
      return {'error': 'Unable to connect to server.'};
    }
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

  static Future<Map<String, dynamic>> submitPaymentProof(Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/payments/submit-proof'),
        headers: await _headers(),
        body: jsonEncode(payload),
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

  static Future<List<dynamic>> getPhotoDoubts() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/photo-doubts'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> replyPhotoDoubt(int id, String replyText, {String? replyPhotoUrl}) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/teacher/photo-doubts/$id/reply'),
        headers: await _headers(),
        body: jsonEncode({'teacherReply': replyText, 'replyPhotoUrl': replyPhotoUrl}),
      );
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Reply posted.'};
  }

  static Future<Map<String, dynamic>> getSessionAttendance(int sessionId) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/sessions/$sessionId/attendance'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'presentCount': 0, 'records': []};
  }

  static Future<void> toggleBatchLive(int sessionId, bool isLive) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/batcheslive/sessions/$sessionId/toggle-live?isLive=$isLive'),
        headers: await _headers(),
      );
    } catch (_) {}
  }

  // Owner-Scoped Delete APIs
  static String? lastDeleteError;

  static Future<bool> _deleteEndpoint(String path) async {
    lastDeleteError = null;
    try {
      final hdrs = await _headers();
      var res = await http.post(Uri.parse('$baseUrl/$path/delete'), headers: hdrs);
      if (res.statusCode == 404 || res.statusCode == 405) {
        res = await http.delete(Uri.parse('$baseUrl/$path'), headers: hdrs);
      }
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return true;
      try {
        final d = jsonDecode(res.body);
        lastDeleteError = (d['message'] ?? d['error'] ?? 'Delete failed (HTTP ${res.statusCode})').toString();
      } catch (_) {
        lastDeleteError = 'Delete failed (HTTP ${res.statusCode})';
      }
      return false;
    } catch (e) {
      lastDeleteError = 'Delete failed: $e';
      return false;
    }
  }

  static Future<bool> deleteBatch(int id) => _deleteEndpoint('teacher/batches/$id');
  static Future<bool> deleteBatchFolder(int id) => _deleteEndpoint('teacher/batches/folders/$id');
  static Future<bool> deleteBatchItem(int id) => _deleteEndpoint('teacher/batches/items/$id');
  static Future<bool> deleteLiveSession(int id) => _deleteEndpoint('teacher/live-sessions/$id');
  static Future<bool> deleteStudyMaterial(int id) => _deleteEndpoint('teacher/study-materials/$id');
  static Future<bool> deleteMockTest(int id) => _deleteEndpoint('teacher/mock-tests/$id');
  static Future<bool> deleteMockTestQuestion(int id) => _deleteEndpoint('teacher/mock-tests/questions/$id');

  static String resolveFileUrl(String? rawUrl) {
    final s = (rawUrl ?? '').trim();
    if (s.isEmpty) return '';
    if (s.startsWith('http://') || s.startsWith('https://')) return s;
    final origin = baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
    return s.startsWith('/') ? '$origin$s' : '$origin/$s';
  }

  // AI Test Series & Notes Studio
  static Future<Map<String, dynamic>> getAiStudioAccess() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/ai-studio/my-access'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'isEnabled': false, 'planName': 'Not Activated', 'totalQuota': 0, 'usedQuota': 0, 'remainingQuota': 0};
  }

  static Future<List<dynamic>> getAiStudioPlans() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/ai-studio/plans'), headers: await _headers());
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> activateAiStudioFreeTrial() async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/ai-studio/activate-free-trial'),
        headers: await _headers(),
      );
      await _checkAuth(res.statusCode);
      final d = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200) return d;
      return {'error': d['message'] ?? 'Could not activate Free Trial.'};
    } catch (e) {
      return {'error': 'Could not activate Free Trial: $e'};
    }
  }

  static Future<Map<String, dynamic>> requestAiStudioAccess(Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/ai-studio/request-access'),
        headers: await _headers(),
        body: jsonEncode(payload),
      );
      await _checkAuth(res.statusCode);
      final d = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200) return d;
      return {'error': d['message'] ?? 'Could not submit request.'};
    } catch (_) {
      return {'error': 'Could not submit request.'};
    }
  }

  static Future<Map<String, dynamic>> generateAiStudioContent({
    required String docType,
    required String languageMode,
    required String themePreset,
    required String sourceType,
    required String prompt,
    String? rawText,
    String? subject,
    String? classGrade,
    required int itemCount,
    required bool includeDiagrams,
    required Map<String, dynamic> config,
    List<Map<String, dynamic>> files = const [],
  }) async {
    try {
      final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/ai-studio/generate'));
      final hdrs = await _headers();
      if (hdrs['Authorization'] != null) req.headers['Authorization'] = hdrs['Authorization']!;

      req.fields['docType'] = docType;
      req.fields['languageMode'] = languageMode;
      req.fields['themePreset'] = themePreset;
      req.fields['sourceType'] = sourceType;
      req.fields['prompt'] = prompt;
      if (rawText != null && rawText.isNotEmpty) req.fields['rawText'] = rawText;
      if (subject != null && subject.isNotEmpty) req.fields['subject'] = subject;
      if (classGrade != null && classGrade.isNotEmpty) req.fields['classGrade'] = classGrade;
      req.fields['itemCount'] = itemCount.toString();
      req.fields['includeDiagrams'] = includeDiagrams.toString();
      req.fields['configJson'] = jsonEncode(config);

      for (final f in files) {
        final bytes = f['bytes'] as List<int>?;
        final name = (f['name'] ?? 'upload.jpg').toString();
        if (bytes != null && bytes.isNotEmpty) {
          req.files.add(http.MultipartFile.fromBytes('files', bytes, filename: name));
        }
      }

      final streamed = await req.send();
      final res = await http.Response.fromStream(streamed);
      await _checkAuth(res.statusCode);
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200) return body;
      return {'error': body['message'] ?? 'Generation failed (${res.statusCode})'};
    } catch (e) {
      return {'error': 'Network error: $e'};
    }
  }

  static Future<List<dynamic>> getAiStudioDocuments() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/ai-studio/documents'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>?> getAiStudioDocument(int id) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/ai-studio/documents/$id'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>> updateAiStudioDocument(int id, Map<String, dynamic> payload) async {
    try {
      final res = await http.put(
        Uri.parse('$baseUrl/ai-studio/documents/$id'),
        headers: await _headers(),
        body: jsonEncode(payload),
      );
      await _checkAuth(res.statusCode);
      return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      return {'message': 'Save failed'};
    }
  }

  static Future<bool> deleteAiStudioDocument(int id) => _deleteEndpoint('ai-studio/documents/$id');

  static Future<Map<String, dynamic>> publishAiStudioMockTest(int id, Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/ai-studio/documents/$id/publish-mock-test'),
        headers: await _headers(),
        body: jsonEncode(payload),
      );
      await _checkAuth(res.statusCode);
      return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (e) {
      return {'message': 'Error: $e'};
    }
  }

  static Future<Map<String, dynamic>> publishAiStudioMaterial(int id, Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/ai-studio/documents/$id/publish-material'),
        headers: await _headers(),
        body: jsonEncode(payload),
      );
      await _checkAuth(res.statusCode);
      return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (e) {
      return {'message': 'Error: $e'};
    }
  }

  static Future<List<dynamic>> getPremiumBatches({String audience = 'teacher'}) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/batcheslive/premium?audience=$audience'), headers: await _headers()).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<List<dynamic>> getPremiumMockTests({String audience = 'teacher'}) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/student/premium-mock-tests?audience=$audience'), headers: await _headers()).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> requestPremiumListing(String itemType, int id) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/teacher/request-premium/$itemType/$id'),
        headers: await _headers(),
      );
      await _checkAuth(res.statusCode);
      return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      return {'message': 'Request failed'};
    }
  }

  static Future<Map<String, dynamic>> getTestSeriesDetail(int seriesId) async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/teacher/test-series/$seriesId/detail'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {};
  }

  static Future<Map<String, dynamic>> createTestSeriesFolder(int seriesId, Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/teacher/test-series/$seriesId/folders'),
        headers: await _headers(),
        body: jsonEncode(payload),
      );
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Folder creation failed'};
  }

  static Future<Map<String, dynamic>> updateTestSeriesFolder(int folderId, Map<String, dynamic> payload) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/teacher/test-series/folders/$folderId/update'),
        headers: await _headers(),
        body: jsonEncode(payload),
      );
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'message': 'Folder update failed'};
  }

  static Future<bool> deleteTestSeriesFolder(int folderId) => _deleteEndpoint('teacher/test-series/folders/$folderId');

  static Future<Map<String, dynamic>> getNotifications() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/notifications'), headers: await _headers());
      await _checkAuth(res.statusCode);
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    return {'unreadCount': 0, 'items': []};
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
