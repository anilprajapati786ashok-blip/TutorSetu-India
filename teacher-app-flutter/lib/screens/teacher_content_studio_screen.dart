import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import 'ai_studio_screen.dart';
import 'manage_test_series_folders_screen.dart';

class TeacherContentStudioScreen extends StatefulWidget {
  final int initialTab;
  const TeacherContentStudioScreen({super.key, this.initialTab = 0});

  @override
  State<TeacherContentStudioScreen> createState() => _TeacherContentStudioScreenState();
}

class _TeacherContentStudioScreenState extends State<TeacherContentStudioScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  bool _loading = true;
  List<dynamic> _materials = [];
  List<dynamic> _tests = [];
  List<dynamic> _comments = [];
  List<dynamic> _photoDoubts = [];
  final Set<int> _convertingTestIds = {};

  Future<void> _convertPdfToMcqs(int testId) async {
    setState(() => _convertingTestIds.add(testId));
    final res = await TeacherApiService.extractMockTestQuestionsFromPdf(testId);
    if (!mounted) return;
    setState(() => _convertingTestIds.remove(testId));
    if (res['error'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: Colors.red, content: Text(res['error'].toString())),
      );
      return;
    }
    final count = res['extractedCount'] ?? 0;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: TutorSetuTeacherTheme.successGreen,
        content: Text('⚡ Extracted $count live CBT questions from PDF!'),
      ),
    );
    _loadAll();
  }

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this, initialIndex: widget.initialTab);
    _loadAll();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    final mats = await TeacherApiService.getMyStudyMaterials();
    final tests = await TeacherApiService.getMyMockTests();
    final comments = await TeacherApiService.getStudentComments();
    final doubts = await TeacherApiService.getPhotoDoubts();
    if (mounted) {
      setState(() {
        _materials = mats;
        _tests = tests;
        _comments = comments;
        _photoDoubts = doubts;
        _loading = false;
      });
    }
  }

  void _showPublishNoteModal() {
    final titleCtrl = TextEditingController();
    final subjectCtrl = TextEditingController(text: 'Mathematics');
    final classCtrl = TextEditingController(text: 'Class 10');
    final priceCtrl = TextEditingController(text: '49');
    final summaryCtrl = TextEditingController();
    String categoryName = 'Class 1-12';
    String docType = 'Notes';
    bool isFree = true;
    String? pdfUrl;
    String? pdfName;
    bool autoExtractPdf = true;
    String? thumbUrl;
    String? thumbName;
    bool uploading = false;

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
                const Text('Publish Notes / Syllabus / PYQ', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                const SizedBox(height: 12),
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title (e.g., Class 10 Trigonometry PYQs)')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: categoryName,
                        decoration: const InputDecoration(labelText: 'Exam Category'),
                        items: const [
                          DropdownMenuItem(value: 'Class 1-12', child: Text('Class 1-12')),
                          DropdownMenuItem(value: 'JEE', child: Text('JEE (Mains/Adv)')),
                          DropdownMenuItem(value: 'NEET', child: Text('NEET UG')),
                          DropdownMenuItem(value: 'UPSC', child: Text('UPSC / PSC')),
                          DropdownMenuItem(value: 'One-Day Exams', child: Text('One-Day Exams')),
                        ],
                        onChanged: (v) => setModalState(() => categoryName = v ?? 'Class 1-12'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: docType,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: const [
                          DropdownMenuItem(value: 'Notes', child: Text('Notes')),
                          DropdownMenuItem(value: 'PYQ', child: Text('PYQ')),
                          DropdownMenuItem(value: 'Worksheet', child: Text('Worksheet')),
                          DropdownMenuItem(value: 'FormulaSheet', child: Text('Formula Sheet')),
                        ],
                        onChanged: (v) => setModalState(() => docType = v ?? 'Notes'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: subjectCtrl, decoration: const InputDecoration(labelText: 'Subject'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: classCtrl, decoration: const InputDecoration(labelText: 'Class / Sub-Category'))),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: summaryCtrl, decoration: const InputDecoration(labelText: 'Syllabus / Topic Summary (Optional)')),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Publish as FREE Resource'),
                  value: isFree,
                  activeThumbColor: TutorSetuTeacherTheme.successGreen,
                  onChanged: (v) => setModalState(() => isFree = v),
                ),
                if (!isFree)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price (₹)')),
                  ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: uploading
                          ? null
                          : () async {
                              final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], withData: true);
                              if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                              final f = picked.files.first;
                              setModalState(() => uploading = true);
                              final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                              setModalState(() {
                                uploading = false;
                                pdfUrl = res['url']?.toString();
                                pdfName = f.name;
                              });
                            },
                      icon: const Icon(Icons.picture_as_pdf),
                      label: Text(pdfName ?? 'Upload PDF'),
                    ),
                    OutlinedButton.icon(
                      onPressed: uploading
                          ? null
                          : () async {
                              final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png'], withData: true);
                              if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                              final f = picked.files.first;
                              setModalState(() => uploading = true);
                              final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                              setModalState(() {
                                uploading = false;
                                thumbUrl = res['url']?.toString();
                                thumbName = f.name;
                              });
                            },
                      icon: const Icon(Icons.image_outlined),
                      label: Text(thumbName ?? 'Thumbnail Image'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty) return;
                    Navigator.pop(ctx);
                    await TeacherApiService.publishStudyMaterial({
                      'title': titleCtrl.text.trim(),
                      'subject': subjectCtrl.text.trim(),
                      'classGrade': classCtrl.text.trim(),
                      'category': docType,
                      'categoryName': categoryName,
                      'subCategoryName': classCtrl.text.trim(),
                      'fileUrl': pdfUrl ?? 'https://tutorsetu.in/materials/sample.pdf',
                      'thumbnailUrl': thumbUrl,
                      'price': isFree ? 0 : (double.tryParse(priceCtrl.text) ?? 49),
                      'isFree': isFree,
                      'syllabusSummary': summaryCtrl.text.trim(),
                    });
                    _loadAll();
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Published to Student App!')));
                  },
                  child: const Text('Publish Study Material'),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }

  static const Map<String, List<String>> _examCatMap = {
    'School Classes': ['Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10', 'Class 11', 'Class 12', 'Class 1-5'],
    'JEE': ['JEE Main', 'JEE Advanced'],
    'NEET': ['NEET'],
    'UPSC': ['UPSC'],
    'One Day Exams': ['SSC CGL', 'SSC CHSL', 'SSC MTS', 'UP Police', 'Delhi Police', 'Railway NTPC', 'Banking', 'UPSSSC PET'],
  };

  void _showCreateTestModal() {
    final titleCtrl = TextEditingController();
    final subjectCtrl = TextEditingController(text: 'Mathematics');
    final durCtrl = TextEditingController(text: '30');
    final marksCtrl = TextEditingController(text: '50');
    final priceCtrl = TextEditingController(text: '99');
    final thumbUrlCtrl = TextEditingController();
    String categoryName = 'School Classes';
    String subCategoryName = 'Class 10';
    bool isFree = true;
    String? thumbUrl;
    String? thumbName;
    String? pdfUrl;
    String? pdfName;
    bool autoExtractPdf = true;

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
                const Text('Create Digital Mock Test / Test Series', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                const SizedBox(height: 12),
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Test Title (e.g., SSC CGL Tier-1 Mock #1)')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: categoryName,
                        decoration: const InputDecoration(labelText: 'Category'),
                        items: _examCatMap.keys.map((k) => DropdownMenuItem(value: k, child: Text(k, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setModalState(() {
                            categoryName = v;
                            subCategoryName = (_examCatMap[v] ?? [v]).first;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: (_examCatMap[categoryName] ?? [categoryName]).contains(subCategoryName)
                            ? subCategoryName
                            : (_examCatMap[categoryName] ?? [categoryName]).first,
                        decoration: const InputDecoration(labelText: 'Sub-Category'),
                        items: (_examCatMap[categoryName] ?? [categoryName])
                            .map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => subCategoryName = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(controller: subjectCtrl, decoration: const InputDecoration(labelText: 'Subject')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: durCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duration (Mins)'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: marksCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Total Marks'))),
                  ],
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Offer Test for FREE'),
                  value: isFree,
                  activeThumbColor: TutorSetuTeacherTheme.successGreen,
                  onChanged: (v) => setModalState(() => isFree = v),
                ),
                if (!isFree)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Test Series Price (₹)')),
                  ),
                TextField(
                  controller: thumbUrlCtrl,
                  decoration: const InputDecoration(labelText: 'Thumbnail Image URL (optional)'),
                  onChanged: (v) => setModalState(() => thumbUrl = v.trim()),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png'], withData: true);
                    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                    final f = picked.files.first;
                    final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                    setModalState(() {
                      thumbUrl = res['url']?.toString();
                      thumbUrlCtrl.text = thumbUrl ?? '';
                      thumbName = f.name;
                    });
                  },
                  icon: const Icon(Icons.image_outlined),
                  label: Text(thumbName ?? 'Upload Thumbnail Image (Optional)'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], withData: true);
                    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                    final f = picked.files.first;
                    final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                    setModalState(() {
                      pdfUrl = res['url']?.toString();
                      pdfName = f.name;
                    });
                  },
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: Text(pdfName ?? 'Upload Test Paper PDF (Optional)'),
                ),
                if (pdfUrl != null && pdfUrl!.isNotEmpty)
                  Material(
                    color: Colors.transparent,
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: autoExtractPdf,
                      activeColor: TutorSetuTeacherTheme.saffronOrange,
                      title: const Text('⚡ Auto-create live clickable MCQ test from PDF', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: const Text('Uses AI to extract all MCQs & answers into live CBT quiz', style: TextStyle(fontSize: 11)),
                      onChanged: (v) => setModalState(() => autoExtractPdf = v ?? true),
                    ),
                  ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty) return;
                    Navigator.pop(ctx);
                    final createdRes = await TeacherApiService.createMockTest({
                      'title': titleCtrl.text.trim(),
                      'subject': subjectCtrl.text.trim(),
                      'classGrade': subCategoryName,
                      'categoryName': categoryName,
                      'subCategoryName': subCategoryName,
                      'durationMinutes': int.tryParse(durCtrl.text) ?? 30,
                      'totalMarks': double.tryParse(marksCtrl.text) ?? 50,
                      'thumbnailUrl': (thumbUrl ?? '').isNotEmpty ? thumbUrl : null,
                      'testPdfUrl': pdfUrl,
                      'price': isFree ? 0 : (double.tryParse(priceCtrl.text) ?? 99),
                      'isFree': isFree,
                    });
                    _loadAll();
                    final newId = ((createdRes['test']?['id'] ?? 0) as num).toInt();
                    if (autoExtractPdf && pdfUrl != null && pdfUrl!.isNotEmpty && newId > 0) {
                      await _convertPdfToMcqs(newId);
                    } else if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mock Test created! Tap "+ Add MCQ" to add questions.')));
                    }
                  },
                  child: const Text('Create Mock Test'),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }

  void _showAddQuestionModal(int testId, String testTitle) {
    final qCtrl = TextEditingController();
    final aCtrl = TextEditingController();
    final bCtrl = TextEditingController();
    final cCtrl = TextEditingController();
    final dCtrl = TextEditingController();
    String correct = 'A';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('Add MCQ to $testTitle', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: qCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Question Text')),
                const SizedBox(height: 8),
                TextField(controller: aCtrl, decoration: const InputDecoration(labelText: 'Option A')),
                const SizedBox(height: 6),
                TextField(controller: bCtrl, decoration: const InputDecoration(labelText: 'Option B')),
                const SizedBox(height: 6),
                TextField(controller: cCtrl, decoration: const InputDecoration(labelText: 'Option C')),
                const SizedBox(height: 6),
                TextField(controller: dCtrl, decoration: const InputDecoration(labelText: 'Option D')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: correct,
                  decoration: const InputDecoration(labelText: 'Correct Option'),
                  items: const [
                    DropdownMenuItem(value: 'A', child: Text('Option A')),
                    DropdownMenuItem(value: 'B', child: Text('Option B')),
                    DropdownMenuItem(value: 'C', child: Text('Option C')),
                    DropdownMenuItem(value: 'D', child: Text('Option D')),
                  ],
                  onChanged: (v) => setDlgState(() => correct = v ?? 'A'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (qCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await TeacherApiService.addMockTestQuestion(testId, {
                  'questionText': qCtrl.text.trim(),
                  'optionA': aCtrl.text.trim(),
                  'optionB': bCtrl.text.trim(),
                  'optionC': cCtrl.text.trim(),
                  'optionD': dCtrl.text.trim(),
                  'correctOption': correct,
                  'marks': 1.0,
                });
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('MCQ Question added to test!')));
              },
              child: const Text('Save Question'),
            ),
          ],
        ),
      ),
    );
  }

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

  Widget _thumbBox(String? rawUrl, IconData fallbackIcon) {
    final resolved = TeacherApiService.resolveFileUrl(rawUrl);
    if (resolved.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          resolved,
          width: 52,
          height: 52,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _thumbFallback(fallbackIcon),
        ),
      );
    }
    return _thumbFallback(fallbackIcon);
  }

  Widget _thumbFallback(IconData icon) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [TutorSetuTeacherTheme.navyBlue, Color(0xFF1D4ED8)]),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: Colors.white, size: 24),
    );
  }

  void _showBulkImportMcqModal(int testId, String testTitle) {
    final rawCtrl = TextEditingController();
    bool importing = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Import MCQs — $testTitle', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Paste either:\n• JSON array: [{"question":"...","a":"...","b":"...","c":"...","d":"...","ans":"A"}]\n• OR one per line: Question | Opt A | Opt B | Opt C | Opt D | A',
                    style: TextStyle(fontSize: 11.5, color: TutorSetuTeacherTheme.textMuted),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: rawCtrl,
                    maxLines: 8,
                    decoration: const InputDecoration(
                      labelText: 'Paste JSON or Pipe-Separated MCQs',
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: importing ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: importing
                  ? null
                  : () async {
                      final raw = rawCtrl.text.trim();
                      if (raw.isEmpty) return;
                      setDlg(() => importing = true);
                      int added = 0;
                      try {
                        if (raw.startsWith('[')) {
                          final list = jsonDecode(raw) as List<dynamic>;
                          for (final item in list) {
                            final m = Map<String, dynamic>.from(item as Map);
                            final q = (m['question'] ?? m['questionText'] ?? '').toString().trim();
                            if (q.isEmpty) continue;
                            await TeacherApiService.addMockTestQuestion(testId, {
                              'questionText': q,
                              'optionA': (m['a'] ?? m['optionA'] ?? '').toString(),
                              'optionB': (m['b'] ?? m['optionB'] ?? '').toString(),
                              'optionC': (m['c'] ?? m['optionC'] ?? '').toString(),
                              'optionD': (m['d'] ?? m['optionD'] ?? '').toString(),
                              'correctOption': (m['ans'] ?? m['correctOption'] ?? 'A').toString().toUpperCase(),
                              'marks': ((m['marks'] ?? 1) as num).toDouble(),
                            });
                            added++;
                          }
                        } else {
                          for (final line in raw.split('\n')) {
                            final parts = line.split('|').map((e) => e.trim()).toList();
                            if (parts.length < 6 || parts[0].isEmpty) continue;
                            await TeacherApiService.addMockTestQuestion(testId, {
                              'questionText': parts[0],
                              'optionA': parts[1],
                              'optionB': parts[2],
                              'optionC': parts[3],
                              'optionD': parts[4],
                              'correctOption': parts[5].toUpperCase(),
                              'marks': 1.0,
                            });
                            added++;
                          }
                        }
                      } catch (_) {}
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _loadAll();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(added > 0 ? 'Imported $added MCQ(s)!' : 'Could not parse MCQs. Check format.')),
                        );
                      }
                    },
              child: Text(importing ? 'Importing...' : 'Import MCQs'),
            ),
          ],
        ),
      ),
    );
  }

  void _showReplyCommentDialog(Map<String, dynamic> c) {
    final replyCtrl = TextEditingController(text: (c['teacherReply'] ?? '').toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reply to ${c['userName']}'),
        content: TextField(controller: replyCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Your Reply')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await TeacherApiService.replyToComment(((c['id'] ?? 1) as num).toInt(), replyCtrl.text.trim());
              _loadAll();
            },
            child: const Text('Send Reply'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Content & Test Series Studio'),
          actions: [
            IconButton(
              icon: const Icon(Icons.auto_awesome, color: TutorSetuTeacherTheme.saffronOrange),
              tooltip: 'AI Test & Notes Studio',
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiStudioScreen())).then((_) => _loadAll()),
            ),
            IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll),
          ],
          bottom: TabBar(
            controller: _tabCtrl,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: TutorSetuTeacherTheme.saffronOrange,
            tabs: const [
              Tab(text: 'Notes & PYQs'),
              Tab(text: 'Mock Tests'),
              Tab(text: 'Student Comments'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabCtrl,
                children: [
                  _buildNotesTab(),
                  _buildTestsTab(),
                  _buildCommentsTab(),
                ],
              ),
      ),
    );
  }

  Widget _buildNotesTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _showPublishNoteModal,
              icon: const Icon(Icons.upload_file),
              label: const Text('+ Publish New Notes / Syllabus / PYQ'),
            ),
          ),
        ),
        Expanded(
          child: _materials.isEmpty
              ? const Center(child: Text('No notes published yet. Tap above to publish your first PDF!'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: _materials.length,
                  itemBuilder: (_, i) {
                    final m = Map<String, dynamic>.from(_materials[i] as Map);
                    final mid = ((m['id'] ?? 0) as num).toInt();
                    final isFree = m['isFreeTier'] == true || ((m['price'] ?? 0) as num) <= 0;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: Colors.transparent,
                        child: ListTile(
                          leading: _thumbBox(m['thumbnailUrl']?.toString(), Icons.picture_as_pdf),
                          title: Text((m['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: (isFree ? TutorSetuTeacherTheme.successGreen : TutorSetuTeacherTheme.saffronOrange).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    isFree ? 'FREE' : '₹${m['price']}',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: isFree ? TutorSetuTeacherTheme.successGreen : TutorSetuTeacherTheme.saffronOrange),
                                  ),
                                ),
                                Text('${m['subject']} • ${m['classGrade']}', style: const TextStyle(fontSize: 11.5, color: TutorSetuTeacherTheme.textMuted)),
                              ],
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            tooltip: 'Delete Note',
                            onPressed: () async {
                              if (!await _confirmDelete((m['title'] ?? 'Note').toString())) return;
                              final ok = await TeacherApiService.deleteStudyMaterial(mid);
                              if (ok) {
                                _loadAll();
                              } else if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: Colors.red, content: Text(TeacherApiService.lastDeleteError ?? 'Could not delete study material.')));
                              }
                            },
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildTestsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _showCreateTestModal,
              icon: const Icon(Icons.quiz_outlined),
              label: const Text('+ Create Digital Mock Test / Test Series'),
            ),
          ),
        ),
        Expanded(
          child: _tests.isEmpty
              ? const Center(child: Text('No mock tests created yet.'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: _tests.length,
                  itemBuilder: (_, i) {
                    final t = Map<String, dynamic>.from(_tests[i] as Map);
                    final tid = ((t['id'] ?? 1) as num).toInt();
                    final hasPdf = (t['testPdfUrl'] ?? '').toString().isNotEmpty;
                    final mcqCount = ((t['questionCount'] ?? 0) as num).toInt();
                    final isFree = t['isFree'] == true || ((t['price'] ?? 0) as num) <= 0;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _thumbBox(t['thumbnailUrl']?.toString(), Icons.quiz_outlined),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text((t['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: (isFree ? TutorSetuTeacherTheme.successGreen : TutorSetuTeacherTheme.saffronOrange).withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              isFree ? 'FREE' : '₹${t['price']}',
                                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: isFree ? TutorSetuTeacherTheme.successGreen : TutorSetuTeacherTheme.saffronOrange),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: TutorSetuTeacherTheme.navyBlue.withValues(alpha: 0.08),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              '${hasPdf ? 'PDF Attached' : 'No PDF'} • $mcqCount MCQs',
                                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: TutorSetuTeacherTheme.navyBlue),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text('${t['subject']} • ${t['durationMinutes']} mins • ${t['folderCount'] ?? 0} Folders (${t['testCount'] ?? 0} Tests)', style: const TextStyle(fontSize: 11.5, color: TutorSetuTeacherTheme.textMuted)),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                  tooltip: 'Delete Mock Test',
                                  onPressed: () async {
                                    if (!await _confirmDelete((t['title'] ?? 'Mock Test').toString())) return;
                                    final ok = await TeacherApiService.deleteMockTest(tid);
                                    if (ok) {
                                      _loadAll();
                                    } else if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: Colors.red, content: Text(TeacherApiService.lastDeleteError ?? 'Could not delete mock test.')));
                                    }
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                if (hasPdf)
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: TutorSetuTeacherTheme.saffronOrange,
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: _convertingTestIds.contains(tid) ? null : () => _convertPdfToMcqs(tid),
                                    icon: _convertingTestIds.contains(tid)
                                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                        : const Icon(Icons.bolt_rounded, size: 17),
                                    label: Text(_convertingTestIds.contains(tid) ? 'Extracting MCQs...' : '⚡ Convert PDF to Live MCQs'),
                                  ),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.navyBlue),
                                  onPressed: () async {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => ManageTestSeriesFoldersScreen(seriesId: tid, initialSeries: t)),
                                    );
                                    _loadAll();
                                  },
                                  icon: const Icon(Icons.folder_copy_outlined, size: 16),
                                  label: const Text('Manage Folders & Tests'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _showAddQuestionModal(tid, (t['title'] ?? 'Test').toString()),
                                  icon: const Icon(Icons.add, size: 16),
                                  label: const Text('Add MCQ'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _showBulkImportMcqModal(tid, (t['title'] ?? 'Test').toString()),
                                  icon: const Icon(Icons.playlist_add_check, size: 16),
                                  label: const Text('Import MCQs (JSON/Text)'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final res = await TeacherApiService.requestPremiumListing('mocktest', tid);
                                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((res['message'] ?? 'Requested!').toString())));
                                  },
                                  icon: const Icon(Icons.workspace_premium, size: 16, color: TutorSetuTeacherTheme.saffronOrange),
                                  label: const Text('Request Premium Listing'),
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

  void _showReplyDoubtDialog(Map<String, dynamic> doubt) {
    final replyCtrl = TextEditingController(text: (doubt['teacherReply'] ?? '').toString());
    String? replyPhotoUrl;
    String? replyPhotoName;
    bool uploading = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('Reply to ${doubt['studentName'] ?? 'Student'}', style: const TextStyle(color: TutorSetuTeacherTheme.navyBlue, fontWeight: FontWeight.w800, fontSize: 16)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text((doubt['questionText'] ?? '').toString(), style: const TextStyle(fontSize: 12.5, color: TutorSetuTeacherTheme.textMuted)),
                const SizedBox(height: 10),
                TextField(controller: replyCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Your Solution / Explanation')),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: uploading
                      ? null
                      : () async {
                          final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                          if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                          setDlgState(() => uploading = true);
                          final f = picked.files.first;
                          final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'doubts');
                          setDlgState(() {
                            replyPhotoUrl = res['url']?.toString();
                            replyPhotoName = f.name;
                            uploading = false;
                          });
                        },
                  icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                  label: Text(uploading ? 'Uploading...' : (replyPhotoName ?? 'Attach Solution Photo (Optional)')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (replyCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await TeacherApiService.replyPhotoDoubt((doubt['id'] as num).toInt(), replyCtrl.text.trim(), replyPhotoUrl: replyPhotoUrl);
                _loadAll();
              },
              child: const Text('Send Reply'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCommentsTab() {
    if (_comments.isEmpty && _photoDoubts.isEmpty) {
      return const Center(child: Text('No student doubts or comments yet.'));
    }
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (_photoDoubts.isNotEmpty) ...[
          const Text('Student Doubts (With Photos)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: TutorSetuTeacherTheme.navyBlue)),
          const SizedBox(height: 8),
          ..._photoDoubts.map((raw) {
            final d = Map<String, dynamic>.from(raw as Map);
            final photoUrl = (d['photoUrl'] ?? '').toString();
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text((d['studentName'] ?? 'Student').toString(), style: const TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                        Chip(label: Text((d['status'] ?? 'Open').toString(), style: const TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text((d['questionText'] ?? '').toString(), style: const TextStyle(fontSize: 13.5)),
                    if (photoUrl.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(photoUrl, height: 140, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                      ),
                    ],
                    if ((d['teacherReply'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: TutorSetuTeacherTheme.iceBackground, borderRadius: BorderRadius.circular(8)),
                        child: Text('Your Reply: ${d['teacherReply']}', style: const TextStyle(fontSize: 12.5, color: TutorSetuTeacherTheme.navyBlue, fontWeight: FontWeight.w600)),
                      ),
                    ],
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _showReplyDoubtDialog(d),
                        icon: const Icon(Icons.reply, size: 16),
                        label: Text((d['teacherReply'] ?? '').toString().isNotEmpty ? 'Update Reply' : 'Reply Doubt'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
        ],
        if (_comments.isNotEmpty) ...[
          const Text('Content Comments', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: TutorSetuTeacherTheme.navyBlue)),
          const SizedBox(height: 8),
          ..._comments.map((raw) {
            final c = Map<String, dynamic>.from(raw as Map);
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text((c['userName'] ?? 'Student').toString(), style: const TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                        Chip(label: Text((c['itemType'] ?? 'Batch').toString(), style: const TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text((c['commentText'] ?? '').toString(), style: const TextStyle(fontSize: 13.5)),
                    if (c['teacherReply'] != null && c['teacherReply'].toString().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: TutorSetuTeacherTheme.iceBackground, borderRadius: BorderRadius.circular(8)),
                        child: Text('Your Reply: ${c['teacherReply']}', style: const TextStyle(fontSize: 12.5, color: TutorSetuTeacherTheme.navyBlue, fontWeight: FontWeight.w600)),
                      ),
                    ],
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _showReplyCommentDialog(c),
                        icon: const Icon(Icons.reply, size: 16),
                        label: const Text('Reply'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}
