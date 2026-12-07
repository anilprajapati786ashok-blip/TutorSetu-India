import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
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
  final info = (payeeType == 'Teacher' && payeeTeacherId != null)
      ? await ApiService.getTeacherPaymentInfo(payeeTeacherId)
      : await ApiService.getAdminPaymentInfo();

  if (!context.mounted) return false;

  final upiCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final refCtrl = TextEditingController();
  String? screenshotUrl;
  String? screenshotName;
  bool uploading = false;
  bool submitting = false;

  final upiId = (info['paymentUpiId'] ?? 'punee98395@barodampay').toString();
  final merchantName = (info['merchantName'] ?? 'MR PUNEET OJHA').toString();
  final phone = (info['paymentPhone'] ?? '9005719111').toString();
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
                Center(
                  child: qrUrl.isNotEmpty
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            qrUrl,
                            height: 170,
                            width: 170,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => QrImageView(
                              data: 'upi://pay?pa=${Uri.encodeComponent(upiId)}&pn=${Uri.encodeComponent(merchantName)}&am=${amount.toStringAsFixed(2)}&cu=INR',
                              size: 170,
                            ),
                          ),
                        )
                      : QrImageView(
                          data: 'upi://pay?pa=${Uri.encodeComponent(upiId)}&pn=${Uri.encodeComponent(merchantName)}&am=${amount.toStringAsFixed(2)}&cu=INR',
                          size: 170,
                        ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: TutorSetuTheme.iceBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: TutorSetuTheme.navyBlue.withValues(alpha: 0.14)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'UPI ID: $upiId',
                              style: const TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue, fontSize: 13),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy, size: 18, color: TutorSetuTheme.saffronOrange),
                            tooltip: 'Copy UPI ID',
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: upiId));
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('UPI ID copied!')));
                            },
                          ),
                        ],
                      ),
                      Text('Phone / Number: $phone', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                      const SizedBox(height: 6),
                      Text(message, style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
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
                  label: Text(uploading ? 'Uploading Screenshot...' : (screenshotName ?? 'Upload Payment Screenshot *')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: upiCtrl,
                  decoration: const InputDecoration(labelText: 'Your UPI ID (used for payment) *', isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Your Phone Number *', isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: refCtrl,
                  decoration: const InputDecoration(labelText: 'Transaction / UTR Ref (Optional)', isDense: true),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          if (screenshotUrl == null || screenshotUrl!.isEmpty || upiCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Please upload screenshot and enter your UPI ID & Phone Number.')),
                            );
                            return;
                          }
                          setModalState(() => submitting = true);
                          final res = await ApiService.submitPaymentProof({
                            'payeeType': payeeType,
                            'payeeTeacherId': payeeTeacherId,
                            'itemType': itemType,
                            'itemId': itemId,
                            'itemTitle': itemTitle,
                            'amount': amount,
                            'screenshotUrl': screenshotUrl,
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
