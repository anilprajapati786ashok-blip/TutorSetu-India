import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';

class ClassCalendarScreen extends StatefulWidget {
  const ClassCalendarScreen({super.key});

  @override
  State<ClassCalendarScreen> createState() => _ClassCalendarScreenState();
}

class _ClassCalendarScreenState extends State<ClassCalendarScreen> {
  bool _loading = true;
  int _selectedDayIndex = 0;
  List<Map<String, dynamic>> _events = [];

  final List<DateTime> _weekDays = List.generate(7, (i) => DateTime.now().add(Duration(days: i)));

  @override
  void initState() {
    super.initState();
    _loadCalendar();
  }

  Future<void> _loadCalendar() async {
    setState(() => _loading = true);
    final data = await ApiService.getCalendar();
    final List<Map<String, dynamic>> merged = [];

    for (final key in ['demos', 'connections', 'batchSessions', 'examPlans']) {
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
          'title': 'Free Demo with Ananya Sharma',
          'subtitle': 'Online Google Meet • Mathematics (Class 10)',
          'scheduledAt': now.add(const Duration(hours: 3)).toIso8601String(),
          'status': 'Confirmed',
        },
        {
          'type': 'OneOnOne',
          'title': 'Physics 1-on-1 Tuition — Rajesh Verma',
          'subtitle': 'Mon, Wed, Fri • 06:00 PM - 07:00 PM',
          'scheduledAt': now.add(const Duration(days: 1, hours: 2)).toIso8601String(),
          'status': 'Active',
        },
        {
          'type': 'LiveBatch',
          'title': 'CBSE Class 10 Maths Mastery: Quadratic Equations',
          'subtitle': 'YouTube Unlisted Live • 60 mins',
          'scheduledAt': now.add(const Duration(days: 2, hours: 4)).toIso8601String(),
          'status': 'Scheduled',
        },
        {
          'type': 'ExamReminder',
          'title': 'Exam Target: CBSE Board Pre-Board 1',
          'subtitle': 'AI Study Plan Milestone • Weekly Mock Test Due',
          'scheduledAt': now.add(const Duration(days: 4)).toIso8601String(),
          'status': 'Upcoming',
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

  Color _typeColor(String type) {
    switch (type) {
      case 'FreeDemo':
        return TutorSetuTheme.saffronOrange;
      case 'LiveBatch':
        return Colors.red.shade700;
      case 'ExamReminder':
        return Colors.purple.shade700;
      default:
        return TutorSetuTheme.navyBlue;
    }
  }

  IconData _typeIcon(String type) {
    switch (type) {
      case 'FreeDemo':
        return Icons.play_circle_outline;
      case 'LiveBatch':
        return Icons.live_tv_rounded;
      case 'ExamReminder':
        return Icons.alarm_on_rounded;
      default:
        return Icons.school_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Class & Exam Timetable'),
          actions: [
            IconButton(icon: const Icon(Icons.refresh), onPressed: _loadCalendar),
          ],
        ),
        body: Column(
          children: [
            // 7-day strip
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
                          gradient: selected ? TutorSetuTheme.heroGradient : null,
                          color: selected ? null : TutorSetuTheme.iceBackground,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: selected ? TutorSetuTheme.navyBlue : Colors.grey.shade300),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              DateFormat('EEE').format(day),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: selected ? Colors.white70 : TutorSetuTheme.textMuted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              DateFormat('dd').format(day),
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: selected ? Colors.white : TutorSetuTheme.navyBlue,
                              ),
                            ),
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
                  ? const Padding(padding: EdgeInsets.all(16), child: ShimmerListPlaceholder(count: 4))
                  : _events.isEmpty
                      ? const EmptyStateIllustration(
                          icon: Icons.event_available,
                          title: 'No Classes Scheduled Yet',
                          subtitle: 'Book a free demo or enroll in a live batch to see your weekly timetable here.',
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _events.length,
                          itemBuilder: (context, i) {
                            final ev = _events[i];
                            final type = (ev['type'] ?? 'OneOnOne').toString();
                            final color = _typeColor(type);
                            final dt = DateTime.tryParse((ev['scheduledAt'] ?? '').toString()) ?? DateTime.now();
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: TutorSetuTheme.softShadow,
                                border: Border(left: BorderSide(color: color, width: 4.5)),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(_typeIcon(type), color: color, size: 24),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: color.withValues(alpha: 0.1),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Text(type, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
                                            ),
                                            const Spacer(),
                                            Text(
                                              DateFormat('dd MMM, hh:mm a').format(dt),
                                              style: const TextStyle(fontSize: 11.5, color: TutorSetuTheme.textMuted, fontWeight: FontWeight.w600),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          (ev['title'] ?? '').toString(),
                                          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          (ev['subtitle'] ?? '').toString(),
                                          style: const TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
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
