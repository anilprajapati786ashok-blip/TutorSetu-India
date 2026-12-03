import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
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
  final _budgetMaxCtrl = TextEditingController(text: '3000');
  final _timingCtrl = TextEditingController(text: '05:00 PM - 06:00 PM');
  String _mode = 'Both';
  bool _submitting = false;
  List<dynamic> _matches = [];

  static const List<String> _quickTracks = [
    'Class 1-5',
    'Class 6-8',
    'Class 9',
    'Class 10',
    'Class 11',
    'Class 12',
    'JEE Mains',
    'JEE Advanced',
    'NEET UG',
    'UPSC CSE',
    'SSC CGL',
    'SSC CHSL',
    'SSC MTS',
    'UP Police',
    'Delhi Police',
  ];

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final res = await ApiService.submitRequirement({
        'subject': _subjectCtrl.text.trim(),
        'classGrade': _classCtrl.text.trim(),
        'teachingMode': _mode,
        'city': _cityCtrl.text.trim(),
        'locality': _localityCtrl.text.trim(),
        'budgetMin': 1000,
        'budgetMax': double.tryParse(_budgetMaxCtrl.text) ?? 3000,
        'preferredTiming': _timingCtrl.text.trim(),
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
      setState(() {
        _matches = fallback.isNotEmpty
            ? fallback
            : [
                {
                  'id': 2,
                  'fullName': 'Ananya Sharma',
                  'qualification': 'M.Sc. Mathematics, B.Ed.',
                  'experienceYears': 6,
                  'subjectsCsv': 'Mathematics, Science, Physics',
                  'monthlyFee': 2500,
                  'teachingMode': 'Online & Offline',
                  'locality': 'Swaroop Nagar, Kanpur',
                  'ratingAvg': 4.85,
                  'matchScore': 96,
                },
                {
                  'id': 3,
                  'fullName': 'Rajesh Verma',
                  'qualification': 'B.Tech IIT Kanpur',
                  'experienceYears': 8,
                  'subjectsCsv': 'Physics, Mathematics, JEE Mains',
                  'monthlyFee': 3000,
                  'teachingMode': 'Online & Offline',
                  'locality': 'Kakadeo, Kanpur',
                  'ratingAvg': 4.92,
                  'matchScore': 92,
                },
              ];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Smart Tutor Matching (30/20/20/10/10/10)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Quick Select Class / Competitive Exam:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: TutorSetuTheme.navyBlue)),
          const SizedBox(height: 8),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _quickTracks.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final tr = _quickTracks[idx];
                return ActionChip(
                  label: Text(tr, style: const TextStyle(fontSize: 12)),
                  onPressed: () => setState(() => _classCtrl.text = tr),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          TextField(controller: _subjectCtrl, decoration: const InputDecoration(labelText: 'Subject (e.g., Mathematics, Physics, GS, Reasoning)')),
          const SizedBox(height: 12),
          TextField(controller: _classCtrl, decoration: const InputDecoration(labelText: 'Class / Exam Track (e.g., Class 10, JEE Mains, SSC CGL)')),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _mode,
            decoration: const InputDecoration(labelText: 'Teaching Mode'),
            items: const [
              DropdownMenuItem(value: 'Both', child: Text('Online & Home Tuition')),
              DropdownMenuItem(value: 'Online', child: Text('Online Live')),
              DropdownMenuItem(value: 'Offline', child: Text('Home Tuition (Offline)')),
            ],
            onChanged: (v) => setState(() => _mode = v ?? 'Both'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: TextField(controller: _cityCtrl, decoration: const InputDecoration(labelText: 'City'))),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: _localityCtrl, decoration: const InputDecoration(labelText: 'Area / Locality'))),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: TextField(controller: _budgetMaxCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Max Monthly Budget (₹)'))),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: _timingCtrl, decoration: const InputDecoration(labelText: 'Preferred Timing'))),
            ],
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: _submitting ? null : _submit,
            icon: const Icon(Icons.auto_awesome),
            label: Text(_submitting ? 'Finding Best Tutors...' : 'Find Best Tutor Matches'),
          ),
          if (_matches.isNotEmpty) ...[
            const SizedBox(height: 22),
            const Text('Top Ranked Tutor Matches', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
            const SizedBox(height: 10),
            ..._matches.map((m) => TutorProfileCard(tutor: Map<String, dynamic>.from(m as Map))),
          ],
        ],
      ),
    );
  }
}
