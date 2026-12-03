import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';

class TeachingToolsScreen extends StatefulWidget {
  const TeachingToolsScreen({super.key});

  @override
  State<TeachingToolsScreen> createState() => _TeachingToolsScreenState();
}

class _TeachingToolsScreenState extends State<TeachingToolsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  bool _loading = false;

  List<dynamic> _students = [];
  List<dynamic> _homeworkList = [];
  List<dynamic> _doubts = [];
  List<dynamic> _reports = [];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _loadAllData();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    setState(() => _loading = true);
    try {
      final stds = await TeacherApiService.getActiveStudents();
      final hw = await TeacherApiService.getHomework();
      final doubts = await TeacherApiService.getDoubts();
      final reps = await TeacherApiService.getProgressReports(1);

      if (mounted) {
        setState(() {
          _students = stds;
          _homeworkList = hw;
          _doubts = doubts;
          _reports = reps;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showMarkAttendanceDialog(Map<String, dynamic> student) {
    bool isPresent = true;
    final remarksCtrl = TextEditingController(text: 'Attentive in class');
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: Text('Mark Attendance: ${student['fullName']}', style: const TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.navyBlue, fontSize: 16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Date: ${DateTime.now().toString().split(' ').first}'),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ChoiceChip(
                    label: const Text('Present ✓'),
                    selected: isPresent,
                    selectedColor: const Color(0xFFEAF7EE),
                    onSelected: (v) => setModalState(() => isPresent = true),
                  ),
                  const SizedBox(width: 12),
                  ChoiceChip(
                    label: const Text('Absent ✗'),
                    selected: !isPresent,
                    selectedColor: Colors.red.shade50,
                    onSelected: (v) => setModalState(() => isPresent = false),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: remarksCtrl,
                decoration: const InputDecoration(labelText: 'Session Remarks / Topic Covered'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(ctx);
                await TeacherApiService.markAttendance(
                  student['studentId'] as int,
                  DateTime.now().toIso8601String().split('T').first,
                  isPresent,
                  remarks: remarksCtrl.text.trim(),
                );
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Attendance recorded for ${student['fullName']}!')),
                  );
                }
              },
              child: const Text('Save Attendance'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAssignHomeworkDialog() {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final subjectCtrl = TextEditingController(text: 'Mathematics');
    final maxMarksCtrl = TextEditingController(text: '25');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Assign New Homework 📝', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.navyBlue)),
            const SizedBox(height: 12),
            TextField(controller: subjectCtrl, decoration: const InputDecoration(labelText: 'Subject', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Homework Title / Topic', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: descCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Instructions / Exercise Questions', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: maxMarksCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Max Marks', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await TeacherApiService.assignHomework({
                  'studentId': _students.isNotEmpty ? _students.first['studentId'] : 1,
                  'subject': subjectCtrl.text.trim(),
                  'title': titleCtrl.text.trim(),
                  'description': descCtrl.text.trim(),
                  'dueDate': DateTime.now().add(const Duration(days: 3)).toIso8601String(),
                  'maxMarks': int.tryParse(maxMarksCtrl.text) ?? 25,
                });
                _loadAllData();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Homework assigned to student!')));
                }
              },
              icon: const Icon(Icons.send),
              label: const Text('Assign Homework'),
            ),
          ],
        ),
      ),
    );
  }

  void _showGradeHomeworkDialog(Map<String, dynamic> hw) {
    final marksCtrl = TextEditingController(text: '22');
    final feedbackCtrl = TextEditingController(text: 'Excellent step-by-step working. Minor calculation slip in Q3.');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Grade: ${hw['title']}', style: const TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.navyBlue, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Student: ${hw['studentName']} • Max Marks: ${hw['maxMarks']}'),
            const SizedBox(height: 10),
            TextField(controller: marksCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Marks Awarded')),
            const SizedBox(height: 10),
            TextField(controller: feedbackCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Teacher Remarks / Constructive Feedback')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await TeacherApiService.gradeHomework(
                hw['id'] as int,
                int.tryParse(marksCtrl.text) ?? 20,
                feedbackCtrl.text.trim(),
              );
              _loadAllData();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Homework graded & feedback sent!')));
              }
            },
            child: const Text('Submit Grade'),
          ),
        ],
      ),
    );
  }

  void _showReplyDoubtDialog(Map<String, dynamic> doubt) {
    final answerCtrl = TextEditingController(text: 'When b^2 - 4ac < 0, the term inside square root becomes negative, resulting in imaginary/complex conjugate roots.');
    final videoUrlCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Solve Doubt: ${doubt['title']}', style: const TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.navyBlue, fontSize: 15)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Question: ${doubt['description'] ?? ""}', style: const TextStyle(fontSize: 13, color: TutorSetuTeacherTheme.textMuted)),
            const SizedBox(height: 12),
            TextField(controller: answerCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Written Explanation / Solution')),
            const SizedBox(height: 10),
            TextField(controller: videoUrlCtrl, decoration: const InputDecoration(labelText: 'Optional Video / Loom / YouTube explanation URL')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await TeacherApiService.replyDoubt(
                doubt['id'] as int,
                answerCtrl.text.trim(),
                videoUrl: videoUrlCtrl.text.trim().isNotEmpty ? videoUrlCtrl.text.trim() : null,
              );
              _loadAllData();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Doubt solution posted to student!')));
              }
            },
            child: const Text('Send Explanation'),
          ),
        ],
      ),
    );
  }

  void _showCreateReportDialog() {
    final attCtrl = TextEditingController(text: '95');
    final sylCtrl = TextEditingController(text: '80');
    final testCtrl = TextEditingController(text: '88');
    final weakCtrl = TextEditingController(text: 'Triangles Geometry Theorems');
    final remarksCtrl = TextEditingController(text: 'Making consistent progress. Strong in algebra; needs practice in geometric proofs.');
    final planCtrl = TextEditingController(text: 'Complete NCERT exemplar proofs & 2 full-length mock tests.');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
        child: ListView(
          shrinkWrap: true,
          children: [
            const Text('Generate Monthly Progress Report 📊', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.navyBlue)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: TextField(controller: attCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Attendance %'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: sylCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Syllabus %'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: testCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Avg Test Score'))),
              ],
            ),
            const SizedBox(height: 10),
            TextField(controller: weakCtrl, decoration: const InputDecoration(labelText: 'Weak Topics Identified')),
            const SizedBox(height: 10),
            TextField(controller: remarksCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Teacher Remarks for Parents')),
            const SizedBox(height: 10),
            TextField(controller: planCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Next Month Action Plan')),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                await TeacherApiService.createProgressReport({
                  'studentId': 1,
                  'monthYear': 'December 2026',
                  'attendancePercentage': double.tryParse(attCtrl.text) ?? 95,
                  'syllabusCompletedPercentage': double.tryParse(sylCtrl.text) ?? 80,
                  'testScoreAverage': double.tryParse(testCtrl.text) ?? 88,
                  'weakTopics': weakCtrl.text.trim(),
                  'teacherRemarks': remarksCtrl.text.trim(),
                  'nextMonthPlan': planCtrl.text.trim(),
                });
                _loadAllData();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Monthly progress report published for parents!')));
                }
              },
              icon: const Icon(Icons.send),
              label: const Text('Publish Report to Parents'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Teaching Tools & Students'),
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: TutorSetuTeacherTheme.saffronOrange,
          tabs: const [
            Tab(text: 'Students & Attendance'),
            Tab(text: 'Homework & Grading'),
            Tab(text: 'Doubt Solver'),
            Tab(text: 'Monthly Reports'),
          ],
        ),
        actions: [
          IconButton(onPressed: _loadAllData, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabCtrl,
              children: [
                _buildStudentsTab(),
                _buildHomeworkTab(),
                _buildDoubtsTab(),
                _buildReportsTab(),
              ],
            ),
    );
  }

  Widget _buildStudentsTab() {
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _students.length,
      itemBuilder: (ctx, i) {
        final s = _students[i];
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
                    Text(s['fullName'] ?? 'Student', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: TutorSetuTeacherTheme.navyBlue)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xFFEAF7EE), borderRadius: BorderRadius.circular(8)),
                      child: Text('Active (${s['attendanceRate'] ?? 94}%)', style: const TextStyle(color: TutorSetuTeacherTheme.successGreen, fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text('Subject: ${s['subject']}  •  Fee: ₹${s['monthlyFee']}/mo', style: const TextStyle(color: TutorSetuTeacherTheme.textMuted, fontSize: 13)),
                Text('Phone: ${s['mobileNumber']}', style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _showMarkAttendanceDialog(s),
                      icon: const Icon(Icons.check_circle_outline, size: 16),
                      label: const Text('Mark Attendance'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHomeworkTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Assigned Homework', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: TutorSetuTeacherTheme.navyBlue)),
              ElevatedButton.icon(
                onPressed: _showAssignHomeworkDialog,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Assign Homework'),
                style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _homeworkList.length,
            itemBuilder: (ctx, i) {
              final hw = _homeworkList[i];
              final isSubmitted = hw['status'] == 'Submitted';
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
                          Expanded(child: Text(hw['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: TutorSetuTeacherTheme.navyBlue))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: TutorSetuTeacherTheme.orangeLight, borderRadius: BorderRadius.circular(6)),
                            child: Text(hw['status'] ?? '', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.saffronOrange)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('Student: ${hw['studentName']} • Max: ${hw['maxMarks']} marks', style: const TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted)),
                      if (hw['solutionUrl'] != null) ...[
                        const SizedBox(height: 6),
                        Text('Submission: ${hw['solutionUrl']}', style: const TextStyle(fontSize: 12, color: Colors.blue)),
                      ],
                      const SizedBox(height: 10),
                      if (isSubmitted)
                        Align(
                          alignment: Alignment.centerRight,
                          child: ElevatedButton.icon(
                            onPressed: () => _showGradeHomeworkDialog(hw),
                            icon: const Icon(Icons.edit, size: 16),
                            label: const Text('Grade & Give Feedback'),
                          ),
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

  Widget _buildDoubtsTab() {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _doubts.length,
      itemBuilder: (ctx, i) {
        final d = _doubts[i];
        final isAnswered = d['status'] == 'Resolved' || d['answer'] != null;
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
                    Expanded(child: Text(d['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: TutorSetuTeacherTheme.navyBlue))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: isAnswered ? const Color(0xFFEAF7EE) : TutorSetuTeacherTheme.orangeLight, borderRadius: BorderRadius.circular(6)),
                      child: Text(isAnswered ? 'Resolved' : 'Pending', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isAnswered ? TutorSetuTeacherTheme.successGreen : TutorSetuTeacherTheme.saffronOrange)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text('From: ${d['studentName']} • ${d['subject']}', style: const TextStyle(color: TutorSetuTeacherTheme.textMuted, fontSize: 12)),
                const SizedBox(height: 6),
                Text(d['description'] ?? '', style: const TextStyle(fontSize: 13)),
                if (d['answer'] != null) ...[
                  const Divider(height: 16),
                  Text('Your Answer: ${d['answer']}', style: const TextStyle(fontWeight: FontWeight.w600, color: TutorSetuTeacherTheme.navyBlue, fontSize: 12)),
                ] else ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      onPressed: () => _showReplyDoubtDialog(d),
                      icon: const Icon(Icons.reply, size: 16),
                      label: const Text('Reply with Solution'),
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

  Widget _buildReportsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Monthly Progress Reports', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: TutorSetuTeacherTheme.navyBlue)),
              ElevatedButton.icon(
                onPressed: _showCreateReportDialog,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('New Report'),
                style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _reports.length,
            itemBuilder: (ctx, i) {
              final r = _reports[i];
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
                          Text('${r['studentName']} - ${r['monthYear']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: TutorSetuTeacherTheme.navyBlue)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: const Color(0xFFEAF7EE), borderRadius: BorderRadius.circular(6)),
                            child: const Text('Verified', style: TextStyle(color: TutorSetuTeacherTheme.successGreen, fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildStatPill('Attendance', '${r['attendancePercentage']}%'),
                          _buildStatPill('Syllabus', '${r['syllabusCompletedPercentage']}%'),
                          _buildStatPill('Avg Score', '${r['testScoreAverage']}%'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text('Remarks: ${r['teacherRemarks']}', style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                      const SizedBox(height: 4),
                      Text('Next Month: ${r['nextMonthPlan']}', style: const TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted)),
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

  Widget _buildStatPill(String title, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: TutorSetuTeacherTheme.iceBackground, borderRadius: BorderRadius.circular(8)),
      child: Column(
        children: [
          Text(title, style: const TextStyle(fontSize: 10, color: TutorSetuTeacherTheme.textMuted)),
          Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.navyBlue)),
        ],
      ),
    );
  }
}
