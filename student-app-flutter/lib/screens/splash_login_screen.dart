import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import 'student_home_screen.dart';
import 'policy_pages_screen.dart';

class SplashLoginScreen extends StatefulWidget {
  const SplashLoginScreen({super.key});

  @override
  State<SplashLoginScreen> createState() => _SplashLoginScreenState();
}

class _SplashLoginScreenState extends State<SplashLoginScreen> {
  final PageController _pageCtrl = PageController();
  int _slideIndex = 0;

  // Auth mode: 'login' | 'register'
  String _authMode = 'login';
  // Login method: 'email' | 'mobile'
  String _loginMethod = 'email';

  // Login controllers
  final _loginEmailCtrl = TextEditingController();
  final _loginPassCtrl = TextEditingController();
  final _mobileLoginCtrl = TextEditingController();
  final _mobileOtpCtrl = TextEditingController();
  String? _mobileVerificationId;
  bool _mobileOtpSent = false;
  int _resendSeconds = 0;
  Timer? _resendTimer;

  // Register controllers
  final _mobileCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();
  final _regEmailCtrl = TextEditingController();
  final _regPassCtrl = TextEditingController();
  final _parentMobileCtrl = TextEditingController();

  bool _isMinor = true;
  bool _parentConsent = true;
  bool _obscurePass = true;
  bool _loading = false;
  bool _signupEmailOtpSent = false;
  bool _signupEmailVerified = false;
  final _signupOtpCtrl = TextEditingController();

  @override
  void dispose() {
    _resendTimer?.cancel();
    _pageCtrl.dispose();
    _loginEmailCtrl.dispose();
    _loginPassCtrl.dispose();
    _mobileLoginCtrl.dispose();
    _mobileOtpCtrl.dispose();
    _mobileCtrl.dispose();
    _nameCtrl.dispose();
    _stateCtrl.dispose();
    _cityCtrl.dispose();
    _areaCtrl.dispose();
    _pincodeCtrl.dispose();
    _regEmailCtrl.dispose();
    _regPassCtrl.dispose();
    _parentMobileCtrl.dispose();
    _signupOtpCtrl.dispose();
    super.dispose();
  }

