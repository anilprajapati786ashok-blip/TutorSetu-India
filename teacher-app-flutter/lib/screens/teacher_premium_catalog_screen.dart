import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class TeacherPremiumCatalogScreen extends StatefulWidget {
  final int initialTab; // 0 = Premium Batches, 1 = Premium Test Series
  const TeacherPremiumCatalogScreen({super.key, this.initialTab = 0});

  @override
  State<TeacherPremiumCatalogScreen> createState() => _TeacherPremiumCatalogScreenState();
}

class _TeacherPremiumCatalogScreenState extends State<TeacherPremiumCatalogScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  bool _loading = true;
  List<dynamic> _batches = [];
  List<dynamic> _tests = [];
  Map<String, dynamic> _adminPayInfo = {};

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final res = await Future.wait([
      TeacherApiService.getPremiumBatches(audience: 'teacher'),
      TeacherApiService.getPremiumMockTests(audience: 'teacher'),
      TeacherApiService.getAdminPaymentInfo(),
    ]);
    if (!mounted) return;
    setState(() {
      _batches = res[0] as List<dynamic>;
      _tests = res[1] as List<dynamic>;
      _adminPayInfo = res[2] as Map<String, dynamic>;
      _loading = false;
    });
  }

  void _openCentralAdminCheckout({required String itemType, required int itemId, required String title, required double amount}) {
    final utrCtrl = TextEditingController();
    final upiCtrl = TextEditingController();
    bool submitting = false;
    final adminUpi = (_adminPayInfo['paymentUpiId'] ?? 'punee98395@barodampay').toString();
    final adminName = (_adminPayInfo['merchantName'] ?? 'MR PUNEET OJHA').toString();
    final orderRef = 'TS_${itemType}_$itemId';
    final upiLink = 'upi://pay?pa=${Uri.encodeComponent(adminUpi)}&pn=${Uri.encodeComponent(adminName)}&am=${amount.toStringAsFixed(2)}&cu=INR&tn=${Uri.encodeComponent(orderRef)}';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Pay ₹${amount.toStringAsFixed(0)} via Admin UPI', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(title, style: const TextStyle(fontSize: 12.5, color: TutorSetuTeacherTheme.textMuted)),
                  const SizedBox(height: 12),
                  Center(child: QrImageView(data: upiLink, size: 165, backgroundColor: Colors.white)),
                  const SizedBox(height: 8),
                  Center(
                    child: InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: adminUpi));
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Admin UPI ID copied!')));
                      },
                      child: Text('$adminUpi (Tap to Copy)', style: const TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.saffronOrange)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: () => launchUrl(Uri.parse(upiLink), mode: LaunchMode.externalApplication),
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: Text('Pay ₹${amount.toStringAsFixed(0)} via UPI App'),
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: utrCtrl, decoration: const InputDecoration(labelText: '12-Digit UTR / Transaction ID *', isDense: true)),
                  const SizedBox(height: 8),
                  TextField(controller: upiCtrl, decoration: const InputDecoration(labelText: 'Your UPI ID (Optional)', isDense: true)),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.successGreen),
                    onPressed: submitting
                        ? null
                        : () async {
                            if (utrCtrl.text.trim().length < 6) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter valid UTR / Transaction ID.')));
                              return;
                            }
                            setModalState(() => submitting = true);
                            final res = await TeacherApiService.submitPaymentProof({
                              'payeeType': 'Admin',
                              'itemType': itemType,
                              'itemId': itemId,
                              'itemTitle': title,
                              'amount': amount,
                              'screenshotUrl': '',
                              'payerUpiId': upiCtrl.text.trim(),
                              'payerPhone': '',
                              'transactionRef': utrCtrl.text.trim(),
                            });
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((res['message'] ?? res['error'] ?? 'Submitted!').toString())));
                          },
                    child: Text(submitting ? 'Submitting...' : 'Submit UTR for Admin Verification'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppLanguageController.t('Premium Educator Catalog', 'प्रीमियम शिक्षक कैटलॉग')),
          bottom: TabBar(
            controller: _tabCtrl,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: TutorSetuTeacherTheme.saffronOrange,
            tabs: [
              Tab(text: AppLanguageController.t('Premium Batches', 'प्रीमियम बैच')),
              Tab(text: AppLanguageController.t('Test Series', 'टेस्ट सीरीज')),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabCtrl,
                children: [
                  _batches.isEmpty
                      ? Center(child: Text(AppLanguageController.t('No Premium Batches available yet.', 'अभी कोई प्रीमियम बैच उपलब्ध नहीं है।')))
                      : ListView.builder(
                          padding: const EdgeInsets.all(14),
                          itemCount: _batches.length,
                          itemBuilder: (_, i) {
                            final b = Map<String, dynamic>.from(_batches[i] as Map);
                            final bid = ((b['id'] ?? 0) as num).toInt();
                            final fee = ((b['monthlyFee'] ?? 0) as num).toDouble();
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                title: Text((b['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                                subtitle: Text('${b['subject']} • ${b['classGrade']} • ${fee <= 0 ? 'FREE' : '₹${fee.toStringAsFixed(0)}'}'),
                                trailing: fee <= 0
                                    ? const Chip(label: Text('FREE'))
                                    : ElevatedButton(
                                        onPressed: () => _openCentralAdminCheckout(itemType: 'Batch', itemId: bid, title: (b['title'] ?? 'Batch').toString(), amount: fee),
                                        child: Text('Subscribe ₹${fee.toStringAsFixed(0)}'),
                                      ),
                              ),
                            );
                          },
                        ),
                  _tests.isEmpty
                      ? Center(child: Text(AppLanguageController.t('No Premium Test Series available yet.', 'अभी कोई प्रीमियम टेस्ट सीरीज उपलब्ध नहीं है।')))
                      : ListView.builder(
                          padding: const EdgeInsets.all(14),
                          itemCount: _tests.length,
                          itemBuilder: (_, i) {
                            final t = Map<String, dynamic>.from(_tests[i] as Map);
                            final tid = ((t['id'] ?? 0) as num).toInt();
                            final price = ((t['price'] ?? 0) as num).toDouble();
                            final isFree = t['isFree'] == true || price <= 0;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                title: Text((t['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                                subtitle: Text('${t['subject']} • ${t['durationMinutes']} mins • ${isFree ? 'FREE' : '₹${price.toStringAsFixed(0)}'}'),
                                trailing: isFree
                                    ? const Chip(label: Text('FREE'))
                                    : ElevatedButton(
                                        onPressed: () => _openCentralAdminCheckout(itemType: 'MockTest', itemId: tid, title: (t['title'] ?? 'Test Series').toString(), amount: price),
                                        child: Text('Buy ₹${price.toStringAsFixed(0)}'),
                                      ),
                              ),
                            );
                          },
                        ),
                ],
              ),
      ),
    );
  }
}
