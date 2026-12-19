import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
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
  double _udharBalance = 0.0;
  double _udharLimit = 2000.0;
  Map<String, dynamic> _adminPayInfo = {
    'merchantName': 'MR PUNEET OJHA',
    'paymentQrUrl': '',
    'paymentUpiId': 'punee98395@barodampay',
    'paymentPhone': '9005719111',
    'paymentApprovalMessage': 'Payment karne ke baad apna screenshot aur UPI details submit karein.',
  };
  List<dynamic> _studentProofs = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        TeacherApiService.getEarningsLedger(),
        TeacherApiService.getReferrals(),
        TeacherApiService.getDashboard(),
        TeacherApiService.getAdminPaymentInfo(),
        TeacherApiService.getStudentPaymentProofs(),
      ]);
      if (mounted) {
        final dash = results[2] as Map<String, dynamic>;
        setState(() {
          _ledger = results[0] as Map<String, dynamic>;
          _referrals = results[1] as Map<String, dynamic>;
          _udharBalance = ((dash['udharKhataBalance'] ?? 0) as num).toDouble();
          _udharLimit = ((dash['udharKhataLimit'] ?? 2000) as num).toDouble();
          _adminPayInfo = results[3] as Map<String, dynamic>;
          _studentProofs = results[4] as List<dynamic>;
        });
      }
    } catch (_) {
    }
  }

  void _showPayAdminKhataModal() {
    _showAdminUpiPaymentModal(
      modalTitle: 'Pay Admin 10% Commission (Udhar Khata)',
      payeeType: 'TeacherCommission',
      itemType: 'UdharKhata',
      itemTitle: 'Udhar Khata 10% Commission Settlement',
      defaultAmount: _udharBalance > 0 ? _udharBalance : 100,
      amountEditable: true,
    );
  }

  void _showAdminUpiPaymentModal({
    required String modalTitle,
    required String payeeType,
    required String itemType,
    required String itemTitle,
    required double defaultAmount,
    bool amountEditable = false,
  }) {
    final amtCtrl = TextEditingController(text: defaultAmount.toStringAsFixed(0));
    final upiCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    String? screenshotUrl;
    String? screenshotName;
    bool uploading = false;
    bool submitting = false;
    bool showStaticFallback = false;

    final adminUpi = (_adminPayInfo['paymentUpiId'] ?? 'punee98395@barodampay').toString();
    final adminPhone = (_adminPayInfo['paymentPhone'] ?? '9005719111').toString();
    final adminName = (_adminPayInfo['merchantName'] ?? 'MR PUNEET OJHA').toString();
    final adminQr = (_adminPayInfo['paymentQrUrl'] ?? '').toString();
    final adminMsg = (_adminPayInfo['paymentApprovalMessage'] ?? '').toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final currentAmt = (double.tryParse(amtCtrl.text.trim()) ?? defaultAmount);
          final safeAmt = currentAmt > 0 ? currentAmt : defaultAmount;
          final upiDeepLink =
              'upi://pay?pa=${Uri.encodeComponent(adminUpi)}&pn=${Uri.encodeComponent(adminName)}&am=${safeAmt.toStringAsFixed(2)}&cu=INR&tn=${Uri.encodeComponent(itemTitle)}';
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(modalTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                    const SizedBox(height: 10),
                    // Branded UPI QR Card
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: TutorSetuTeacherTheme.navyBlue.withValues(alpha: 0.16)),
                        boxShadow: TutorSetuTeacherTheme.softShadow,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                            color: TutorSetuTeacherTheme.navyBlue,
                            child: const Text(
                              'SCAN & PAY WITH ANY UPI APP',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE8F5E9),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: TutorSetuTeacherTheme.successGreen.withValues(alpha: 0.35)),
                                  ),
                                  child: Text(
                                    'Amount Auto-Filled: ₹${safeAmt.toStringAsFixed(2)}',
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: TutorSetuTeacherTheme.successGreen),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: Colors.grey.shade200),
                                  ),
                                  child: QrImageView(data: upiDeepLink, size: 165),
                                ),
                                if (adminQr.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  TextButton(
                                    onPressed: () => setModalState(() => showStaticFallback = !showStaticFallback),
                                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                    child: Text(
                                      showStaticFallback ? 'Hide static QR fallback' : 'Show static QR fallback',
                                      style: const TextStyle(fontSize: 11.5, color: TutorSetuTeacherTheme.textMuted),
                                    ),
                                  ),
                                  if (showStaticFallback)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.network(adminQr, height: 140, width: 140, fit: BoxFit.contain),
                                      ),
                                    ),
                                ],
                                const SizedBox(height: 8),
                              Text(adminName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: TutorSetuTeacherTheme.navyBlue)),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () {
                                  Clipboard.setData(ClipboardData(text: adminUpi));
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('UPI ID copied!')));
                                },
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF4F7FC),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: TutorSetuTeacherTheme.navyBlue.withValues(alpha: 0.15)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(adminUpi, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: TutorSetuTeacherTheme.navyBlue)),
                                      const SizedBox(width: 6),
                                      const Icon(Icons.copy, size: 14, color: TutorSetuTeacherTheme.saffronOrange),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(color: const Color(0xFFFFF4E5), borderRadius: BorderRadius.circular(12)),
                                child: Text('Phone: $adminPhone', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: TutorSetuTeacherTheme.saffronOrange)),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () => launchUrl(Uri.parse(upiDeepLink), mode: LaunchMode.externalApplication),
                                  icon: const Icon(Icons.open_in_new, size: 16),
                                  label: const Text('Pay with UPI App'),
                                ),
                              ),
                              if (adminMsg.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(adminMsg, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: TutorSetuTeacherTheme.textMuted)),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amtCtrl,
                    readOnly: !amountEditable,
                    keyboardType: TextInputType.number,
                    onChanged: amountEditable ? (_) => setModalState(() {}) : null,
                    decoration: const InputDecoration(labelText: 'Amount Paid (₹)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: upiCtrl, decoration: const InputDecoration(labelText: 'Your UPI ID (used to pay) *')),
                  const SizedBox(height: 8),
                  TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Your Phone Number *')),
                  const SizedBox(height: 8),
                  TextField(controller: refCtrl, decoration: const InputDecoration(labelText: 'UTR / Transaction Ref (Optional)')),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: uploading
                        ? null
                        : () async {
                            final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                            if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                            setModalState(() => uploading = true);
                            final f = picked.files.first;
                            final res = await TeacherApiService.uploadFile(f.bytes!, f.name, 'documents');
                            setModalState(() {
                              screenshotUrl = res['url']?.toString();
                              screenshotName = f.name;
                              uploading = false;
                            });
                          },
                    icon: const Icon(Icons.upload_file),
                    label: Text(uploading ? 'Uploading Screenshot...' : (screenshotName ?? 'Upload Payment Screenshot *')),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            if (screenshotUrl == null || screenshotUrl!.isEmpty || upiCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please upload screenshot and enter UPI ID & Phone.')));
                              return;
                            }
                            setModalState(() => submitting = true);
                            final res = await TeacherApiService.submitPaymentProof({
                              'payeeType': payeeType,
                              'itemType': itemType,
                              'itemTitle': itemTitle,
                              'amount': double.tryParse(amtCtrl.text) ?? defaultAmount,
                              'screenshotUrl': screenshotUrl,
                              'payerUpiId': upiCtrl.text.trim(),
                              'payerPhone': phoneCtrl.text.trim(),
                              'transactionRef': refCtrl.text.trim(),
                            });
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((res['message'] ?? res['error'] ?? 'Submitted!').toString())));
                            _loadData();
                          },
                    child: Text(submitting ? 'Submitting...' : 'Submit Payment Proof to Admin'),
                  ),
                ],
              ),
            ),
          ),
        );
        },
      ),
    );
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

  void _handlePlanUpgrade(String planName, double price) async {
    if (price <= 0 || planName == 'Free') {
      await TeacherApiService.upgradePlan('Free');
      setState(() => _currentPlan = 'Free');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Switched to Free Plan.')),
        );
      }
      return;
    }
    _showAdminUpiPaymentModal(
      modalTitle: 'Upgrade to $planName Plan (₹${price.toStringAsFixed(0)}/mo)',
      payeeType: 'Admin',
      itemType: 'TeacherPlan',
      itemTitle: planName,
      defaultAmount: price,
      amountEditable: false,
    );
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
            // Udhar Khata (10% Commission) Card
            Card(
              color: _udharBalance >= _udharLimit ? const Color(0xFFFFEBEE) : const Color(0xFFFFF4E5),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Udhar Khata (10% Commission)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: TutorSetuTeacherTheme.navyBlue)),
                        Text('₹${_udharBalance.toStringAsFixed(0)} / ₹${_udharLimit.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.saffronOrange)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _udharLimit > 0 ? (_udharBalance / _udharLimit).clamp(0.0, 1.0) : 0.0,
                        minHeight: 8,
                        backgroundColor: Colors.white,
                        valueColor: AlwaysStoppedAnimation<Color>(_udharBalance >= _udharLimit ? Colors.red : TutorSetuTeacherTheme.saffronOrange),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Remaining Limit: ₹${(_udharLimit - _udharBalance).clamp(0.0, _udharLimit).toStringAsFixed(0)} • '
                      '${_udharBalance >= _udharLimit ? 'Limit reached! Pay Admin to approve more students.' : '10% commission is added per student approval (₹${_udharLimit.toStringAsFixed(0)} limit).'}',
                      style: const TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.navyBlue, foregroundColor: Colors.white),
                      onPressed: _showPayAdminKhataModal,
                      icon: const Icon(Icons.qr_code_scanner, size: 18),
                      label: const Text('Settle Udhar Khata (Pay Admin)'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Incoming Student Payment Proofs
            const Text('Student Payment Proofs (Approval Queue)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: TutorSetuTeacherTheme.navyBlue)),
            const SizedBox(height: 8),
            if (_studentProofs.isEmpty)
              const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No student payment proofs submitted yet.')))
            else
              ..._studentProofs.map((sp) {
                final pid = ((sp['id'] ?? 0) as num).toInt();
                final status = (sp['status'] ?? 'Pending').toString();
                final screenshotUrl = (sp['screenshotUrl'] ?? '').toString();
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${sp['studentName'] ?? 'Student'} • ₹${sp['amount'] ?? 0}',
                                style: const TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: status == 'Approved' ? const Color(0xFFEAF7EE) : (status == 'Rejected' ? const Color(0xFFFFEBEE) : const Color(0xFFFFF4E5)),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(status, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: status == 'Approved' ? Colors.green.shade800 : (status == 'Rejected' ? Colors.red.shade800 : TutorSetuTeacherTheme.saffronOrange))),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text('Item: ${sp['itemTitle'] ?? ''} (${sp['itemType'] ?? ''}) • 10% Khata Fee: ₹${sp['commissionAmount'] ?? 0}', style: const TextStyle(fontSize: 12)),
                        Text('Payer UPI: ${sp['payerUpiId'] ?? ''} • Phone: ${sp['payerPhone'] ?? ''}', style: const TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (screenshotUrl.isNotEmpty)
                              OutlinedButton.icon(
                                onPressed: () => showDialog(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: Text('Screenshot #$pid'),
                                    content: Image.network(screenshotUrl, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Text('Unable to load image')),
                                    actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
                                  ),
                                ),
                                icon: const Icon(Icons.image_outlined, size: 16),
                                label: const Text('View Screenshot'),
                              ),
                            if (status == 'Pending') ...[
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.successGreen, foregroundColor: Colors.white),
                                onPressed: () async {
                                  final res = await TeacherApiService.reviewStudentPaymentProof(pid, 'Approved');
                                  if (!mounted) return;
                                  if (res['error'] != null) {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: Colors.red, content: Text(res['error'].toString())));
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: TutorSetuTeacherTheme.successGreen, content: Text((res['message'] ?? 'Approved!').toString())));
                                    _loadData();
                                  }
                                },
                                child: const Text('Approve'),
                              ),
                              OutlinedButton(
                                onPressed: () async {
                                  await TeacherApiService.reviewStudentPaymentProof(pid, 'Rejected');
                                  _loadData();
                                },
                                child: const Text('Reject', style: TextStyle(color: Colors.red)),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 14),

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
              onSelect: () => _handlePlanUpgrade('Free', 0),
            ),
            const SizedBox(height: 8),
            _buildPlanCard(
              title: 'Pro Plan (Recommended)',
              price: '₹299 / month',
              features: ['Priority profile search ranking', 'Unlimited student lead inquiries', 'Verified Teacher Pro Badge', 'Transparent 10% platform fee'],
              isSelected: _currentPlan == 'Pro',
              isPopular: true,
              onSelect: () => _handlePlanUpgrade('Pro', 299),
            ),
            const SizedBox(height: 8),
            _buildPlanCard(
              title: 'Premium Plan',
              price: '₹599 / month',
              features: ['Top-of-page featured listing', 'Dedicated Relationship Manager', 'Custom YouTube Batch Branding', 'Zero commission on 1st tuition'],
              isSelected: _currentPlan == 'Premium',
              onSelect: () => _handlePlanUpgrade('Premium', 599),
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
