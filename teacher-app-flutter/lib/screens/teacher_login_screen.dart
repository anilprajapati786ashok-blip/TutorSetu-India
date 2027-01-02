import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import 'teacher_dashboard_screen.dart';
import 'teacher_policy_pages_screen.dart';

class TeacherLoginScreen extends StatefulWidget {
  const TeacherLoginScreen({super.key});

  @override
  State<TeacherLoginScreen> createState() => _TeacherLoginScreenState();
}

class _TeacherLoginScreenState extends State<TeacherLoginScreen> {
  String _mode = 'login'; // 'login' | 'register'
  String _loginMethod = 'email'; // 'email' | 'mobile'
  bool _obscure = true;
  bool _loading = false;
  bool _signupEmailOtpSent = false;
  bool _signupEmailVerified = false;
  final _signupOtpCtrl = TextEditingController();

  final _loginEmailCtrl = TextEditingController();
  final _loginPassCtrl = TextEditingController();
  final _mobileLoginCtrl = TextEditingController();
  final _mobileOtpCtrl = TextEditingController();
  String? _mobileVerificationId;
  bool _mobileOtpSent = false;
  int _resendSeconds = 0;
  Timer? _resendTimer;

  final _nameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();

  @override
  void dispose() {
    _resendTimer?.cancel();
    _loginEmailCtrl.dispose();
    _loginPassCtrl.dispose();
    _mobileLoginCtrl.dispose();
    _mobileOtpCtrl.dispose();
    _nameCtrl.dispose();
    _mobileCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _stateCtrl.dispose();
    _cityCtrl.dispose();
    _addressCtrl.dispose();
    _pincodeCtrl.dispose();
    _signupOtpCtrl.dispose();
    super.dispose();
  }

