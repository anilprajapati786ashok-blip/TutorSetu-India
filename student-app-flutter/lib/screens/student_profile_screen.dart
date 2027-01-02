import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import '../services/pincode_service.dart';
import '../widgets/safe_youtube_player.dart';
import 'mock_test_quiz_screen.dart';
import 'tutor_detail_screen.dart';
import 'splash_login_screen.dart';
import 'lecture_player_screen.dart';

class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({super.key});

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  bool _loading = true;
  bool _saving = false;
  bool _uploadingDp = false;
  bool _lookingUpPin = false;
  List<String> _pinAreas = [];

  Map<String, dynamic> _profile = {};
  List<dynamic> _starredTeachers = [];
  List<dynamic> _subscriptions = [];
  List<dynamic> _downloads = [];

  final _nameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _classCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _nameCtrl.dispose();
    _mobileCtrl.dispose();
    _stateCtrl.dispose();
    _cityCtrl.dispose();
    _areaCtrl.dispose();
    _pincodeCtrl.dispose();
    _emailCtrl.dispose();
    _classCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    final prof = await ApiService.getStudentProfile();
    final starred = await ApiService.getStarredTeachers();
    final subs = await ApiService.getMySubscriptions();
    final dls = await ApiService.getInAppDownloads();

    if (!mounted) return;
    _nameCtrl.text = (prof['fullName'] ?? '').toString();
    _mobileCtrl.text = (prof['mobileNumber'] ?? '').toString();
    _stateCtrl.text = (prof['state'] ?? '').toString();
    _cityCtrl.text = (prof['city'] ?? '').toString();
    _areaCtrl.text = (prof['locality'] ?? '').toString();
    _pincodeCtrl.text = (prof['pincode'] ?? '').toString();
    _emailCtrl.text = (prof['email'] ?? '').toString();
    _classCtrl.text = (prof['classGrade'] ?? 'Class 10').toString();

    setState(() {
      _profile = prof;
      _starredTeachers = starred;
      _subscriptions = subs;
      _downloads = dls;
      _loading = false;
    });
  }

  Future<void> _uploadDp() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
    final f = picked.files.first;
    setState(() => _uploadingDp = true);
    final res = await ApiService.uploadFile(f.bytes!, f.name, 'profiles');
    final url = res['url']?.toString();
    if (url != null) {
      _profile['profilePhotoUrl'] = url;
      await ApiService.updateStudentProfile({
        'fullName': _nameCtrl.text.trim(),
        'mobileNumber': _mobileCtrl.text.trim(),
        'state': _stateCtrl.text.trim(),
        'city': _cityCtrl.text.trim(),
        'locality': _areaCtrl.text.trim(),
        'pincode': _pincodeCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'classGrade': _classCtrl.text.trim(),
        'profilePhotoUrl': url,
      });
    }
    if (mounted) {
      setState(() => _uploadingDp = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile photo updated!')));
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
        if (_pinAreas.isNotEmpty && !_pinAreas.contains(_areaCtrl.text.trim())) {
          _areaCtrl.text = _pinAreas.first;
        }
      }
    });
  }

  Future<void> _saveProfile() async {
    setState(() => _saving = true);
    await ApiService.updateStudentProfile({
      'fullName': _nameCtrl.text.trim(),
      'mobileNumber': _mobileCtrl.text.trim(),
      'state': _stateCtrl.text.trim(),
      'city': _cityCtrl.text.trim(),
      'locality': _areaCtrl.text.trim(),
      'pincode': _pincodeCtrl.text.trim(),
      'email': _emailCtrl.text.trim(),
      'classGrade': _classCtrl.text.trim(),
      'profilePhotoUrl': _profile['profilePhotoUrl'],
    });
    if (mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(backgroundColor: TutorSetuTheme.successGreen, content: Text('Student profile saved!')),
      );
    }
  }

  void _shareAppInvite() {
    final code = _profile['referralCode'] ?? 'TS5001SETU';
    final msg = 'Join TutorSetu India for Verified Home & Online Tutors, Live Batches & Mock Tests! Use my invite code $code: https://tutorsetu.in/app';
    Clipboard.setData(ClipboardData(text: msg));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Invite link copied to clipboard! Share with friends ($code).')),
    );
  }

  Future<void> _confirmAndLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Out?'),
        content: const Text('Are you sure you want to log out of your TutorSetu Student account?'),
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
    await ApiService.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const SplashLoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Student Profile'),
          actions: [
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Refer & Share App',
              onPressed: _shareAppInvite,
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
            indicatorColor: TutorSetuTheme.saffronOrange,
            tabs: const [
              Tab(text: 'Edit Profile'),
              Tab(text: 'Starred Teachers'),
              Tab(text: 'My Subscriptions'),
              Tab(text: 'My Downloads'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabCtrl,
                children: [
                  _buildEditProfileTab(),
                  _buildStarredTeachersTab(),
                  _buildSubscriptionsTab(),
                  _buildInAppDownloadsTab(),
                ],
              ),
      ),
    );
  }

  Widget _buildEditProfileTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: TutorSetuTheme.heroGradient,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Stack(
                  children: [
                    TutorAvatar(
                      name: _nameCtrl.text.isEmpty ? 'Student' : _nameCtrl.text,
                      photoUrl: _profile['profilePhotoUrl']?.toString(),
                      radius: 34,
                    ),
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: TutorSetuTheme.saffronOrange,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: _uploadingDp
                              ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Icon(Icons.camera_alt, size: 15, color: Colors.white),
                          onPressed: _uploadingDp ? null : _uploadDp,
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
                      const SizedBox(height: 3),
                      Text(_emailCtrl.text, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: _profile['hasUnlimitedChat'] == true ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _profile['hasUnlimitedChat'] == true ? 'App Premium Active ★' : 'Standard Free Plan',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                  const SizedBox(height: 10),
                  TextField(controller: _mobileCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile Number')),
                  const SizedBox(height: 10),
                  TextField(controller: _emailCtrl, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email Address')),
                  const SizedBox(height: 10),
                  TextField(controller: _classCtrl, decoration: const InputDecoration(labelText: 'Class / Target Exam')),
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
                            labelText: 'Pincode (Auto-fills address)',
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
                      Expanded(flex: 2, child: TextField(controller: _areaCtrl, decoration: const InputDecoration(labelText: 'Area / Locality'))),
                    ],
                  ),
                  if (_pinAreas.length > 1) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: _pinAreas.contains(_areaCtrl.text.trim()) ? _areaCtrl.text.trim() : _pinAreas.first,
                      decoration: const InputDecoration(labelText: 'Select Post Office / Area'),
                      items: _pinAreas.map((a) => DropdownMenuItem(value: a, child: Text(a, overflow: TextOverflow.ellipsis))).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _areaCtrl.text = v);
                      },
                    ),
                  ],
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _saving ? null : _saveProfile,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Saving...' : 'Save Profile Changes'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _shareAppInvite,
                    icon: const Icon(Icons.card_giftcard),
                    label: const Text('Refer & Share TutorSetu App with Friends'),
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
          ),
        ],
      ),
    );
  }

  Widget _buildStarredTeachersTab() {
    if (_starredTeachers.isEmpty) {
      return const EmptyStateIllustration(
        icon: Icons.star_border_rounded,
        title: 'No Starred Teachers Yet',
        subtitle: 'Tap the ★ icon on any Teacher Profile to bookmark them here for quick access.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _starredTeachers.length,
      itemBuilder: (ctx, i) {
        final t = _starredTeachers[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: Colors.transparent,
            child: ListTile(
              leading: TutorAvatar(name: (t['fullName'] ?? 'T').toString(), photoUrl: t['profilePhotoUrl']?.toString(), radius: 22),
              title: Text((t['fullName'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${t['subjectsCsv'] ?? ''} • ${t['city'] ?? ''} • ★ ${t['ratingAvg'] ?? 4.8}'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 15),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TutorDetailScreen(teacherId: (t['teacherId'] as num).toInt()))),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSubscriptionsTab() {
    if (_subscriptions.isEmpty) {
      return const EmptyStateIllustration(
        icon: Icons.subscriptions_outlined,
        title: 'No Active Subscriptions',
        subtitle: 'Batches, Subject Courses, Notes, Test Series & App Premium passes you purchase will appear here.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _subscriptions.length,
      itemBuilder: (ctx, i) {
        final s = _subscriptions[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: Colors.transparent,
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: TutorSetuTheme.orangeLight,
                child: Icon(Icons.workspace_premium, color: TutorSetuTheme.saffronOrange),
              ),
              title: Text((s['itemTitle'] ?? s['itemType'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${s['itemType']} • Paid ₹${s['amountPaid'] ?? 0} • Ref: ${s['paymentReference'] ?? 'RZP_TS'}'),
              trailing: s['teacherId'] != null
                  ? TextButton(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TutorDetailScreen(teacherId: (s['teacherId'] as num).toInt()))),
                      child: const Text('Open'),
                    )
                  : const VerifiedTrustBadge(label: 'Active'),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInAppDownloadsTab() {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: const TabBar(
              labelColor: TutorSetuTheme.navyBlue,
              unselectedLabelColor: TutorSetuTheme.textMuted,
              indicatorColor: TutorSetuTheme.saffronOrange,
              tabs: [
                Tab(text: 'Videos'),
                Tab(text: 'Notes & Syllabus'),
                Tab(text: 'Test Series'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildDownloadCategoryList('Videos'),
                _buildDownloadCategoryList('Notes'),
                _buildDownloadCategoryList('TestSeries'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadCategoryList(String cat) {
    final items = _downloads.where((d) => (d['category'] ?? '').toString() == cat).toList();
    if (items.isEmpty) {
      return EmptyStateIllustration(
        icon: Icons.download_done_rounded,
        title: 'No In-App $cat Saved',
        subtitle: 'Tap "Save to In-App Downloads" on any video, note, or test series to access it inside your profile.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final d = items[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: Colors.transparent,
            child: ListTile(
              leading: const Icon(Icons.offline_pin, color: TutorSetuTheme.successGreen),
              title: Text((d['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Teacher: ${d['teacherName'] ?? 'TutorSetu'} • Saved inside App'),
              trailing: OutlinedButton(
                onPressed: () {
                  final title = (d['title'] ?? 'Resource').toString();
                  final rawUrl = (d['fileUrl'] ?? '').toString();
                  final resolvedUrl = ApiService.resolveMediaUrl(rawUrl);

                  if (cat == 'Videos') {
                    if (resolvedUrl.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Video URL unavailable.')));
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => LecturePlayerScreen(
                          title: title,
                          videoUrlOrId: resolvedUrl,
                          teacherName: (d['teacherName'] ?? 'TutorSetu Faculty').toString(),
                        ),
                      ),
                    );
                  } else if (cat == 'TestSeries') {
                    int? tid = (d['itemId'] as num?)?.toInt();
                    if (tid == null) {
                      final m = RegExp(r'/tests/(\d+)').firstMatch(rawUrl);
                      if (m != null) tid = int.tryParse(m.group(1)!);
                    }
                    if (tid != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => MockTestQuizScreen(testId: tid!, title: title, durationMinutes: 30)),
                      );
                    } else if (resolvedUrl.isNotEmpty) {
                      showInAppPdfDialog(context, url: resolvedUrl, title: title);
                    }
                  } else {
                    if (resolvedUrl.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PDF file URL unavailable.')));
                      return;
                    }
                    showInAppPdfDialog(context, url: resolvedUrl, title: title);
                  }
                },
                child: const Text('Open'),
              ),
            ),
          ),
        );
      },
    );
  }
}
