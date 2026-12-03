import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../screens/tutor_detail_screen.dart';

class TutorProfileCard extends StatelessWidget {
  final Map<String, dynamic> tutor;
  final bool isSelectedForCompare;
  final ValueChanged<bool?>? onCompareChanged;
  final VoidCallback? onMatchTap;

  const TutorProfileCard({
    super.key,
    required this.tutor,
    this.isSelectedForCompare = false,
    this.onCompareChanged,
    this.onMatchTap,
  });

  @override
  Widget build(BuildContext context) {
    final tutorId = ((tutor['id'] ?? tutor['teacherId'] ?? 2) as num).toInt();
    final badges = (tutor['badges'] as List?)?.map((e) => e.toString()).toList() ?? ['Mobile', 'ID', 'Qualification', 'Background'];
    final matchScore = tutor['match'] ?? tutor['matchScore'] ?? 95;
    final name = (tutor['name'] ?? tutor['fullName'] ?? 'Tutor').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: TutorSetuTheme.softShadow,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TutorDetailScreen(teacherId: tutorId))),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TutorAvatar(name: name, photoUrl: tutor['profilePhotoUrl']?.toString(), radius: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            InkWell(
                              onTap: onMatchTap,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                decoration: BoxDecoration(color: TutorSetuTheme.orangeLight, borderRadius: BorderRadius.circular(20)),
                                child: Text('$matchScore% Match', style: const TextStyle(color: TutorSetuTheme.saffronOrange, fontWeight: FontWeight.w800, fontSize: 11.5)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${tutor['qualification'] ?? "Verified Educator"} • ${tutor['exp'] ?? tutor['experienceYears'] ?? 5} yrs exp',
                          style: const TextStyle(color: TutorSetuTheme.textMuted, fontSize: 12.5),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const VerifiedTrustBadge(label: 'Verified'),
                            const SizedBox(width: 8),
                            Text('★ ${tutor['rating'] ?? tutor['ratingAvg'] ?? 4.8}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: TutorSetuTheme.navyBlue)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Subjects: ${tutor['subjects'] ?? tutor['subjectsCsv'] ?? "Maths, Science"}',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: TutorSetuTheme.textDark),
              ),
              const SizedBox(height: 3),
              Text(
                'Mode: ${tutor['mode'] ?? tutor['teachingMode'] ?? "Online & Offline"}  •  ${tutor['locality'] ?? tutor['city'] ?? "Kanpur"}',
                style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: badges
                    .take(3)
                    .map((b) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: const Color(0xFFEAF7EE), borderRadius: BorderRadius.circular(8)),
                          child: Text('$b ✓', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: TutorSetuTheme.successGreen)),
                        ))
                    .toList(),
              ),
              const Divider(height: 18),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TutorDetailScreen(teacherId: tutorId))),
                    icon: const Icon(Icons.layers_outlined, size: 15),
                    label: Text(
                      'Batches & Fee • ${tutor['fee'] ?? "₹${tutor['monthlyFee'] ?? 2500}/mo"}',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: TutorSetuTheme.navyBlue,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onCompareChanged != null) ...[
                        Checkbox(
                          value: isSelectedForCompare,
                          activeColor: TutorSetuTheme.navyBlue,
                          visualDensity: VisualDensity.compact,
                          onChanged: onCompareChanged,
                        ),
                        const Text('Compare', style: TextStyle(fontSize: 12)),
                        const SizedBox(width: 6),
                      ],
                      ElevatedButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TutorDetailScreen(teacherId: tutorId))),
                        style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9)),
                        child: const Text('Free Demo', style: TextStyle(fontSize: 12.5)),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
