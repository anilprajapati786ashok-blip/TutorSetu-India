import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';
import 'tutor_detail_screen.dart';

class NearbyTutorsMapScreen extends StatefulWidget {
  const NearbyTutorsMapScreen({super.key});

  @override
  State<NearbyTutorsMapScreen> createState() => _NearbyTutorsMapScreenState();
}

class _NearbyTutorsMapScreenState extends State<NearbyTutorsMapScreen> {
  final MapController _mapController = MapController();
  String _selectedCity = 'Kanpur';
  bool _loading = true;
  List<Map<String, dynamic>> _mapTutors = [];
  Map<String, dynamic>? _selectedTutor;

  // Approximate locality coordinates (never exact home address)
  static const Map<String, LatLng> _localityCoords = {
    'Swaroop Nagar': LatLng(26.4807, 80.3121),
    'Kakadeo': LatLng(26.4765, 80.2924),
    'Kalyanpur': LatLng(26.5048, 80.2463),
    'Civil Lines': LatLng(26.4730, 80.3461),
    'Kidwai Nagar': LatLng(26.4335, 80.3315),
    'Gomti Nagar': LatLng(26.8500, 81.0000),
    'Aliganj': LatLng(26.8920, 80.9460),
    'Hazratganj': LatLng(26.8467, 80.9462),
  };

  static const Map<String, LatLng> _cityCenters = {
    'Kanpur': LatLng(26.4720, 80.3150),
    'Lucknow': LatLng(26.8600, 80.9550),
  };

  @override
  void initState() {
    super.initState();
    _loadNearbyTutors();
  }

  Future<void> _loadNearbyTutors() async {
    setState(() => _loading = true);
    final raw = await ApiService.searchTutors(city: _selectedCity, mode: 'Offline');
    final List<Map<String, dynamic>> items = [];

    if (raw.isNotEmpty) {
      for (int i = 0; i < raw.length; i++) {
        final t = Map<String, dynamic>.from(raw[i] as Map);
        final loc = (t['locality'] ?? '').toString();
        final base = _localityCoords[loc] ?? _cityCenters[_selectedCity] ?? const LatLng(26.4720, 80.3150);
        // Apply small deterministic jitter (~150m) so pins don't overlap and never reveal exact address
        final offsetLat = ((i % 3) - 1) * 0.0022;
        final offsetLng = (((i + 1) % 3) - 1) * 0.0025;
        t['approxLatLng'] = LatLng(base.latitude + offsetLat, base.longitude + offsetLng);
        items.add(t);
      }
    } else {
      // Rich fallback demo tutors for Kanpur & Lucknow localities
      final demoList = _selectedCity == 'Lucknow'
          ? [
              {
                'teacherId': 4,
                'fullName': 'Vikram Tiwari',
                'locality': 'Gomti Nagar',
                'city': 'Lucknow',
                'subjectsCsv': 'Physics, JEE Prep',
                'monthlyFee': 3200,
                'ratingAvg': 4.8,
                'experienceYears': 8,
                'approxLatLng': const LatLng(26.8515, 81.0020),
              },
              {
                'teacherId': 5,
                'fullName': 'Neha Srivastava',
                'locality': 'Aliganj',
                'city': 'Lucknow',
                'subjectsCsv': 'Mathematics, Class 9-12',
                'monthlyFee': 2600,
                'ratingAvg': 4.9,
                'experienceYears': 6,
                'approxLatLng': const LatLng(26.8935, 80.9480),
              },
            ]
          : [
              {
                'teacherId': 2,
                'fullName': 'Ananya Sharma',
                'locality': 'Swaroop Nagar',
                'city': 'Kanpur',
                'subjectsCsv': 'Mathematics, Physics',
                'monthlyFee': 2500,
                'ratingAvg': 4.9,
                'experienceYears': 6,
                'approxLatLng': const LatLng(26.4818, 80.3135),
              },
              {
                'teacherId': 3,
                'fullName': 'Rajesh Verma',
                'locality': 'Kakadeo',
                'city': 'Kanpur',
                'subjectsCsv': 'Physics, Chemistry (JEE/NEET)',
                'monthlyFee': 3000,
                'ratingAvg': 4.7,
                'experienceYears': 9,
                'approxLatLng': const LatLng(26.4778, 80.2940),
              },
              {
                'teacherId': 6,
                'fullName': 'Priya Mishra',
                'locality': 'Kalyanpur',
                'city': 'Kanpur',
                'subjectsCsv': 'Biology, Science (Class 8-12)',
                'monthlyFee': 2200,
                'ratingAvg': 4.8,
                'experienceYears': 5,
                'approxLatLng': const LatLng(26.5060, 80.2480),
              },
            ];
      items.addAll(demoList);
    }

    if (mounted) {
      setState(() {
        _mapTutors = items;
        _selectedTutor = items.isNotEmpty ? items.first : null;
        _loading = false;
      });
      final center = _cityCenters[_selectedCity] ?? const LatLng(26.4720, 80.3150);
      _mapController.move(center, 12.6);
    }
  }

