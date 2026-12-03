import 'package:flutter/material.dart';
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
  bool _obscure = true;
  bool _loading = false;
  bool _signupEmailOtpSent = false;
  bool _signupEmailVerified = false;
  final _signupOtpCtrl = TextEditingController();

  final _loginEmailCtrl = TextEditingController(text: 'ananya.sharma@tutorsetu.in');
  final _loginPassCtrl = TextEditingController(text: 'TutorSetu@123');

  final _nameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _stateCtrl = TextEditingController(text: 'Uttar Pradesh');
  final _cityCtrl = TextEditingController(text: 'Kanpur');
  final _addressCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();

  @override
  void dispose() {
    _loginEmailCtrl.dispose();
    _loginPassCtrl.dispose();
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
    return ResponsiveWebContainer(
      child: Scaffold(
        backgroundColor: TutorSetuTeacherTheme.iceBackground,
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
                const Text(
                  'TutorSetu Teacher Partner',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: TutorSetuTeacherTheme.navyBlue),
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
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: TutorSetuTeacherTheme.softShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: TutorSetuTeacherTheme.iceBackground, borderRadius: BorderRadius.circular(12)),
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
                                    style: TextStyle(fontWeight: FontWeight.w800, color: _mode == 'login' ? Colors.white : TutorSetuTeacherTheme.navyBlue),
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
                                    style: TextStyle(fontWeight: FontWeight.w800, color: _mode == 'register' ? Colors.white : TutorSetuTeacherTheme.navyBlue),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_mode == 'login') ...[
                        TextField(
                          controller: _loginEmailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(labelText: 'Email Address', prefixIcon: Icon(Icons.email_outlined)),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _loginPassCtrl,
                          obscureText: _obscure,
                          decoration: InputDecoration(
                            labelText: 'Password',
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
                            Expanded(child: TextField(controller: _stateCtrl, decoration: const InputDecoration(labelText: 'State'))),
                            const SizedBox(width: 10),
                            Expanded(child: TextField(controller: _cityCtrl, decoration: const InputDecoration(labelText: 'City'))),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(flex: 2, child: TextField(controller: _addressCtrl, decoration: const InputDecoration(labelText: 'Offline Batch Address / Locality'))),
                            const SizedBox(width: 10),
                            Expanded(child: TextField(controller: _pincodeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Pincode'))),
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
                        onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const TeacherDashboardScreen())),
                        child: const Text('Explore Demo Mode (Offline Preview)', style: TextStyle(color: TutorSetuTeacherTheme.navyBlue, fontWeight: FontWeight.w700)),
                      ),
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
