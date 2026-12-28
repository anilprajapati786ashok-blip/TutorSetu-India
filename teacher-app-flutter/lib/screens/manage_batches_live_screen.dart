import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import 'availability_and_docs_screen.dart';
import 'digital_classroom_screen.dart';

class ManageBatchesLiveScreen extends StatefulWidget {
  const ManageBatchesLiveScreen({super.key});

  @override
  State<ManageBatchesLiveScreen> createState() => _ManageBatchesLiveScreenState();
}

class _ManageBatchesLiveScreenState extends State<ManageBatchesLiveScreen> {
  final _titleCtrl = TextEditingController();
  final _youtubeUrlCtrl = TextEditingController();
  final _zoomUrlCtrl = TextEditingController();
  final _zoomPassCtrl = TextEditingController();
  final _summaryCtrl = TextEditingController();
  final _durationCtrl = TextEditingController();
  String _meetingPlatform = 'InAppClassroom'; // 'InAppClassroom' | 'Zoom' | 'YouTube'
  bool _isLiveNow = true;
  bool _submitting = false;
  bool _uploadingPdf = false;
  bool _uploadingSessionThumb = false;
  String? _notesPdfUrl;
  String? _notesPdfName;
  String? _sessionThumbUrl;
  String? _sessionThumbName;

  List<dynamic> _myBatches = [];
  List<dynamic> _homeStudents = [];
  int _selectedBatchId = 1;
  String _verificationStatus = 'Draft';

  Future<bool> _confirmDelete(String label) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Delete'),
        content: Text('Delete "$label"? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return res == true;
  }