  @override
  Widget build(BuildContext context) {
    final center = _cityCenters[_selectedCity] ?? const LatLng(26.4720, 80.3150);

    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Nearby Verified Tutors'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedCity,
                  dropdownColor: TutorSetuTheme.navyBlue,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  iconEnabledColor: Colors.white,
                  items: const [
                    DropdownMenuItem(value: 'Kanpur', child: Text('Kanpur')),
                    DropdownMenuItem(value: 'Lucknow', child: Text('Lucknow')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _selectedCity = val);
                      _loadNearbyTutors();
                    }
                  },
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            // Privacy Rule Banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: TutorSetuTheme.orangeLight,
              child: const Row(
                children: [
                  Icon(Icons.privacy_tip_outlined, size: 16, color: TutorSetuTheme.saffronOrange),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Privacy Protected: Only approximate locality zones (~1.2 km radius) are shown. Exact home addresses stay hidden.',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: TutorSetuTheme.textDark),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: center,
                      initialZoom: 12.6,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'in.tutorsetu.student',
                      ),
                      CircleLayer(
                        circles: _mapTutors.map((t) {
                          final pos = t['approxLatLng'] as LatLng;
                          final isSelected = _selectedTutor?['teacherId'] == t['teacherId'];
                          return CircleMarker(
                            point: pos,
                            radius: isSelected ? 48 : 36,
                            useRadiusInMeter: false,
                            color: (isSelected ? TutorSetuTheme.saffronOrange : TutorSetuTheme.navyBlue).withValues(alpha: 0.16),
                            borderColor: isSelected ? TutorSetuTheme.saffronOrange : TutorSetuTheme.navyBlue,
                            borderStrokeWidth: 2,
                          );
                        }).toList(),
                      ),
                      MarkerLayer(
                        markers: _mapTutors.map((t) {
                          final pos = t['approxLatLng'] as LatLng;
                          final isSelected = _selectedTutor?['teacherId'] == t['teacherId'];
                          return Marker(
                            point: pos,
                            width: 110,
                            height: 52,
                            child: GestureDetector(
                              onTap: () => setState(() => _selectedTutor = t),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isSelected ? TutorSetuTheme.saffronOrange : TutorSetuTheme.navyBlue,
                                      borderRadius: BorderRadius.circular(14),
                                      boxShadow: TutorSetuTheme.softShadow,
                                    ),
                                    child: Text(
                                      '₹${t['monthlyFee'] ?? 2500}',
                                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                  Icon(
                                    Icons.location_on,
                                    color: isSelected ? TutorSetuTheme.saffronOrange : TutorSetuTheme.navyBlue,
                                    size: 24,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                  if (_loading)
                    const Positioned(
                      top: 12,
                      left: 0,
                      right: 0,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  // Bottom Tutor Card Preview
                  if (_selectedTutor != null)
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 14,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 18, offset: const Offset(0, 6)),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                TutorAvatar(
                                  name: (_selectedTutor!['fullName'] ?? 'Tutor').toString(),
                                  photoUrl: _selectedTutor!['profilePhotoUrl']?.toString(),
                                  radius: 26,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              (_selectedTutor!['fullName'] ?? 'Tutor').toString(),
                                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          const VerifiedTrustBadge(label: 'Verified'),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${_selectedTutor!['subjectsCsv'] ?? 'All Subjects'}',
                                        style: const TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          const Icon(Icons.location_on_outlined, size: 14, color: TutorSetuTheme.saffronOrange),
                                          const SizedBox(width: 3),
                                          Text(
                                            'Approx. ${_selectedTutor!['locality'] ?? _selectedCity} • ★ ${_selectedTutor!['ratingAvg'] ?? 4.8}',
                                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Home Tuition Fee', style: TextStyle(fontSize: 11, color: TutorSetuTheme.textMuted)),
                                    Text(
                                      '₹${_selectedTutor!['monthlyFee'] ?? 2500}/mo',
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: TutorSetuTheme.navyBlue),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                ElevatedButton.icon(
                                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                                  label: const Text('Book Free Demo'),
                                  onPressed: () {
                                    final tid = (_selectedTutor!['teacherId'] ?? _selectedTutor!['id'] ?? 2) as int;
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(builder: (_) => TutorDetailScreen(teacherId: tid)),
                                    );
                                  },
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
          ],
        ),
      ),
    );
  }
}
