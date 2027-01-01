import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class ManageTestSeriesFoldersScreen extends StatefulWidget {
  final int seriesId;
  final Map<String, dynamic>? initialSeries;

  const ManageTestSeriesFoldersScreen({
    super.key,
    required this.seriesId,
    this.initialSeries,
  });

  @override
  State<ManageTestSeriesFoldersScreen> createState() => _ManageTestSeriesFoldersScreenState();
}

class _ManageTestSeriesFoldersScreenState extends State<ManageTestSeriesFoldersScreen> {
  bool _loading = true;
  Map<String, dynamic> _series = {};
  List<dynamic> _folders = [];
  List<dynamic> _standalone = [];
  final Set<int> _extractingIds = {};

  @override
  void initState() {
    super.initState();
    if (widget.initialSeries != null) {
      _series = Map<String, dynamic>.from(widget.initialSeries!);
    }
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await TeacherApiService.getTestSeriesDetail(widget.seriesId);
    if (!mounted) return;
    setState(() {
      if (res['series'] is Map) _series = Map<String, dynamic>.from(res['series'] as Map);
      _folders = (res['folders'] as List<dynamic>?) ?? [];
      _standalone = (res['standaloneTests'] as List<dynamic>?) ?? [];
      _loading = false;
    });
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

  void _showFolderDialog({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: (existing?['folderName'] ?? '').toString());
    final descCtrl = TextEditingController(text: (existing?['description'] ?? '').toString());
    final thumbCtrl = TextEditingController(text: (existing?['thumbnailUrl'] ?? '').toString());
    String? thumbName;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(isEdit ? 'Edit Subject / Paper Folder' : 'New Test Series Folder'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Folder Name (e.g. Full Length Mocks / Physics) *')),
                const SizedBox(height: 10),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description (Optional)')),
                const SizedBox(height: 10),
                TextField(controller: thumbCtrl, decoration: const InputDecoration(labelText: 'Custom 16:9 Thumbnail URL (Optional)')),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png'], withData: true);
                    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                    final f = picked.files.first;
                    final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                    setDlg(() {
                      thumbCtrl.text = (res['url'] ?? '').toString();
                      thumbName = f.name;
                    });
                  },
                  icon: const Icon(Icons.image_outlined, size: 17),
                  label: Text(thumbName ?? 'Upload 16:9 Folder Thumbnail'),
                ),
                if (thumbCtrl.text.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Image.network(TeacherApiService.resolveFileUrl(thumbCtrl.text.trim()), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                final payload = {
                  'folderName': nameCtrl.text.trim(),
                  'description': descCtrl.text.trim(),
                  'thumbnailUrl': thumbCtrl.text.trim().isNotEmpty ? thumbCtrl.text.trim() : null,
                };
                if (isEdit) {
                  await TeacherApiService.updateTestSeriesFolder((existing['id'] as num).toInt(), payload);
                } else {
                  await TeacherApiService.createTestSeriesFolder(widget.seriesId, payload);
                }
                _load();
              },
              child: Text(isEdit ? 'Save Folder' : 'Create Folder'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddOrEditTestDialog({int? folderId, Map<String, dynamic>? existingTest}) {
    final isEdit = existingTest != null;
    final titleCtrl = TextEditingController(text: (existingTest?['title'] ?? '').toString());
    final subjCtrl = TextEditingController(text: (existingTest?['subject'] ?? _series['subject'] ?? 'General').toString());
    final durCtrl = TextEditingController(text: (existingTest?['durationMinutes'] ?? 30).toString());
    final marksCtrl = TextEditingController(text: (existingTest?['totalMarks'] ?? 50).toString());
    final thumbCtrl = TextEditingController(text: (existingTest?['thumbnailUrl'] ?? '').toString());
    String? pdfUrl = existingTest?['testPdfUrl']?.toString();
    String? pdfName;
    String? thumbName;
    String testType = (existingTest?['testType'] ?? 'FULL_LENGTH_MOCK').toString();
    if (!['FULL_LENGTH_MOCK', 'CHAPTER_WISE', 'PYQ', 'WEEKLY_TEST'].contains(testType)) testType = 'FULL_LENGTH_MOCK';
    bool isFreePreview = existingTest?['isFreePreview'] == true;
    bool autoExtract = true;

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
                  Text(isEdit ? 'Edit Mock Test' : 'Add Mock Test to Folder', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Test Title (e.g. Mock Test #1 - Full Syllabus) *')),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: testType,
                    decoration: const InputDecoration(labelText: 'Test Type'),
                    items: const [
                      DropdownMenuItem(value: 'FULL_LENGTH_MOCK', child: Text('Full-Length Mock Test')),
                      DropdownMenuItem(value: 'CHAPTER_WISE', child: Text('Chapter-wise Test')),
                      DropdownMenuItem(value: 'PYQ', child: Text('Previous Year (PYQ)')),
                      DropdownMenuItem(value: 'WEEKLY_TEST', child: Text('Weekly Test')),
                    ],
                    onChanged: (v) => setModalState(() => testType = v ?? 'FULL_LENGTH_MOCK'),
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: subjCtrl, decoration: const InputDecoration(labelText: 'Subject')),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: durCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duration (Mins)'))),
                      const SizedBox(width: 10),
                      Expanded(child: TextField(controller: marksCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Total Marks'))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Free Preview Test (Unlocked for everyone)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    value: isFreePreview,
                    activeThumbColor: TutorSetuTeacherTheme.successGreen,
                    onChanged: (v) => setModalState(() => isFreePreview = v),
                  ),
                  TextField(controller: thumbCtrl, decoration: const InputDecoration(labelText: 'Custom 16:9 Thumbnail URL (Optional)')),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png'], withData: true);
                      if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                      final f = picked.files.first;
                      final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'materials');
                      setModalState(() {
                        thumbCtrl.text = (res['url'] ?? '').toString();
                        thumbName = f.name;
                      });
                    },
                    icon: const Icon(Icons.image_outlined),
                    label: Text(thumbName ?? 'Upload 16:9 Test Thumbnail'),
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
                    label: Text(pdfName ?? (pdfUrl != null && pdfUrl!.isNotEmpty ? 'PDF Attached ✓ (Change)' : 'Upload Test PDF (Optional)')),
                  ),
                  if (!isEdit && pdfUrl != null && pdfUrl!.isNotEmpty)
                    Material(
                      color: Colors.transparent,
                      child: CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: autoExtract,
                        activeColor: TutorSetuTeacherTheme.saffronOrange,
                        title: const Text('⚡ Auto-extract CBT MCQs from PDF (up to 200 Qs)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                        onChanged: (v) => setModalState(() => autoExtract = v ?? true),
                      ),
                    ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () async {
                      if (titleCtrl.text.trim().isEmpty) return;
                      Navigator.pop(ctx);
                      final payload = {
                        'title': titleCtrl.text.trim(),
                        'subject': subjCtrl.text.trim(),
                        'classGrade': (_series['classGrade'] ?? 'All').toString(),
                        'categoryName': _series['categoryName'],
                        'subCategoryName': _series['subCategoryName'],
                        'taxonomyPath': _series['taxonomyPath'],
                        'testType': testType,
                        'durationMinutes': int.tryParse(durCtrl.text) ?? 30,
                        'totalMarks': double.tryParse(marksCtrl.text) ?? 50,
                        'thumbnailUrl': thumbCtrl.text.trim().isNotEmpty ? thumbCtrl.text.trim() : null,
                        'testPdfUrl': pdfUrl,
                        'price': 0,
                        'isFree': _series['isFree'] == true,
                        'isFreePreview': isFreePreview,
                        'testSeriesId': widget.seriesId,
                        'folderId': folderId ?? existingTest?['folderId'],
                      };
                      if (isEdit) {
                        await TeacherApiService.updateMockTest((existingTest['id'] as num).toInt(), payload);
                        _load();
                      } else {
                        final res = await TeacherApiService.createMockTest(payload);
                        final newId = ((res['test']?['id'] ?? 0) as num).toInt();
                        await _load();
                        if (autoExtract && pdfUrl != null && pdfUrl!.isNotEmpty && newId > 0) {
                          await _extractPdfForTest(newId);
                        }
                      }
                    },
                    child: Text(isEdit ? 'Save Test' : 'Add Test'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _extractPdfForTest(int testId) async {
    setState(() => _extractingIds.add(testId));
    final res = await TeacherApiService.extractMockTestQuestionsFromPdf(testId);
    if (!mounted) return;
    setState(() => _extractingIds.remove(testId));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ((res['extractedCount'] ?? 0) as num) > 0 ? TutorSetuTeacherTheme.successGreen : Colors.red,
        content: Text((res['message'] ?? 'Extraction completed').toString()),
      ),
    );
    _load();
  }

  void _showAddMcqDialog(int testId, String testTitle) {
    final qCtrl = TextEditingController();
    final aCtrl = TextEditingController();
    final bCtrl = TextEditingController();
    final cCtrl = TextEditingController();
    final dCtrl = TextEditingController();
    final expCtrl = TextEditingController();
    String correct = 'A';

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
                  Text('Add MCQ to $testTitle', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  TextField(controller: qCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Question *')),
                  const SizedBox(height: 8),
                  TextField(controller: aCtrl, decoration: const InputDecoration(labelText: 'Option A *')),
                  const SizedBox(height: 8),
                  TextField(controller: bCtrl, decoration: const InputDecoration(labelText: 'Option B *')),
                  const SizedBox(height: 8),
                  TextField(controller: cCtrl, decoration: const InputDecoration(labelText: 'Option C *')),
                  const SizedBox(height: 8),
                  TextField(controller: dCtrl, decoration: const InputDecoration(labelText: 'Option D *')),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: correct,
                    decoration: const InputDecoration(labelText: 'Correct Option'),
                    items: const ['A', 'B', 'C', 'D'].map((o) => DropdownMenuItem(value: o, child: Text('Option $o'))).toList(),
                    onChanged: (v) => setModalState(() => correct = v ?? 'A'),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: expCtrl, decoration: const InputDecoration(labelText: 'Solution / Explanation (Optional)')),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: () async {
                      if (qCtrl.text.trim().isEmpty || aCtrl.text.trim().isEmpty || bCtrl.text.trim().isEmpty) return;
                      Navigator.pop(ctx);
                      await TeacherApiService.addMockTestQuestion(testId, {
                        'questionText': qCtrl.text.trim(),
                        'optionA': aCtrl.text.trim(),
                        'optionB': bCtrl.text.trim(),
                        'optionC': cCtrl.text.trim(),
                        'optionD': dCtrl.text.trim(),
                        'correctOption': correct,
                        'explanation': expCtrl.text.trim(),
                        'marks': 1,
                      });
                      _load();
                    },
                    child: const Text('Save Question'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _testRow(Map<String, dynamic> ct) {
    final tid = ((ct['id'] ?? 0) as num).toInt();
    final hasPdf = (ct['testPdfUrl'] ?? '').toString().isNotEmpty;
    final mcqCount = ((ct['questionCount'] ?? 0) as num).toInt();
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                TutorSetuThumbBox(
                  customThumb: ct['thumbnailUrl']?.toString(),
                  width: 76,
                  height: 43,
                  fallbackIcon: Icons.quiz_rounded,
                  showPlayOverlay: false,
                  badgeText: '${ct['durationMinutes'] ?? 30}m',
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text((ct['title'] ?? 'Test').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                      const SizedBox(height: 2),
                      Text(
                        '${ct['subject'] ?? ''} • $mcqCount MCQs${hasPdf ? ' • PDF ✓' : ''}${ct['isFreePreview'] == true ? ' • Free Preview' : ''}',
                        style: const TextStyle(fontSize: 11.5, color: TutorSetuTeacherTheme.textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: () => _showAddOrEditTestDialog(existingTest: ct),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                  onPressed: () async {
                    if (!await _confirmDelete((ct['title'] ?? 'Test').toString())) return;
                    if (await TeacherApiService.deleteMockTest(tid)) _load();
                  },
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _showAddMcqDialog(tid, (ct['title'] ?? 'Test').toString()),
                  icon: const Icon(Icons.add, size: 15),
                  label: const Text('Add MCQ', style: TextStyle(fontSize: 11.5)),
                ),
                if (hasPdf)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange),
                    onPressed: _extractingIds.contains(tid) ? null : () => _extractPdfForTest(tid),
                    icon: _extractingIds.contains(tid)
                        ? const SizedBox(width: 13, height: 13, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.bolt_rounded, size: 15),
                    label: Text(_extractingIds.contains(tid) ? 'Extracting...' : '⚡ PDF -> Live MCQs', style: const TextStyle(fontSize: 11.5)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final thumbUrl = TeacherApiService.resolveFileUrl(_series['thumbnailUrl']?.toString());
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: Text((_series['title'] ?? 'Test Series Folders').toString()),
          actions: [
            IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: thumbUrl.isNotEmpty
                            ? Image.network(thumbUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _seriesBannerFallback())
                            : _seriesBannerFallback(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text((_series['title'] ?? '').toString(), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                              Text(
                                '${_series['taxonomyPath'] ?? _series['categoryName'] ?? ''} • ${_series['validityDays'] ?? 180}d • ${_series['languageLabel'] ?? 'Bilingual'}',
                                style: const TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange),
                          onPressed: () => _showFolderDialog(),
                          icon: const Icon(Icons.create_new_folder_outlined, size: 17),
                          label: const Text('New Folder'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (_folders.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              const Text('No folders inside this Test Series yet.', style: TextStyle(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                              const Text('Create folders (e.g., Full-Length Mocks, Subject Tests, PYQs) and add individual CBT tests inside them.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: TutorSetuTeacherTheme.textMuted)),
                              const SizedBox(height: 12),
                              ElevatedButton(onPressed: () => _showFolderDialog(), child: const Text('Create First Folder')),
                            ],
                          ),
                        ),
                      )
                    else
                      ..._folders.map((raw) {
                        final f = Map<String, dynamic>.from(raw as Map);
                        final fid = ((f['id'] ?? 0) as num).toInt();
                        final tests = (f['tests'] as List<dynamic>?) ?? [];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ExpansionTile(
                            initiallyExpanded: true,
                            leading: TutorSetuThumbBox(
                              customThumb: f['thumbnailUrl']?.toString(),
                              width: 72,
                              height: 41,
                              fallbackIcon: Icons.folder_rounded,
                              showPlayOverlay: false,
                              badgeText: '${tests.length}',
                            ),
                            title: Text((f['folderName'] ?? 'Folder').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                            subtitle: Text('${tests.length} Test${tests.length == 1 ? '' : 's'}', style: const TextStyle(fontSize: 12)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(icon: const Icon(Icons.edit_outlined, size: 18), onPressed: () => _showFolderDialog(existing: f)),
                                IconButton(icon: const Icon(Icons.add_circle_outline, color: TutorSetuTeacherTheme.saffronOrange), onPressed: () => _showAddOrEditTestDialog(folderId: fid)),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                                  onPressed: () async {
                                    if (!await _confirmDelete((f['folderName'] ?? 'Folder').toString())) return;
                                    if (await TeacherApiService.deleteTestSeriesFolder(fid)) _load();
                                  },
                                ),
                              ],
                            ),
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    if (tests.isEmpty)
                                      const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('No tests in this folder yet.', style: TextStyle(fontSize: 12.5, color: TutorSetuTeacherTheme.textMuted)))
                                    else
                                      ...tests.map((ct) => _testRow(Map<String, dynamic>.from(ct as Map))),
                                    OutlinedButton.icon(
                                      onPressed: () => _showAddOrEditTestDialog(folderId: fid),
                                      icon: const Icon(Icons.add, size: 16),
                                      label: const Text('Add Test in This Folder'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    if (_standalone.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const Text('Unassigned Tests', style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      ..._standalone.map((ct) => _testRow(Map<String, dynamic>.from(ct as Map))),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _seriesBannerFallback() {
    return Container(
      decoration: const BoxDecoration(gradient: TutorSetuTeacherTheme.heroGradient),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.quiz_rounded, color: Colors.white, size: 40),
            const SizedBox(height: 6),
            Text((_series['title'] ?? 'Test Series').toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}
