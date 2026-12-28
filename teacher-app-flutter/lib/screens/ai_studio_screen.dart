import 'dart:convert';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class AiStudioScreen extends StatefulWidget {
  const AiStudioScreen({super.key});

  @override
  State<AiStudioScreen> createState() => _AiStudioScreenState();
}

class _AiStudioScreenState extends State<AiStudioScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  bool _loading = true;
  bool _generating = false;
  bool _exporting = false;

  Map<String, dynamic> _access = {};
  List<dynamic> _history = [];

  // Source & Generation Inputs
  String _sourceType = 'prompt'; // prompt | photo | pdf | text
  final _promptCtrl = TextEditingController();
  final _rawTextCtrl = TextEditingController();
  final _subjectCtrl = TextEditingController(text: 'Mathematics');
  final _classCtrl = TextEditingController(text: 'Class 10');
  int _itemCount = 5;
  bool _includeDiagrams = true;
  final List<Map<String, dynamic>> _pickedFiles = []; // {name, bytes}

  // Format & Style Controls
  String _docType = 'mcq_slide';
  String _languageMode = 'bilingual_hi_top';
  String _themePreset = 'manthan_classic';
  String _aspectRatio = '16:9'; // 16:9 | A4 | 9:16
  double _qFontSize = 15.0;
  double _secFontSize = 13.0;
  double _optFontSize = 13.0;
  double _cardPadding = 16.0;
  bool _showPageCounter = true;
  bool _showWatermark = false;

  final _instituteCtrl = TextEditingController(text: 'TutorSetu Academy');
  final _teacherNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _taglineCtrl = TextEditingController(text: 'Learn Smart • Score High');

  // 3-Step Studio & Exam Options
  int _studioStep = 0; // 0 = Templates, 1 = Source & Options, 2 = Live Editor
  String _examTag = 'Board 10/12';
  String _questionTypeMix = 'MCQ';
  String _difficultyMix = 'Balanced';

  // Active Document State
  int? _activeDocId;
  String _activeTitle = '';
  Map<String, dynamic>? _activeContent;
  int _currentSlideIndex = 0;
  final GlobalKey _captureKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _loadInitial();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _promptCtrl.dispose();
    _rawTextCtrl.dispose();
    _subjectCtrl.dispose();
    _classCtrl.dispose();
    _instituteCtrl.dispose();
    _teacherNameCtrl.dispose();
    _phoneCtrl.dispose();
    _taglineCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    setState(() => _loading = true);
    final res = await Future.wait([
      TeacherApiService.getAiStudioAccess(),
      TeacherApiService.getAiStudioDocuments(),
      TeacherApiService.getProfile(),
    ]);
    if (!mounted) return;
    final profile = res[2] as Map<String, dynamic>;
    setState(() {
      _access = res[0] as Map<String, dynamic>;
      _history = res[1] as List<dynamic>;
      if (_teacherNameCtrl.text.isEmpty) {
        _teacherNameCtrl.text = (profile['fullName'] ?? '').toString();
      }
      if (_phoneCtrl.text.isEmpty) {
        _phoneCtrl.text = (profile['paymentPhone'] ?? profile['mobileNumber'] ?? '').toString();
      }
      _loading = false;
    });
  }

  Map<String, dynamic> _buildConfigMap() => {
        'qFontSize': _qFontSize,
        'secFontSize': _secFontSize,
        'optFontSize': _optFontSize,
        'cardPadding': _cardPadding,
        'aspectRatio': _aspectRatio,
        'showPageCounter': _showPageCounter,
        'showWatermark': _showWatermark,
        'institute': _instituteCtrl.text.trim(),
        'teacherName': _teacherNameCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'tagline': _taglineCtrl.text.trim(),
      };

  void _applyConfigMap(Map<String, dynamic> cfg) {
    _qFontSize = ((cfg['qFontSize'] ?? 15) as num).toDouble();
    _secFontSize = ((cfg['secFontSize'] ?? 13) as num).toDouble();
    _optFontSize = ((cfg['optFontSize'] ?? 13) as num).toDouble();
    _cardPadding = ((cfg['cardPadding'] ?? 16) as num).toDouble();
    _aspectRatio = (cfg['aspectRatio'] ?? '16:9').toString();
    _showPageCounter = cfg['showPageCounter'] != false;
    _showWatermark = cfg['showWatermark'] == true;
    if ((cfg['institute'] ?? '').toString().isNotEmpty) _instituteCtrl.text = cfg['institute'].toString();
    if ((cfg['teacherName'] ?? '').toString().isNotEmpty) _teacherNameCtrl.text = cfg['teacherName'].toString();
    if ((cfg['phone'] ?? '').toString().isNotEmpty) _phoneCtrl.text = cfg['phone'].toString();
    if ((cfg['tagline'] ?? '').toString().isNotEmpty) _taglineCtrl.text = cfg['tagline'].toString();
  }

  // Theme Colors
  _StudioPalette _palette() {
    switch (_themePreset) {
      case 'modern_blue':
        return const _StudioPalette(
          bg: Colors.white,
          headerBg: Color(0xFF0A1F5C),
          headerAccent: Color(0xFF3B82F6),
          headerText: Colors.white,
          primaryText: Color(0xFF0F172A),
          secondaryText: Color(0xFF1D4ED8),
          border: Color(0xFFCBD5E1),
          boxBg: Color(0xFFF1F5F9),
        );
      case 'chalkboard_dark':
        return const _StudioPalette(
          bg: Color(0xFF182228),
          headerBg: Color(0xFF0F171C),
          headerAccent: Color(0xFFFACC15),
          headerText: Color(0xFFFACC15),
          primaryText: Colors.white,
          secondaryText: Color(0xFFFDE68A),
          border: Color(0xFF334155),
          boxBg: Color(0xFF22303A),
        );
      case 'print_bw':
        return const _StudioPalette(
          bg: Colors.white,
          headerBg: Colors.black,
          headerAccent: Colors.black,
          headerText: Colors.white,
          primaryText: Colors.black,
          secondaryText: Color(0xFF374151),
          border: Colors.black54,
          boxBg: Color(0xFFF9FAFB),
        );
      case 'manthan_classic':
      default:
        return const _StudioPalette(
          bg: Color(0xFFFDF8EE),
          headerBg: Color(0xFF111827),
          headerAccent: Color(0xFFD4A017),
          headerText: Color(0xFFFDE047),
          primaryText: Color(0xFF0A1F5C),
          secondaryText: Color(0xFF7C1D1D),
          border: Color(0xFFD6C7A9),
          boxBg: Color(0xFFF7EEDB),
        );
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 88);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _pickedFiles.add({'name': picked.name, 'bytes': bytes});
    });
  }

  Future<void> _pickMultiFiles({required bool pdfOnly}) async {
    final picked = await FilePicker.platform.pickFiles(
      allowMultiple: !pdfOnly,
      type: FileType.custom,
      allowedExtensions: pdfOnly ? ['pdf'] : ['jpg', 'jpeg', 'png', 'webp'],
      withData: true,
    );
    if (picked == null) return;
    setState(() {
      for (final f in picked.files) {
        if (f.bytes != null) {
          _pickedFiles.add({'name': f.name, 'bytes': f.bytes!});
        }
      }
    });
  }

  void _showRequestUpgradeDialog() async {
    final utrCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    bool submitting = false;
    bool uploadingShot = false;
    String? screenshotUrl;
    String? screenshotName;
    final freeTrialEligible = _access['freeTrialEligible'] == true;
    final results = await Future.wait([
      TeacherApiService.getAdminPaymentInfo(),
      TeacherApiService.getAiStudioPlans(),
    ]);
    final adminPay = results[0] as Map<String, dynamic>;
    final allPlans = (results[1] as List<dynamic>).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final trialPlan = allPlans.cast<Map<String, dynamic>?>().firstWhere((p) => p?['isFreeTrial'] == true, orElse: () => null);
    final paidPlans = allPlans.where((p) => p['isFreeTrial'] != true).toList();
    Map<String, dynamic>? selectedPaidPlan = paidPlans.isNotEmpty ? paidPlans.first : null;
    String plan = (selectedPaidPlan?['name'] ?? '').toString();
    int quota = ((selectedPaidPlan?['credits'] ?? 0) as num).toInt();
    double planPrice = ((selectedPaidPlan?['priceInr'] ?? 0) as num).toDouble();

    final adminUpi = (adminPay['paymentUpiId'] ?? '').toString().trim();
    final adminPhone = (adminPay['paymentPhone'] ?? '').toString().trim();
    final adminMsg = (adminPay['paymentApprovalMessage'] ?? '').toString().trim();
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final upiUri = adminUpi.isNotEmpty && planPrice > 0
              ? 'upi://pay?pa=$adminUpi&pn=TutorSetu%20India&am=${planPrice.toStringAsFixed(2)}&cu=INR&tn=${Uri.encodeComponent("AI Studio $plan Plan")}'
              : '';
          final qrImg = upiUri.isNotEmpty
              ? 'https://api.qrserver.com/v1/create-qr-code/?size=200x200&data=${Uri.encodeComponent(upiUri)}'
              : '';
          return AlertDialog(
            title: const Text('Unlock / Upgrade AI Studio', style: TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (freeTrialEligible && trialPlan != null) ...[
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TutorSetuTeacherTheme.successGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: submitting
                          ? null
                          : () async {
                              setDlg(() => submitting = true);
                              final res = await TeacherApiService.activateAiStudioFreeTrial();
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              if (!mounted) return;
                              if (res['error'] != null) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: Colors.red, content: Text(res['error'].toString())));
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: TutorSetuTeacherTheme.successGreen, content: Text((res['message'] ?? 'Free Trial activated!').toString())));
                                _loadInitial();
                              }
                            },
                      icon: const Icon(Icons.bolt_rounded),
                      label: Text(
                        'Activate ${trialPlan['name']} (${trialPlan['credits']} Credits • ${trialPlan['validityDays']} Days • Free)',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                      ),
                    ),
                    const Divider(height: 20),
                  ],
                  if (paidPlans.isEmpty)
                    const Text(
                      'No paid upgrade plans are currently active. Please contact Admin.',
                      style: TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted),
                    )
                  else ...[
                    const Text(
                      'Choose a Paid Upgrade Plan, pay exact amount via UPI/QR, and upload your screenshot & 12-digit UTR below.',
                      style: TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      initialValue: ((selectedPaidPlan?['id'] ?? 0) as num).toInt(),
                      decoration: const InputDecoration(labelText: 'Select Paid Upgrade Plan'),
                      items: paidPlans
                          .map((p) => DropdownMenuItem<int>(
                                value: ((p['id'] ?? 0) as num).toInt(),
                                child: Text('${p['name']} (${p['credits']} Credits • ₹${p['priceInr']})'),
                              ))
                          .toList(),
                      onChanged: (pid) => setDlg(() {
                        final found = paidPlans.firstWhere((p) => ((p['id'] ?? 0) as num).toInt() == pid, orElse: () => paidPlans.first);
                        selectedPaidPlan = found;
                        plan = (found['name'] ?? '').toString();
                        quota = ((found['credits'] ?? 0) as num).toInt();
                        planPrice = ((found['priceInr'] ?? 0) as num).toDouble();
                      }),
                    ),
                  ],
                  if (paidPlans.isNotEmpty && planPrice > 0 && qrImg.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: TutorSetuTeacherTheme.navyBlue.withValues(alpha: 0.2)),
                      ),
                      child: Column(
                        children: [
                          Text('Pay ₹${planPrice.toStringAsFixed(0)} to TutorSetu Admin', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: TutorSetuTeacherTheme.navyBlue)),
                          const SizedBox(height: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => launchUrl(Uri.parse(upiUri), mode: LaunchMode.externalApplication),
                            child: Column(
                              children: [
                                Image.network(qrImg, width: 145, height: 145, errorBuilder: (_, __, ___) => const Icon(Icons.qr_code_2, size: 90)),
                                const SizedBox(height: 4),
                                const Text('Tap QR to open UPI app', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: TutorSetuTeacherTheme.saffronOrange)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange, foregroundColor: Colors.white),
                              onPressed: () => launchUrl(Uri.parse(upiUri), mode: LaunchMode.externalApplication),
                              icon: const Icon(Icons.open_in_new, size: 16),
                              label: Text('Pay ₹${planPrice.toStringAsFixed(0)} via UPI App'),
                            ),
                          ),
                          const SizedBox(height: 6),
                          InkWell(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: adminUpi));
                              ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Copied UPI ID: $adminUpi')));
                            },
                            child: Chip(
                              avatar: const Icon(Icons.copy, size: 14),
                              label: Text(adminUpi, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                            ),
                          ),
                          if (adminPhone.isNotEmpty)
                            Text('Admin Support: $adminPhone', style: const TextStyle(fontSize: 11, color: TutorSetuTeacherTheme.textMuted)),
                          if (adminMsg.isNotEmpty)
                            Text(adminMsg, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10.5, color: TutorSetuTeacherTheme.textMuted)),
                        ],
                      ),
                    ),
                  ],
                  if (paidPlans.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: utrCtrl,
                    decoration: const InputDecoration(labelText: '12-Digit UTR / Transaction Ref *'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: uploadingShot
                        ? null
                        : () async {
                            final picker = ImagePicker();
                            final xfile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
                            if (xfile == null) return;
                            setDlg(() => uploadingShot = true);
                            final bytes = await xfile.readAsBytes();
                            final up = await TeacherApiService.uploadFile(bytes, xfile.name, 'documents');
                            setDlg(() {
                              uploadingShot = false;
                              screenshotUrl = up['url']?.toString();
                              screenshotName = xfile.name;
                            });
                          },
                    icon: uploadingShot
                        ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.upload_file, size: 17),
                    label: Text(screenshotName != null ? 'Screenshot: $screenshotName ✓' : 'Upload Payment Screenshot Proof'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Note for Admin (Optional)'),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Payment verified hone par Admin aapka plan turant active kar dega.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: TutorSetuTeacherTheme.navyBlue),
                  ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: submitting ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
              if (paidPlans.isNotEmpty)
                ElevatedButton(
                onPressed: submitting
                    ? null
                    : () async {
                        setDlg(() => submitting = true);
                        final res = await TeacherApiService.requestAiStudioAccess({
                          'requestedPlan': plan,
                          'requestedQuota': quota,
                          'paymentUtr': utrCtrl.text.trim(),
                          'screenshotUrl': screenshotUrl,
                          'amountPaid': planPrice,
                          'note': noteCtrl.text.trim(),
                        });
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        if (res['error'] != null) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: Colors.red, content: Text(res['error'].toString())));
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: TutorSetuTeacherTheme.successGreen, content: Text((res['message'] ?? 'Request sent!').toString())));
                        }
                        _loadInitial();
                      },
                child: Text(submitting ? 'Sending...' : 'Submit Request'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _generate() async {
    if (_access['isEnabled'] != true || ((_access['remainingQuota'] ?? 0) as num) <= 0) {
      _showRequestUpgradeDialog();
      return;
    }
    if (_promptCtrl.text.trim().isEmpty && _rawTextCtrl.text.trim().isEmpty && _pickedFiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a topic, paste text, or upload a photo/PDF.')),
      );
      return;
    }

    setState(() => _generating = true);
    final enrichedPrompt =
        '${_promptCtrl.text.trim()} | Exam Target: $_examTag | Question Type: $_questionTypeMix | Difficulty: $_difficultyMix';
    final res = await TeacherApiService.generateAiStudioContent(
      docType: _docType,
      languageMode: _languageMode,
      themePreset: _themePreset,
      sourceType: _sourceType,
      prompt: enrichedPrompt,
      rawText: _rawTextCtrl.text.trim(),
      subject: _subjectCtrl.text.trim(),
      classGrade: _classCtrl.text.trim(),
      itemCount: _itemCount,
      includeDiagrams: _includeDiagrams,
      config: _buildConfigMap(),
      files: _pickedFiles,
    );
    if (!mounted) return;
    setState(() => _generating = false);

    if (res['error'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: Colors.red, content: Text(res['error'].toString())));
      return;
    }

    final doc = res['document'] as Map<String, dynamic>?;
    if (doc != null) {
      _loadDocumentIntoEditor(doc);
      setState(() => _studioStep = 2);
      _loadInitial();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(backgroundColor: TutorSetuTeacherTheme.successGreen, content: Text('Generated & saved to Studio!')));
    }
  }

  Future<void> _regenerateSingleQuestion(int index) async {
    if (_access['isEnabled'] != true || ((_access['remainingQuota'] ?? 0) as num) <= 0) {
      _showRequestUpgradeDialog();
      return;
    }
    setState(() => _generating = true);
    final res = await TeacherApiService.generateAiStudioContent(
      docType: _docType,
      languageMode: _languageMode,
      themePreset: _themePreset,
      sourceType: 'prompt',
      prompt: 'Generate 1 fresh $_questionTypeMix question ($_difficultyMix, $_examTag) on ${_subjectCtrl.text} (${_classCtrl.text}): ${_promptCtrl.text.trim()}',
      rawText: '',
      subject: _subjectCtrl.text.trim(),
      classGrade: _classCtrl.text.trim(),
      itemCount: 1,
      includeDiagrams: _includeDiagrams,
      config: _buildConfigMap(),
      files: const [],
    );
    if (!mounted) return;
    setState(() => _generating = false);
    final doc = res['document'] as Map<String, dynamic>?;
    final rawJson = doc?['contentJson']?.toString();
    if (rawJson != null) {
      try {
        final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
        final newQs = (decoded['questions'] as List?) ?? [];
        final curQs = (_activeContent?['questions'] as List?) ?? [];
        if (newQs.isNotEmpty && index < curQs.length) {
          setState(() {
            curQs[index] = newQs.first;
          });
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Question regenerated!')));
        }
      } catch (_) {}
    }
  }

  void _loadDocumentIntoEditor(Map<String, dynamic> doc) {
    final contentRaw = (doc['contentJson'] ?? '{}').toString();
    final configRaw = (doc['configJson'] ?? '{}').toString();
    Map<String, dynamic> parsedContent = {};
    Map<String, dynamic> parsedConfig = {};
    try {
      parsedContent = jsonDecode(contentRaw) as Map<String, dynamic>;
    } catch (_) {}
    try {
      parsedConfig = jsonDecode(configRaw) as Map<String, dynamic>;
    } catch (_) {}

    setState(() {
      _activeDocId = (doc['id'] as num?)?.toInt();
      _activeTitle = (doc['title'] ?? 'AI Studio Document').toString();
      _docType = (doc['docType'] ?? _docType).toString();
      _languageMode = (doc['languageMode'] ?? _languageMode).toString();
      _themePreset = (doc['themePreset'] ?? _themePreset).toString();
      _applyConfigMap(parsedConfig);
      _activeContent = parsedContent;
      _currentSlideIndex = 0;
      _studioStep = 2;
    });
  }

  Future<void> _saveEdits() async {
    if (_activeDocId == null || _activeContent == null) return;
    final items = _isNotesType()
        ? ((_activeContent!['sections'] as List?)?.length ?? 1)
        : ((_activeContent!['questions'] as List?)?.length ?? 1);
    final res = await TeacherApiService.updateAiStudioDocument(_activeDocId!, {
      'title': _activeTitle,
      'themePreset': _themePreset,
      'languageMode': _languageMode,
      'configJson': jsonEncode(_buildConfigMap()),
      'contentJson': jsonEncode(_activeContent),
      'itemCount': items,
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((res['message'] ?? 'Saved!').toString())));
    }
  }

  bool _isNotesType() => _docType == 'chapter_notes' || _docType == 'formula_sheet';

  void _swapLanguageOrder() {
    if (_activeContent == null) return;
    setState(() {
      if (_isNotesType()) {
        final secs = (_activeContent!['sections'] as List?) ?? [];
        for (final s in secs) {
          final m = s as Map<String, dynamic>;
          final p = (m['body_primary'] ?? '').toString();
          final sec = (m['body_secondary'] ?? '').toString();
          if (sec.isNotEmpty) {
            m['body_primary'] = sec;
            m['body_secondary'] = p;
          }
        }
      } else {
        final qs = (_activeContent!['questions'] as List?) ?? [];
        for (final q in qs) {
          final m = q as Map<String, dynamic>;
          final pq = (m['primary_question'] ?? '').toString();
          final sq = (m['secondary_question'] ?? '').toString();
          if (sq.isNotEmpty) {
            m['primary_question'] = sq;
            m['secondary_question'] = pq;
          }
          final opts = (m['options'] as List?) ?? [];
          for (final o in opts) {
            final om = o as Map<String, dynamic>;
            final po = (om['primary'] ?? '').toString();
            final so = (om['secondary'] ?? '').toString();
            if (so.isNotEmpty) {
              om['primary'] = so;
              om['secondary'] = po;
            }
          }
        }
      }
    });
  }

  Future<void> _exportPdf() async {
    if (_activeContent == null) return;
    if (_access['canExportPdf'] == false) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PDF export is disabled for your plan.')));
      return;
    }
    setState(() => _exporting = true);
    try {
      final fontReg = await PdfGoogleFonts.notoSansDevanagariRegular();
      final fontBold = await PdfGoogleFonts.notoSansDevanagariBold();
      final pdf = pw.Document(
        theme: pw.ThemeData.withFont(base: fontReg, bold: fontBold),
      );

      final headerStrip = '${_instituteCtrl.text.trim()}  •  ${_teacherNameCtrl.text.trim()}  ${_phoneCtrl.text.trim()}';

      if (_isNotesType()) {
        final cover = (_activeContent!['cover'] as Map<String, dynamic>?) ?? {};
        final secs = (_activeContent!['sections'] as List?) ?? [];
        pdf.addPage(
          pw.MultiPage(
            pageFormat: PdfPageFormat.a4,
            header: (_) => pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              color: PdfColor.fromHex('#0A1F5C'),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(headerStrip, style: pw.TextStyle(color: PdfColors.white, fontSize: 9, fontWeight: pw.FontWeight.bold)),
                  pw.Text(_taglineCtrl.text.trim(), style: pw.TextStyle(color: PdfColor.fromHex('#FDE047'), fontSize: 8)),
                ],
              ),
            ),
            build: (_) => [
              pw.SizedBox(height: 12),
              pw.Text((cover['title_primary'] ?? _activeTitle).toString(), style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#0A1F5C'))),
              if ((cover['title_secondary'] ?? '').toString().isNotEmpty)
                pw.Text(cover['title_secondary'].toString(), style: pw.TextStyle(fontSize: 14, color: PdfColor.fromHex('#7C1D1D'))),
              if ((cover['subtitle'] ?? '').toString().isNotEmpty)
                pw.Padding(padding: const pw.EdgeInsets.only(top: 4), child: pw.Text(cover['subtitle'].toString(), style: const pw.TextStyle(fontSize: 11))),
              pw.Divider(),
              ...secs.map((s) {
                final m = s as Map<String, dynamic>;
                final bullets = (m['bullets'] as List?) ?? [];
                return pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.SizedBox(height: 10),
                    pw.Text((m['heading'] ?? '').toString(), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#0A1F5C'))),
                    pw.SizedBox(height: 4),
                    pw.Text((m['body_primary'] ?? '').toString(), style: const pw.TextStyle(fontSize: 11)),
                    if ((m['body_secondary'] ?? '').toString().isNotEmpty)
                      pw.Text(m['body_secondary'].toString(), style: pw.TextStyle(fontSize: 10, color: PdfColor.fromHex('#7C1D1D'))),
                    ...bullets.map((b) => pw.Bullet(text: b.toString(), style: const pw.TextStyle(fontSize: 10))),
                    if ((m['formula_box'] ?? '').toString().isNotEmpty)
                      pw.Container(
                        margin: const pw.EdgeInsets.symmetric(vertical: 6),
                        padding: const pw.EdgeInsets.all(8),
                        decoration: pw.BoxDecoration(color: PdfColor.fromHex('#FDF8EE'), border: pw.Border.all(color: PdfColor.fromHex('#D4A017'))),
                        child: pw.Text('Formula: ${m['formula_box']}', style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
                      ),
                  ],
                );
              }),
            ],
          ),
        );
      } else {
        final qs = (_activeContent!['questions'] as List?) ?? [];
        pdf.addPage(
          pw.MultiPage(
            pageFormat: _aspectRatio == '16:9' ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
            header: (_) => pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              color: PdfColor.fromHex('#111827'),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(headerStrip, style: pw.TextStyle(color: PdfColor.fromHex('#FDE047'), fontSize: 9, fontWeight: pw.FontWeight.bold)),
                  pw.Text(_activeTitle, style: const pw.TextStyle(color: PdfColors.white, fontSize: 9)),
                ],
              ),
            ),
            build: (_) => qs.map((q) {
              final m = q as Map<String, dynamic>;
              final opts = (m['options'] as List?) ?? [];
              return pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 12),
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: _themePreset == 'manthan_classic' ? PdfColor.fromHex('#FDF8EE') : PdfColors.white,
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Q${m['number'] ?? ''}. ${m['primary_question'] ?? ''}', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                    if ((m['secondary_question'] ?? '').toString().isNotEmpty)
                      pw.Text(m['secondary_question'].toString(), style: pw.TextStyle(fontSize: 10.5, color: PdfColor.fromHex('#7C1D1D'))),
                    pw.SizedBox(height: 6),
                    ...opts.map((o) {
                      final om = o as Map<String, dynamic>;
                      final so = (om['secondary'] ?? '').toString();
                      return pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 3),
                        child: pw.Text('(${om['label']}) ${om['primary']}${so.isNotEmpty ? '  |  $so' : ''}', style: const pw.TextStyle(fontSize: 10)),
                      );
                    }),
                    if (_docType == 'answer_key') ...[
                      pw.SizedBox(height: 4),
                      pw.Text('Ans: ${m['correct_option']} — ${m['explanation_primary'] ?? ''}', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#15803D'))),
                    ],
                  ],
                ),
              );
            }).toList(),
          ),
        );
      }

      await Printing.layoutPdf(onLayout: (_) async => pdf.save(), name: '${_activeTitle.replaceAll(' ', '_')}.pdf');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('PDF error: $e')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _saveImageToGallery() async {
    if (_access['canExportImages'] == false) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Image export is disabled for your plan.')));
      return;
    }
    try {
      final boundary = _captureKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();

      if (kIsWeb) {
        await Share.shareXFiles([XFile.fromData(bytes, name: 'tutor_slide.png', mimeType: 'image/png')]);
      } else {
        await Gal.putImageBytes(bytes, name: 'TutorSetu_Slide_${DateTime.now().millisecondsSinceEpoch}');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(backgroundColor: TutorSetuTeacherTheme.successGreen, content: Text('Slide PNG saved to Gallery!')));
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Image save error: $e')));
    }
  }

  void _showPublishModal({required bool isMockTest}) {
    if (_activeDocId == null) return;
    final titleCtrl = TextEditingController(text: _activeTitle);
    final subjectCtrl = TextEditingController(text: _subjectCtrl.text.trim());
    final classCtrl = TextEditingController(text: _classCtrl.text.trim());
    final priceCtrl = TextEditingController(text: '0');
    final timerCtrl = TextEditingController(text: '30');
    bool isFree = true;
    String catName = 'Class 1-12';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(isMockTest ? 'Publish to Mock Tests' : 'Publish to Study Materials', style: const TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: catName,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    DropdownMenuItem(value: 'Class 1-12', child: Text('Class 1-12')),
                    DropdownMenuItem(value: 'JEE', child: Text('JEE')),
                    DropdownMenuItem(value: 'NEET', child: Text('NEET')),
                    DropdownMenuItem(value: 'UPSC', child: Text('UPSC')),
                    DropdownMenuItem(value: 'One-Day Exams', child: Text('One-Day Exams')),
                  ],
                  onChanged: (v) => setDlg(() => catName = v ?? 'Class 1-12'),
                ),
                const SizedBox(height: 8),
                TextField(controller: subjectCtrl, decoration: const InputDecoration(labelText: 'Subject')),
                const SizedBox(height: 8),
                TextField(controller: classCtrl, decoration: const InputDecoration(labelText: 'Class / Exam')),
                if (isMockTest) ...[
                  const SizedBox(height: 8),
                  TextField(controller: timerCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duration (Minutes)')),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Offer FREE in Student App'),
                  value: isFree,
                  onChanged: (v) => setDlg(() => isFree = v),
                ),
                if (!isFree)
                  TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price (₹)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                final payload = {
                  'title': titleCtrl.text.trim(),
                  'subject': subjectCtrl.text.trim(),
                  'classGrade': classCtrl.text.trim(),
                  'categoryName': catName,
                  'isFree': isFree,
                  'price': isFree ? 0 : (double.tryParse(priceCtrl.text) ?? 0),
                  if (isMockTest) 'durationMinutes': int.tryParse(timerCtrl.text) ?? 30,
                };
                final res = isMockTest
                    ? await TeacherApiService.publishAiStudioMockTest(_activeDocId!, payload)
                    : await TeacherApiService.publishAiStudioMaterial(_activeDocId!, payload);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((res['message'] ?? 'Published!').toString())));
                }
              },
              child: const Text('Publish Now'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditQuestionModal(int index) {
    final qs = (_activeContent?['questions'] as List?) ?? [];
    if (index < 0 || index >= qs.length) return;
    final q = Map<String, dynamic>.from(qs[index] as Map);
    final pqCtrl = TextEditingController(text: (q['primary_question'] ?? '').toString());
    final sqCtrl = TextEditingController(text: (q['secondary_question'] ?? '').toString());
    final opts = (q['options'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    while (opts.length < 4) {
      opts.add({'label': String.fromCharCode(65 + opts.length), 'primary': '', 'secondary': ''});
    }
    final optCtrls = opts.map((o) => TextEditingController(text: (o['primary'] ?? '').toString())).toList();
    String correct = (q['correct_option'] ?? 'A').toString().toUpperCase();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Edit Question ${index + 1}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: pqCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Primary Question')),
                const SizedBox(height: 8),
                TextField(controller: sqCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Secondary Translation (Optional)')),
                const SizedBox(height: 8),
                for (int i = 0; i < 4; i++) ...[
                  TextField(controller: optCtrls[i], decoration: InputDecoration(labelText: 'Option ${String.fromCharCode(65 + i)}')),
                  const SizedBox(height: 6),
                ],
                DropdownButtonFormField<String>(
                  initialValue: ['A', 'B', 'C', 'D'].contains(correct) ? correct : 'A',
                  decoration: const InputDecoration(labelText: 'Correct Option'),
                  items: const [
                    DropdownMenuItem(value: 'A', child: Text('A')),
                    DropdownMenuItem(value: 'B', child: Text('B')),
                    DropdownMenuItem(value: 'C', child: Text('C')),
                    DropdownMenuItem(value: 'D', child: Text('D')),
                  ],
                  onChanged: (v) => setDlg(() => correct = v ?? 'A'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  q['primary_question'] = pqCtrl.text.trim();
                  q['secondary_question'] = sqCtrl.text.trim();
                  q['correct_option'] = correct;
                  for (int i = 0; i < 4; i++) {
                    opts[i]['primary'] = optCtrls[i].text.trim();
                  }
                  q['options'] = opts;
                  qs[index] = q;
                });
                Navigator.pop(ctx);
              },
              child: const Text('Apply'),
            ),
          ],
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
          title: const Text('AI Test Series & Notes Studio'),
          actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loadInitial)],
          bottom: TabBar(
            controller: _tabCtrl,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: TutorSetuTeacherTheme.saffronOrange,
            tabs: const [
              Tab(text: 'Studio Builder'),
              Tab(text: 'Saved History'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabCtrl,
                children: [
                  _buildBuilderTab(),
                  _buildHistoryTab(),
                ],
              ),
      ),
    );
  }

  Widget _buildBuilderTab() {
    final isEnabled = _access['isEnabled'] == true;
    final rem = ((_access['remainingQuota'] ?? 0) as num).toInt();
    final tot = ((_access['totalQuota'] ?? 0) as num).toInt();
    final plan = (_access['planName'] ?? 'Not Activated').toString();
    final exp = _access['expiresAt']?.toString().split('T').first ?? 'No expiry';
    final pendingReq = _access['pendingRequest'];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Quota Header Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: TutorSetuTeacherTheme.heroGradient,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('AI Studio • $plan', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(
                          isEnabled ? 'Credits Remaining: $rem / $tot  •  Expires: $exp' : 'Status: Locked (Request Admin Activation)',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange, foregroundColor: Colors.white),
                    onPressed: _showRequestUpgradeDialog,
                    child: Text(isEnabled && rem > 0 ? 'Upgrade' : 'Request Access'),
                  ),
                ],
              ),
              if (pendingReq != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(8)),
                  child: Text('Pending Admin Request: ${pendingReq['requestedPlan']} (${pendingReq['requestedQuota']} credits)', style: const TextStyle(color: Colors.amberAccent, fontSize: 11.5)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3-Step Studio Stepper Bar
        SegmentedButton<int>(
          segments: const [
            ButtonSegment<int>(value: 0, icon: Icon(Icons.dashboard_customize_outlined, size: 16), label: Text('1. Templates')),
            ButtonSegment<int>(value: 1, icon: Icon(Icons.auto_awesome, size: 16), label: Text('2. Source')),
            ButtonSegment<int>(value: 2, icon: Icon(Icons.edit_note, size: 16), label: Text('3. Editor')),
          ],
          selected: {_studioStep},
          onSelectionChanged: (s) => setState(() => _studioStep = s.first),
        ),
        const SizedBox(height: 12),

        if (_studioStep == 0) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Choose Studio Template Preset', style: TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final tpl in const [
                        ('mcq_slide', 'manthan_classic', '16:9', 'Manthan 16:9 Bilingual MCQ', Icons.slideshow),
                        ('exam_paper_2col', 'pw_navy', 'A4', 'PW/Allen A4 2-Col Test Paper', Icons.newspaper),
                        ('chapter_notes', 'minimal_print', 'A4', 'Chapter Notes Booklet + TOC', Icons.menu_book),
                        ('formula_sheet', 'obsidian_dark', '16:9', 'Formula / One-Liner Card', Icons.functions),
                        ('answer_key', 'warm_book', 'A4', 'Answer Key + Solutions', Icons.fact_check_outlined),
                      ])
                        ChoiceChip(
                          avatar: Icon(tpl.$5, size: 16),
                          label: Text(tpl.$4, style: const TextStyle(fontSize: 12)),
                          selected: _docType == tpl.$1,
                          onSelected: (_) => setState(() {
                            _docType = tpl.$1;
                            _themePreset = tpl.$2;
                            _aspectRatio = tpl.$3;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text('Exam Target & Difficulty Mix', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: ['Board 10/12', 'UP TGT/PGT', 'NEET', 'JEE', 'SSC CGL']
                        .map((e) => ChoiceChip(label: Text(e, style: const TextStyle(fontSize: 11.5)), selected: _examTag == e, onSelected: (_) => setState(() => _examTag = e)))
                        .toList(),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: ['MCQ', 'Assertion-Reason', 'Numerical', 'True/False']
                        .map((q) => ChoiceChip(label: Text(q, style: const TextStyle(fontSize: 11.5)), selected: _questionTypeMix == q, onSelected: (_) => setState(() => _questionTypeMix = q)))
                        .toList(),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: ['Balanced', 'Easy', 'Medium', 'Hard']
                        .map((d) => ChoiceChip(label: Text(d, style: const TextStyle(fontSize: 11.5)), selected: _difficultyMix == d, onSelected: (_) => setState(() => _difficultyMix = d)))
                        .toList(),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => setState(() => _studioStep = 1),
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Next: Add Source & Generate'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],

        // Source Input Card (Step 2)
        if (_studioStep == 1) ...[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('1. Source Input', style: TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTeacherTheme.navyBlue)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in const [
                      ('prompt', 'Topic Prompt'),
                      ('photo', 'Book/Copy Photo'),
                      ('pdf', 'Upload PDF'),
                      ('text', 'Paste Text'),
                    ])
                      ChoiceChip(
                        label: Text(s.$2, style: const TextStyle(fontSize: 12)),
                        selected: _sourceType == s.$1,
                        onSelected: (_) => setState(() => _sourceType = s.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: _subjectCtrl, decoration: const InputDecoration(labelText: 'Subject', isDense: true))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: _classCtrl, decoration: const InputDecoration(labelText: 'Class / Exam', isDense: true))),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _promptCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Topic / Instructions',
                    hintText: 'e.g. 10 PYQs on Coordinate Geometry with Quadrant diagrams (Bilingual)',
                  ),
                ),
                if (_sourceType == 'text') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _rawTextCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Paste Raw Questions or Chapter Text'),
                  ),
                ],
                if (_sourceType == 'photo') ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (!kIsWeb)
                        OutlinedButton.icon(
                          onPressed: () => _pickPhoto(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined, size: 18),
                          label: const Text('Camera'),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => _pickMultiFiles(pdfOnly: false),
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text('Pick Photos (System Picker)'),
                      ),
                    ],
                  ),
                ],
                if (_sourceType == 'pdf') ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _pickMultiFiles(pdfOnly: true),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('Pick PDF File'),
                  ),
                ],
                if (_pickedFiles.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: _pickedFiles
                        .asMap()
                        .entries
                        .map((e) => Chip(
                              label: Text(e.value['name'].toString(), style: const TextStyle(fontSize: 11)),
                              onDeleted: () => setState(() => _pickedFiles.removeAt(e.key)),
                            ))
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Format & Style Controls
        Card(
          child: ExpansionTile(
            title: const Text('2. Format, Language & Branding Controls', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: TutorSetuTeacherTheme.navyBlue)),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            children: [
              DropdownButtonFormField<String>(
                initialValue: _docType,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Document Type'),
                items: const [
                  DropdownMenuItem(value: 'mcq_slide', child: Text('Bilingual MCQ Slides (1/page Manthan Style)')),
                  DropdownMenuItem(value: 'exam_paper_1col', child: Text('Exam Paper (A4 1-Column)')),
                  DropdownMenuItem(value: 'exam_paper_2col', child: Text('Exam Paper (A4 2-Column)')),
                  DropdownMenuItem(value: 'chapter_notes', child: Text('Complete Chapter Notes Booklet')),
                  DropdownMenuItem(value: 'formula_sheet', child: Text('Formula / One-Liner Sheet')),
                  DropdownMenuItem(value: 'answer_key', child: Text('Answer Key + Explanations')),
                ],
                onChanged: (v) => setState(() => _docType = v ?? 'mcq_slide'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _languageMode,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Language Mode'),
                items: const [
                  DropdownMenuItem(value: 'bilingual_hi_top', child: Text('Bilingual (Hindi Top + English Bottom)')),
                  DropdownMenuItem(value: 'bilingual_en_top', child: Text('Bilingual (English Top + Hindi Bottom)')),
                  DropdownMenuItem(value: 'hi_only', child: Text('Hindi Only')),
                  DropdownMenuItem(value: 'en_only', child: Text('English Only')),
                  DropdownMenuItem(value: 'hinglish_mix', child: Text('Hinglish Mix')),
                ],
                onChanged: (v) => setState(() => _languageMode = v ?? 'bilingual_hi_top'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _themePreset,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Theme Preset'),
                      items: const [
                        DropdownMenuItem(value: 'manthan_classic', child: Text('Manthan Classic')),
                        DropdownMenuItem(value: 'modern_blue', child: Text('Modern Royal Blue')),
                        DropdownMenuItem(value: 'chalkboard_dark', child: Text('Chalkboard Dark')),
                        DropdownMenuItem(value: 'print_bw', child: Text('Print-Friendly B&W')),
                      ],
                      onChanged: (v) => setState(() => _themePreset = v ?? 'manthan_classic'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _aspectRatio,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Aspect Ratio'),
                      items: const [
                        DropdownMenuItem(value: '16:9', child: Text('16:9 Slide')),
                        DropdownMenuItem(value: 'A4', child: Text('A4 Portrait')),
                        DropdownMenuItem(value: '9:16', child: Text('9:16 Mobile Card')),
                      ],
                      onChanged: (v) => setState(() => _aspectRatio = v ?? '16:9'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('Items: $_itemCount', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                  Expanded(
                    child: Builder(
                      builder: (_) {
                        final maxItems = ((_access['maxItemsPerJob'] ?? 100) as num).toDouble().clamp(5.0, 100.0);
                        final safeVal = _itemCount.toDouble().clamp(1.0, maxItems);
                        return Slider(
                          value: safeVal,
                          min: 1,
                          max: maxItems,
                          divisions: (maxItems - 1).round(),
                          onChanged: (v) => setState(() => _itemCount = v.round()),
                        );
                      },
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Text('Q Size: ${_qFontSize.round()}', style: const TextStyle(fontSize: 11.5)),
                  Expanded(child: Slider(value: _qFontSize, min: 11, max: 24, onChanged: (v) => setState(() => _qFontSize = v))),
                  Text('Sub: ${_secFontSize.round()}', style: const TextStyle(fontSize: 11.5)),
                  Expanded(child: Slider(value: _secFontSize, min: 9, max: 20, onChanged: (v) => setState(() => _secFontSize = v))),
                ],
              ),
              Row(
                children: [
                  Text('Opt: ${_optFontSize.round()}', style: const TextStyle(fontSize: 11.5)),
                  Expanded(child: Slider(value: _optFontSize, min: 10, max: 20, onChanged: (v) => setState(() => _optFontSize = v))),
                  Text('Pad: ${_cardPadding.round()}', style: const TextStyle(fontSize: 11.5)),
                  Expanded(child: Slider(value: _cardPadding, min: 8, max: 28, onChanged: (v) => setState(() => _cardPadding = v))),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto-include SVG Diagrams & Charts', style: TextStyle(fontSize: 13)),
                value: _includeDiagrams,
                onChanged: (v) => setState(() => _includeDiagrams = v),
              ),
              Row(
                children: [
                  Expanded(child: TextField(controller: _instituteCtrl, decoration: const InputDecoration(labelText: 'Institute Name', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _teacherNameCtrl, decoration: const InputDecoration(labelText: 'Teacher Name', isDense: true))),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'Phone', isDense: true))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _taglineCtrl, decoration: const InputDecoration(labelText: 'Tagline', isDense: true))),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Page Counter', style: TextStyle(fontSize: 12)),
                      value: _showPageCounter,
                      onChanged: (v) => setState(() => _showPageCounter = v ?? true),
                    ),
                  ),
                  Expanded(
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Watermark', style: TextStyle(fontSize: 12)),
                      value: _showWatermark,
                      onChanged: (v) => setState(() => _showWatermark = v ?? false),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange, padding: const EdgeInsets.symmetric(vertical: 14)),
          onPressed: _generating ? null : _generate,
          icon: _generating
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Icon(Icons.auto_awesome),
          label: Text(_generating ? 'Generating with Gemini AI...' : 'Generate Now (1 Credit)', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
        ],

        if (_studioStep == 2 && _activeContent != null) ...[
          const SizedBox(height: 6),
          _buildPreviewAndEditorSection(),
        ] else if (_studioStep == 2 && _activeContent == null) ...[
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: Text('No active document yet. Choose a template & generate in Steps 1–2!')),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPreviewAndEditorSection() {
    final pal = _palette();
    final isNotes = _isNotesType();
    final items = isNotes ? ((_activeContent!['sections'] as List?) ?? []) : ((_activeContent!['questions'] as List?) ?? []);
    if (items.isEmpty) {
      return const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No items generated yet.')));
    }
    if (_currentSlideIndex >= items.length) _currentSlideIndex = 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Live Editor Action Bar
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text('Live Preview (${_currentSlideIndex + 1}/${items.length})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: TutorSetuTeacherTheme.navyBlue)),
            Wrap(
              spacing: 6,
              children: [
                OutlinedButton.icon(onPressed: _swapLanguageOrder, icon: const Icon(Icons.swap_vert, size: 16), label: const Text('Swap Lang', style: TextStyle(fontSize: 12))),
                if (!isNotes) ...[
                  OutlinedButton.icon(onPressed: () => _showEditQuestionModal(_currentSlideIndex), icon: const Icon(Icons.edit, size: 16), label: const Text('Edit', style: TextStyle(fontSize: 12))),
                  OutlinedButton.icon(onPressed: _generating ? null : () => _regenerateSingleQuestion(_currentSlideIndex), icon: const Icon(Icons.refresh, size: 16), label: const Text('Regen 1 Q', style: TextStyle(fontSize: 12))),
                ],
                OutlinedButton.icon(onPressed: _saveEdits, icon: const Icon(Icons.save_outlined, size: 16), label: const Text('Save', style: TextStyle(fontSize: 12))),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Slide / Page Navigation + Reorder/Delete
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              onPressed: _currentSlideIndex > 0 ? () => setState(() => _currentSlideIndex--) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isNotes && items.length > 1) ...[
                  IconButton(
                    tooltip: 'Move Up',
                    onPressed: _currentSlideIndex > 0
                        ? () => setState(() {
                              final tmp = items[_currentSlideIndex - 1];
                              items[_currentSlideIndex - 1] = items[_currentSlideIndex];
                              items[_currentSlideIndex] = tmp;
                              _currentSlideIndex--;
                            })
                        : null,
                    icon: const Icon(Icons.arrow_upward, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Delete Item',
                    onPressed: () => setState(() {
                      items.removeAt(_currentSlideIndex);
                      if (_currentSlideIndex >= items.length && _currentSlideIndex > 0) _currentSlideIndex--;
                    }),
                    icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                  ),
                ],
              ],
            ),
            IconButton(
              onPressed: _currentSlideIndex < items.length - 1 ? () => setState(() => _currentSlideIndex++) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),

        // Captured Slide/Page Card
        RepaintBoundary(
          key: _captureKey,
          child: Container(
            decoration: BoxDecoration(
              color: pal.bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: pal.border, width: 1.5),
              boxShadow: TutorSetuTeacherTheme.softShadow,
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                if (_showWatermark)
                  Positioned.fill(
                    child: Center(
                      child: Transform.rotate(
                        angle: -0.35,
                        child: Text(
                          _instituteCtrl.text.trim(),
                          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: pal.primaryText.withValues(alpha: 0.06)),
                        ),
                      ),
                    ),
                  ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Black-Gold / Branded Top Strip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: pal.headerBg,
                        border: Border(bottom: BorderSide(color: pal.headerAccent, width: 2.5)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${_instituteCtrl.text.trim()}  •  ${_teacherNameCtrl.text.trim()}',
                              style: TextStyle(color: pal.headerText, fontWeight: FontWeight.w800, fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (_showPageCounter)
                            Text(
                              '${_currentSlideIndex + 1} / ${items.length}',
                              style: TextStyle(color: pal.headerText, fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(_cardPadding),
                      child: isNotes
                          ? _buildNotesSectionCard(Map<String, dynamic>.from(items[_currentSlideIndex] as Map), pal)
                          : _buildMcqSlideCard(Map<String, dynamic>.from(items[_currentSlideIndex] as Map), pal),
                    ),
                    // Subtle Bottom Tagline Strip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      color: pal.boxBg,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(_taglineCtrl.text.trim(), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: pal.secondaryText)),
                          if (_phoneCtrl.text.trim().isNotEmpty)
                            Text('📞 ${_phoneCtrl.text.trim()}', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: pal.primaryText)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Export & Publish Actions
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ElevatedButton.icon(
              onPressed: _exporting ? null : _exportPdf,
              icon: const Icon(Icons.picture_as_pdf, size: 18),
              label: Text(_exporting ? 'Building PDF...' : 'Download PDF'),
            ),
            OutlinedButton.icon(
              onPressed: _saveImageToGallery,
              icon: const Icon(Icons.image_outlined, size: 18),
              label: const Text('Save Slide Image'),
            ),
            if (!isNotes)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.successGreen),
                onPressed: () => _showPublishModal(isMockTest: true),
                icon: const Icon(Icons.quiz_outlined, size: 18),
                label: const Text('Publish to Mock Tests'),
              ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange),
              onPressed: () => _showPublishModal(isMockTest: false),
              icon: const Icon(Icons.menu_book_outlined, size: 18),
              label: const Text('Publish to Study Materials'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMcqSlideCard(Map<String, dynamic> q, _StudioPalette pal) {
    final opts = (q['options'] as List?) ?? [];
    final svg = (q['svg_diagram'] ?? '').toString().trim();
    final secQ = (q['secondary_question'] ?? '').toString().trim();
    final tag = (q['exam_tag'] ?? '').toString().trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tag.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: pal.headerAccent.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(6)),
            child: Text(tag, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: pal.primaryText)),
          ),
        Text(
          'Q${q['number'] ?? (_currentSlideIndex + 1)}. ${q['primary_question'] ?? ''}',
          style: TextStyle(fontSize: _qFontSize, fontWeight: FontWeight.w800, color: pal.primaryText, height: 1.35),
        ),
        if (secQ.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(secQ, style: TextStyle(fontSize: _secFontSize, fontWeight: FontWeight.w600, color: pal.secondaryText, height: 1.3)),
        ],
        if (svg.startsWith('<svg')) ...[
          const SizedBox(height: 10),
          Center(
            child: SizedBox(
              height: 150,
              child: SvgPicture.string(svg, fit: BoxFit.contain),
            ),
          ),
        ],
        const SizedBox(height: 12),
        ...opts.map((o) {
          final om = Map<String, dynamic>.from(o as Map);
          final lbl = (om['label'] ?? '').toString();
          final isCorr = lbl.toUpperCase() == (q['correct_option'] ?? '').toString().toUpperCase();
          final secO = (om['secondary'] ?? '').toString().trim();
          return Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 7),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: isCorr && _docType == 'answer_key' ? TutorSetuTeacherTheme.successGreen.withValues(alpha: 0.14) : pal.boxBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: isCorr && _docType == 'answer_key' ? TutorSetuTeacherTheme.successGreen : pal.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('($lbl) ${om['primary'] ?? ''}', style: TextStyle(fontSize: _optFontSize, fontWeight: FontWeight.w700, color: pal.primaryText)),
                if (secO.isNotEmpty)
                  Text(secO, style: TextStyle(fontSize: (_optFontSize - 1.5).clamp(9, 20), color: pal.secondaryText)),
              ],
            ),
          );
        }),
        if (_docType == 'answer_key' && (q['explanation_primary'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('Explanation: ${q['explanation_primary']}', style: TextStyle(fontSize: 12, color: pal.primaryText, fontStyle: FontStyle.italic)),
        ],
      ],
    );
  }

  Widget _buildNotesSectionCard(Map<String, dynamic> s, _StudioPalette pal) {
    final bullets = (s['bullets'] as List?) ?? [];
    final svg = (s['svg_diagram'] ?? '').toString().trim();
    final formula = (s['formula_box'] ?? '').toString().trim();
    final tbl = s['table'] as Map<String, dynamic>?;
    final headers = (tbl?['headers'] as List?) ?? [];
    final rows = (tbl?['rows'] as List?) ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text((s['heading'] ?? '').toString(), style: TextStyle(fontSize: _qFontSize + 1, fontWeight: FontWeight.w900, color: pal.primaryText)),
        const SizedBox(height: 6),
        Text((s['body_primary'] ?? '').toString(), style: TextStyle(fontSize: _optFontSize, color: pal.primaryText, height: 1.4)),
        if ((s['body_secondary'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(s['body_secondary'].toString(), style: TextStyle(fontSize: _secFontSize, color: pal.secondaryText)),
        ],
        if (bullets.isNotEmpty) ...[
          const SizedBox(height: 8),
          ...bullets.map((b) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('• ', style: TextStyle(fontWeight: FontWeight.bold, color: pal.headerAccent)),
                    Expanded(child: Text(b.toString(), style: TextStyle(fontSize: _optFontSize, color: pal.primaryText))),
                  ],
                ),
              )),
        ],
        if (formula.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: pal.boxBg, borderRadius: BorderRadius.circular(8), border: Border.all(color: pal.headerAccent)),
            child: Text('Formula: $formula', style: TextStyle(fontWeight: FontWeight.w800, fontSize: _optFontSize, color: pal.primaryText)),
          ),
        ],
        if (svg.startsWith('<svg')) ...[
          const SizedBox(height: 10),
          Center(child: SizedBox(height: 150, child: SvgPicture.string(svg, fit: BoxFit.contain))),
        ],
        if (headers.isNotEmpty && rows.isNotEmpty) ...[
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              border: TableBorder.all(color: pal.border),
              defaultColumnWidth: const IntrinsicColumnWidth(),
              children: [
                TableRow(
                  decoration: BoxDecoration(color: pal.headerBg),
                  children: headers.map((h) => Padding(padding: const EdgeInsets.all(6), child: Text(h.toString(), style: TextStyle(color: pal.headerText, fontWeight: FontWeight.bold, fontSize: 11.5)))).toList(),
                ),
                ...rows.map((r) => TableRow(
                      children: (r as List).map((c) => Padding(padding: const EdgeInsets.all(6), child: Text(c.toString(), style: TextStyle(color: pal.primaryText, fontSize: 11.5)))).toList(),
                    )),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHistoryTab() {
    if (_history.isEmpty) {
      return const Center(child: Text('No AI Studio documents saved yet.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _history.length,
      itemBuilder: (_, i) {
        final d = Map<String, dynamic>.from(_history[i] as Map);
        final did = ((d['id'] ?? 0) as num).toInt();
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: Colors.transparent,
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: TutorSetuTeacherTheme.orangeLight,
                child: Icon(Icons.auto_awesome, color: TutorSetuTeacherTheme.saffronOrange),
              ),
              title: Text((d['title'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${d['docType']} • ${d['languageMode']} • ${d['itemCount']} items'),
              onTap: () async {
                final full = await TeacherApiService.getAiStudioDocument(did);
                if (full != null) {
                  _loadDocumentIntoEditor(full);
                  _tabCtrl.animateTo(0);
                }
              },
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: () async {
                  final ok = await TeacherApiService.deleteAiStudioDocument(did);
                  if (ok) _loadInitial();
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StudioPalette {
  final Color bg;
  final Color headerBg;
  final Color headerAccent;
  final Color headerText;
  final Color primaryText;
  final Color secondaryText;
  final Color border;
  final Color boxBg;

  const _StudioPalette({
    required this.bg,
    required this.headerBg,
    required this.headerAccent,
    required this.headerText,
    required this.primaryText,
    required this.secondaryText,
    required this.border,
    required this.boxBg,
  });
}
