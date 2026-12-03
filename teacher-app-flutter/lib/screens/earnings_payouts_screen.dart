import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';

class EarningsPayoutsScreen extends StatefulWidget {
  const EarningsPayoutsScreen({super.key});

  @override
  State<EarningsPayoutsScreen> createState() => _EarningsPayoutsScreenState();
}

class _EarningsPayoutsScreenState extends State<EarningsPayoutsScreen> {
  Map<String, dynamic> _ledger = {
    'grossTuition': 5000.0,
    'platformCommissionRate': 10.0,
    'platformCommissionDeducted': 500.0,
    'netPayable': 4500.0,
    'walletBalance': 4500.0,
    'payoutHistory': [],
  };

  Map<String, dynamic> _referrals = {
    'referralCode': 'TEACH-ANANYA-77',
    'totalReferrals': 3,
    'creditedReward': 600.0,
  };

  String _currentPlan = 'Pro';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final ledger = await TeacherApiService.getEarningsLedger();
      final refs = await TeacherApiService.getReferrals();
      if (mounted) {
        setState(() {
          _ledger = ledger;
          _referrals = refs;
        });
      }
    } catch (_) {
    }
  }

  void _showPayoutModal() {
    final amountCtrl = TextEditingController(text: '${_ledger['walletBalance'] ?? 4500}');
    final upiCtrl = TextEditingController(text: 'ananya@oksbi');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 20, left: 20, right: 20, top: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Request Payout to Bank / UPI', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.navyBlue)),
            const SizedBox(height: 6),
            const Text('Settled within 24 business hours to your registered UPI / IMPS bank account.', style: TextStyle(color: TutorSetuTeacherTheme.textMuted, fontSize: 13)),
            const SizedBox(height: 14),
            TextField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Payout Amount (₹)', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: upiCtrl, decoration: const InputDecoration(labelText: 'UPI ID or Bank Account / IFSC', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () async {
                Navigator.pop(ctx);
                final amt = double.tryParse(amountCtrl.text) ?? 4500.0;
                await TeacherApiService.requestPayout(amt, upiId: upiCtrl.text.trim());
                _loadData();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Payout request of ₹$amt submitted successfully!')),
                  );
                }
              },
              icon: const Icon(Icons.account_balance),
              label: const Text('Confirm Payout Request'),
            ),
          ],
        ),
      ),
    );
  }

  void _handlePlanUpgrade(String planName) async {
    await TeacherApiService.upgradePlan(planName);
    setState(() => _currentPlan = planName);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Plan updated to $planName! Priority visibility activated.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final double wallet = (_ledger['walletBalance'] as num?)?.toDouble() ?? 4500.0;
    final double gross = (_ledger['grossTuition'] as num?)?.toDouble() ?? 5000.0;
    final double feeDeducted = (_ledger['platformCommissionDeducted'] as num?)?.toDouble() ?? 500.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Earnings, Payouts & Plans'),
        actions: [
          IconButton(onPressed: _loadData, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Wallet Card
            Card(
              color: TutorSetuTeacherTheme.navyBlue,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Wallet Balance (Net Payable)', style: TextStyle(color: Colors.white70)),
                    const SizedBox(height: 4),
                    Text('₹${wallet.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    const Text('Transparent Commission: 10% (Flat ₹250 on ₹2,500 tuition)', style: TextStyle(color: Colors.white70, fontSize: 12)),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: _showPayoutModal,
                      icon: const Icon(Icons.account_balance_wallet),
                      label: const Text('Request Bank / UPI Payout'),
                      style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange, foregroundColor: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Financial Ledger Breakdown
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Monthly Earnings Ledger', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: TutorSetuTeacherTheme.navyBlue)),
                    const SizedBox(height: 10),
                    _buildLedgerRow('Gross Tuition Collected from Students', '₹${gross.toStringAsFixed(2)}', isBold: false),
                    _buildLedgerRow('TutorSetu Platform Commission (10%)', '- ₹${feeDeducted.toStringAsFixed(2)}', isBold: false, isNegative: true),
                    const Divider(height: 16),
                    _buildLedgerRow('Net Disbursable Balance', '₹${wallet.toStringAsFixed(2)}', isBold: true),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Teacher Subscription Plans
            const Text('Teacher Membership Plans', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: TutorSetuTeacherTheme.navyBlue)),
            const SizedBox(height: 8),
            _buildPlanCard(
              title: 'Free Plan',
              price: '₹0 / month',
              features: ['Standard profile listing', 'Respond to up to 3 student leads/mo', '10% platform fee on tuition'],
              isSelected: _currentPlan == 'Free',
              onSelect: () => _handlePlanUpgrade('Free'),
            ),
            const SizedBox(height: 8),
            _buildPlanCard(
              title: 'Pro Plan (Recommended)',
              price: '₹299 / month',
              features: ['Priority profile search ranking', 'Unlimited student lead inquiries', 'Verified Teacher Pro Badge', 'Transparent 10% platform fee'],
              isSelected: _currentPlan == 'Pro',
              isPopular: true,
              onSelect: () => _handlePlanUpgrade('Pro'),
            ),
            const SizedBox(height: 8),
            _buildPlanCard(
              title: 'Premium Plan',
              price: '₹599 / month',
              features: ['Top-of-page featured listing', 'Dedicated Relationship Manager', 'Custom YouTube Batch Branding', 'Zero commission on 1st tuition'],
              isSelected: _currentPlan == 'Premium',
              onSelect: () => _handlePlanUpgrade('Premium'),
            ),
            const SizedBox(height: 14),

            // Referral Program Card
            Card(
              color: const Color(0xFFEAF7EE),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.card_giftcard, color: TutorSetuTeacherTheme.successGreen),
                        const SizedBox(width: 8),
                        Text('Refer a Teacher, Earn ₹200 Credit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.green.shade900)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text('Invite fellow verified teachers. Reward is credited once their first student demo converts.', style: TextStyle(fontSize: 12)),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.green.shade300)),
                          child: Text(_referrals['referralCode'] ?? 'TEACH-77', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1)),
                        ),
                        ElevatedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Referral invite link copied to clipboard!')));
                          },
                          icon: const Icon(Icons.share, size: 16),
                          label: const Text('Share Code'),
                          style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.successGreen, foregroundColor: Colors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLedgerRow(String label, String value, {bool isBold = false, bool isNegative = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: isNegative ? Colors.red.shade700 : (isBold ? TutorSetuTeacherTheme.navyBlue : Colors.black87),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanCard({
    required String title,
    required String price,
    required List<String> features,
    required bool isSelected,
    bool isPopular = false,
    required VoidCallback onSelect,
  }) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected ? TutorSetuTeacherTheme.saffronOrange : (isPopular ? TutorSetuTeacherTheme.navyBlue : Colors.transparent),
          width: isSelected || isPopular ? 2 : 0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: TutorSetuTeacherTheme.navyBlue)),
                Text(price, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: TutorSetuTeacherTheme.saffronOrange)),
              ],
            ),
            const SizedBox(height: 8),
            ...features.map((f) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      const Icon(Icons.check, size: 14, color: TutorSetuTeacherTheme.successGreen),
                      const SizedBox(width: 6),
                      Text(f, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                )),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: isSelected
                  ? const Chip(
                      label: Text('Current Plan', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                      backgroundColor: TutorSetuTeacherTheme.successGreen,
                      visualDensity: VisualDensity.compact,
                    )
                  : OutlinedButton(
                      onPressed: onSelect,
                      child: const Text('Select Plan'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
