import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import '../services/pincode_service.dart';
import '../widgets/tutor_profile_card.dart';

class RequirementFormScreen extends StatefulWidget {
  const RequirementFormScreen({super.key});

  @override
  State<RequirementFormScreen> createState() => _RequirementFormScreenState();
}

class _RequirementFormScreenState extends State<RequirementFormScreen> {
  final _subjectCtrl = TextEditingController(text: 'Mathematics');
  final _classCtrl = TextEditingController(text: 'Class 10');
  final _cityCtrl = TextEditingController(text: 'Kanpur');
  final _localityCtrl = TextEditingController(text: 'Swaroop Nagar');
  final _pincodeCtrl = TextEditingController();
  double _budgetMax = 3000;
  String _selectedTiming = 'Evening (5-8 PM)';
  String _mode = 'Both';
  bool _submitting = false;
  bool _lookingUpPin = false;
  List<String> _pinAreas = [];
  List<dynamic> _matches = [];

  static const List<String> _subjectChips = [
    'Mathematics',
    'Physics',
    'Chemistry',
    'Biology',
    'Science',
    'English',
    'Hindi',
    'Reasoning & GS',
    'Accounts',
  ];

  static const List<String> _quickTracks = [
    'Class 1-5',
    'Class 6-8',
    'Class 9',
    'Class 10',
    'Class 11',
    'Class 12',
    'JEE Mains',
    'NEET UG',
    'UPSC CSE',
    'SSC CGL',
    'UP Police',
  ];