  Future<void> _showReverify90DaysDialog(String email) async {
    final otpCtrl = TextEditingController();
    await TeacherApiService.sendEmailOtp(email, purpose: 'Reverify90Days');
    if (!mounted) return;
    final verified = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('90-Day Security Email Check', style: TextStyle(color: TutorSetuTeacherTheme.navyBlue, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Please enter the 6-digit OTP sent to $email via Brevo (Demo: 123456).', style: const TextStyle(fontSize: 12.5)),
            const SizedBox(height: 12),
            TextField(controller: otpCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '6-digit Email OTP', isDense: true)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final res = await TeacherApiService.verifyEmailOtp(email, otpCtrl.text.trim(), purpose: 'Reverify90Days');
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
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const TeacherDashboardScreen()));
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
    final res = await TeacherApiService.sendMobileOtp(mobile);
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
    final res = await TeacherApiService.verifyMobileOtp(mobile, otp, verificationId);
    if (!mounted) return;
    setState(() => _loading = false);

    if (res['error'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['error'].toString())));
      return;
    }
    _resendTimer?.cancel();
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const TeacherDashboardScreen()));
  }

  Future<void> _handleLogin() async {
    if (_loginEmailCtrl.text.trim().isEmpty || _loginPassCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter Email and Password.')));
      return;
    }
    setState(() => _loading = true);
    final res = await TeacherApiService.emailLogin(_loginEmailCtrl.text.trim(), _loginPassCtrl.text);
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
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const TeacherDashboardScreen()));
  }

  Future<void> _handleRegister() async {
    if (_nameCtrl.text.trim().isEmpty || _mobileCtrl.text.trim().length < 10 || _emailCtrl.text.trim().isEmpty || _passCtrl.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter Name, 10-digit Mobile, Email & Password (6+ chars).')));
      return;
    }
    setState(() => _loading = true);
    final res = await TeacherApiService.registerTeacher({
      'fullName': _nameCtrl.text.trim(),
      'mobileNumber': _mobileCtrl.text.trim(),
      'email': _emailCtrl.text.trim(),
      'password': _passCtrl.text,
      'state': _stateCtrl.text.trim(),
      'city': _cityCtrl.text.trim(),
      'locality': _addressCtrl.text.trim(),
      'pincode': _pincodeCtrl.text.trim(),
    });
    if (!mounted) return;
    setState(() => _loading = false);
    if (res['message'] != null && res['token'] == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['message'].toString())));
      return;
    }
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const TeacherDashboardScreen()));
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
          title: const Text('Reset Password via Email OTP', style: TextStyle(color: TutorSetuTeacherTheme.navyBlue, fontWeight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                  final res = await TeacherApiService.sendEmailOtp(emailCtrl.text.trim(), purpose: 'ForgotPassword');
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
                  final res = await TeacherApiService.resetPasswordWithOtp(emailCtrl.text.trim(), otpCtrl.text.trim(), newPassCtrl.text);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((res['message'] ?? 'Password updated!').toString())));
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardSurface = isDark ? const Color(0xFF1A1D24) : Colors.white;
    final subtleBg = isDark ? const Color(0xFF232732) : TutorSetuTeacherTheme.iceBackground;
    final inactivePillText = isDark ? Colors.white70 : TutorSetuTeacherTheme.navyBlue;

    return ResponsiveWebContainer(
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset('assets/images/logo.jpeg', height: 110, width: 110, fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'TutorSetu Teacher Partner',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: isDark ? Colors.white : TutorSetuTeacherTheme.navyBlue),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Genuine Leads • Batches & Notes Studio • Transparent Payouts',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: TutorSetuTeacherTheme.saffronOrange, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: cardSurface,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: TutorSetuTeacherTheme.softShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: subtleBg, borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () => setState(() => _mode = 'login'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: _mode == 'login' ? TutorSetuTeacherTheme.navyBlue : Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'Sign In',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontWeight: FontWeight.w800, color: _mode == 'login' ? Colors.white : inactivePillText),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => setState(() => _mode = 'register'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: _mode == 'register' ? TutorSetuTeacherTheme.navyBlue : Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'Create Teacher Account',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontWeight: FontWeight.w800, color: _mode == 'register' ? Colors.white : inactivePillText),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_mode == 'login') ...[
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: subtleBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: TutorSetuTeacherTheme.saffronOrange.withValues(alpha: 0.25)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() => _loginMethod = 'email'),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                    decoration: BoxDecoration(
                                      color: _loginMethod == 'email' ? TutorSetuTeacherTheme.saffronOrange : Colors.transparent,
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
                                      color: _loginMethod == 'mobile' ? TutorSetuTeacherTheme.saffronOrange : Colors.transparent,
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
                            decoration: const InputDecoration(labelText: 'Email Address', hintText: 'e.g. educator@example.com', prefixIcon: Icon(Icons.email_outlined)),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _loginPassCtrl,
                            obscureText: _obscure,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              hintText: 'Enter your password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                                onPressed: () => setState(() => _obscure = !_obscure),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _showForgotPasswordModal,
                              child: const Text('Forgot Password?', style: TextStyle(color: TutorSetuTeacherTheme.saffronOrange, fontWeight: FontWeight.w700)),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: _loading ? null : _handleLogin,
                            child: _loading
                                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                : const Text('Sign In to Teacher Hub'),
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
                                color: TutorSetuTeacherTheme.successGreen.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: TutorSetuTeacherTheme.successGreen.withValues(alpha: 0.3)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.check_circle, size: 16, color: TutorSetuTeacherTheme.successGreen),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'OTP sent to +91 ${_mobileLoginCtrl.text.trim()}',
                                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: TutorSetuTeacherTheme.successGreen),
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
                        TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Educator Full Name', prefixIcon: Icon(Icons.person_outline))),
                        const SizedBox(height: 10),
                        TextField(controller: _mobileCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile Number (10-digit)', prefixIcon: Icon(Icons.phone_android))),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: 'Email Address',
                            prefixIcon: const Icon(Icons.email_outlined),
                            suffixIcon: _signupEmailVerified
                                ? const Icon(Icons.verified, color: TutorSetuTeacherTheme.successGreen)
                                : TextButton(
                                    onPressed: () async {
                                      if (_emailCtrl.text.trim().isEmpty) return;
                                      final res = await TeacherApiService.sendEmailOtp(_emailCtrl.text.trim(), purpose: 'Signup');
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
                                  final res = await TeacherApiService.verifyEmailOtp(_emailCtrl.text.trim(), _signupOtpCtrl.text.trim(), purpose: 'Signup');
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
                          controller: _passCtrl,
                          obscureText: _obscure,
                          decoration: const InputDecoration(labelText: 'Create Password (6+ chars)', prefixIcon: Icon(Icons.lock_outline)),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: TextField(controller: _stateCtrl, decoration: const InputDecoration(labelText: 'State', hintText: 'e.g. Uttar Pradesh'))),
                            const SizedBox(width: 10),
                            Expanded(child: TextField(controller: _cityCtrl, decoration: const InputDecoration(labelText: 'City', hintText: 'e.g. Lucknow'))),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(flex: 2, child: TextField(controller: _addressCtrl, decoration: const InputDecoration(labelText: 'Offline Batch Address / Locality', hintText: 'e.g. Gomti Nagar'))),
                            const SizedBox(width: 10),
                            Expanded(child: TextField(controller: _pincodeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Pincode', hintText: 'e.g. 226010'))),
                          ],
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _loading ? null : _handleRegister,
                          child: _loading
                              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Text('Create Teacher Account'),
                        ),
                      ],
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherPolicyPagesScreen())),
                        child: const Text('Educator Terms, Privacy & Payout Policy', style: TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted)),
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
  }
}
