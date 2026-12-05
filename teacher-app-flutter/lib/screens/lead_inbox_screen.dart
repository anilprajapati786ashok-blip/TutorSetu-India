import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import 'availability_and_docs_screen.dart';

class LeadInboxScreen extends StatefulWidget {
  const LeadInboxScreen({super.key});

  @override
  State<LeadInboxScreen> createState() => _LeadInboxScreenState();
}

class _LeadInboxScreenState extends State<LeadInboxScreen> {
  bool _loading = false;
  List<dynamic> _leads = [];
  String _verificationStatus = 'Draft';

  @override
  void initState() {
    super.initState();
    _fetchLeads();
  }

  Future<void> _fetchLeads() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        TeacherApiService.getLeads(),
        TeacherApiService.getDashboard(),
      ]);
      if (mounted) {
        setState(() {
          _leads = results[0] as List<dynamic>;
          final dash = results[1] as Map<String, dynamic>;
          _verificationStatus = (dash['verificationStatus'] ?? 'Draft').toString();
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showVerificationRequiredDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Verification Required', style: TextStyle(color: TutorSetuTeacherTheme.navyBlue, fontWeight: FontWeight.w800)),
        content: Text(
          'Your educator account status is "$_verificationStatus". Please upload your Govt ID & Qualification Certificate and wait for Admin verification before accepting student leads.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const AvailabilityAndDocsScreen())).then((_) => _fetchLeads());
            },
            child: const Text('Upload Govt ID & Certificate'),
          ),
        ],
      ),
    );
  }

  void _showAcceptDemoModal(Map<String, dynamic> lead) {
    if (_verificationStatus != 'Verified') {
      _showVerificationRequiredDialog();
      return;
    }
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
      body: Column(
        children: [
          if (_verificationStatus != 'Verified')
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4E5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: TutorSetuTeacherTheme.saffronOrange),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_user_outlined, color: TutorSetuTeacherTheme.saffronOrange),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Verification Required ($_verificationStatus): Upload Govt ID & Qualification Certificate to accept leads.',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: TutorSetuTeacherTheme.navyBlue),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AvailabilityAndDocsScreen())).then((_) => _fetchLeads()),
                    child: const Text('Upload', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          Expanded(
            child: RefreshIndicator(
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
                                child: ElevatedButton.icon(
                                  onPressed: () => _showAcceptDemoModal(l),
                                  icon: Icon(_verificationStatus == 'Verified' ? Icons.check_circle_outline : Icons.lock_outline, size: 16),
                                  label: Text(_verificationStatus == 'Verified' ? 'Accept & Propose Demo' : 'Verify to Accept'),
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
          ),
        ],
      ),
    );
  }
}
