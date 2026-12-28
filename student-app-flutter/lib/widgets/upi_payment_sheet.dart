import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

Future<bool> showUpiPaymentSheet(
  BuildContext context, {
  required String payeeType,
  int? payeeTeacherId,
  required String itemType,
  int? itemId,
  required String itemTitle,
  required double amount,
}) async {
  if (amount <= 0) return false;
  // Centralized Admin-only UPI Checkout for all purchases
  final info = await ApiService.getAdminPaymentInfo();

  if (!context.mounted) return false;

  final upiCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final refCtrl = TextEditingController();
  String? screenshotUrl;
  String? screenshotName;
  bool uploading = false;
  bool submitting = false;
  bool showStaticFallback = false;

  final upiId = (info['paymentUpiId'] ?? '').toString().trim();
  final merchantName = (info['merchantName'] ?? 'TutorSetu India').toString();
  final phone = (info['paymentPhone'] ?? '').toString().trim();
  final qrUrl = (info['paymentQrUrl'] ?? '').toString();
  final message = (info['paymentApprovalMessage'] ??
          'Payment karne ke baad apna screenshot aur UPI details submit karein. Verification ke baad kuchh hi samay mein aapka access approve ho jayega.')
      .toString();

  final result = await showModalBottomSheet<bool>(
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
                Text(
                  'Pay ₹${amount.toStringAsFixed(0)} via UPI / QR',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue),
                ),
                const SizedBox(height: 4),
                Text(
                  '$itemTitle • To: $merchantName',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: TutorSetuTheme.textMuted),
                ),
                const SizedBox(height: 12),
                // Branded UPI QR Card
                Builder(
                  builder: (_) {
                    final orderRef = 'TS_${itemType}_${itemId ?? 0}';
                    final upiDeepLink =
                        'upi://pay?pa=${Uri.encodeComponent(upiId)}&pn=${Uri.encodeComponent(merchantName)}&am=${amount.toStringAsFixed(2)}&cu=INR&tn=${Uri.encodeComponent(orderRef)}';
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: TutorSetuTheme.navyBlue.withValues(alpha: 0.16)),
                        boxShadow: TutorSetuTheme.softShadow,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                            color: TutorSetuTheme.navyBlue,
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
                                    border: Border.all(color: TutorSetuTheme.successGreen.withValues(alpha: 0.35)),
                                  ),
                                  child: Text(
                                    'Amount Auto-Filled: ₹${amount.toStringAsFixed(2)}',
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: TutorSetuTheme.successGreen),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => launchUrl(Uri.parse(upiDeepLink), mode: LaunchMode.externalApplication),
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: Colors.grey.shade200),
                                    ),
                                    child: Column(
                                      children: [
                                        QrImageView(data: upiDeepLink, size: 170),
                                        const SizedBox(height: 4),
                                        const Text('Tap QR to pay exact amount', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: TutorSetuTheme.saffronOrange)),
                                      ],
                                    ),
                                  ),
                                ),
                                if (qrUrl.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  TextButton(
                                    onPressed: () => setModalState(() => showStaticFallback = !showStaticFallback),
                                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                                    child: Text(
                                      showStaticFallback ? 'Hide static QR fallback' : 'Show static QR fallback',
                                      style: const TextStyle(fontSize: 11.5, color: TutorSetuTheme.textMuted),
                                    ),
                                  ),
                                  if (showStaticFallback)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.network(qrUrl, height: 140, width: 140, fit: BoxFit.contain),
                                      ),
                                    ),
                                ],
                                const SizedBox(height: 8),
                                InkWell(
                                  onTap: () {
                                    Clipboard.setData(ClipboardData(text: upiId));
                                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('UPI ID copied!')));
                                  },
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: TutorSetuTheme.iceBackground,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: TutorSetuTheme.navyBlue.withValues(alpha: 0.15)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(upiId, style: const TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue, fontSize: 12.5)),
                                        const SizedBox(width: 6),
                                        const Icon(Icons.copy, size: 14, color: TutorSetuTheme.saffronOrange),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(color: const Color(0xFFFFF4E5), borderRadius: BorderRadius.circular(12)),
                                  child: Text('Phone: $phone', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: TutorSetuTheme.saffronOrange)),
                                ),
                                const SizedBox(height: 10),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTheme.saffronOrange),
                                    onPressed: () => launchUrl(Uri.parse(upiDeepLink), mode: LaunchMode.externalApplication),
                                    icon: const Icon(Icons.open_in_new, size: 16),
                                    label: Text('Pay ₹${amount.toStringAsFixed(0)} via UPI App'),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: refCtrl,
                  decoration: const InputDecoration(labelText: '12-Digit UTR / Transaction ID *', hintText: 'e.g., 412345678901', isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: upiCtrl,
                  decoration: const InputDecoration(labelText: 'Your UPI ID (Optional)', isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Your Phone Number (Optional)', isDense: true),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: uploading
                      ? null
                      : () async {
                          final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                          if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                          setModalState(() => uploading = true);
                          final f = picked.files.first;
                          final res = await ApiService.uploadFile(f.bytes!, f.name, 'documents');
                          setModalState(() {
                            screenshotUrl = res['url']?.toString();
                            screenshotName = f.name;
                            uploading = false;
                          });
                        },
                  icon: const Icon(Icons.upload_file),
                  label: Text(uploading ? 'Uploading Screenshot...' : (screenshotName ?? 'Upload Payment Screenshot (Optional)')),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          if (refCtrl.text.trim().length < 6) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Please enter your valid UTR / Transaction ID.')),
                            );
                            return;
                          }
                          setModalState(() => submitting = true);
                          final res = await ApiService.submitPaymentProof({
                            'payeeType': 'Admin',
                            'payeeTeacherId': payeeTeacherId,
                            'itemType': itemType,
                            'itemId': itemId,
                            'itemTitle': itemTitle,
                            'amount': amount,
                            'screenshotUrl': screenshotUrl ?? '',
                            'payerUpiId': upiCtrl.text.trim(),
                            'payerPhone': phoneCtrl.text.trim(),
                            'transactionRef': refCtrl.text.trim(),
                          });
                          if (!ctx.mounted) return;
                          if (res['error'] != null) {
                            setModalState(() => submitting = false);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['error'].toString())));
                            return;
                          }
                          Navigator.pop(ctx, true);
                        },
                  child: Text(submitting ? 'Submitting...' : 'Submit Payment Proof'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  if (result == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: TutorSetuTheme.saffronOrange,
        content: Text('Payment proof submitted! Status: Pending Approval.'),
      ),
    );
    return true;
  }
  return false;
}
