import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import 'teacher_login_screen.dart';
import 'teacher_policy_pages_screen.dart';

class TeacherProfileScreen extends StatefulWidget {
  const TeacherProfileScreen({super.key});

  @override
  State<TeacherProfileScreen> createState() => _TeacherProfileScreenState();
}

class _TeacherProfileScreenState extends State<TeacherProfileScreen> {
  bool _loading = true;
  bool _saving = false;
  bool _uploadingDp = false;
  String? _photoUrl;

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

  String _teachingMode = 'Both';
  bool _demoAvailable = true;
  bool _demoIsFree = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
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
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await TeacherApiService.getProfile();
    final user = (res['user'] as Map?) ?? res;
    final prof = (res['profile'] as Map?) ?? res;

    _nameCtrl.text = (user['fullName'] ?? 'Ananya Sharma').toString();
    _mobileCtrl.text = (user['mobileNumber'] ?? '9876543210').toString();
    _emailCtrl.text = (user['email'] ?? 'ananya.sharma@tutorsetu.in').toString();
    _stateCtrl.text = (user['state'] ?? 'Uttar Pradesh').toString();
    _cityCtrl.text = (user['city'] ?? 'Kanpur').toString();
    _localityCtrl.text = (user['locality'] ?? 'Swaroop Nagar').toString();
    _pincodeCtrl.text = (user['pincode'] ?? '208002').toString();
    _batchAddrCtrl.text = (prof['offlineBatchAddress'] ?? 'Swaroop Nagar, Kanpur').toString();
    _qualCtrl.text = (prof['qualification'] ?? 'M.Sc. Mathematics, B.Ed.').toString();
    _expCtrl.text = (prof['experienceYears'] ?? '6').toString();
    _subjectsCtrl.text = (prof['subjectsCsv'] ?? prof['primarySubjects'] ?? 'Mathematics, Physics').toString();
    _classesCtrl.text = (prof['classesCsv'] ?? prof['targetClasses'] ?? 'Class 9, Class 10, JEE Mains').toString();
    _langsCtrl.text = (prof['languagesCsv'] ?? prof['languagesSpoken'] ?? 'Hindi, English').toString();
    _monthlyFeeCtrl.text = (prof['monthlyFee'] ?? '2500').toString();
    _sessionFeeCtrl.text = (prof['perSessionFee'] ?? '400').toString();
    _bioCtrl.text = (prof['bio'] ?? 'Passionate educator helping students master concepts from basics to exam excellence.').toString();
    _chatLimitCtrl.text = (prof['freeChatMessageLimit'] ?? '5').toString();
    _demoFeeCtrl.text = (prof['demoFee'] ?? '0').toString();
    _teachingMode = (prof['teachingMode'] ?? 'Both').toString();
    _demoAvailable = prof['demoAvailable'] != false;
    _demoIsFree = prof['demoIsFree'] != false;
    _photoUrl = prof['profilePhotoUrl']?.toString();

    if (mounted) setState(() => _loading = false);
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
      _photoUrl = url;
    }
    if (mounted) {
      setState(() => _uploadingDp = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Teacher DP Photo updated!')));
    }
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
    });
    if (mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(backgroundColor: TutorSetuTeacherTheme.successGreen, content: Text('Teacher profile & settings saved!')),
      );
    }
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
              onPressed: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const TeacherLoginScreen()), (_) => false),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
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
                                const SizedBox(width: 10),
                                Expanded(child: TextField(controller: _pincodeCtrl, decoration: const InputDecoration(labelText: 'Pincode'))),
                              ],
                            ),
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
                  ],
                ),
              ),
      ),
    );
  }
}