  Future<void> _showReverify90DaysDialog(String email) async {
    final otpCtrl = TextEditingController();
    await ApiService.sendEmailOtp(email, purpose: 'Reverify90Days');
    if (!mounted) return;
    final verified = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('90-Day Security Email Check', style: TextStyle(color: TutorSetuTheme.navyBlue, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('For your security, please verify the 6-digit OTP sent to $email via Brevo (Demo: 123456).', style: const TextStyle(fontSize: 12.5)),
            const SizedBox(height: 12),
            TextField(controller: otpCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '6-digit Email OTP', isDense: true)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final res = await ApiService.verifyEmailOtp(email, otpCtrl.text.trim(), purpose: 'Reverify90Days');
              if (!ctx.mounted) return;
              if (res['verified'] == true) {
                Navigator.pop(ctx, true);
              } else {
                ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text((res['message'] ?? 'Invalid OTP').toString())));
              }
            },
            child: const Text('Verify & Continue'),
          ),
        ],
      ),
    );
    if (verified == true && mounted) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const StudentHomeScreen()));
    }
  }

  void _startResendCountdown([int seconds = 60]) {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = seconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds -= 1);
      }
    });
  }

  Future<void> _handleSendMobileOtp() async {
    final mobile = _mobileLoginCtrl.text.trim();
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(mobile)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid 10-digit Indian mobile number.')),
      );
      return;
    }
    setState(() => _loading = true);
    final res = await ApiService.sendMobileOtp(mobile);
    if (!mounted) return;
    setState(() => _loading = false);

    if (res['ok'] == true && res['verificationId'] != null) {
      setState(() {
        _mobileVerificationId = res['verificationId'].toString();
        _mobileOtpSent = true;
        _mobileOtpCtrl.clear();
      });
      _startResendCountdown((res['cooldownSeconds'] as num?)?.toInt() ?? 60);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((res['message'] ?? 'OTP sent to +91 $mobile').toString())),
      );
      return;
    }

    if (res['retryAfterSeconds'] is num) {
      final wait = (res['retryAfterSeconds'] as num).toInt().clamp(1, 60);
      _startResendCountdown(wait);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text((res['error'] ?? 'Failed to send OTP.').toString())),
    );
  }

  Future<void> _handleVerifyMobileOtp() async {
    final mobile = _mobileLoginCtrl.text.trim();
    final otp = _mobileOtpCtrl.text.trim();
    final verificationId = _mobileVerificationId ?? '';
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(mobile)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid 10-digit mobile number.')),
      );
      return;
    }
    if (otp.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter the OTP sent to your mobile number.')),
      );
      return;
    }
    if (verificationId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please request a new OTP first.')),
      );
      return;
    }

    setState(() => _loading = true);
    final res = await ApiService.verifyMobileOtp(mobile, otp, verificationId);
    if (!mounted) return;
    setState(() => _loading = false);

    if (res['error'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['error'].toString())));
      return;
    }
    _resendTimer?.cancel();
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const StudentHomeScreen()));
  }

  Future<void> _handleEmailLogin() async {
    if (_loginEmailCtrl.text.trim().isEmpty || _loginPassCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your Email and Password.')),
      );
      return;
    }
    setState(() => _loading = true);
    final res = await ApiService.emailLogin(_loginEmailCtrl.text.trim(), _loginPassCtrl.text);
    if (!mounted) return;
    setState(() => _loading = false);
    if (res['error'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['error'].toString())));
      return;
    }
    if (res['requiresEmailReverification'] == true) {
      await _showReverify90DaysDialog(_loginEmailCtrl.text.trim());
      return;
    }
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const StudentHomeScreen()));
  }

  Future<void> _handleRegister() async {
    if (_nameCtrl.text.trim().isEmpty ||
        _mobileCtrl.text.trim().length < 10 ||
        _regEmailCtrl.text.trim().isEmpty ||
        _regPassCtrl.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill Name, 10-digit Mobile, Email & Password (6+ chars).')),
      );
      return;
    }
    if (_isMinor && (_parentMobileCtrl.text.trim().length < 10 || !_parentConsent)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Parent/Guardian mobile & consent are required for students under 18.')),
      );
      return;
    }

    setState(() => _loading = true);
    final res = await ApiService.registerStudent({
      'mobileNumber': _mobileCtrl.text.trim(),
      'fullName': _nameCtrl.text.trim(),
      'state': _stateCtrl.text.trim(),
      'city': _cityCtrl.text.trim(),
      'locality': _areaCtrl.text.trim(),
      'pincode': _pincodeCtrl.text.trim(),
      'email': _regEmailCtrl.text.trim(),
      'password': _regPassCtrl.text,
      'role': 'Student',
      'isMinor': _isMinor,
      'parentMobile': _isMinor ? _parentMobileCtrl.text.trim() : null,
      'parentConsentGiven': _isMinor ? _parentConsent : true,
    });
    if (!mounted) return;
    setState(() => _loading = false);

    if (res['message'] != null && res['token'] == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['message'].toString())));
      return;
    }
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const StudentHomeScreen()));
  }

  void _showForgotPasswordModal() {
    final emailCtrl = TextEditingController(text: _loginEmailCtrl.text.trim());
    final otpCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    bool otpSent = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Reset Password via Email OTP', style: TextStyle(color: TutorSetuTheme.navyBlue, fontWeight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Verify your email with Brevo OTP to reset your password.', style: TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted)),
                const SizedBox(height: 12),
                TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Registered Email', isDense: true)),
                if (otpSent) ...[
                  const SizedBox(height: 10),
                  TextField(controller: otpCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '6-digit Email OTP (Demo: 123456)', isDense: true)),
                  const SizedBox(height: 10),
                  TextField(controller: newPassCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'New Password (6+ chars)', isDense: true)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            if (!otpSent)
              ElevatedButton(
                onPressed: () async {
                  if (emailCtrl.text.trim().isEmpty) return;
                  final res = await ApiService.sendEmailOtp(emailCtrl.text.trim(), purpose: 'ForgotPassword');
                  setDlgState(() => otpSent = true);
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text((res['message'] ?? 'OTP sent!').toString())));
                  }
                },
                child: const Text('Send Email OTP'),
              )
            else
              ElevatedButton(
                onPressed: () async {
                  if (otpCtrl.text.trim().isEmpty || newPassCtrl.text.length < 6) return;
                  Navigator.pop(ctx);
                  final res = await ApiService.resetPasswordWithOtp(emailCtrl.text.trim(), otpCtrl.text.trim(), newPassCtrl.text);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text((res['message'] ?? 'Password updated!').toString())),
                    );
                  }
                },
                child: const Text('Verify & Reset'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppLang.current,
      builder: (context, lang, _) {
        final slides = [
          {
            'icon': Icons.verified_user_rounded,
            'title': AppLang.t('100% Verified Tutors', '100% सत्यापित ट्यूटर'),
            'desc': AppLang.t(
              'Aadhaar, Qualification & Background checked mentors for Class 1–12, JEE, NEET, UPSC & One-Day Exams.',
              'कक्षा 1–12, JEE, NEET, UPSC और One-Day Exams के लिए सत्यापित शिक्षक।',
            ),
          },
          {
            'icon': Icons.auto_awesome_rounded,
            'title': AppLang.t('Smart 6-Factor Matching', 'स्मार्ट ट्यूटर मैचिंग'),
            'desc': AppLang.t(
              'Book a Free Demo class online or at home before paying a single rupee.',
              'बिना किसी शुल्क के पहले फ्री डेमो क्लास बुक करें और फिर तय करें।',
            ),
          },
          {
            'icon': Icons.shield_rounded,
            'title': AppLang.t('14-Day Replacement & Safety', '14-दिन रिप्लेसमेंट गारंटी'),
            'desc': AppLang.t(
              'Student Hub, attendance tracking, weekly mock tests & locality-only privacy.',
              'स्टूडेंट हब, साप्ताहिक टेस्ट और पूरी तरह सुरक्षित चैट व लोकेशन गोपनीयता।',
            ),
          },
        ];

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final cardSurface = isDark ? const Color(0xFF1A1D24) : Colors.white;
        final subtleBg = isDark ? const Color(0xFF232732) : TutorSetuTheme.iceBackground;
        final inactivePillText = isDark ? Colors.white70 : TutorSetuTheme.navyBlue;

        return ResponsiveWebContainer(
          child: Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset('assets/images/logo.jpeg', height: 46, width: 46, fit: BoxFit.cover),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('TutorSetu India', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: TutorSetuTheme.navyBlue)),
                              Text('Student Learning & Tuition App', style: TextStyle(fontSize: 11.5, color: TutorSetuTheme.saffronOrange, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: AppLang.toggle,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: TutorSetuTheme.navyBlue.withValues(alpha: 0.25)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.translate, size: 15, color: TutorSetuTheme.navyBlue),
                                const SizedBox(width: 5),
                                Text(
                                  AppLang.isHindi ? 'हिंदी / EN' : 'EN / हिंदी',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: TutorSetuTheme.navyBlue),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 3-Slide Branded Onboarding Carousel
                    Container(
                      height: 156,
                      decoration: BoxDecoration(
                        gradient: TutorSetuTheme.heroGradient,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: TutorSetuTheme.softShadow,
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: PageView.builder(
                              controller: _pageCtrl,
                              itemCount: slides.length,
                              onPageChanged: (i) => setState(() => _slideIndex = i),
                              itemBuilder: (context, i) {
                                final s = slides[i];
                                return Padding(
                                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        child: Icon(s['icon'] as IconData, color: TutorSetuTheme.saffronOrange, size: 34),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(s['title'] as String, style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w800)),
                                            const SizedBox(height: 5),
                                            Text(
                                              s['desc'] as String,
                                              style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.35),
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                slides.length,
                                (i) => AnimatedContainer(
                                  duration: const Duration(milliseconds: 250),
                                  margin: const EdgeInsets.symmetric(horizontal: 4),
                                  height: 6,
                                  width: _slideIndex == i ? 22 : 7,
                                  decoration: BoxDecoration(
                                    color: _slideIndex == i ? TutorSetuTheme.saffronOrange : Colors.white38,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Sign In / Create Account Card
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: cardSurface,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: TutorSetuTheme.softShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Mode Toggle
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: subtleBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => setState(() => _authMode = 'login'),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      decoration: BoxDecoration(
                                        color: _authMode == 'login' ? TutorSetuTheme.navyBlue : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        AppLang.t('Sign In', 'साइन इन'),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: _authMode == 'login' ? Colors.white : inactivePillText,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => setState(() => _authMode = 'register'),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      decoration: BoxDecoration(
                                        color: _authMode == 'register' ? TutorSetuTheme.navyBlue : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        AppLang.t('Create Account', 'नया खाता बनाएं'),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: _authMode == 'register' ? Colors.white : inactivePillText,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          if (_authMode == 'login') ...[
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: subtleBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: TutorSetuTheme.saffronOrange.withValues(alpha: 0.25)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => setState(() => _loginMethod = 'email'),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 8),
                                        decoration: BoxDecoration(
                                          color: _loginMethod == 'email' ? TutorSetuTheme.saffronOrange : Colors.transparent,
                                          borderRadius: BorderRadius.circular(9),
                                        ),
                                        child: Text(
                                          'Email OTP',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: _loginMethod == 'email' ? Colors.white : inactivePillText,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => setState(() => _loginMethod = 'mobile'),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 8),
                                        decoration: BoxDecoration(
                                          color: _loginMethod == 'mobile' ? TutorSetuTheme.saffronOrange : Colors.transparent,
                                          borderRadius: BorderRadius.circular(9),
                                        ),
                                        child: Text(
                                          'Mobile OTP',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: _loginMethod == 'mobile' ? Colors.white : inactivePillText,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            if (_loginMethod == 'email') ...[
                              TextField(
                                controller: _loginEmailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                decoration: const InputDecoration(labelText: 'Email Address', hintText: 'e.g. student@example.com', prefixIcon: Icon(Icons.email_outlined)),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _loginPassCtrl,
                                obscureText: _obscurePass,
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  hintText: 'Enter your password',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    icon: Icon(_obscurePass ? Icons.visibility_off : Icons.visibility),
                                    onPressed: () => setState(() => _obscurePass = !_obscurePass),
                                  ),
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _showForgotPasswordModal,
                                  child: const Text('Forgot Password?', style: TextStyle(color: TutorSetuTheme.saffronOrange, fontWeight: FontWeight.w700)),
                                ),
                              ),
                              ElevatedButton(
                                onPressed: _loading ? null : _handleEmailLogin,
                                child: _loading
                                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                    : Text(AppLang.t('Sign In to TutorSetu', 'लॉगिन करें')),
                              ),
                            ] else ...[
                              TextField(
                                controller: _mobileLoginCtrl,
                                keyboardType: TextInputType.phone,
                                maxLength: 10,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                onChanged: (_) {
                                  if (_mobileOtpSent) {
                                    setState(() {
                                      _mobileOtpSent = false;
                                      _mobileVerificationId = null;
                                      _mobileOtpCtrl.clear();
                                    });
                                  }
                                },
                                decoration: const InputDecoration(
                                  labelText: 'Mobile Number',
                                  hintText: '10-digit Indian mobile',
                                  prefixText: '+91 ',
                                  prefixIcon: Icon(Icons.phone_android_rounded),
                                  counterText: '',
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (!_mobileOtpSent) ...[
                                ElevatedButton.icon(
                                  onPressed: (_loading || _resendSeconds > 0) ? null : _handleSendMobileOtp,
                                  icon: _loading
                                      ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                      : const Icon(Icons.sms_outlined, size: 18),
                                  label: Text(
                                    _resendSeconds > 0 ? 'Wait ${_resendSeconds}s' : 'Send OTP',
                                  ),
                                ),
                              ] else ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: TutorSetuTheme.successGreen.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: TutorSetuTheme.successGreen.withValues(alpha: 0.3)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.check_circle, size: 16, color: TutorSetuTheme.successGreen),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'OTP sent to +91 ${_mobileLoginCtrl.text.trim()}',
                                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: TutorSetuTheme.successGreen),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: (_loading || _resendSeconds > 0) ? null : _handleSendMobileOtp,
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(horizontal: 8),
                                          minimumSize: Size.zero,
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: Text(
                                          _resendSeconds > 0 ? 'Resend (${_resendSeconds}s)' : 'Resend OTP',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: _mobileOtpCtrl,
                                  keyboardType: TextInputType.number,
                                  maxLength: 6,
                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                  decoration: const InputDecoration(
                                    labelText: 'Enter SMS OTP',
                                    hintText: '6-digit OTP',
                                    prefixIcon: Icon(Icons.lock_clock_outlined),
                                    counterText: '',
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton(
                                  onPressed: _loading ? null : _handleVerifyMobileOtp,
                                  child: _loading
                                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                      : const Text('Verify & Login'),
                                ),
                              ],
                            ],
                          ] else ...[
                            TextField(
                              controller: _nameCtrl,
                              decoration: const InputDecoration(labelText: 'Student Full Name', hintText: 'Enter full name', prefixIcon: Icon(Icons.person_outline)),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _mobileCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(labelText: 'Mobile Number (10-digit)', hintText: 'e.g. 9876543210', prefixIcon: Icon(Icons.phone_android)),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _stateCtrl,
                                    decoration: const InputDecoration(labelText: 'State', hintText: 'e.g. Uttar Pradesh', prefixIcon: Icon(Icons.map_outlined)),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: _cityCtrl,
                                    decoration: const InputDecoration(labelText: 'City', hintText: 'e.g. Lucknow', prefixIcon: Icon(Icons.location_city)),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: TextField(
                                    controller: _areaCtrl,
                                    decoration: const InputDecoration(labelText: 'Area / Locality', hintText: 'e.g. Gomti Nagar', prefixIcon: Icon(Icons.place_outlined)),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: _pincodeCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(labelText: 'Pincode', hintText: 'e.g. 226010'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _regEmailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              decoration: InputDecoration(
                                labelText: 'Email Address',
                                prefixIcon: const Icon(Icons.email_outlined),
                                suffixIcon: _signupEmailVerified
                                    ? const Icon(Icons.verified, color: TutorSetuTheme.successGreen)
                                    : TextButton(
                                        onPressed: () async {
                                          if (_regEmailCtrl.text.trim().isEmpty) return;
                                          final res = await ApiService.sendEmailOtp(_regEmailCtrl.text.trim(), purpose: 'Signup');
                                          setState(() => _signupEmailOtpSent = true);
                                          if (mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((res['message'] ?? 'OTP sent!').toString())));
                                          }
                                        },
                                        child: const Text('Send OTP', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                      ),
                              ),
                            ),
                            if (_signupEmailOtpSent && !_signupEmailVerified) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _signupOtpCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(labelText: 'Email OTP (Demo: 123456)', isDense: true),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    onPressed: () async {
                                      final res = await ApiService.verifyEmailOtp(_regEmailCtrl.text.trim(), _signupOtpCtrl.text.trim(), purpose: 'Signup');
                                      if (res['verified'] == true) {
                                        setState(() => _signupEmailVerified = true);
                                      } else if (mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((res['message'] ?? 'Invalid OTP').toString())));
                                      }
                                    },
                                    child: const Text('Verify'),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 10),
                            TextField(
                              controller: _regPassCtrl,
                              obscureText: _obscurePass,
                              decoration: InputDecoration(
                                labelText: 'Create Password (6+ chars)',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  icon: Icon(_obscurePass ? Icons.visibility_off : Icons.visibility),
                                  onPressed: () => setState(() => _obscurePass = !_obscurePass),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: TutorSetuTheme.iceBackground,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: TutorSetuTheme.navyBlue.withValues(alpha: 0.12)),
                              ),
                              child: Column(
                                children: [
                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    title: const Text('Student is under 18 (Minor)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                                    value: _isMinor,
                                    activeThumbColor: TutorSetuTheme.saffronOrange,
                                    onChanged: (v) => setState(() => _isMinor = v),
                                  ),
                                  if (_isMinor) ...[
                                    TextField(
                                      controller: _parentMobileCtrl,
                                      keyboardType: TextInputType.phone,
                                      decoration: const InputDecoration(labelText: 'Parent / Guardian Mobile', isDense: true),
                                    ),
                                    CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      dense: true,
                                      controlAffinity: ListTileControlAffinity.leading,
                                      activeColor: TutorSetuTheme.successGreen,
                                      value: _parentConsent,
                                      onChanged: (v) => setState(() => _parentConsent = v ?? false),
                                      title: const Text('Parent/Guardian consents to TutorSetu safety rules.', style: TextStyle(fontSize: 11.5)),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton(
                              onPressed: _loading ? null : _handleRegister,
                              child: _loading
                                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                  : const Text('Create Account & Continue'),
                            ),
                          ],

                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              TextButton(
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PolicyPagesScreen(initialTab: 0))),
                                child: const Text('Terms', style: TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                              ),
                              const Text('•', style: TextStyle(color: TutorSetuTheme.textMuted)),
                              TextButton(
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PolicyPagesScreen(initialTab: 1))),
                                child: const Text('Privacy', style: TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                              ),
                              const Text('•', style: TextStyle(color: TutorSetuTheme.textMuted)),
                              TextButton(
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PolicyPagesScreen(initialTab: 2))),
                                child: const Text('14-Day Guarantee', style: TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