  Widget _thumbBox(String? rawUrl, {double width = 56, double height = 56}) {
    final resolved = TeacherApiService.resolveFileUrl(rawUrl);
    if (resolved.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          resolved,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _thumbFallback(width: width, height: height),
        ),
      );
    }
    return _thumbFallback(width: width, height: height);
  }

  Widget _thumbFallback({double width = 56, double height = 56}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [TutorSetuTeacherTheme.navyBlue, Color(0xFF1D4ED8)]),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.cast_for_education, color: Colors.white, size: 24),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadBatches();
  }

  Future<void> _loadBatches() async {
    final results = await Future.wait([
      TeacherApiService.getMyBatches(),
      TeacherApiService.getDashboard(),
      TeacherApiService.getCalendar(),
    ]);
    final list = results[0] as List<dynamic>;
    final dash = results[1] as Map<String, dynamic>;
    final cal = results[2] as Map<String, dynamic>;
    final conns = (cal['connections'] as List<dynamic>? ?? []);
    if (mounted) {
      setState(() {
        _myBatches = list;
        _homeStudents = conns;
        _verificationStatus = (dash['verificationStatus'] ?? 'Draft').toString();
        if (_myBatches.isNotEmpty) {
          _selectedBatchId = ((_myBatches.first['id'] ?? 1) as num).toInt();
        }
      });
    }
  }

  void _showVerificationRequiredDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Verification Required', style: TextStyle(color: TutorSetuTeacherTheme.navyBlue, fontWeight: FontWeight.w800)),
        content: Text(
          'Your educator account status is "$_verificationStatus". Please upload your Govt ID & Qualification Certificate and wait for Admin verification before publishing live batches.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const AvailabilityAndDocsScreen())).then((_) => _loadBatches());
            },
            child: const Text('Upload Govt ID & Certificate'),
          ),
        ],
      ),
    );
  }

  void _showCreateBatchModal() {
    if (_verificationStatus != 'Verified') {
      _showVerificationRequiredDialog();
      return;
    }
    final bTitleCtrl = TextEditingController();
    final bSubjectCtrl = TextEditingController(text: 'Mathematics');
    final bClassCtrl = TextEditingController(text: 'Class 10');
    final bFeeCtrl = TextEditingController(text: '0');
    final bSchedCtrl = TextEditingController(text: 'Mon-Wed-Fri 6:30 PM IST');
    String catName = 'Class 1-12';
    bool isFreeBatch = false;
    bool isPrivateHomeTuition = false;
    final Set<int> selectedStudentIds = {};
    String? thumbUrl;
    String? thumbName;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Create New Course Batch', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                const SizedBox(height: 12),
                TextField(controller: bTitleCtrl, decoration: const InputDecoration(labelText: 'Batch Title')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: catName,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    DropdownMenuItem(value: 'Class 1-12', child: Text('Class 1-12')),
                    DropdownMenuItem(value: 'JEE', child: Text('JEE')),
                    DropdownMenuItem(value: 'NEET', child: Text('NEET')),
                    DropdownMenuItem(value: 'UPSC', child: Text('UPSC')),
                    DropdownMenuItem(value: 'One-Day Exams', child: Text('One-Day Exams')),
                  ],
                  onChanged: (v) => setModalState(() => catName = v ?? 'Class 1-12'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: bSubjectCtrl, decoration: const InputDecoration(labelText: 'Subject'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: bClassCtrl, decoration: const InputDecoration(labelText: 'Class / Exam'))),
                  ],
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Offer Batch for FREE (₹0)', style: TextStyle(fontWeight: FontWeight.w700)),
                  value: isFreeBatch,
                  activeThumbColor: TutorSetuTeacherTheme.successGreen,
                  onChanged: (v) => setModalState(() {
                    isFreeBatch = v;
                    if (v) bFeeCtrl.text = '0';
                  }),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Private Home Tuition Batch', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Only visible to assigned Home Tuition students', style: TextStyle(fontSize: 11.5)),
                  value: isPrivateHomeTuition,
                  activeThumbColor: TutorSetuTeacherTheme.saffronOrange,
                  onChanged: (v) => setModalState(() => isPrivateHomeTuition = v),
                ),
                if (isPrivateHomeTuition) ...[
                  if (_homeStudents.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'No accepted Home Tuition students yet. You can still create this private batch and assign students later.',
                        style: TextStyle(fontSize: 11.5, color: TutorSetuTeacherTheme.textMuted),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: _homeStudents.map((c) {
                        final sid = ((c['studentId'] ?? c['studentUserId'] ?? c['id'] ?? 0) as num).toInt();
                        final sname = (c['studentName'] ?? 'Student #$sid').toString();
                        final sel = selectedStudentIds.contains(sid);
                        return FilterChip(
                          label: Text(sname, style: const TextStyle(fontSize: 11.5)),
                          selected: sel,
                          onSelected: (on) => setModalState(() {
                            if (on) {
                              selectedStudentIds.add(sid);
                            } else {
                              selectedStudentIds.remove(sid);
                            }
                          }),
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    if (!isFreeBatch) ...[
                      Expanded(child: TextField(controller: bFeeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Monthly Fee (₹)', hintText: 'e.g. 499'))),
                      const SizedBox(width: 10),
                    ],
                    Expanded(child: TextField(controller: bSchedCtrl, decoration: const InputDecoration(labelText: 'Schedule'))),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png'], withData: true);
                    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                    final f = picked.files.first;
                    final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                    setModalState(() {
                      thumbUrl = res['url']?.toString();
                      thumbName = f.name;
                    });
                  },
                  icon: const Icon(Icons.image_outlined),
                  label: Text(thumbName ?? 'Upload Batch Thumbnail Image'),
                ),
                if (thumbUrl != null && thumbUrl!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(TeacherApiService.resolveFileUrl(thumbUrl), height: 110, width: double.infinity, fit: BoxFit.cover),
                  ),
                ],
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: () async {
                    if (bTitleCtrl.text.trim().isEmpty) return;
                    Navigator.pop(ctx);
                    final parsedFee = isFreeBatch ? 0.0 : (double.tryParse(bFeeCtrl.text.trim()) ?? 0.0);
                    await TeacherApiService.createBatch({
                      'title': bTitleCtrl.text.trim(),
                      'subject': bSubjectCtrl.text.trim(),
                      'classGrade': bClassCtrl.text.trim(),
                      'monthlyFee': parsedFee < 0 ? 0.0 : parsedFee,
                      'isFree': isFreeBatch || parsedFee <= 0,
                      'scheduleText': bSchedCtrl.text.trim(),
                      'maxStudents': 50,
                      'thumbnailUrl': thumbUrl,
                      'categoryName': catName,
                      'subCategoryName': bClassCtrl.text.trim(),
                      'isPrivateHomeTuition': isPrivateHomeTuition,
                      'assignedStudentIdsCsv': isPrivateHomeTuition && selectedStudentIds.isNotEmpty
                          ? selectedStudentIds.join(',')
                          : null,
                    });
                    _loadBatches();
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Course Batch created!')));
                  },
                  child: const Text('Create Batch'),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }

  void _showAddFolderDialog(int batchId) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String? folderThumbUrl;
    String? folderThumbName;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Create Subject / Module Folder'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Folder Name (e.g., Module 2: Quadratics)')),
                const SizedBox(height: 10),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description')),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png'], withData: true);
                    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                    final f = picked.files.first;
                    final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                    setDlg(() {
                      folderThumbUrl = res['url']?.toString();
                      folderThumbName = f.name;
                    });
                  },
                  icon: const Icon(Icons.image_outlined, size: 17),
                  label: Text(folderThumbName ?? 'Upload Folder Thumbnail (Optional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await TeacherApiService.createBatchFolder(batchId, nameCtrl.text.trim(), descCtrl.text.trim(), thumbnailUrl: folderThumbUrl);
                _loadBatches();
              },
              child: const Text('Create Folder'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddPlaylistItemDialog(int folderId) {
    final titleCtrl = TextEditingController();
    final ytCtrl = TextEditingController();
    final durCtrl = TextEditingController(text: '45');
    String itemType = 'Video';
    String? fileUrl;
    String? fileName;
    String? thumbUrl;
    String? thumbName;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Add Lecture / Note to Playlist'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Lecture / Note Title')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: itemType,
                  decoration: const InputDecoration(labelText: 'Item Type'),
                  items: const [
                    DropdownMenuItem(value: 'Video', child: Text('Video Lecture (YouTube / MP4 / HLS)')),
                    DropdownMenuItem(value: 'Note', child: Text('PDF Note / DPP')),
                  ],
                  onChanged: (v) => setDlgState(() => itemType = v ?? 'Video'),
                ),
                const SizedBox(height: 10),
                if (itemType == 'Video') ...[
                  TextField(controller: ytCtrl, decoration: const InputDecoration(labelText: 'Video URL (YouTube Unlisted or .mp4/.m3u8)')),
                  const SizedBox(height: 10),
                  TextField(controller: durCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duration (Minutes)')),
                ] else
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], withData: true);
                      if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                      final f = picked.files.first;
                      final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                      setDlgState(() {
                        fileUrl = res['url']?.toString();
                        fileName = f.name;
                      });
                    },
                    icon: const Icon(Icons.picture_as_pdf),
                    label: Text(fileName ?? 'Upload PDF Note'),
                  ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png'], withData: true);
                    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                    final f = picked.files.first;
                    final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                    setDlgState(() {
                      thumbUrl = res['url']?.toString();
                      thumbName = f.name;
                    });
                  },
                  icon: const Icon(Icons.image_outlined, size: 17),
                  label: Text(thumbName ?? 'Upload Thumbnail (Optional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await TeacherApiService.addPlaylistItem(folderId, {
                  'title': titleCtrl.text.trim(),
                  'itemType': itemType,
                  'youtubeUrl': itemType == 'Video' ? ytCtrl.text.trim() : null,
                  'fileUrl': itemType == 'Note' ? fileUrl : null,
                  'durationMinutes': int.tryParse(durCtrl.text) ?? 45,
                  'isFreePreview': true,
                  'thumbnailUrl': thumbUrl,
                });
                _loadBatches();
              },
              child: const Text('Add to Playlist'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _publishSession() async {
    if (_verificationStatus != 'Verified') {
      _showVerificationRequiredDialog();
      return;
    }
    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a Live Session Title.')));
      return;
    }
    setState(() => _submitting = true);
    try {
      await TeacherApiService.scheduleYouTubeLiveSession({
        'batchId': _selectedBatchId,
        'sessionTitle': _titleCtrl.text.trim(),
        'topicSummary': _summaryCtrl.text.trim(),
        'scheduledAt': DateTime.now().toIso8601String(),
        'durationMinutes': int.tryParse(_durationCtrl.text) ?? 60,
        'youtubeUnlistedUrl': _meetingPlatform == 'YouTube' ? _youtubeUrlCtrl.text.trim() : '',
        'meetingPlatform': _meetingPlatform,
        'zoomMeetingUrl': _meetingPlatform == 'Zoom' ? _zoomUrlCtrl.text.trim() : null,
        'zoomPasscode': _meetingPlatform == 'Zoom' ? _zoomPassCtrl.text.trim() : null,
        'isLiveNow': _isLiveNow,
        if (_notesPdfUrl != null) 'notesPdfUrl': _notesPdfUrl,
        if (_sessionThumbUrl != null) 'thumbnailUrl': _sessionThumbUrl,
      });
      await _loadBatches();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: TutorSetuTeacherTheme.navyBlue,
            content: Text(_isLiveNow
                ? '🔴 LIVE NOW class started! Students can join now.'
                : 'Session scheduled successfully for batch enrolled students!'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Course Batches, Playlists & Live'),
          actions: [IconButton(icon: const Icon(Icons.add_circle_outline), tooltip: 'Create Batch', onPressed: _showCreateBatchModal)],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_verificationStatus != 'Verified') ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF4E5),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: TutorSetuTeacherTheme.saffronOrange),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.lock_outline, color: TutorSetuTeacherTheme.saffronOrange),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Verification Required ($_verificationStatus)',
                            style: const TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Publishing live batches and course playlists is locked until Admin verifies your Govt ID & Qualification Certificate.',
                      style: TextStyle(fontSize: 12.5, color: TutorSetuTeacherTheme.textMuted),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AvailabilityAndDocsScreen())).then((_) => _loadBatches()),
                      icon: const Icon(Icons.upload_file, size: 18),
                      label: const Text('Upload Govt ID & Qualification Certificate'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Your Teaching Batches', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.navyBlue)),
                TextButton.icon(onPressed: _showCreateBatchModal, icon: const Icon(Icons.add), label: const Text('New Batch')),
              ],
            ),
            const SizedBox(height: 8),
            if (_myBatches.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Icon(Icons.layers_outlined, size: 42, color: TutorSetuTeacherTheme.saffronOrange),
                      const SizedBox(height: 8),
                      const Text('No batches yet', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: TutorSetuTeacherTheme.navyBlue)),
                      const SizedBox(height: 4),
                      const Text('Tap + New Batch to create your first batch and add subject playlists.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: TutorSetuTeacherTheme.textMuted)),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(onPressed: _showCreateBatchModal, icon: const Icon(Icons.add), label: const Text('Create First Batch')),
                    ],
                  ),
                ),
              ),
            ..._myBatches.map((b) {
              final bid = ((b['id'] ?? 1) as num).toInt();
              final isSelected = bid == _selectedBatchId;
              final folders = (b['folders'] as List<dynamic>? ?? []);
              final sessions = (b['sessions'] as List<dynamic>? ?? []);
              final isFree = ((b['monthlyFee'] ?? 0) as num) <= 0;
              final isPrivateHome = b['isPrivateHomeTuition'] == true;
              final thumbUrl = TeacherApiService.resolveFileUrl(b['thumbnailUrl']?.toString());
              final totalLectures = folders.fold<int>(0, (sum, f) => sum + ((f['items'] as List?)?.length ?? 0));
              return Card(
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: isSelected ? TutorSetuTeacherTheme.saffronOrange : Colors.transparent, width: 2),
                ),
                margin: const EdgeInsets.only(bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Full-width Banner / Branded Gradient Thumbnail
                    InkWell(
                      onTap: () => setState(() => _selectedBatchId = bid),
                      child: SizedBox(
                        height: 126,
                        width: double.infinity,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (thumbUrl.isNotEmpty)
                              Image.network(thumbUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _batchBannerFallback(b))
                            else
                              _batchBannerFallback(b),
                            Positioned(
                              top: 10,
                              left: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isPrivateHome
                                      ? Colors.deepPurple
                                      : (isFree ? TutorSetuTeacherTheme.successGreen : TutorSetuTeacherTheme.saffronOrange),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  isPrivateHome ? 'HOME TUITION ONLINE' : (isFree ? 'FREE BATCH' : '₹${b['monthlyFee']}/mo'),
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: Colors.black54,
                                    child: Icon(
                                      isSelected ? Icons.check_circle : Icons.radio_button_unchecked,
                                      color: isSelected ? TutorSetuTeacherTheme.saffronOrange : Colors.white,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: Colors.black54,
                                    child: IconButton(
                                      padding: EdgeInsets.zero,
                                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 18),
                                      tooltip: 'Delete Batch',
                                      onPressed: () async {
                                        if (!await _confirmDelete((b['title'] ?? 'Batch').toString())) return;
                                        final ok = await TeacherApiService.deleteBatch(bid);
                                        if (ok) {
                                          _loadBatches();
                                        } else if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: Colors.red, content: Text(TeacherApiService.lastDeleteError ?? 'Could not delete batch.')));
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text((b['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: TutorSetuTeacherTheme.navyBlue)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _chipPill((b['subject'] ?? 'Subject').toString(), TutorSetuTeacherTheme.navyBlue),
                              _chipPill((b['classGrade'] ?? 'All Classes').toString(), TutorSetuTeacherTheme.saffronOrange),
                              _chipPill('${b['enrolledCount'] ?? 0} Students', TutorSetuTeacherTheme.successGreen),
                              _chipPill('${folders.length} Folders • $totalLectures Lectures', Colors.blueGrey),
                            ],
                          ),
                          if ((b['scheduleText'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text('🕒 ${b['scheduleText']}', style: const TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted)),
                          ],
                          const Divider(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Folders (${folders.length})', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: TutorSetuTeacherTheme.navyBlue)),
                              Wrap(
                                spacing: 4,
                                children: [
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: TutorSetuTeacherTheme.navyBlue,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    ),
                                    onPressed: () => _openBatchWorkspace(b),
                                    icon: const Icon(Icons.dashboard_customize_outlined, size: 15),
                                    label: const Text('Manage Batch', style: TextStyle(fontSize: 11.5)),
                                  ),
                                  TextButton.icon(
                                    onPressed: () async {
                                      final res = await TeacherApiService.requestPremiumListing('batch', bid);
                                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((res['message'] ?? 'Requested!').toString())));
                                    },
                                    icon: const Icon(Icons.workspace_premium, size: 15, color: TutorSetuTeacherTheme.saffronOrange),
                                    label: const Text('Go Premium', style: TextStyle(fontSize: 11.5)),
                                  ),
                                  TextButton.icon(onPressed: () => _showAddFolderDialog(bid), icon: const Icon(Icons.create_new_folder_outlined, size: 16), label: const Text('Add Folder')),
                                ],
                              ),
                            ],
                      ),
                      ...folders.map((f) {
                        final fid = ((f['id'] ?? 1) as num).toInt();
                        final items = (f['items'] as List<dynamic>? ?? []);
                        final firstItemYt = items.isNotEmpty ? (items.first['youtubeUrl'] ?? '').toString() : null;
                        return ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          leading: TutorSetuThumbBox(
                            customThumb: f['thumbnailUrl']?.toString(),
                            videoUrl: firstItemYt,
                            width: 58,
                            height: 40,
                            fallbackIcon: Icons.folder_rounded,
                            showPlayOverlay: false,
                            badgeText: '${items.length}',
                          ),
                          title: Text((f['folderName'] ?? 'Folder').toString(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.playlist_add, color: TutorSetuTeacherTheme.saffronOrange),
                                tooltip: 'Add Video / Note',
                                onPressed: () => _showAddPlaylistItemDialog(fid),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                                tooltip: 'Delete Folder',
                                onPressed: () async {
                                  if (!await _confirmDelete((f['folderName'] ?? 'Folder').toString())) return;
                                  final ok = await TeacherApiService.deleteBatchFolder(fid);
                                  if (ok) {
                                    _loadBatches();
                                  } else if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: Colors.red, content: Text(TeacherApiService.lastDeleteError ?? 'Could not delete folder.')));
                                  }
                                },
                              ),
                            ],
                          ),
                          children: items
                              .map((it) {
                                final iid = ((it['id'] ?? 0) as num).toInt();
                                final isVid = it['itemType'] == 'Video';
                                return Material(
                                  color: Colors.transparent,
                                  child: ListTile(
                                    dense: true,
                                    leading: TutorSetuThumbBox(
                                      customThumb: it['thumbnailUrl']?.toString(),
                                      videoUrl: isVid ? it['youtubeUrl']?.toString() : null,
                                      width: 68,
                                      height: 42,
                                      fallbackIcon: isVid ? Icons.play_circle_fill_rounded : Icons.picture_as_pdf,
                                      showPlayOverlay: isVid,
                                      badgeText: isVid ? '${it['durationMinutes'] ?? 45}m' : 'PDF',
                                    ),
                                    title: Text((it['title'] ?? '').toString(), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                    trailing: IconButton(
                                      icon: const Icon(Icons.delete_outline, color: Colors.red, size: 17),
                                      onPressed: () async {
                                        if (!await _confirmDelete((it['title'] ?? 'Item').toString())) return;
                                        final ok = await TeacherApiService.deleteBatchItem(iid);
                                        if (ok) {
                                          _loadBatches();
                                        } else if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: Colors.red, content: Text(TeacherApiService.lastDeleteError ?? 'Could not delete item.')));
                                        }
                                      },
                                    ),
                                  ),
                                );
                              })
                              .toList(),
                        );
                      }),
                      if (sessions.isNotEmpty) ...[
                        const Divider(),
                        Text('Scheduled & Live Classes (${sessions.length})', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: TutorSetuTeacherTheme.navyBlue)),
                        const SizedBox(height: 6),
                        ...sessions.map((s) {
                          final sid = ((s['id'] ?? 0) as num).toInt();
                          final liveNow = s['isLiveNow'] == true;
                          return Material(
                            color: Colors.transparent,
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: _thumbBox(s['thumbnailUrl']?.toString(), width: 42, height: 42),
                              title: Text((s['sessionTitle'] ?? 'Live Class').toString(), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                              subtitle: Text('${s['meetingPlatform'] ?? 'InAppClassroom'} • ${liveNow ? 'LIVE NOW' : 'Scheduled'}', style: TextStyle(fontSize: 11, color: liveNow ? Colors.red : TutorSetuTeacherTheme.textMuted, fontWeight: liveNow ? FontWeight.bold : FontWeight.normal)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: Icon(liveNow ? Icons.stop_circle_outlined : Icons.podcasts, color: liveNow ? Colors.red : TutorSetuTeacherTheme.successGreen, size: 20),
                                    tooltip: liveNow ? 'End Live' : 'Go Live',
                                    onPressed: () async {
                                      await TeacherApiService.toggleBatchLive(sid, !liveNow);
                                      _loadBatches();
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                                    tooltip: 'Delete Class',
                                    onPressed: () async {
                                      if (!await _confirmDelete((s['sessionTitle'] ?? 'Session').toString())) return;
                                      final ok = await TeacherApiService.deleteLiveSession(sid);
                                      if (ok) {
                                        _loadBatches();
                                      } else if (mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: Colors.red, content: Text(TeacherApiService.lastDeleteError ?? 'Could not delete session.')));
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
                ],
              ),
            );
            }),
            const SizedBox(height: 14),

            // Go Live Form
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.video_camera_front, color: TutorSetuTeacherTheme.saffronOrange),
                        SizedBox(width: 8),
                        Expanded(child: Text('Go Live / Schedule Class', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: TutorSetuTeacherTheme.navyBlue))),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _meetingPlatform,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Class Mode / Platform'),
                      items: const [
                        DropdownMenuItem(value: 'InAppClassroom', child: Text('In-App Classroom (Whiteboard)', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'Zoom', child: Text('Zoom Meeting', overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 'YouTube', child: Text('YouTube Live (Unlisted)', overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() => _meetingPlatform = v ?? 'InAppClassroom'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Live Session Title',
                        hintText: 'e.g., Quadratic Equations - Lecture 2 (Live)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_meetingPlatform == 'YouTube') ...[
                      TextField(
                        controller: _youtubeUrlCtrl,
                        decoration: const InputDecoration(
                          labelText: 'YouTube Unlisted Video / Stream URL',
                          hintText: 'https://www.youtube.com/watch?v=...',
                          prefixIcon: Icon(Icons.link, color: TutorSetuTeacherTheme.saffronOrange),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ] else if (_meetingPlatform == 'Zoom') ...[
                      TextField(
                        controller: _zoomUrlCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Zoom Meeting URL',
                          hintText: 'https://zoom.us/j/...',
                          prefixIcon: Icon(Icons.videocam, color: Color(0xFF2D8CFF)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _zoomPassCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Zoom Passcode (Optional)',
                          hintText: 'e.g., 123456',
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: _summaryCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Topic Summary & Notes',
                        hintText: 'e.g., Board Exam PYQs & Live Doubt Clearing',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _durationCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Duration (Minutes)',
                        hintText: '60',
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _uploadingSessionThumb
                          ? null
                          : () async {
                              final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png'], withData: true);
                              if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                              final f = picked.files.first;
                              setState(() => _uploadingSessionThumb = true);
                              final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                              setState(() {
                                _uploadingSessionThumb = false;
                                _sessionThumbUrl = res['url']?.toString();
                                _sessionThumbName = f.name;
                              });
                            },
                      icon: const Icon(Icons.image_outlined),
                      label: Text(_sessionThumbName != null ? 'Thumbnail: $_sessionThumbName' : 'Upload Live Class Thumbnail (Optional)'),
                    ),
                    if (_sessionThumbUrl != null && _sessionThumbUrl!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(TeacherApiService.resolveFileUrl(_sessionThumbUrl), height: 100, width: double.infinity, fit: BoxFit.cover),
                      ),
                    ],
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _uploadingPdf
                          ? null
                          : () async {
                              final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'], withData: true);
                              if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                              final f = picked.files.first;
                              setState(() => _uploadingPdf = true);
                              final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                              setState(() {
                                _uploadingPdf = false;
                                _notesPdfUrl = res['url']?.toString();
                                _notesPdfName = f.name;
                              });
                            },
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: Text(_notesPdfName != null ? 'Notes PDF: $_notesPdfName' : 'Upload Batch Notes PDF (Optional)'),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Mark Session as LIVE NOW (🔴)', style: TextStyle(fontWeight: FontWeight.bold)),
                      value: _isLiveNow,
                      activeThumbColor: Colors.red,
                      onChanged: (v) => setState(() => _isLiveNow = v),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _submitting ? null : _publishSession,
                        icon: const Icon(Icons.podcasts),
                        label: Text(_submitting ? 'Publishing...' : 'Publish Live Class'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          if (_verificationStatus != 'Verified') {
                            _showVerificationRequiredDialog();
                            return;
                          }
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DigitalClassroomScreen(
                                sessionId: _selectedBatchId,
                                batchId: _selectedBatchId,
                                classTitle: _titleCtrl.text.trim().isEmpty ? 'Live Digital Classroom' : _titleCtrl.text.trim(),
                                meetingPlatform: _meetingPlatform,
                                zoomMeetingUrl: _zoomUrlCtrl.text.trim(),
                                zoomPasscode: _zoomPassCtrl.text.trim(),
                                notesPdfUrl: _notesPdfUrl ?? '',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.cast_for_education),
                        label: const Text('Enter Digital Classroom (Notepad + Video)'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _batchBannerFallback(Map<String, dynamic> b) {
    final title = (b['title'] ?? 'Course Batch').toString();
    final subject = (b['subject'] ?? 'Subject').toString();
    final cls = (b['classGrade'] ?? 'All Classes').toString();
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [TutorSetuTeacherTheme.navyBlue, Color(0xFF1652E6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 36, 16, 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 4),
                Text('$subject • $cls', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipPill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
    );
  }

  void _openBatchWorkspace(Map<String, dynamic> b) {
    final bid = ((b['id'] ?? 0) as num).toInt();
    final folders = (b['folders'] as List<dynamic>? ?? []);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (wsCtx) => Scaffold(
          appBar: AppBar(
            title: Text('${b['title'] ?? 'Batch'} • Workspace'),
            actions: [
              IconButton(
                icon: const Icon(Icons.create_new_folder_outlined),
                tooltip: 'Add Folder',
                onPressed: () {
                  Navigator.pop(wsCtx);
                  _showAddFolderDialog(bid);
                },
              ),
            ],
          ),
          body: folders.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.folder_open, size: 48, color: TutorSetuTeacherTheme.navyBlue),
                      const SizedBox(height: 10),
                      const Text('No subject folders yet', style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(wsCtx);
                          _showAddFolderDialog(bid);
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Create First Folder'),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: folders.length,
                  itemBuilder: (_, idx) {
                    final f = Map<String, dynamic>.from(folders[idx] as Map);
                    final fid = ((f['id'] ?? 0) as num).toInt();
                    final items = (f['items'] as List<dynamic>? ?? []);
                    final firstYt = items.isNotEmpty ? (items.first['youtubeUrl'] ?? '').toString() : null;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                TutorSetuThumbBox(
                                  customThumb: f['thumbnailUrl']?.toString(),
                                  videoUrl: firstYt,
                                  width: 72,
                                  height: 46,
                                  fallbackIcon: Icons.folder_rounded,
                                  showPlayOverlay: false,
                                  badgeText: '${items.length}',
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text((f['folderName'] ?? 'Folder').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                                      Text('${items.length} Lecture${items.length == 1 ? '' : 's'} / Notes', style: const TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted)),
                                    ],
                                  ),
                                ),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange),
                                  onPressed: () {
                                    Navigator.pop(wsCtx);
                                    _showAddPlaylistItemDialog(fid);
                                  },
                                  icon: const Icon(Icons.add, size: 16),
                                  label: const Text('Add Video/PDF', style: TextStyle(fontSize: 11.5)),
                                ),
                              ],
                            ),
                            const Divider(height: 16),
                            if (items.isEmpty)
                              const Text('No lectures added in this folder yet.', style: TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted))
                            else
                              ...items.map((raw) {
                                final it = Map<String, dynamic>.from(raw as Map);
                                final iid = ((it['id'] ?? 0) as num).toInt();
                                final isVid = it['itemType'] == 'Video';
                                final resUrl = isVid ? (it['youtubeUrl'] ?? '').toString() : TeacherApiService.resolveFileUrl(it['fileUrl']?.toString());
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    children: [
                                      TutorSetuThumbBox(
                                        customThumb: it['thumbnailUrl']?.toString(),
                                        videoUrl: isVid ? it['youtubeUrl']?.toString() : null,
                                        width: 96,
                                        height: 56,
                                        fallbackIcon: isVid ? Icons.play_circle_fill_rounded : Icons.picture_as_pdf,
                                        showPlayOverlay: isVid,
                                        badgeText: isVid ? '${it['durationMinutes'] ?? 45}m' : 'PDF',
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text((it['title'] ?? 'Lecture').toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                                            Text(isVid ? 'Video • ${it['durationMinutes'] ?? 45} mins' : 'PDF Resource', style: const TextStyle(fontSize: 11.5, color: TutorSetuTeacherTheme.textMuted)),
                                          ],
                                        ),
                                      ),
                                      if (resUrl.isNotEmpty)
                                        IconButton(
                                          tooltip: 'Preview',
                                          icon: const Icon(Icons.open_in_new, color: TutorSetuTeacherTheme.navyBlue, size: 19),
                                          onPressed: () => launchUrl(Uri.parse(resUrl), mode: LaunchMode.externalApplication),
                                        ),
                                      IconButton(
                                        tooltip: 'Delete',
                                        icon: const Icon(Icons.delete_outline, color: Colors.red, size: 19),
                                        onPressed: () async {
                                          if (!await _confirmDelete((it['title'] ?? 'Item').toString())) return;
                                          final ok = await TeacherApiService.deleteBatchItem(iid);
                                          if (ok) {
                                            if (wsCtx.mounted) Navigator.pop(wsCtx);
                                            _loadBatches();
                                          } else if (mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: Colors.red, content: Text(TeacherApiService.lastDeleteError ?? 'Could not delete item.')));
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              }),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
