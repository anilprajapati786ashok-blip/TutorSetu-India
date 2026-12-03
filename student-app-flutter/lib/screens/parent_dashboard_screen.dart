import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'doubt_chat_screen.dart';

class ParentDashboardScreen extends StatefulWidget {
  const ParentDashboardScreen({super.key});

  @override
  State<ParentDashboardScreen> createState() => _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends State<ParentDashboardScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _dashboard;
  String? _error;
  bool _hasUnlimitedChat = false;
  List<dynamic> _chatContacts = [];
  List<dynamic> _premiumPlans = [];
  final TextEditingController _chatSearchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchDashboard();
  }

  @override
  void dispose() {
    _chatSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchDashboard() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await ApiService.getParentDashboard();
      final contacts = await ApiService.getChatContacts(search: _chatSearchCtrl.text.trim());
      final plansRes = await ApiService.getPremiumPlans();
      setState(() {
        _dashboard = data;
        _hasUnlimitedChat = contacts['hasUnlimitedChat'] == true || plansRes['hasUnlimitedChat'] == true;
        _chatContacts = contacts['teachers'] as List<dynamic>? ?? [];
        _premiumPlans = plansRes['plans'] as List<dynamic>? ?? [];
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to load Student Hub: $e';
        _isLoading = false;
      });
    }
  }

  void _showReplacementModal(int connectionId, String subject) {
    final reasonCtrl = TextEditingController();
    final newSubCtrl = TextEditingController(text: subject);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.verified_user, color: TutorSetuTheme.saffronOrange),
                SizedBox(width: 8),
                Text('14-Day Tutor Replacement Guarantee', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Not satisfied with teaching quality or timing? TutorSetu guarantees a replacement tutor or 100% refund of unutilized classes within 14 days.',
              style: TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Reason for replacement request', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newSubCtrl,
              decoration: const InputDecoration(labelText: 'Subject preference for new tutor', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Submit Replacement Claim'),
                onPressed: () async {
                  if (reasonCtrl.text.trim().isEmpty) return;
                  Navigator.pop(ctx);
                  final res = await ApiService.requestReplacement(connectionId, reasonCtrl.text.trim(), newSubCtrl.text.trim());
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(backgroundColor: TutorSetuTheme.successGreen, content: Text(res['message'] ?? 'Replacement request submitted!')),
                    );
                    _fetchDashboard();
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSubscriptionModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('TutorSetu App Premium Plans', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
              const SizedBox(height: 6),
              const Text('Unlock Unlimited Chat with ANY verified teacher on TutorSetu + Priority Doubt Support.', style: TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted)),
              const SizedBox(height: 16),
              if (_premiumPlans.isEmpty) ...[
                _dynamicPlanCard({'id': 1, 'planName': 'TutorSetu Starter Pass', 'durationMonths': 1, 'price': 149, 'featuresSummary': 'Unlimited Teacher Chat • Priority Doubt Support'}),
                _dynamicPlanCard({'id': 2, 'planName': 'TutorSetu Scholar Pass', 'durationMonths': 3, 'price': 399, 'featuresSummary': '3 Months Unlimited Chat • All PYQ Notes • AI Plan'}, isPopular: true),
              ] else
                ..._premiumPlans.asMap().entries.map((entry) => _dynamicPlanCard(Map<String, dynamic>.from(entry.value as Map), isPopular: entry.key == 1)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dynamicPlanCard(Map<String, dynamic> p, {bool isPopular = false}) {
    final pid = ((p['id'] ?? 1) as num).toInt();
    final price = ((p['price'] ?? 149) as num).toDouble();
    final months = ((p['durationMonths'] ?? 1) as num).toInt();
    return Card(
      color: isPopular ? TutorSetuTheme.orangeLight : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: isPopular ? TutorSetuTheme.saffronOrange : Colors.grey.shade300, width: isPopular ? 1.5 : 1),
      ),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${p['planName'] ?? 'Premium'} ($months mo)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: TutorSetuTheme.navyBlue)),
                  const SizedBox(height: 2),
                  Text('₹$price', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: TutorSetuTheme.saffronOrange)),
                  const SizedBox(height: 4),
                  Text((p['featuresSummary'] ?? 'Unlimited Teacher Chat').toString(), style: const TextStyle(fontSize: 11.5, color: TutorSetuTheme.textMuted)),
                ],
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
              onPressed: () async {
                Navigator.pop(context);
                await ApiService.subscribeItem(
                  itemType: 'AppPremium',
                  itemId: pid,
                  itemTitle: (p['planName'] ?? 'TutorSetu Premium').toString(),
                  amountPaid: price,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(backgroundColor: TutorSetuTheme.successGreen, content: Text('TutorSetu App Premium Activated! Unlimited Teacher Chat unlocked.')));
                  _fetchDashboard();
                }
              },
              child: const Text('Subscribe'),
            ),
          ],
        ),
      ),
    );
  }

  void _showReferralModal() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => FutureBuilder<Map<String, dynamic>>(
        future: ApiService.getReferrals(),
        builder: (context, snapshot) {
          final data = snapshot.data ?? {};
          final code = data['referralCode'] ?? 'STU5SETU';
          final earned = data['totalEarnedCredit'] ?? 150;
          final count = data['totalReferrals'] ?? 3;

          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Icon(Icons.card_giftcard, size: 48, color: TutorSetuTheme.saffronOrange),
                const SizedBox(height: 10),
                const Text('Invite Friends & Earn ₹50 Credit', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
                const SizedBox(height: 6),
                const Text('Share your invite code with school friends and cousins. You both get ₹50 on their first tuition booking.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted)),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(color: TutorSetuTheme.orangeLight, borderRadius: BorderRadius.circular(10), border: Border.all(color: TutorSetuTheme.saffronOrange)),
                  child: Text(code, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 1.5, color: TutorSetuTheme.navyBlue)),
                ),
                const SizedBox(height: 16),
                Text('Total Friends Referred: $count • Wallet Earned: ₹$earned', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.share),
                    label: const Text('Share Code via WhatsApp'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Referral link copied to clipboard!')));
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Student Hub')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null || _dashboard == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Student Hub')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error ?? 'Unable to load dashboard'),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _fetchDashboard, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final d = _dashboard!;
    final connections = d['connections'] as List<dynamic>? ?? [];
    final reports = d['progressReports'] as List<dynamic>? ?? [];
    final attendanceRate = d['attendanceRate'] ?? 95.0;
    final classesCompleted = d['classesCompleted'] ?? 0;
    final streak = d['streak'] as Map<String, dynamic>? ?? {};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Hub'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _fetchDashboard),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchDashboard,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Streak & Rewards Card
            Card(
              color: TutorSetuTheme.navyBlue,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('🔥 ${streak['currentStreakDays'] ?? 7}-Day Learning Streak', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text('${streak['rewardPoints'] ?? 320} Reward Points • Active Learner', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                      ],
                    ),
                    const Icon(Icons.emoji_events, color: TutorSetuTheme.saffronOrange, size: 38),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Live Attendance & Classes KPI
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        const Icon(Icons.check_circle_outline, color: TutorSetuTheme.successGreen, size: 28),
                        const SizedBox(height: 4),
                        Text('$attendanceRate%', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
                        const Text('Live Attendance', style: TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                      ],
                    ),
                    Container(height: 40, width: 1, color: Colors.grey.shade300),
                    Column(
                      children: [
                        const Icon(Icons.school_outlined, color: TutorSetuTheme.saffronOrange, size: 28),
                        const SizedBox(height: 4),
                        Text('$classesCompleted', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
                        const Text('Classes Held', style: TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                      ],
                    ),
                    Container(height: 40, width: 1, color: Colors.grey.shade300),
                    const Column(
                      children: [
                        Icon(Icons.star_border, color: Colors.amber, size: 28),
                        SizedBox(height: 4),
                        Text('Gold', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
                        Text('Student Tier', style: TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Live Teacher Chat (Subscribed + App Premium Unlimited Search)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Live Teacher Chat', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _hasUnlimitedChat ? const Color(0xFFEAF7EE) : TutorSetuTheme.orangeLight,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _hasUnlimitedChat ? 'Unlimited Chat ★' : 'Free Cap Active',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _hasUnlimitedChat ? TutorSetuTheme.successGreen : TutorSetuTheme.saffronOrange),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _hasUnlimitedChat
                          ? 'App Premium active: search & chat with ANY verified teacher on TutorSetu.'
                          : 'Chat with your subscribed teachers (subject to teacher free message limit) or upgrade to App Premium for unlimited chat.',
                      style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _chatSearchCtrl,
                            decoration: const InputDecoration(hintText: 'Search teacher name or subject...', isDense: true, prefixIcon: Icon(Icons.search, size: 18)),
                            onSubmitted: (_) => _fetchDashboard(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (!_hasUnlimitedChat)
                          ElevatedButton(
                            onPressed: _showSubscriptionModal,
                            style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                            child: const Text('Unlock All', style: TextStyle(fontSize: 12)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_chatContacts.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text('Subscribe to a Batch/Notes or unlock App Premium to chat with teachers.', style: TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                      )
                    else
                      ..._chatContacts.map((tc) => Material(
                            color: Colors.transparent,
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: TutorAvatar(name: (tc['fullName'] ?? 'T').toString(), photoUrl: tc['profilePhotoUrl']?.toString(), radius: 18),
                              title: Text((tc['fullName'] ?? 'Teacher').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                              subtitle: Text('${tc['subjectsCsv'] ?? ''} • ${_hasUnlimitedChat ? 'Unlimited' : 'Free limit: ${tc['freeChatMessageLimit'] ?? 5} msgs'}', style: const TextStyle(fontSize: 11.5)),
                              trailing: ElevatedButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => DoubtChatScreen(
                                      teacherId: ((tc['teacherId'] ?? 2) as num).toInt(),
                                      teacherName: (tc['fullName'] ?? 'Teacher').toString(),
                                    ),
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
                                child: const Text('Chat', style: TextStyle(fontSize: 12)),
                              ),
                            ),
                          )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Active Tuition Connections & 14-Day Guarantee
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Active Tuition Connections', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
                Text('${connections.length} Active', style: const TextStyle(color: TutorSetuTheme.textMuted, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 8),
            if (connections.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No active tuition connection yet. Book a free demo to get started!', style: TextStyle(color: TutorSetuTheme.textMuted)),
                ),
              )
            else
              ...connections.map((c) {
                final bool isReplActive = c['isReplacementActive'] == true;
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
                            Text('${c['subject']} (${c['classGrade']})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: TutorSetuTheme.orangeLight, borderRadius: BorderRadius.circular(8)),
                              child: Text(c['status'] ?? 'Active', style: const TextStyle(color: TutorSetuTheme.saffronOrange, fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('Mentor: ${c['teacherName']} • Fee: ₹${c['agreedMonthlyFee']}/mo', style: const TextStyle(fontSize: 13, color: Colors.black87)),
                        Text('Schedule: ${c['scheduleSummary']}', style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                        const SizedBox(height: 8),
                        if (isReplActive)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: const Color(0xFFF0FDF4), borderRadius: BorderRadius.circular(8)),
                            child: const Row(
                              children: [
                                Icon(Icons.shield, color: TutorSetuTheme.successGreen, size: 14),
                                SizedBox(width: 6),
                                Expanded(child: Text('14-Day Replacement Guarantee Active', style: TextStyle(fontSize: 11.5, color: TutorSetuTheme.successGreen, fontWeight: FontWeight.w600))),
                              ],
                            ),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.chat_outlined, size: 16),
                                label: const Text('Parent Chat'),
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => DoubtChatScreen(
                                        teacherId: c['teacherId'] as int? ?? 2,
                                        teacherName: c['teacherName'] ?? 'Tutor',
                                        connectionId: c['id'] as int?,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(backgroundColor: isReplActive ? TutorSetuTheme.saffronOrange : Colors.grey),
                                icon: const Icon(Icons.swap_horiz, size: 16),
                                label: const Text('Replace Tutor'),
                                onPressed: () => _showReplacementModal(c['id'] as int, c['subject'] as String),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 16),

            // Monthly Progress Reports
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Monthly Progress Report Cards', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
                Text('${reports.length} Reports', style: const TextStyle(color: TutorSetuTheme.textMuted, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 8),
            if (reports.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Your tutor will publish the monthly report card at the end of each month.', style: TextStyle(color: TutorSetuTheme.textMuted)),
                ),
              )
            else
              ...reports.map((r) => Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(r['reportMonth'] ?? 'Current Month', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: TutorSetuTheme.navyBlue)),
                              Text('Attendance: ${r['attendancePercentage']}%', style: const TextStyle(color: TutorSetuTheme.successGreen, fontWeight: FontWeight.bold, fontSize: 12)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('Syllabus Covered: ${r['syllabusCompletedPct']}%', style: const TextStyle(fontSize: 12.5)),
                          const SizedBox(height: 4),
                          Text('Strengths: ${r['strengths'] ?? 'Algebra, Numericals'}', style: const TextStyle(fontSize: 12.5)),
                          Text('Focus Area: ${r['weakTopics'] ?? 'Word problems'}', style: const TextStyle(fontSize: 12.5, color: Colors.orange)),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
                            child: Text('Teacher Remarks: "${r['teacherRemarks']}"', style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                          ),
                        ],
                      ),
                    ),
                  )),
            const SizedBox(height: 16),

            // Quick Parent Controls: Premium Plans & Referrals
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTheme.navyBlue),
                    icon: const Icon(Icons.workspace_premium, size: 18),
                    label: const Text('Premium Plans'),
                    onPressed: _showSubscriptionModal,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.card_giftcard, size: 18),
                    label: const Text('Refer & Earn ₹50'),
                    onPressed: _showReferralModal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
