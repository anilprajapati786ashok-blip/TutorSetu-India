import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';

class AvailabilityAndDocsScreen extends StatefulWidget {
  const AvailabilityAndDocsScreen({super.key});

  @override
  State<AvailabilityAndDocsScreen> createState() => _AvailabilityAndDocsScreenState();
}

class _AvailabilityAndDocsScreenState extends State<AvailabilityAndDocsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  bool _loading = false;
  List<dynamic> _slots = [];

  final List<String> _daysOfWeek = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  String _selectedDay = 'Monday';
  final _slotTimeCtrl = TextEditingController(text: '05:00 PM - 06:30 PM');

  // Documents status
  final Map<String, String> _docStatus = {
    'Govt ID (Aadhaar / Passport / Voter ID)': 'Approved ✓',
    'Degree & Teaching Certificates': 'Approved ✓',
    'Police Clearance / Background Verification': 'Approved ✓',
    'Profile Photograph': 'Approved ✓',
  };

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _loadSlots();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSlots() async {
    setState(() => _loading = true);
    try {
      final data = await TeacherApiService.getAvailability();
      if (mounted) setState(() => _slots = data);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showAddSlotDialog() {
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: const Text('Add Availability Slot', style: TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.navyBlue, fontSize: 16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _selectedDay,
                decoration: const InputDecoration(labelText: 'Day of Week'),
                items: _daysOfWeek.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
                onChanged: (v) => setModalState(() => _selectedDay = v ?? 'Monday'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _slotTimeCtrl,
                decoration: const InputDecoration(labelText: 'Slot Timing (e.g. 05:00 PM - 06:30 PM)'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(ctx);
                await TeacherApiService.addAvailabilitySlot(_selectedDay, _slotTimeCtrl.text.trim());
                _loadSlots();
                if (mounted) {
                  messenger.showSnackBar(
                    SnackBar(content: Text('Availability slot added for $_selectedDay!')),
                  );
                }
              },
              child: const Text('Add Slot'),
            ),
          ],
        ),
      ),
    );
  }

  void _showUploadDocDialog(String docType) {
    String? pickedFileName;
    String? uploadedUrl;
    bool uploading = false;
    final isProfilePhoto = docType.toLowerCase().contains('photo');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('Upload: $docType', style: const TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTeacherTheme.navyBlue, fontSize: 15)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Pick a real image (.jpg, .png) or PDF (.pdf) up to 5 MB for 4-Level Trust Verification.',
                style: TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: uploading
                    ? null
                    : () async {
                        final picked = await FilePicker.platform.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: isProfilePhoto ? ['jpg', 'jpeg', 'png'] : ['jpg', 'jpeg', 'png', 'pdf'],
                          withData: true,
                        );
                        if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                        final f = picked.files.first;
                        setDlgState(() => uploading = true);
                        final res = await TeacherApiService.uploadFile(f.bytes!, f.name, isProfilePhoto ? 'profiles' : 'documents');
                        setDlgState(() {
                          uploading = false;
                          uploadedUrl = res['url']?.toString();
                          pickedFileName = f.name;
                        });
                      },
                icon: uploading
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.upload_file),
                label: Text(pickedFileName != null ? 'Uploaded: $pickedFileName' : 'Choose File from Device'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: uploadedUrl == null
                  ? null
                  : () async {
                      Navigator.pop(ctx);
                      if (isProfilePhoto) {
                        await TeacherApiService.updateProfilePhoto(uploadedUrl!);
                      }
                      await TeacherApiService.uploadDocument(docType, uploadedUrl!);
                      setState(() => _docStatus[docType] = 'Under Review ⏳');
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$docType uploaded for Admin review!')));
                      }
                    },
              child: const Text('Submit Document'),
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
        title: const Text('Availability & Verification'),
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: TutorSetuTeacherTheme.saffronOrange,
          tabs: const [
            Tab(text: 'Weekly Slots Grid'),
            Tab(text: '4-Level Verification Badges'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _buildSlotsGrid(),
          _buildDocsTab(),
        ],
      ),
      ),
    );
  }

  Widget _buildSlotsGrid() {
    return _loading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: TutorSetuTeacherTheme.navyBlue,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Weekly Teaching Schedule 🗓️', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                          ElevatedButton.icon(
                            onPressed: _showAddSlotDialog,
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Add Slot'),
                            style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTeacherTheme.saffronOrange),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Parents see these open slots when booking Free Demo & regular classes.',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ..._daysOfWeek.map((day) {
                final daySlots = _slots.where((s) => s['dayOfWeek'] == day).toList();
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(day, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: TutorSetuTeacherTheme.navyBlue)),
                        const SizedBox(height: 8),
                        if (daySlots.isEmpty)
                          const Text('No slots configured. Mark as off day or add time slot.', style: TextStyle(color: TutorSetuTeacherTheme.textMuted, fontSize: 12))
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: daySlots.map((s) {
                              final isBooked = s['isBooked'] == true;
                              return Chip(
                                label: Text(
                                  '${s['slotTime']} ${isBooked ? "(Booked)" : "(Open)"}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isBooked ? Colors.red.shade700 : TutorSetuTeacherTheme.navyBlue,
                                  ),
                                ),
                                backgroundColor: isBooked ? Colors.red.shade50 : TutorSetuTeacherTheme.orangeLight,
                              );
                            }).toList(),
                          ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
  }

  Widget _buildDocsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF7EE),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: TutorSetuTeacherTheme.successGreen.withValues(alpha: 0.3)),
          ),
          child: const Row(
            children: [
              Icon(Icons.verified_user, color: TutorSetuTeacherTheme.successGreen, size: 32),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Trust Badge Level: 4 of 4 Verified', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: TutorSetuTeacherTheme.navyBlue)),
                    SizedBox(height: 2),
                    Text('Verified teachers receive 3.8x more student lead inquiries.', style: TextStyle(fontSize: 12, color: TutorSetuTeacherTheme.textMuted)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ..._docStatus.entries.map((entry) {
          final isApproved = entry.value.contains('Approved');
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: Icon(
                isApproved ? Icons.check_circle : Icons.hourglass_top,
                color: isApproved ? TutorSetuTeacherTheme.successGreen : TutorSetuTeacherTheme.saffronOrange,
              ),
              title: Text(entry.key, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: Text('Status: ${entry.value}', style: TextStyle(color: isApproved ? TutorSetuTeacherTheme.successGreen : TutorSetuTeacherTheme.saffronOrange, fontWeight: FontWeight.w600, fontSize: 12)),
              trailing: OutlinedButton(
                onPressed: () => _showUploadDocDialog(entry.key),
                child: Text(isApproved ? 'Re-upload' : 'Upload'),
              ),
            ),
          );
        }),
      ],
    );
  }
}
