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
  String _selectedSubject = 'All';
  String _selectedMode = 'All';
  bool _isMapView = true;
  bool _loading = true;
  List<Map<String, dynamic>> _mapTutors = [];
  Map<String, dynamic>? _selectedTutor;

  static const List<String> _subjects = ['All', 'Mathematics', 'Physics', 'Chemistry', 'Science', 'English', 'Biology'];
  static const List<String> _modes = ['All', 'Offline', 'Online', 'Both'];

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
    'All Cities': LatLng(26.6500, 80.6000),
  };

  @override
  void initState() {
    super.initState();
    _loadNearbyTutors();
  }

  Future<void> _loadNearbyTutors() async {
    setState(() => _loading = true);
    final raw = await ApiService.searchTutors(
      city: _selectedCity == 'All Cities' ? null : _selectedCity,
      subject: _selectedSubject == 'All' ? null : _selectedSubject,
      mode: _selectedMode == 'All' ? null : _selectedMode,
    );
    final List<Map<String, dynamic>> items = [];

    for (int i = 0; i < raw.length; i++) {
      final t = Map<String, dynamic>.from(raw[i] as Map);
      final loc = (t['locality'] ?? '').toString();
      final city = (t['city'] ?? _selectedCity).toString();
      final base = _localityCoords[loc] ?? _cityCenters[city] ?? _cityCenters[_selectedCity] ?? const LatLng(26.4720, 80.3150);
      // Deterministic spread so pins never overlap and never expose exact address
      final offsetLat = ((i % 4) - 1.5) * 0.0028;
      final offsetLng = (((i + 1) % 4) - 1.5) * 0.0032;
      t['approxLatLng'] = LatLng(base.latitude + offsetLat, base.longitude + offsetLng);
      items.add(t);
    }

    if (mounted) {
      setState(() {
        _mapTutors = items;
        _selectedTutor = items.isNotEmpty ? items.first : null;
        _loading = false;
      });
      if (_isMapView) {
        final center = _cityCenters[_selectedCity] ?? const LatLng(26.4720, 80.3150);
        try {
          _mapController.move(center, _selectedCity == 'All Cities' ? 8.2 : 12.6);
        } catch (_) {}
      }
    }
  }

  String _feeLabel(Map<String, dynamic> t) {
    final fee = ((t['monthlyFee'] ?? 0) as num).toDouble();
    return fee > 0 ? '₹${fee.toStringAsFixed(0)}/mo' : 'Ask Fee';
  }

  String _shortFeePin(Map<String, dynamic> t) {
    final fee = ((t['monthlyFee'] ?? 0) as num).toDouble();
    return fee > 0 ? '₹${fee.toStringAsFixed(0)}' : 'Ask Fee';
  }

  @override
  Widget build(BuildContext context) {
    final center = _cityCenters[_selectedCity] ?? const LatLng(26.4720, 80.3150);

    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Find Teacher'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedCity,
                  dropdownColor: TutorSetuTheme.navyBlue,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                  iconEnabledColor: Colors.white,
                  items: const [
                    DropdownMenuItem(value: 'Kanpur', child: Text('Kanpur')),
                    DropdownMenuItem(value: 'Lucknow', child: Text('Lucknow')),
                    DropdownMenuItem(value: 'All Cities', child: Text('All Cities')),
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
            // Map | List Toggle + Privacy Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              color: TutorSetuTheme.navyBlue.withValues(alpha: 0.05),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment<bool>(value: true, icon: Icon(Icons.map_outlined, size: 17), label: Text('Map View')),
                            ButtonSegment<bool>(value: false, icon: Icon(Icons.view_list_rounded, size: 17), label: Text('List View')),
                          ],
                          selected: {_isMapView},
                          onSelectionChanged: (s) => setState(() => _isMapView = s.first),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${_mapTutors.length} Tutors',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Subject & Mode Filter Chips
                  SizedBox(
                    height: 34,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        ..._modes.map((m) {
                          final sel = _selectedMode == m;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(m == 'All' ? 'All Modes' : m, style: const TextStyle(fontSize: 11.5)),
                              selected: sel,
                              onSelected: (_) {
                                setState(() => _selectedMode = m);
                                _loadNearbyTutors();
                              },
                            ),
                          );
                        }),
                        const VerticalDivider(width: 12),
                        ..._subjects.map((sub) {
                          final sel = _selectedSubject == sub;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterChip(
                              label: Text(sub == 'All' ? 'All Subjects' : sub, style: const TextStyle(fontSize: 11.5)),
                              selected: sel,
                              onSelected: (_) {
                                setState(() => _selectedSubject = sub);
                                _loadNearbyTutors();
                              },
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Body: Map or List
            Expanded(
              child: _isMapView
                  ? Stack(
                      children: [
                        FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(initialCenter: center, initialZoom: 12.6),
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
                                  radius: isSelected ? 42 : 28,
                                  useRadiusInMeter: false,
                                  color: (isSelected ? TutorSetuTheme.saffronOrange : TutorSetuTheme.navyBlue).withValues(alpha: 0.14),
                                  borderColor: isSelected ? TutorSetuTheme.saffronOrange : TutorSetuTheme.navyBlue,
                                  borderStrokeWidth: 1.5,
                                );
                              }).toList(),
                            ),
                            MarkerLayer(
                              markers: _mapTutors.map((t) {
                                final pos = t['approxLatLng'] as LatLng;
                                final isSelected = _selectedTutor?['teacherId'] == t['teacherId'];
                                return Marker(
                                  point: pos,
                                  width: 82,
                                  height: 44,
                                  child: GestureDetector(
                                    onTap: () => setState(() => _selectedTutor = t),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: isSelected ? TutorSetuTheme.saffronOrange : TutorSetuTheme.navyBlue,
                                            borderRadius: BorderRadius.circular(12),
                                            boxShadow: TutorSetuTheme.softShadow,
                                          ),
                                          child: Text(
                                            _shortFeePin(t),
                                            style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                        Icon(
                                          Icons.location_on,
                                          color: isSelected ? TutorSetuTheme.saffronOrange : TutorSetuTheme.navyBlue,
                                          size: 20,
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
                        if (!_loading && _mapTutors.isEmpty)
                          Center(
                            child: Card(
                              margin: const EdgeInsets.all(24),
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.person_search, size: 42, color: TutorSetuTheme.navyBlue),
                                    const SizedBox(height: 8),
                                    const Text('No tutors matched your filters', style: TextStyle(fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 6),
                                    TextButton(
                                      onPressed: () {
                                        setState(() {
                                          _selectedCity = 'All Cities';
                                          _selectedMode = 'All';
                                          _selectedSubject = 'All';
                                        });
                                        _loadNearbyTutors();
                                      },
                                      child: const Text('Reset Filters'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        if (_selectedTutor != null)
                          Positioned(
                            left: 12,
                            right: 12,
                            bottom: 12,
                            child: _buildTutorCard(_selectedTutor!, isFloating: true),
                          ),
                      ],
                    )
                  : _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _mapTutors.isEmpty
                          ? const Center(child: Text('No verified tutors found for the selected filters.'))
                          : ListView.builder(
                              padding: const EdgeInsets.all(14),
                              itemCount: _mapTutors.length,
                              itemBuilder: (_, i) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _buildTutorCard(_mapTutors[i]),
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTutorCard(Map<String, dynamic> t, {bool isFloating = false}) {
    final tid = ((t['teacherId'] ?? t['id'] ?? 2) as num).toInt();
    final photo = (t['photoUrl'] ?? t['profilePhotoUrl'])?.toString();
    final exp = ((t['experienceYears'] ?? 0) as num).toStringAsFixed(0);
    final rating = (t['ratingAvg'] ?? 4.8).toString();
    final loc = (t['locality'] ?? t['city'] ?? _selectedCity).toString();
    final mode = (t['teachingMode'] ?? 'Both').toString();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TutorSetuTheme.navyBlue.withValues(alpha: 0.1)),
        boxShadow: isFloating
            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.14), blurRadius: 18, offset: const Offset(0, 6))]
            : TutorSetuTheme.softShadow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              TutorAvatar(name: (t['fullName'] ?? 'Tutor').toString(), photoUrl: photo, radius: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            (t['fullName'] ?? 'Tutor').toString(),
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
                      (t['subjectsCsv'] ?? 'All Subjects').toString(),
                      style: const TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '📍 Approx. $loc • $exp yrs exp • ★ $rating • $mode',
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                  const Text('Tuition Fee', style: TextStyle(fontSize: 10.5, color: TutorSetuTheme.textMuted)),
                  Text(
                    _feeLabel(t),
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: TutorSetuTheme.navyBlue),
                  ),
                ],
              ),
              const Spacer(),
              OutlinedButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TutorDetailScreen(teacherId: tid))),
                child: const Text('View Profile'),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                icon: const Icon(Icons.calendar_today_rounded, size: 15),
                label: const Text('Book Free Demo'),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TutorDetailScreen(teacherId: tid))),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
