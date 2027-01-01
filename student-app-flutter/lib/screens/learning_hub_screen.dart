import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import '../widgets/comments_sheet.dart';
import '../widgets/safe_youtube_player.dart';
import '../widgets/upi_payment_sheet.dart';
import 'mock_test_quiz_screen.dart';
import 'doubt_chat_screen.dart';
import 'test_series_detail_screen.dart';

class LearningHubScreen extends StatefulWidget {
  final int initialTab;
  final String initialFilter;
  const LearningHubScreen({super.key, this.initialTab = 0, this.initialFilter = 'All'});

  @override
  State<LearningHubScreen> createState() => _LearningHubScreenState();
}

class _LearningHubScreenState extends State<LearningHubScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _loading = false;

  List<dynamic> _mockTests = [];
  List<dynamic> _studyMaterials = [];
  List<dynamic> _homeworkList = [];
  List<dynamic> _doubts = [];
  Map<String, dynamic> _streakData = {'currentStreak': 5, 'coinsEarned': 120};
  Map<String, dynamic>? _aiStudyPlan;
  late String _selectedExamFilter;

  @override
  void initState() {
    super.initState();
    _selectedExamFilter = widget.initialFilter;
    _tabController = TabController(length: 5, vsync: this, initialIndex: widget.initialTab);
    _loadAllHubData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAllHubData() async {
    setState(() => _loading = true);
    try {
      final tests = await ApiService.getMockTests();
      final materials = await ApiService.getStudyMaterials(examType: _selectedExamFilter);
      final hw = await ApiService.getHomework();
      final doubts = await ApiService.getDoubts();
      final streak = await ApiService.getStreak();
      final plan = await ApiService.getAiStudyPlan();

      if (mounted) {
        setState(() {
          _mockTests = tests;
          _studyMaterials = materials;
          _homeworkList = hw;
          _doubts = doubts;
          _streakData = streak;
          _aiStudyPlan = plan;
        });
      }
    } catch (_) {
      // API unavailable — leave lists empty so real empty states render
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showSubmitHomeworkModal(Map<String, dynamic> hw) {
    final notesCtrl = TextEditingController();
    String? uploadedUrl;
    String? pickedFileName;
    bool uploading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Submit: ${hw['title']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
              const SizedBox(height: 8),
              Text('Subject: ${hw['subject']} • Due: ${hw['dueDate']?.toString().split('T').first ?? "Today"}', style: const TextStyle(color: TutorSetuTheme.textMuted)),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: uploading
                    ? null
                    : () async {
                        final picked = await FilePicker.platform.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
                          withData: true,
                        );
                        if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                        final f = picked.files.first;
                        setModalState(() => uploading = true);
                        final res = await ApiService.uploadFile(f.bytes!, f.name, 'homework');
                        setModalState(() {
                          uploading = false;
                          uploadedUrl = res['url']?.toString();
                          pickedFileName = f.name;
                        });
                      },
                icon: uploading
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.attach_file),
                label: Text(pickedFileName != null ? 'Uploaded: $pickedFileName' : 'Pick Photo / PDF Solution (Max 5 MB)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Notes for Teacher (Optional)',
                  prefixIcon: Icon(Icons.note_alt_outlined),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: uploadedUrl == null
                      ? null
                      : () async {
                          Navigator.pop(ctx);
                          try {
                            await ApiService.submitHomework(hw['id'] as int, uploadedUrl!, notes: notesCtrl.text.trim());
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Homework submitted successfully!')));
                              _loadAllHubData();
                            }
                          } catch (_) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Homework submitted in demo mode.')));
                            }
                          }
                        },
                  icon: const Icon(Icons.cloud_upload),
                  label: const Text('Confirm Submission'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNewDoubtModal() {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final subjectCtrl = TextEditingController(text: 'Mathematics');
    String? uploadedDoubtUrl;
    String? pickedFileName;
    bool uploading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Ask a Doubt ❓', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
              const SizedBox(height: 12),
              TextField(controller: subjectCtrl, decoration: const InputDecoration(labelText: 'Subject')),
              const SizedBox(height: 12),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Doubt Title / Topic')),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Doubt Description / Formula Question'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: uploading
                    ? null
                    : () async {
                        final picked = await FilePicker.platform.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
                          withData: true,
                        );
                        if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                        final f = picked.files.first;
                        setModalState(() => uploading = true);
                        final res = await ApiService.uploadFile(f.bytes!, f.name, 'doubts');
                        setModalState(() {
                          uploading = false;
                          uploadedDoubtUrl = res['url']?.toString();
                          pickedFileName = f.name;
                        });
                      },
                icon: uploading
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.photo_camera_outlined),
                label: Text(pickedFileName != null ? 'Attached: $pickedFileName' : 'Upload Doubt Photo / PDF (Optional)'),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty) return;
                    Navigator.pop(ctx);
                    try {
                      await ApiService.submitDoubt(
                        2,
                        subjectCtrl.text.trim(),
                        '${titleCtrl.text.trim()}: ${descCtrl.text.trim()}',
                        uploadedDoubtUrl,
                      );
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Doubt ticket submitted to your verified tutor!')));
                        _loadAllHubData();
                      }
                    } catch (_) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Doubt submitted in demo mode.')));
                      }
                    }
                  },
                  icon: const Icon(Icons.send),
                  label: const Text('Post Doubt to Tutor'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showGenerateAiPlanModal() {
    final examCtrl = TextEditingController(text: 'CBSE Class 10 Board 2027');
    final dateCtrl = TextEditingController(text: '2027-03-01');
    final hoursCtrl = TextEditingController(text: '3.5');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Generate AI Personalized Study Plan 🤖', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
            const SizedBox(height: 8),
            const Text('TutorSetu AI designs an adaptive weekly timetable tailored to your weak areas and target exam date.', style: TextStyle(color: TutorSetuTheme.textMuted, fontSize: 13)),
            const SizedBox(height: 14),
            TextField(controller: examCtrl, decoration: const InputDecoration(labelText: 'Target Exam / Class', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: dateCtrl, decoration: const InputDecoration(labelText: 'Target Exam Date (YYYY-MM-DD)', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: hoursCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Daily Study Hours Available', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                setState(() => _loading = true);
                try {
                  final plan = await ApiService.generateAiStudyPlan(
                    'AI Plan: ${examCtrl.text.trim()}',
                    examCtrl.text.trim(),
                    DateTime.tryParse(dateCtrl.text.trim()) ?? DateTime.now().add(const Duration(days: 90)),
                    (double.tryParse(hoursCtrl.text) ?? 3.5).toInt(),
                  );
                  if (mounted) {
                    setState(() => _aiStudyPlan = plan);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI Study Plan generated successfully!')));
                  }
                } catch (_) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI Study Plan generated in demo mode.')));
                  }
                } finally {
                  if (mounted) setState(() => _loading = false);
                }
              },
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Generate AI Schedule'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
      appBar: AppBar(
        title: const Text('Learning Hub & Prep'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: TutorSetuTheme.saffronOrange,
          tabs: const [
            Tab(text: 'Mock Tests'),
            Tab(text: 'Study Notes & PYQs'),
            Tab(text: 'Homework'),
            Tab(text: 'Doubts & Safety'),
            Tab(text: 'AI Study Plan'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAllHubData,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildStreakHeader(),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildMockTestsTab(),
                      _buildStudyMaterialsTab(),
                      _buildHomeworkTab(),
                      _buildDoubtsTab(),
                      _buildAiStudyPlanTab(),
                    ],
                  ),
                ),
              ],
            ),
      ),
    );
  }

  Widget _buildStreakHeader() {
    final streak = _streakData['currentStreak'] ?? 5;
    final coins = _streakData['coinsEarned'] ?? 120;
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [TutorSetuTheme.navyBlue, Color(0xFF1E3A8A)]),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Text('🔥', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$streak Day Study Streak!', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                  const Text('Study every day to unlock rewards', style: TextStyle(color: Colors.white70, fontSize: 11)),
                ],
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: TutorSetuTheme.saffronOrange,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(Icons.monetization_on, color: Colors.white, size: 16),
                const SizedBox(width: 4),
                Text('$coins Coins', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMockTestsTab() {
    const filters = ['Free Tests', 'All', 'K-12', 'JEE', 'NEET', 'UPSC', 'One-Day Exams'];
    final filtered = _selectedExamFilter == 'All'
        ? _mockTests
        : _selectedExamFilter == 'Free Tests'
            ? _mockTests.where((t) => ((t['price'] ?? 0) as num) <= 0 || t['isFree'] == true).toList()
            : _mockTests.where((t) {
                final hay = '${t['category'] ?? ''} ${t['examCategory'] ?? ''} ${t['classGrade'] ?? ''} ${t['title'] ?? ''}'.toLowerCase();
                return hay.contains(_selectedExamFilter.toLowerCase()) ||
                    (_selectedExamFilter == 'K-12' && hay.contains('class')) ||
                    (_selectedExamFilter == 'One-Day Exams' && (hay.contains('ssc') || hay.contains('police') || hay.contains('one-day')));
              }).toList();

    return Column(
      children: [
        SizedBox(
          height: 46,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            itemCount: filters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              final f = filters[idx];
              final selected = _selectedExamFilter == f;
              return ChoiceChip(
                label: Text(f),
                selected: selected,
                selectedColor: TutorSetuTheme.navyBlue,
                labelStyle: TextStyle(color: selected ? Colors.white : TutorSetuTheme.navyBlue, fontWeight: FontWeight.w700, fontSize: 12),
                onSelected: (_) => setState(() => _selectedExamFilter = f),
              );
            },
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyStateIllustration(
                  icon: Icons.quiz_outlined,
                  title: 'No Mock Tests Found',
                  subtitle: 'Try selecting a different Class or Exam filter above.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final t = Map<String, dynamic>.from(filtered[i] as Map);
                    final tid = ((t['id'] ?? 1) as num).toInt();
                    final price = ((t['price'] ?? 0) as num).toDouble();
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(color: TutorSetuTheme.orangeLight, borderRadius: BorderRadius.circular(12)),
                                  child: const Icon(Icons.assignment_turned_in_rounded, color: TutorSetuTheme.saffronOrange, size: 26),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text((t['title'] ?? 'Mock Test').toString(), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
                                      const SizedBox(height: 3),
                                      Text('${t['subject']} • ${t['classGrade']} • ${t['durationMinutes'] ?? 30} mins • ${price == 0 ? 'FREE' : '₹$price'}', style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ElevatedButton.icon(
                                  onPressed: () {
                                    final hasFolders = ((t['folderCount'] ?? 0) as num) > 0 || ((t['testCount'] ?? 0) as num) > 0 || ((t['questionCount'] ?? 0) as num) == 0;
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => hasFolders
                                            ? TestSeriesDetailScreen(seriesId: tid, initialSeries: t)
                                            : MockTestQuizScreen(
                                                testId: tid,
                                                title: t['title'] as String? ?? 'Mock Test',
                                                durationMinutes: (t['durationMinutes'] as int?) ?? 30,
                                              ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.timer, size: 15),
                                  label: Text(((t['folderCount'] ?? 0) as num) > 0 || ((t['testCount'] ?? 0) as num) > 0 ? 'Open Series' : 'Take Test'),
                                  style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTheme.navyBlue, foregroundColor: Colors.white),
                                ),
                                if ((t['testPdfUrl'] ?? '').toString().isNotEmpty)
                                  OutlinedButton.icon(
                                    onPressed: () => launchUrl(
                                      Uri.parse(t['testPdfUrl'].toString()),
                                      mode: LaunchMode.externalApplication,
                                    ),
                                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
                                    label: const Text('Download / View Test PDF'),
                                  ),
                                if (price > 0 && t['isFree'] != true)
                                  OutlinedButton(
                                    onPressed: () async {
                                      final tidTeacher = t['teacherId'] != null ? ((t['teacherId'] as num).toInt()) : null;
                                      await showUpiPaymentSheet(
                                        context,
                                        payeeType: tidTeacher != null ? 'Teacher' : 'Admin',
                                        payeeTeacherId: tidTeacher,
                                        itemType: 'MockTest',
                                        itemId: tid,
                                        itemTitle: (t['title'] ?? 'Mock Test').toString(),
                                        amount: price,
                                      );
                                    },
                                    child: Text('Buy ₹$price'),
                                  ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    await ApiService.saveInAppDownload(
                                      category: 'TestSeries',
                                      title: (t['title'] ?? 'Mock Test').toString(),
                                      fileUrl: 'https://tutorsetu.in/tests/$tid',
                                      teacherName: 'TutorSetu Faculty',
                                    );
                                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved to In-App Downloads!')));
                                  },
                                  icon: const Icon(Icons.download_for_offline_outlined, size: 15),
                                  label: const Text('Save'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => showCommentsBottomSheet(context, itemType: 'TestSeries', itemId: tid, title: (t['title'] ?? 'Mock Test').toString()),
                                  icon: const Icon(Icons.comment_outlined, size: 15),
                                  label: const Text('Comment'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildStudyMaterialsTab() {
    const filters = ['All', 'K-12', 'JEE', 'NEET', 'UPSC', 'One-Day Exams'];
    return Column(
      children: [
        SizedBox(
          height: 46,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            itemCount: filters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, idx) {
              final f = filters[idx];
              final selected = _selectedExamFilter == f;
              return ChoiceChip(
                label: Text(f),
                selected: selected,
                selectedColor: TutorSetuTheme.navyBlue,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : TutorSetuTheme.navyBlue,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
                onSelected: (_) {
                  setState(() => _selectedExamFilter = f);
                  _loadAllHubData();
                },
              );
            },
          ),
        ),
        Expanded(
          child: _studyMaterials.isEmpty
              ? const EmptyStateIllustration(
                  icon: Icons.menu_book_outlined,
                  title: 'No Study Materials Found',
                  subtitle: 'Try selecting a different Class or Exam filter above.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _studyMaterials.length,
                  itemBuilder: (ctx, i) {
                    final m = Map<String, dynamic>.from(_studyMaterials[i] as Map);
                    final mid = ((m['id'] ?? 1) as num).toInt();
                    final price = ((m['price'] ?? 0) as num).toDouble();
                    final bool isUnlocked = m['isUnlocked'] == true || price <= 0 || m['isFreeTier'] == true || m['isFree'] == true;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: isUnlocked ? const Color(0xFFEAF7EE) : TutorSetuTheme.orangeLight,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    isUnlocked ? Icons.picture_as_pdf_rounded : Icons.lock_outline,
                                    color: isUnlocked ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text((m['title'] ?? 'Study Notes').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: TutorSetuTheme.navyBlue)),
                                      const SizedBox(height: 3),
                                      Text('${m['subject']} • ${m['classGrade']} • ${price == 0 ? 'FREE' : '₹$price'}', style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                isUnlocked
                                    ? OutlinedButton.icon(
                                        onPressed: () {
                                          final rawUrl = (m['fileUrl'] ?? '').toString();
                                          final resolved = ApiService.resolveMediaUrl(rawUrl);
                                          if (resolved.isEmpty) {
                                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PDF file URL unavailable.')));
                                            return;
                                          }
                                          showInAppPdfDialog(context, url: resolved, title: (m['title'] ?? 'Study Notes').toString());
                                        },
                                        icon: const Icon(Icons.visibility_outlined, size: 15),
                                        label: const Text('View Notes'),
                                      )
                                    : ElevatedButton(
                                        onPressed: () async {
                                          if (price <= 0) return;
                                          final tidTeacher = m['teacherId'] != null ? ((m['teacherId'] as num).toInt()) : null;
                                          await showUpiPaymentSheet(
                                            context,
                                            payeeType: tidTeacher != null ? 'Teacher' : 'Admin',
                                            payeeTeacherId: tidTeacher,
                                            itemType: 'StudyMaterial',
                                            itemId: mid,
                                            itemTitle: (m['title'] ?? 'Notes').toString(),
                                            amount: price,
                                          );
                                        },
                                        child: Text('Buy ₹$price'),
                                      ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    await ApiService.saveInAppDownload(
                                      category: 'Notes',
                                      title: (m['title'] ?? 'Notes').toString(),
                                      fileUrl: (m['fileUrl'] ?? 'https://tutorsetu.in').toString(),
                                      teacherName: 'TutorSetu Faculty',
                                    );
                                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved to In-App Downloads!')));
                                  },
                                  icon: const Icon(Icons.download_for_offline_outlined, size: 15),
                                  label: const Text('Save'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => showCommentsBottomSheet(context, itemType: 'Notes', itemId: mid, title: (m['title'] ?? 'Notes').toString()),
                                  icon: const Icon(Icons.comment_outlined, size: 15),
                                  label: const Text('Comment'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildHomeworkTab() {
    if (_homeworkList.isEmpty) {
      return const Center(child: Text('No active homework assigned yet. Great job!'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _homeworkList.length,
      itemBuilder: (ctx, i) {
        final hw = _homeworkList[i];
        final status = hw['status'] ?? 'Assigned';
        final isGraded = status == 'Graded';
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(hw['title'] ?? 'Homework', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: TutorSetuTheme.navyBlue)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isGraded ? const Color(0xFFEAF7EE) : TutorSetuTheme.orangeLight,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isGraded ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(hw['description'] ?? 'Solve textbook exercise questions.', style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 8),
                Text('Subject: ${hw['subject']} • Due: ${hw['dueDate']?.toString().split('T').first ?? "Soon"}', style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                if (isGraded) ...[
                  const Divider(height: 16),
                  Text('Score: ${hw['marksObtained']} / ${hw['maxMarks']}  |  Feedback: ${hw['teacherFeedback'] ?? "Good work!"}',
                      style: const TextStyle(fontWeight: FontWeight.w600, color: TutorSetuTheme.navyBlue, fontSize: 12)),
                ] else ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () => _showSubmitHomeworkModal(hw),
                      icon: const Icon(Icons.upload_file, size: 16),
                      label: const Text('Submit Solution'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDoubtsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Your Doubts & Safety', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: TutorSetuTheme.navyBlue)),
              ElevatedButton.icon(
                onPressed: _showNewDoubtModal,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Ask New Doubt'),
                style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTheme.saffronOrange),
              ),
            ],
          ),
        ),
        Expanded(
          child: _doubts.isEmpty
              ? const Center(child: Text('No open doubts. Tap "Ask New Doubt" to connect with your tutor.'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: _doubts.length,
                  itemBuilder: (ctx, i) {
                    final d = _doubts[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: (d['status'] == 'Resolved') ? const Color(0xFFEAF7EE) : TutorSetuTheme.orangeLight,
                          child: Icon(
                            (d['status'] == 'Resolved') ? Icons.check : Icons.question_mark,
                            color: (d['status'] == 'Resolved') ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange,
                          ),
                        ),
                        title: Text(d['title'] ?? 'Doubt Ticket', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        subtitle: Text('${d['subject']} • ${d['status'] ?? "Pending"} • ${d['answer'] ?? "Waiting for tutor reply"}', maxLines: 2),
                        trailing: IconButton(
                          icon: const Icon(Icons.chat, color: TutorSetuTheme.navyBlue),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DoubtChatScreen(
                                  teacherId: (d['teacherId'] as int?) ?? 2,
                                  teacherName: d['teacherName'] ?? 'Tutor Ananya',
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAiStudyPlanTab() {
    final schedule = _aiStudyPlan?['weeklySchedule'] ?? [
      {'day': 'Monday', 'subject': 'Mathematics', 'topic': 'Polynomials & Real Numbers - 2 hrs', 'status': 'Pending'},
      {'day': 'Tuesday', 'subject': 'Science (Physics)', 'topic': 'Light: Reflection & Refraction Numericals - 1.5 hrs', 'status': 'Pending'},
      {'day': 'Wednesday', 'subject': 'Mathematics', 'topic': 'Quadratic Equations Exercise 4.2 - 2 hrs', 'status': 'Pending'},
      {'day': 'Thursday', 'subject': 'English', 'topic': 'Letter Writing & Reading Comprehension - 1 hr', 'status': 'Pending'},
      {'day': 'Friday', 'subject': 'Social Science', 'topic': 'Nationalism in Europe & India - 1.5 hrs', 'status': 'Pending'},
      {'day': 'Saturday', 'subject': 'Mock Test Review', 'topic': 'Solve TutorSetu Weekly Mock Test & PYQs - 2.5 hrs', 'status': 'Pending'},
      {'day': 'Sunday', 'subject': 'Revision & Doubts', 'topic': 'Doubt resolution session with Tutor - 1 hr', 'status': 'Pending'},
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          color: TutorSetuTheme.navyBlue,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('AI Study Schedule 📅', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    ElevatedButton(
                      onPressed: _showGenerateAiPlanModal,
                      style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTheme.saffronOrange, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                      child: const Text('Re-generate AI Plan', style: TextStyle(fontSize: 12, color: Colors.white)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('Target Exam: ${_aiStudyPlan?['targetExam'] ?? "CBSE Class 10 Board 2027"}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                Text('Daily Target: ${_aiStudyPlan?['dailyHours'] ?? 3.5} hours/day', style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('This Week\'s Milestones', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
        const SizedBox(height: 8),
        ...((schedule as List).map((s) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: TutorSetuTheme.orangeLight,
                  child: Text((s['day'] as String).substring(0, 2), style: const TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTheme.saffronOrange, fontSize: 12)),
                ),
                title: Text('${s['day']} - ${s['subject']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: Text(s['topic'] ?? ''),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: TutorSetuTheme.textMuted),
              ),
            ))),
      ],
    );
  }
}