  static const List<String> _timings = [
    'Morning (7-10 AM)',
    'Afternoon (2-5 PM)',
    'Evening (5-8 PM)',
    'Night (8-10 PM)',
  ];

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _classCtrl.dispose();
    _cityCtrl.dispose();
    _localityCtrl.dispose();
    _pincodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _onPincodeChanged(String val) async {
    final pin = val.trim();
    if (pin.length != 6 || !RegExp(r'^\d{6}$').hasMatch(pin)) return;
    setState(() => _lookingUpPin = true);
    final res = await PincodeService.lookup(pin);
    if (!mounted) return;
    setState(() {
      _lookingUpPin = false;
      if (res != null) {
        if (res.district.isNotEmpty) _cityCtrl.text = res.district;
        _pinAreas = res.areas;
        if (_pinAreas.isNotEmpty) _localityCtrl.text = _pinAreas.first;
      }
    });
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final res = await ApiService.submitRequirement({
        'subject': _subjectCtrl.text.trim(),
        'classGrade': _classCtrl.text.trim(),
        'teachingMode': _mode,
        'city': _cityCtrl.text.trim(),
        'locality': _localityCtrl.text.trim(),
        'pincode': _pincodeCtrl.text.trim(),
        'budgetMin': 500,
        'budgetMax': _budgetMax,
        'preferredTiming': _selectedTiming,
      });
      final best = res['bestMatches'] as List<dynamic>? ?? [];
      if (best.isNotEmpty) {
        setState(() => _matches = best);
      } else {
        await _loadFallbackMatches();
      }
    } catch (_) {
      await _loadFallbackMatches();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _loadFallbackMatches() async {
    final fallback = await ApiService.searchTutors(
      subject: _subjectCtrl.text.trim(),
      mode: _mode != 'Both' ? _mode : null,
    );
    if (mounted) {
      setState(() => _matches = fallback);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(title: const Text('Find Best Tutor')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(gradient: TutorSetuTheme.heroGradient, borderRadius: BorderRadius.circular(16)),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Post Your Tuition Requirement', style: TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w800)),
                  SizedBox(height: 4),
                  Text('Get instant AI-ranked verified teachers near you or online.', style: TextStyle(color: Colors.white70, fontSize: 12.5)),
                ],
              ),
            ),
            const SizedBox(height: 16),

            const Text('1. Select Subject', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _subjectChips.map((s) {
                final sel = _subjectCtrl.text.trim().toLowerCase() == s.toLowerCase();
                return ChoiceChip(
                  label: Text(s, style: const TextStyle(fontSize: 12)),
                  selected: sel,
                  onSelected: (_) => setState(() => _subjectCtrl.text = s),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            TextField(controller: _subjectCtrl, decoration: const InputDecoration(labelText: 'Or type custom subject')),
            const SizedBox(height: 16),

            const Text('2. Select Class / Exam', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _quickTracks.map((tr) {
                final sel = _classCtrl.text.trim().toLowerCase() == tr.toLowerCase();
                return ChoiceChip(
                  label: Text(tr, style: const TextStyle(fontSize: 12)),
                  selected: sel,
                  onSelected: (_) => setState(() => _classCtrl.text = tr),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            TextField(controller: _classCtrl, decoration: const InputDecoration(labelText: 'Class / Exam Track')),
            const SizedBox(height: 16),

            const Text('3. Preferred Teaching Mode', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
            const SizedBox(height: 8),
            Row(
              children: [
                _modeCard('Offline', 'Home Tuition', Icons.home_outlined),
                const SizedBox(width: 8),
                _modeCard('Online', 'Online Live', Icons.laptop_mac_outlined),
                const SizedBox(width: 8),
                _modeCard('Both', 'Both Modes', Icons.sync_alt),
              ],
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _pincodeCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              onChanged: _onPincodeChanged,
              decoration: InputDecoration(
                labelText: 'Pincode (Optional — auto-fills City & Area)',
                counterText: '',
                suffixIcon: _lookingUpPin
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : null,
              ),
            ),
            if (_pinAreas.length > 1) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _pinAreas.contains(_localityCtrl.text.trim()) ? _localityCtrl.text.trim() : _pinAreas.first,
                decoration: const InputDecoration(labelText: 'Select Area / Post Office'),
                items: _pinAreas.map((a) => DropdownMenuItem(value: a, child: Text(a, overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _localityCtrl.text = v);
                },
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: TextField(controller: _cityCtrl, decoration: const InputDecoration(labelText: 'City'))),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: _localityCtrl, decoration: const InputDecoration(labelText: 'Area / Locality'))),
              ],
            ),
            const SizedBox(height: 16),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('4. Monthly Budget (Max)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: TutorSetuTheme.saffronOrange.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
                  child: Text('₹${_budgetMax.toStringAsFixed(0)}/mo', style: const TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTheme.saffronOrange)),
                ),
              ],
            ),
            Slider(
              value: _budgetMax,
              min: 500,
              max: 10000,
              divisions: 19,
              activeColor: TutorSetuTheme.saffronOrange,
              label: '₹${_budgetMax.toStringAsFixed(0)}',
              onChanged: (v) => setState(() => _budgetMax = v),
            ),
            const SizedBox(height: 8),

            const Text('5. Preferred Timing', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _timings.map((tm) {
                final sel = _selectedTiming == tm;
                return ChoiceChip(
                  label: Text(tm, style: const TextStyle(fontSize: 12)),
                  selected: sel,
                  onSelected: (_) => setState(() => _selectedTiming = tm),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: const Icon(Icons.auto_awesome),
                label: Text(_submitting ? 'Finding Best Tutors...' : 'Find Best Tutor Matches'),
              ),
            ),

            if (_matches.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text(
                'Top Ranked Tutor Matches (${_matches.length})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue),
              ),
              const SizedBox(height: 10),
              ..._matches.map((m) => TutorProfileCard(tutor: Map<String, dynamic>.from(m as Map))),
            ],
          ],
        ),
      ),
    );
  }

  Widget _modeCard(String val, String label, IconData icon) {
    final sel = _mode == val;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _mode = val),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: sel ? TutorSetuTheme.navyBlue : Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? TutorSetuTheme.navyBlue : Colors.grey.shade300),
          ),
          child: Column(
            children: [
              Icon(icon, color: sel ? TutorSetuTheme.saffronOrange : TutorSetuTheme.navyBlue, size: 22),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: sel ? Colors.white : TutorSetuTheme.navyBlue),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
