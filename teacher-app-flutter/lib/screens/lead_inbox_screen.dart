import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';

class LeadInboxScreen extends StatefulWidget {
  const LeadInboxScreen({super.key});

  @override
  State<LeadInboxScreen> createState() => _LeadInboxScreenState();
}

class _LeadInboxScreenState extends State<LeadInboxScreen> {
  bool _loading = false;
  List<dynamic> _leads = [];

  @override
  void initState() {
    super.initState();
    _fetchLeads();
  }

  Future<void> _fetchLeads() async {
    setState(() => _loading = true);
    try {
      final data = await TeacherApiService.getLeads();
      if (mounted) setState(() => _leads = data);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showAcceptDemoModal(Map<String, dynamic> lead) {
    final dateCtrl = TextEditingController(text: DateTime.now().add(const Duration(days: 1)).toString().split(' ').first);
    final slotCtrl = TextEditingController(text: lead['preferredTiming'] ?? '05:00 PM - 06:00 PM');
    final linkCtrl = TextEditingController(text: 'https://meet.google.com/xyz-demo-tutorsetu');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Accept & Schedule Demo: ${lead['studentName']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: TutorSetuTeacherTheme.navyBlue)),
            const SizedBox(height: 6),
            Text('Subject: ${lead['subject']} • ${lead['classGrade']}', style: const TextStyle(color: TutorSetuTeacherTheme.textMuted, fontSize: 13)),
            const SizedBox(height: 14),
            TextField(controller: dateCtrl, decoration: const InputDecoration(labelText: 'Demo Date (YYYY-MM-DD)', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: slotCtrl, decoration: const InputDecoration(labelText: 'Proposed Time Slot', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: linkCtrl, decoration: const InputDecoration(labelText: 'Online Meeting Link (if Online Demo)', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                await TeacherApiService.respondLead(lead['id'] as int, 'Accepted');
                await TeacherApiService.respondDemo(
                  lead['id'] as int,
                  'Accepted',
                  proposedSlot: '${dateCtrl.text.trim()} ${slotCtrl.text.trim()}',
                  meetingLink: linkCtrl.text.trim(),
                );
                _fetchLeads();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Lead accepted! Free Demo slot proposed to ${lead['studentName']}.')),
                  );
                }
              },
              icon: const Icon(Icons.check_circle),
              label: const Text('Confirm & Send Free Demo Slot'),
            ),
          ],
        ),
      ),
    );
  }

  void _showScoreBreakdown(Map<String, dynamic> lead) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Match Quality: ${lead['studentName']}', style: const TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.navyBlue, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('TutorSetu 30/20/20/10/10/10 Matching Algorithm:', style: TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.saffronOrange, fontSize: 13)),
            const SizedBox(height: 10),
            const Text('• Subject & Topic Mastery: 30%'),
            const Text('• Travel Distance & Locality: 20%'),
            const Text('• Availability Slot Overlap: 20%'),
            const Text('• Monthly Budget Compatibility: 10%'),
            const Text('• Historical Parent Rating: 10%'),
            const Text('• 4-Level Verification Trust: 10%'),
            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Overall Genuine Match:', style: TextStyle(fontWeight: FontWeight.bold)),
                Text('${lead['matchScore'] ?? 95}% Match', style: const TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.saffronOrange)),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Genuine Student Leads'),
        actions: [
          IconButton(onPressed: _fetchLeads, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchLeads,
        child: _loading && _leads.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _leads.length,
                itemBuilder: (context, i) {
                  final l = _leads[i];
                  final matchScore = l['matchScore'] ?? 95;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text('${l['subject']} • ${l['classGrade']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.navyBlue)),
                              ),
                              InkWell(
                                onTap: () => _showScoreBreakdown(l),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(color: TutorSetuTeacherTheme.orangeLight, borderRadius: BorderRadius.circular(12)),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text('$matchScore% Match', style: const TextStyle(color: TutorSetuTeacherTheme.saffronOrange, fontWeight: FontWeight.bold, fontSize: 12)),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.info_outline, size: 12, color: TutorSetuTeacherTheme.saffronOrange),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('Student: ${l['studentName']}  |  Area: ${l['locality']}', style: const TextStyle(fontWeight: FontWeight.w500)),
                          Text('Mode: ${l['teachingMode']}  |  Budget: ${l['budget']}'),
                          Text('Preferred Slot: ${l['preferredTiming']}', style: const TextStyle(color: TutorSetuTeacherTheme.textMuted, fontSize: 13)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () async {
                                    final messenger = ScaffoldMessenger.of(context);
                                    await TeacherApiService.respondLead(l['id'] as int, 'Declined');
                                    _fetchLeads();
                                    if (mounted) {
                                      messenger.showSnackBar(const SnackBar(content: Text('Lead declined gracefully.')));
                                    }
                                  },
                                  child: const Text('Decline'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () => _showAcceptDemoModal(l),
                                  child: const Text('Accept & Propose Demo'),
                                ),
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
    );
  }
}
