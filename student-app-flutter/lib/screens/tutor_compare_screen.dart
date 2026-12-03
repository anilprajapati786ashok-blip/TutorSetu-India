import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'tutor_detail_screen.dart';

class TutorCompareScreen extends StatefulWidget {
  final List<int> tutorIds;

  const TutorCompareScreen({super.key, required this.tutorIds});

  @override
  State<TutorCompareScreen> createState() => _TutorCompareScreenState();
}

class _TutorCompareScreenState extends State<TutorCompareScreen> {
  bool _isLoading = true;
  List<dynamic> _tutors = [];

  @override
  void initState() {
    super.initState();
    _fetchComparison();
  }

  Future<void> _fetchComparison() async {
    try {
      final data = await ApiService.compareTutors(widget.tutorIds);
      setState(() {
        _tutors = data;
        _isLoading = false;
      });
    } catch (_) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Compare Shortlisted Tutors'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _tutors.isEmpty
              ? const Center(child: Text('Please select at least 2 tutors to compare.'))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Side-by-Side Tutor Comparison',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Compare qualifications, fees, experience, ratings, and verified badges to choose your best fit mentor.',
                        style: TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted),
                      ),
                      const SizedBox(height: 16),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Card(
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(TutorSetuTheme.orangeLight),
                            columns: [
                              const DataColumn(label: Text('Parameter', style: TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue))),
                              ..._tutors.map((t) => DataColumn(
                                    label: Text(t['fullName'] ?? 'Tutor', style: const TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
                                  )),
                            ],
                            rows: [
                              DataRow(cells: [
                                const DataCell(Text('Qualification', style: TextStyle(fontWeight: FontWeight.w600))),
                                ..._tutors.map((t) => DataCell(Text(t['qualification'] ?? 'Graduate'))),
                              ]),
                              DataRow(cells: [
                                const DataCell(Text('Experience', style: TextStyle(fontWeight: FontWeight.w600))),
                                ..._tutors.map((t) => DataCell(Text('${t['experienceYears'] ?? 0} yrs'))),
                              ]),
                              DataRow(cells: [
                                const DataCell(Text('Monthly Fee', style: TextStyle(fontWeight: FontWeight.w600))),
                                ..._tutors.map((t) => DataCell(Text('₹${t['monthlyFee']}/mo', style: const TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTheme.saffronOrange)))),
                              ]),
                              DataRow(cells: [
                                const DataCell(Text('Rating', style: TextStyle(fontWeight: FontWeight.w600))),
                                ..._tutors.map((t) => DataCell(Text('${t['ratingAvg']} ★ (${t['totalReviews']} reviews)'))),
                              ]),
                              DataRow(cells: [
                                const DataCell(Text('Teaching Mode', style: TextStyle(fontWeight: FontWeight.w600))),
                                ..._tutors.map((t) => DataCell(Text(t['teachingMode'] ?? 'Both'))),
                              ]),
                              DataRow(cells: [
                                const DataCell(Text('Subjects', style: TextStyle(fontWeight: FontWeight.w600))),
                                ..._tutors.map((t) => DataCell(Text(t['subjects'] ?? ''))),
                              ]),
                              DataRow(cells: [
                                const DataCell(Text('Verification', style: TextStyle(fontWeight: FontWeight.w600))),
                                ..._tutors.map((t) => DataCell(Row(
                                      children: [
                                        const Icon(Icons.verified, color: TutorSetuTheme.successGreen, size: 16),
                                        const SizedBox(width: 4),
                                        Text(t['isVerified'] == true ? 'Verified' : 'Under Review', style: const TextStyle(fontSize: 12)),
                                      ],
                                    ))),
                              ]),
                              DataRow(cells: [
                                const DataCell(Text('Action', style: TextStyle(fontWeight: FontWeight.w600))),
                                ..._tutors.map((t) => DataCell(
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => TutorDetailScreen(teacherId: t['teacherId'] as int? ?? 2),
                                            ),
                                          );
                                        },
                                        child: const Text('View Profile', style: TextStyle(fontSize: 12)),
                                      ),
                                    )),
                              ]),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
