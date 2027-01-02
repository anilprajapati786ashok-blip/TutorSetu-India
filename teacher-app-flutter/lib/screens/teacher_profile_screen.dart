import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import '../services/pincode_service.dart';
import 'teacher_login_screen.dart';
import 'teacher_policy_pages_screen.dart';
import 'manage_batches_live_screen.dart';
import 'teacher_content_studio_screen.dart';
import 'lead_inbox_screen.dart';

class TeacherProfileScreen extends StatefulWidget {
  const TeacherProfileScreen({super.key});

  @override
  State<TeacherProfileScreen> createState() => _TeacherProfileScreenState();
}

class _TeacherProfileScreenState extends State<TeacherProfileScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  bool _loading = true;
  bool _saving = false;
  bool _uploadingDp = false;
  bool _lookingUpPin = false;
  List<String> _pinAreas = [];
  String? _photoUrl;

  List<dynamic> _myBatches = [];
  List<dynamic> _myMaterials = [];
  List<dynamic> _myTests = [];

  final _nameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _localityCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();
  final _batchAddrCtrl = TextEditingController();
  final _qualCtrl = TextEditingController();
  final _expCtrl = TextEditingController();
  final _subjectsCtrl = TextEditingController();
  final _classesCtrl = TextEditingController();
  final _langsCtrl = TextEditingController();
  final _monthlyFeeCtrl = TextEditingController();
  final _sessionFeeCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  final _chatLimitCtrl = TextEditingController(text: '5');
  final _demoFeeCtrl = TextEditingController(text: '0');
  final _payUpiCtrl = TextEditingController();
  final _payPhoneCtrl = TextEditingController();
  final _payMsgCtrl = TextEditingController();
  String? _paymentQrUrl;
  bool _uploadingQr = false;
  String? _resumeUrl;
  String? _resumeName;
  bool _uploadingResume = false;

  String _teachingMode = 'Both';
  bool _demoAvailable = true;
  bool _demoIsFree = true;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 6, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _nameCtrl.dispose();
    _mobileCtrl.dispose();
    _emailCtrl.dispose();
    _stateCtrl.dispose();
    _cityCtrl.dispose();
    _localityCtrl.dispose();
    _pincodeCtrl.dispose();
    _batchAddrCtrl.dispose();
    _qualCtrl.dispose();
    _expCtrl.dispose();
    _subjectsCtrl.dispose();
    _classesCtrl.dispose();
    _langsCtrl.dispose();
    _monthlyFeeCtrl.dispose();
    _sessionFeeCtrl.dispose();
    _bioCtrl.dispose();
    _chatLimitCtrl.dispose();
    _demoFeeCtrl.dispose();
    _payUpiCtrl.dispose();
    _payPhoneCtrl.dispose();
    _payMsgCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await TeacherApiService.getProfile();
    final batches = await TeacherApiService.getMyBatches();
    final mats = await TeacherApiService.getMyStudyMaterials();
    final tests = await TeacherApiService.getMyMockTests();
    final user = (res['user'] as Map?) ?? res;
    final prof = (res['profile'] as Map?) ?? res;

    _nameCtrl.text = (user['fullName'] ?? '').toString();
    _mobileCtrl.text = (user['mobileNumber'] ?? '').toString();
    _emailCtrl.text = (user['email'] ?? '').toString();
    _stateCtrl.text = (user['state'] ?? '').toString();
    _cityCtrl.text = (user['city'] ?? '').toString();
    _localityCtrl.text = (user['locality'] ?? '').toString();
    _pincodeCtrl.text = (user['pincode'] ?? '').toString();
    _batchAddrCtrl.text = (prof['offlineBatchAddress'] ?? '').toString();
    _qualCtrl.text = (prof['qualification'] ?? '').toString();
    _expCtrl.text = (prof['experienceYears'] ?? '0').toString();
    _subjectsCtrl.text = (prof['subjectsCsv'] ?? prof['primarySubjects'] ?? '').toString();
    _classesCtrl.text = (prof['classesCsv'] ?? prof['targetClasses'] ?? '').toString();
    _langsCtrl.text = (prof['languagesCsv'] ?? prof['languagesSpoken'] ?? 'Hindi, English').toString();
    _monthlyFeeCtrl.text = (prof['monthlyFee'] ?? '2000').toString();
    _sessionFeeCtrl.text = (prof['perSessionFee'] ?? '300').toString();
    _bioCtrl.text = (prof['bio'] ?? '').toString();
    _chatLimitCtrl.text = (prof['freeChatMessageLimit'] ?? '5').toString();
    _demoFeeCtrl.text = (prof['demoFee'] ?? '0').toString();
    _teachingMode = (prof['teachingMode'] ?? 'Both').toString();
    _demoAvailable = prof['demoAvailable'] != false;
    _demoIsFree = prof['demoIsFree'] != false;
    _photoUrl = prof['profilePhotoUrl']?.toString();
    _paymentQrUrl = prof['paymentQrUrl']?.toString();
    final upi = (prof['paymentUpiId'] ?? '').toString().trim();
    _payUpiCtrl.text = (upi == 'punee98395@barodampay') ? '' : upi;
    final phone = (prof['paymentPhone'] ?? '').toString().trim();
    _payPhoneCtrl.text = (phone == '9005719111') ? '' : phone;
    final pMsg = (prof['paymentApprovalMessage'] ?? '').toString().trim();
    _payMsgCtrl.text = pMsg;
    _resumeUrl = prof['resumeUrl']?.toString();

    if (mounted) {
      setState(() {
        _myBatches = batches;
        _myMaterials = mats;
        _myTests = tests;
        _loading = false;
      });
    }
  }

  Future<void> _pickAndUploadDp() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
    final f = picked.files.first;
    setState(() => _uploadingDp = true);
    final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'profiles');
    final url = res['url']?.toString();
    if (url != null) {
      await TeacherApiService.updateProfilePhoto(url);
      final sep = url.contains('?') ? '&' : '?';
      _photoUrl = '$url${sep}v=${DateTime.now().millisecondsSinceEpoch}';
    }
    if (mounted) {
      setState(() => _uploadingDp = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Teacher DP Photo updated!')));
    }
  }

  Future<void> _onPincodeChanged(String val) async {
    final pin = val.trim();
    if (pin.length != 6 || !RegExp(r'^\d{6}$').hasMatch(pin)) return;
    setState(() => _lookingUpPin = true);
    final res = await PincodeService.lookup(pin);
    if (!mounted) return;
    setState(() {
      _lookingUpPin = false;
      if (res != null) {
        if (res.state.isNotEmpty) _stateCtrl.text = res.state;
        if (res.district.isNotEmpty) _cityCtrl.text = res.district;
        _pinAreas = res.areas;
        if (_pinAreas.isNotEmpty && !_pinAreas.contains(_localityCtrl.text.trim())) {
          _localityCtrl.text = _pinAreas.first;
        }
      }
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await TeacherApiService.updateFullProfile({
      'fullName': _nameCtrl.text.trim(),
      'mobileNumber': _mobileCtrl.text.trim(),
      'email': _emailCtrl.text.trim(),
      'state': _stateCtrl.text.trim(),
      'city': _cityCtrl.text.trim(),
      'locality': _localityCtrl.text.trim(),
      'pincode': _pincodeCtrl.text.trim(),
      'offlineBatchAddress': _batchAddrCtrl.text.trim(),
      'qualification': _qualCtrl.text.trim(),
      'experienceYears': double.tryParse(_expCtrl.text) ?? 5,
      'subjectsCsv': _subjectsCtrl.text.trim(),
      'classesCsv': _classesCtrl.text.trim(),
      'languagesCsv': _langsCtrl.text.trim(),
      'teachingMode': _teachingMode,
      'monthlyFee': double.tryParse(_monthlyFeeCtrl.text) ?? 2500,
      'perSessionFee': double.tryParse(_sessionFeeCtrl.text) ?? 400,
      'travelRadiusKm': 5,
      'bio': _bioCtrl.text.trim(),
      'demoAvailable': _demoAvailable,
      'demoIsFree': _demoIsFree,
      'demoFee': _demoIsFree ? 0 : (double.tryParse(_demoFeeCtrl.text) ?? 99),
      'freeChatMessageLimit': int.tryParse(_chatLimitCtrl.text) ?? 5,
      'profilePhotoUrl': _photoUrl,
      'resumeUrl': _resumeUrl,
    });
    await TeacherApiService.updatePaymentSettings({
      'paymentQrUrl': _paymentQrUrl ?? '',
      'paymentUpiId': _payUpiCtrl.text.trim(),
      'paymentPhone': _payPhoneCtrl.text.trim(),
      'paymentApprovalMessage': _payMsgCtrl.text.trim(),
    });
    if (mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(backgroundColor: TutorSetuTeacherTheme.successGreen, content: Text('Teacher profile & settings saved!')),
      );
    }
  }

  Future<void> _confirmAndLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Out?'),
        content: const Text('Are you sure you want to log out of your TutorSetu Teacher account?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await TeacherApiService.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const TeacherLoginScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Teacher Profile & Settings'),
          actions: [
            IconButton(
              icon: const Icon(Icons.policy_outlined),
              tooltip: 'Policies',
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherPolicyPagesScreen())),
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              tooltip: 'Sign Out',
              onPressed: _confirmAndLogout,
            ),
          ],
          bottom: TabBar(
            controller: _tabCtrl,
            isScrollable: true,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: TutorSetuTeacherTheme.saffronOrange,
            tabs: const [
              Tab(text: 'Profile & Settings'),
              Tab(text: 'Batches & Playlists'),
              Tab(text: 'Demo Classes'),
              Tab(text: 'Notes & Syllabus'),
              Tab(text: 'Test Series'),
              Tab(text: 'Live Classes'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabCtrl,
                children: [
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                    // Profile Header Card
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(gradient: TutorSetuTeacherTheme.heroGradient, borderRadius: BorderRadius.circular(18)),
                      child: Row(
                        children: [
                          Stack(
                            children: [
                              TeacherAvatar(name: _nameCtrl.text, photoUrl: _photoUrl, radius: 34),
                              Positioned(
                                right: -4,
                                bottom: -4,
                                child: CircleAvatar(
                                  radius: 14,
                                  backgroundColor: TutorSetuTeacherTheme.saffronOrange,
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    icon: _uploadingDp
                                        ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                        : const Icon(Icons.camera_alt, size: 15, color: Colors.white),
                                    onPressed: _uploadingDp ? null : _pickAndUploadDp,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_nameCtrl.text, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                                Text(_emailCtrl.text, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                                Text(_qualCtrl.text, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Contact & Address Details
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Personal & Batch Contact Details', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                            const SizedBox(height: 10),
                            TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(child: TextField(controller: _mobileCtrl, decoration: const InputDecoration(labelText: 'Contact Phone'))),
                                const SizedBox(width: 10),
                                Expanded(child: TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Contact Email'))),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TextField(controller: _batchAddrCtrl, decoration: const InputDecoration(labelText: 'Offline Batch / Coaching Address')),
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
                                Expanded(
                                  child: TextField(
                                    controller: _pincodeCtrl,
                                    keyboardType: TextInputType.number,
                                    maxLength: 6,
                                    onChanged: _onPincodeChanged,
                                    decoration: InputDecoration(
                                      labelText: 'Pincode (Auto-fills)',
                                      counterText: '',
                                      suffixIcon: _lookingUpPin
                                          ? const Padding(
                                              padding: EdgeInsets.all(12),
                                              child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                                            )
                                          : null,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(flex: 2, child: TextField(controller: _localityCtrl, decoration: const InputDecoration(labelText: 'Area / Locality'))),
                              ],
                            ),
                            if (_pinAreas.length > 1) ...[
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                initialValue: _pinAreas.contains(_localityCtrl.text.trim()) ? _localityCtrl.text.trim() : _pinAreas.first,
                                decoration: const InputDecoration(labelText: 'Select Post Office / Area'),
                                items: _pinAreas.map((a) => DropdownMenuItem(value: a, child: Text(a, overflow: TextOverflow.ellipsis))).toList(),
                                onChanged: (v) {
                                  if (v != null) setState(() => _localityCtrl.text = v);
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Teaching & Fee Details
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Teaching Expertise & Fees', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                            const SizedBox(height: 10),
                            TextField(controller: _qualCtrl, decoration: const InputDecoration(labelText: 'Qualification (e.g. M.Sc., B.Ed., IIT)')),
                            const SizedBox(height: 10),
                            TextField(controller: _subjectsCtrl, decoration: const InputDecoration(labelText: 'Subjects Taught (comma-separated)')),
                            const SizedBox(height: 10),
                            TextField(controller: _classesCtrl, decoration: const InputDecoration(labelText: 'Categories / Classes (Class 1-12, JEE, NEET, UPSC, SSC)')),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(child: TextField(controller: _monthlyFeeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Monthly Fee (₹)'))),
                                const SizedBox(width: 10),
                                Expanded(child: TextField(controller: _expCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Experience (Yrs)'))),
                              ],
                            ),
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              initialValue: ['Both', 'Online', 'Offline'].contains(_teachingMode) ? _teachingMode : 'Both',
                              decoration: const InputDecoration(labelText: 'Teaching Mode'),
                              items: const [
                                DropdownMenuItem(value: 'Both', child: Text('Online & Home/Batch (Both)')),
                                DropdownMenuItem(value: 'Online', child: Text('Online Only')),
                                DropdownMenuItem(value: 'Offline', child: Text('Offline / Home Tuition Only')),
                              ],
                              onChanged: (v) => setState(() => _teachingMode = v ?? 'Both'),
                            ),
                            const SizedBox(height: 10),
                            TextField(controller: _bioCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Teacher Bio')),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Demo Class & Free Chat Limit Settings
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Demo Class & Student Chat Controls', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Demo Class Available'),
                              value: _demoAvailable,
                              activeThumbColor: TutorSetuTeacherTheme.saffronOrange,
                              onChanged: (v) => setState(() => _demoAvailable = v),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Offer Demo Class for FREE'),
                              subtitle: const Text('Turn off to charge a custom Demo Class fee'),
                              value: _demoIsFree,
                              activeThumbColor: TutorSetuTeacherTheme.successGreen,
                              onChanged: (v) => setState(() => _demoIsFree = v),
                            ),
                            if (!_demoIsFree)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: TextField(
                                  controller: _demoFeeCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(labelText: 'Paid Demo Class Fee (₹)'),
                                ),
                              ),
                            TextField(
                              controller: _chatLimitCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Free Chat Message Limit (Non-Premium Students)',
                                helperText: 'Students with TutorSetu App Premium bypass this limit.',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Your Payout UPI ID & QR (For Admin Payouts)',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: TutorSetuTeacherTheme.navyBlue),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Your UPI ID & QR are used by Admin to transfer your earnings after commission.',
                              style: TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted),
                            ),
                            const SizedBox(height: 12),
                            if ((_paymentQrUrl == null || _paymentQrUrl!.isEmpty) && _payUpiCtrl.text.trim().isEmpty)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF4F7FC),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: TutorSetuTeacherTheme.navyBlue.withValues(alpha: 0.2)),
                                ),
                                child: const Column(
                                  children: [
                                    Icon(Icons.qr_code_2, size: 42, color: TutorSetuTeacherTheme.navyBlue),
                                    SizedBox(height: 6),
                                    Text(
                                      'Upload your UPI QR for Admin payouts',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: TutorSetuTeacherTheme.navyBlue),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Center(
                                child: Container(
                                  width: 250,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: TutorSetuTeacherTheme.navyBlue.withValues(alpha: 0.16)),
                                    boxShadow: TutorSetuTeacherTheme.softShadow,
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    children: [
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
                                        color: TutorSetuTeacherTheme.navyBlue,
                                        child: const Text(
                                          'TEACHER PAYOUT UPI / QR',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.7),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(8),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius: BorderRadius.circular(12),
                                                border: Border.all(color: Colors.grey.shade200),
                                              ),
                                              child: (_paymentQrUrl != null && _paymentQrUrl!.isNotEmpty)
                                                  ? ClipRRect(
                                                      borderRadius: BorderRadius.circular(8),
                                                      child: Image.network(
                                                        TeacherApiService.resolveFileUrl(_paymentQrUrl!),
                                                        height: 145,
                                                        width: 145,
                                                        fit: BoxFit.contain,
                                                        errorBuilder: (_, __, ___) => QrImageView(
                                                          data: 'upi://pay?pa=${Uri.encodeComponent(_payUpiCtrl.text.trim())}&pn=${Uri.encodeComponent(_nameCtrl.text.trim().isEmpty ? 'TutorSetu Teacher' : _nameCtrl.text.trim())}&cu=INR',
                                                          size: 145,
                                                        ),
                                                      ),
                                                    )
                                                  : QrImageView(
                                                      data: 'upi://pay?pa=${Uri.encodeComponent(_payUpiCtrl.text.trim())}&pn=${Uri.encodeComponent(_nameCtrl.text.trim().isEmpty ? 'TutorSetu Teacher' : _nameCtrl.text.trim())}&cu=INR',
                                                      size: 145,
                                                    ),
                                            ),
                                            if (_payUpiCtrl.text.trim().isNotEmpty) ...[
                                              const SizedBox(height: 8),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFF4F7FC),
                                                  borderRadius: BorderRadius.circular(20),
                                                  border: Border.all(color: TutorSetuTeacherTheme.navyBlue.withValues(alpha: 0.14)),
                                                ),
                                                child: Text(
                                                  _payUpiCtrl.text.trim(),
                                                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: TutorSetuTeacherTheme.navyBlue),
                                                ),
                                              ),
                                            ],
                                            if (_payPhoneCtrl.text.trim().isNotEmpty) ...[
                                              const SizedBox(height: 5),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                                decoration: BoxDecoration(color: const Color(0xFFFFF4E5), borderRadius: BorderRadius.circular(12)),
                                                child: Text(
                                                  'Phone: ${_payPhoneCtrl.text.trim()}',
                                                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: TutorSetuTeacherTheme.saffronOrange),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _uploadingQr
                                  ? null
                                  : () async {
                                      final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                                      if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                                      setState(() => _uploadingQr = true);
                                      final f = picked.files.first;
                                      final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'documents');
                                      if (mounted) {
                                        setState(() {
                                          _paymentQrUrl = res['url']?.toString();
                                          _uploadingQr = false;
                                        });
                                      }
                                    },
                              icon: const Icon(Icons.qr_code_2),
                              label: Text(_uploadingQr ? 'Uploading QR...' : 'Upload your UPI QR for Admin payouts'),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _payUpiCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Your UPI ID',
                                hintText: 'e.g. name@oksbi',
                                prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _payPhoneCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'Your Payout Contact Number',
                                hintText: 'e.g. 9876543210',
                                prefixIcon: Icon(Icons.phone_android),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Verification Documents (Govt ID, Qualification & Resume PDF)',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: TutorSetuTeacherTheme.navyBlue),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Upload your Resume/CV (PDF) along with Govt ID & Qualification Certificate for Admin verification.',
                              style: TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _uploadingResume
                                  ? null
                                  : () async {
                                      final picked = await FilePicker.platform.pickFiles(
                                        type: FileType.custom,
                                        allowedExtensions: ['pdf'],
                                        withData: true,
                                      );
                                      if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                                      setState(() => _uploadingResume = true);
                                      final f = picked.files.first;
                                      final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'documents');
                                      final url = res['url']?.toString();
                                      if (url != null && url.isNotEmpty) {
                                        await TeacherApiService.uploadDocument('Resume', url);
                                      }
                                      if (mounted) {
                                        setState(() {
                                          _resumeUrl = url;
                                          _resumeName = f.name;
                                          _uploadingResume = false;
                                        });
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Resume/CV (PDF) uploaded for Admin verification!')),
                                        );
                                      }
                                    },
                              icon: const Icon(Icons.picture_as_pdf_outlined),
                              label: Text(_uploadingResume
                                  ? 'Uploading Resume...'
                                  : (_resumeName ?? ((_resumeUrl != null && _resumeUrl!.isNotEmpty) ? 'Resume PDF Uploaded ✓ (Tap to Replace)' : 'Upload Resume / CV (PDF)'))),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'], withData: true);
                                    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                                    final f = picked.files.first;
                                    final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'documents');
                                    final url = res['url']?.toString();
                                    if (url != null && url.isNotEmpty) {
                                      await TeacherApiService.uploadDocument('GovernmentID', url);
                                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Govt ID uploaded!')));
                                    }
                                  },
                                  icon: const Icon(Icons.badge_outlined, size: 16),
                                  label: const Text('Upload Govt ID'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'], withData: true);
                                    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                                    final f = picked.files.first;
                                    final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'documents');
                                    final url = res['url']?.toString();
                                    if (url != null && url.isNotEmpty) {
                                      await TeacherApiService.uploadDocument('QualificationCertificate', url);
                                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Qualification Certificate uploaded!')));
                                    }
                                  },
                                  icon: const Icon(Icons.school_outlined, size: 16),
                                  label: const Text('Upload Qualification'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(_saving ? 'Saving...' : 'Save Teacher Profile & Settings'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherPolicyPagesScreen())),
                      icon: const Icon(Icons.policy_outlined),
                      label: const Text('View Terms, Privacy & Safety Policies'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.redAccent),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: _confirmAndLogout,
                      icon: const Icon(Icons.logout),
                      label: const Text('Log Out', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
                  ),
                  // Tab 2: Batches & Playlists
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageBatchesLiveScreen())).then((_) => _load()),
                        icon: const Icon(Icons.add),
                        label: const Text('Create / Manage Batches & Subject Playlists'),
                      ),
                      const SizedBox(height: 12),
                      if (_myBatches.isEmpty)
                        const Card(child: Padding(padding: EdgeInsets.all(20), child: Text('No batches created yet. Tap above to create your first batch!')))
                      else
                        ..._myBatches.map((b) => Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: Material(
                                color: Colors.transparent,
                                child: ListTile(
                                  title: Text((b['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                                  subtitle: Text('${b['subject']} • ₹${b['monthlyFee'] ?? 0}/mo • ${b['scheduleText'] ?? ''}'),
                                  trailing: const Icon(Icons.arrow_forward_ios, size: 15),
                                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageBatchesLiveScreen())).then((_) => _load()),
                                ),
                              ),
                            )),
                    ],
                  ),
                  // Tab 3: Demo Classes
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Demo Class Configuration', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                              const SizedBox(height: 6),
                              Text(_demoIsFree ? 'Status: FREE Demo Class Enabled' : 'Status: Paid Demo Class (₹${_demoFeeCtrl.text})'),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LeadInboxScreen())),
                                icon: const Icon(Icons.inbox_outlined),
                                label: const Text('Manage Incoming Demo Requests'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  // Tab 4: Notes & Syllabus
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherContentStudioScreen(initialTab: 0))).then((_) => _load()),
                        icon: const Icon(Icons.upload_file),
                        label: const Text('+ Publish Notes / Syllabus / PYQs'),
                      ),
                      const SizedBox(height: 12),
                      if (_myMaterials.isEmpty)
                        const Card(child: Padding(padding: EdgeInsets.all(20), child: Text('No notes or syllabus uploaded yet.')))
                      else
                        ..._myMaterials.map((m) => Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: Material(
                                color: Colors.transparent,
                                child: ListTile(
                                  title: Text((m['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                                  subtitle: Text('${m['subject']} • ${m['isFreeTier'] == true ? 'FREE' : '₹${m['price']}'}'),
                                ),
                              ),
                            )),
                    ],
                  ),
                  // Tab 5: Test Series
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TeacherContentStudioScreen(initialTab: 1))).then((_) => _load()),
                        icon: const Icon(Icons.quiz_outlined),
                        label: const Text('+ Create Digital Mock Test / Test Series'),
                      ),
                      const SizedBox(height: 12),
                      if (_myTests.isEmpty)
                        const Card(child: Padding(padding: EdgeInsets.all(20), child: Text('No mock tests created yet.')))
                      else
                        ..._myTests.map((t) => Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: Material(
                                color: Colors.transparent,
                                child: ListTile(
                                  title: Text((t['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                                  subtitle: Text('${t['subject']} • ${t['durationMinutes']} mins • ${t['isFree'] == true ? 'FREE' : '₹${t['price']}'}'),
                                ),
                              ),
                            )),
                    ],
                  ),
                  // Tab 6: Live Classes
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManageBatchesLiveScreen())),
                        icon: const Icon(Icons.podcasts),
                        label: const Text('Go Live / Schedule YouTube Unlisted Class'),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}
