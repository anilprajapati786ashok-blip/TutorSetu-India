import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import 'availability_and_docs_screen.dart';

class GrowthHubScreen extends StatefulWidget {
  const GrowthHubScreen({super.key});

  @override
  State<GrowthHubScreen> createState() => _GrowthHubScreenState();
}

class _GrowthHubScreenState extends State<GrowthHubScreen> {
  bool _loading = true;
  Map<String, dynamic> _data = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await TeacherApiService.getGrowthHub();
    if (mounted) {
      setState(() {
        _data = res;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final score = (_data['profileCompleteness'] as num?)?.toInt() ?? 80;
    final tips = (_data['improvementTips'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final cert = (_data['certificateStatus'] as Map?) ?? {};
    final webinars = (_data['webinars'] as List?) ?? [];
    final teachingTips = (_data['teachingTips'] as List?) ?? [];
    final resources = (_data['subjectResources'] as List?) ?? [];

    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Teacher Growth Hub'),
          actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _load)],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Profile Completeness Score Card
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: TutorSetuTeacherTheme.heroGradient,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: TutorSetuTeacherTheme.softShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Profile Completeness', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: TutorSetuTeacherTheme.saffronOrange,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text('$score%', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: score / 100.0,
                              minHeight: 10,
                              backgroundColor: Colors.white24,
                              valueColor: const AlwaysStoppedAnimation<Color>(TutorSetuTeacherTheme.saffronOrange),
                            ),
                          ),
                          if (tips.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            const Text('Boost Your Search Rank:', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            ...tips.map((t) => Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text('• $t', style: const TextStyle(color: Colors.white, fontSize: 12)),
                                )),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AvailabilityAndDocsScreen())),
                              style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.white54)),
                              child: const Text('Complete Profile & Docs', style: TextStyle(color: Colors.white)),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Certificate Progress Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: TutorSetuTeacherTheme.softShadow,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: cert['isUnlocked'] == true ? const Color(0xFFEAF7EE) : TutorSetuTeacherTheme.orangeLight,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.workspace_premium_rounded,
                              size: 32,
                              color: cert['isUnlocked'] == true ? TutorSetuTeacherTheme.successGreen : TutorSetuTeacherTheme.saffronOrange,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (cert['badgeName'] ?? 'TutorSetu Certified Educator').toString(),
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  cert['isUnlocked'] == true
                                      ? 'Unlocked! Displayed on your public profile to boost demo conversions.'
                                      : 'Complete ID + Qualification verification and 1 demo to unlock.',
                                  style: const TextStyle(fontSize: 12.5, color: TutorSetuTeacherTheme.textMuted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Upcoming Free Webinars
                    const Text('Upcoming Free Webinars', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                    const SizedBox(height: 8),
                    ...webinars.map((w) => Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: TutorSetuTeacherTheme.orangeLight,
                              child: Icon(Icons.video_library_rounded, color: TutorSetuTeacherTheme.saffronOrange),
                            ),
                            title: Text((w['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                            subtitle: Text('${w['subject'] ?? 'All'} • ${w['durationMinutes'] ?? 45} mins • FREE\n${w['description'] ?? ''}'),
                            isThreeLine: true,
                            trailing: ElevatedButton(
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Registered for "${w['title']}"! Reminder added.')),
                                );
                              },
                              style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                              child: const Text('Join Free', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                        )),
                    const SizedBox(height: 14),

                    // Teaching Tips & Subject Resources
                    const Text('High-Retention Teaching Tips', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                    const SizedBox(height: 8),
                    ...teachingTips.map((t) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(Icons.lightbulb_outline, color: TutorSetuTeacherTheme.saffronOrange),
                            title: Text((t['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                            subtitle: Text((t['description'] ?? '').toString(), style: const TextStyle(fontSize: 12.5)),
                          ),
                        )),
                    const SizedBox(height: 14),

                    const Text('Subject Resource Packs', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                    const SizedBox(height: 8),
                    ...resources.map((r) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(Icons.picture_as_pdf_outlined, color: TutorSetuTeacherTheme.navyBlue),
                            title: Text((r['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                            subtitle: Text('${r['subject'] ?? ''} — ${r['description'] ?? ''}', style: const TextStyle(fontSize: 12)),
                            trailing: OutlinedButton(
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Downloading ${r['title']}...')),
                                );
                              },
                              child: const Text('Download'),
                            ),
                          ),
                        )),
                  ],
                ),
              ),
      ),
    );
  }
}
