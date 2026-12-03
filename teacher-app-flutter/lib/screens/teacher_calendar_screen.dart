import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';

class TeacherCalendarScreen extends StatefulWidget {
  const TeacherCalendarScreen({super.key});

  @override
  State<TeacherCalendarScreen> createState() => _TeacherCalendarScreenState();
}

class _TeacherCalendarScreenState extends State<TeacherCalendarScreen> {
  bool _loading = true;
  int _selectedDayIndex = 0;
  List<Map<String, dynamic>> _events = [];
  final List<DateTime> _weekDays = List.generate(7, (i) => DateTime.now().add(Duration(days: i)));

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await TeacherApiService.getCalendar();
    final List<Map<String, dynamic>> merged = [];
    for (final key in ['demos', 'connections', 'batchSessions']) {
      final list = data[key] as List<dynamic>? ?? [];
      for (final item in list) {
        merged.add(Map<String, dynamic>.from(item as Map));
      }
    }
    if (merged.isEmpty) {
      final now = DateTime.now();
      merged.addAll([
        {
          'type': 'FreeDemo',
          'title': 'Free Demo: Aarav Gupta (Class 10 Maths)',
          'subtitle': 'Online Google Meet • Requested',
          'scheduledAt': now.add(const Duration(hours: 2)).toIso8601String(),
        },
        {
          'type': 'OneOnOne',
          'title': 'Class 12 Physics — Rohan Verma',
          'subtitle': 'Mon, Wed, Fri • 05:00 PM - 06:30 PM',
          'scheduledAt': now.add(const Duration(days: 1, hours: 3)).toIso8601String(),
        },
        {
          'type': 'LiveBatch',
          'title': 'CBSE Class 10 Maths Mastery: Quadratic Equations',
          'subtitle': 'YouTube Unlisted Live • 60 mins',
          'scheduledAt': now.add(const Duration(days: 2, hours: 5)).toIso8601String(),
        },
      ]);
    }
    if (mounted) {
      setState(() {
        _events = merged;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Teaching Schedule & Calendar'),
          actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _load)],
        ),
        body: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
              child: SizedBox(
                height: 68,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _weekDays.length,
                  itemBuilder: (context, i) {
                    final day = _weekDays[i];
                    final selected = i == _selectedDayIndex;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedDayIndex = i),
                      child: Container(
                        width: 58,
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        decoration: BoxDecoration(
                          gradient: selected ? TutorSetuTeacherTheme.heroGradient : null,
                          color: selected ? null : TutorSetuTeacherTheme.iceBackground,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: selected ? TutorSetuTeacherTheme.navyBlue : Colors.grey.shade300),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(DateFormat('EEE').format(day), style: TextStyle(fontSize: 11.5, color: selected ? Colors.white70 : TutorSetuTeacherTheme.textMuted)),
                            const SizedBox(height: 4),
                            Text(DateFormat('dd').format(day), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: selected ? Colors.white : TutorSetuTeacherTheme.navyBlue)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _events.length,
                      itemBuilder: (context, i) {
                        final ev = _events[i];
                        final dt = DateTime.tryParse((ev['scheduledAt'] ?? '').toString()) ?? DateTime.now();
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: TutorSetuTeacherTheme.orangeLight,
                              child: Icon(Icons.event_available, color: TutorSetuTeacherTheme.saffronOrange),
                            ),
                            title: Text((ev['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: TutorSetuTeacherTheme.navyBlue)),
                            subtitle: Text('${ev['subtitle'] ?? ''}\n${DateFormat('dd MMM, hh:mm a').format(dt)}'),
                            isThreeLine: true,
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
