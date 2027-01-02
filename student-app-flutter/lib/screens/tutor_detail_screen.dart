import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/comments_sheet.dart';
import '../widgets/safe_youtube_player.dart';
import '../widgets/upi_payment_sheet.dart';
import 'doubt_chat_screen.dart';
import 'digital_classroom_screen.dart';
import 'mock_test_quiz_screen.dart';
import 'lecture_player_screen.dart';

class TutorDetailScreen extends StatefulWidget {
  final int teacherId;

  const TutorDetailScreen({super.key, required this.teacherId});

  @override
  State<TutorDetailScreen> createState() => _TutorDetailScreenState();
}

class _TutorDetailScreenState extends State<TutorDetailScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  bool _isLoading = true;
  bool _isStarred = false;
  Map<String, dynamic> _tutor = {};
  final Set<int> _enrolledBatchIds = {};

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 5, vsync: this);
    _fetchDetail();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchDetail() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        ApiService.getTutorDetail(widget.teacherId),
        ApiService.getMySubscriptions(),
      ]);
      final data = results[0] as Map<String, dynamic>;
      final subs = results[1] as List<dynamic>;
      final batchIds = <int>{};
      for (final s in subs) {
        if (s is Map && (s['itemType'] ?? '') == 'Batch' && s['itemId'] != null) {
          batchIds.add((s['itemId'] as num).toInt());
        }
      }
      if (mounted) {
        setState(() {
          _tutor = data;
          _isStarred = data['isStarred'] == true;
          _enrolledBatchIds
            ..clear()
            ..addAll(batchIds);
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _tutor = {};
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _toggleStar() async {
    setState(() => _isStarred = !_isStarred);
    final res = await ApiService.toggleStarredTeacher(widget.teacherId);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text((res['message'] ?? (_isStarred ? 'Added to Starred Teachers!' : 'Removed from Starred Teachers.')).toString())),
      );
    }
  }

  Future<void> _openAskPhotoDoubtSheet() async {
    final qCtrl = TextEditingController();
    String? photoUrl;
    String? photoName;
    bool uploading = false;
    bool submitting = false;
    final previousDoubts = await ApiService.getPhotoDoubts(teacherId: widget.teacherId);
    if (!mounted) return;

    await showModalBottomSheet(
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
                  const Text('Ask Doubt (With Photo)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: qCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Describe your question / doubt',
                      hintText: 'e.g. Unable to solve Q.4 from Quadratic Equations...',
                    ),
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
                            final res = await ApiService.uploadFile(f.bytes!, f.name, 'doubts');
                            setModalState(() {
                              photoUrl = res['url']?.toString();
                              photoName = f.name;
                              uploading = false;
                            });
                          },
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: Text(uploading ? 'Uploading Photo...' : (photoName ?? 'Attach Doubt Photo (Optional)')),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            if (qCtrl.text.trim().isEmpty) return;
                            setModalState(() => submitting = true);
                            final res = await ApiService.postPhotoDoubt(
                              teacherId: widget.teacherId,
                              questionText: qCtrl.text.trim(),
                              photoUrl: photoUrl,
                            );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text((res['message'] ?? 'Doubt submitted!').toString())),
                            );
                          },
                    child: Text(submitting ? 'Submitting...' : 'Submit Doubt to Teacher'),
                  ),
                  if (previousDoubts.isNotEmpty) ...[
                    const Divider(height: 22),
                    const Text('Your Previous Doubts', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: TutorSetuTheme.navyBlue)),
                    const SizedBox(height: 6),
                    ...previousDoubts.take(5).map((d) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: TutorSetuTheme.iceBackground, borderRadius: BorderRadius.circular(10)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text((d['questionText'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                              if ((d['teacherReply'] ?? '').toString().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text('Reply: ${d['teacherReply']}', style: const TextStyle(fontSize: 12, color: TutorSetuTheme.successGreen, fontWeight: FontWeight.w700)),
                                )
                              else
                                const Padding(
                                  padding: EdgeInsets.only(top: 4),
                                  child: Text('Status: Waiting for teacher reply', style: TextStyle(fontSize: 11.5, color: TutorSetuTheme.textMuted)),
                                ),
                            ],
                          ),
                        )),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _buyItem(String itemType, int itemId, String title, double price) async {
    if (price <= 0) {
      await ApiService.subscribeItem(
        itemType: itemType,
        itemId: itemId,
        teacherId: widget.teacherId,
        itemTitle: title,
        amountPaid: 0,
      );
      if (mounted) {
        if (itemType == 'Batch') {
          setState(() => _enrolledBatchIds.add(itemId));
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: TutorSetuTheme.successGreen, content: Text('Unlocked "$title" for Free!')),
        );
      }
      return;
    }
    await showUpiPaymentSheet(
      context,
      payeeType: 'Teacher',
      payeeTeacherId: widget.teacherId,
      itemType: itemType,
      itemId: itemId,
      itemTitle: title,
      amount: price,
    );
  }

  void _openDemoBookingModal() {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    String selectedMode = 'Online';
    String selectedSlot = '05:00 PM - 06:00 PM';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Book 1-on-1 Free Demo Class', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                  ],
                ),
                Text('Mentor: ${_tutor['fullName']} • ${_tutor['subjects']}', style: const TextStyle(color: TutorSetuTheme.textMuted, fontSize: 13)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Online Live'),
                      selected: selectedMode == 'Online',
                      onSelected: (_) => setModalState(() => selectedMode = 'Online'),
                    ),
                    const SizedBox(width: 10),
                    ChoiceChip(
                      label: const Text('Offline Home'),
                      selected: selectedMode == 'Offline',
                      onSelected: (_) => setModalState(() => selectedMode = 'Offline'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text('Date: ${selectedDate.day}/${selectedDate.month}/${selectedDate.year}'),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 30)),
                    );
                    if (picked != null) setModalState(() => selectedDate = picked);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedSlot,
                  decoration: const InputDecoration(labelText: 'Preferred Time Slot'),
                  items: const [
                    DropdownMenuItem(value: '04:00 PM - 05:00 PM', child: Text('04:00 PM - 05:00 PM')),
                    DropdownMenuItem(value: '05:00 PM - 06:00 PM', child: Text('05:00 PM - 06:00 PM')),
                    DropdownMenuItem(value: '06:30 PM - 07:30 PM', child: Text('06:30 PM - 07:30 PM')),
                  ],
                  onChanged: (v) => setModalState(() => selectedSlot = v ?? selectedSlot),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Confirm Free Demo Booking'),
                    onPressed: () async {
                      Navigator.pop(ctx);
                      try {
                        await ApiService.bookDemo(widget.teacherId, selectedDate, selectedMode, meetingLink: selectedSlot);
                      } catch (_) {}
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(backgroundColor: TutorSetuTheme.successGreen, content: Text('Free Demo booked successfully!')),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = (_tutor['fullName'] ?? 'Tutor').toString();
    return ResponsiveWebContainer(
      allowWideGrid: true,
      child: Scaffold(
        appBar: AppBar(
          title: Text(name),
          actions: [
            IconButton(
              icon: Icon(_isStarred ? Icons.star_rounded : Icons.star_border_rounded, color: TutorSetuTheme.saffronOrange),
              tooltip: 'Star Teacher',
              onPressed: _toggleStar,
            ),
            IconButton(
              icon: const Icon(Icons.chat_bubble_outline),
              tooltip: 'Chat with Teacher',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => DoubtChatScreen(teacherId: widget.teacherId, teacherName: name)),
              ),
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  // Header + Contact Details
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(gradient: TutorSetuTheme.heroGradient),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            TutorAvatar(name: name, photoUrl: _tutor['profilePhotoUrl']?.toString(), radius: 30),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(child: Text(name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis)),
                                      const SizedBox(width: 8),
                                      const VerifiedTrustBadge(label: '4-Badge Verified'),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text('${_tutor['qualification']} • ${_tutor['experienceYears']} yrs exp • ★ ${_tutor['ratingAvg']}', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                                  const SizedBox(height: 3),
                                  Text('Subjects: ${_tutor['subjects']}', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            children: [
                              const Icon(Icons.location_on_outlined, color: Colors.white70, size: 16),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Batch / Locality: ${_tutor['offlineBatchAddress'] ?? _tutor['locality'] ?? _tutor['city'] ?? 'Online / Verified'}',
                                  style: const TextStyle(color: Colors.white, fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _openDemoBookingModal,
                                icon: const Icon(Icons.play_circle_outline, size: 17),
                                label: const Text('Book Free Demo'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => DoubtChatScreen(teacherId: widget.teacherId, teacherName: name)),
                                ),
                                icon: const Icon(Icons.chat, size: 17, color: Colors.white),
                                label: const Text('Chat Now', style: TextStyle(color: Colors.white)),
                                style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.white54), padding: const EdgeInsets.symmetric(vertical: 13)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _openAskPhotoDoubtSheet,
                            icon: const Icon(Icons.add_a_photo_outlined, size: 16, color: Colors.white),
                            label: const Text('Ask Doubt (Photo)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.white54), padding: const EdgeInsets.symmetric(vertical: 10)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    color: TutorSetuTheme.navyDark,
                    child: TabBar(
                      controller: _tabCtrl,
                      isScrollable: true,
                      labelColor: Colors.white,
                      unselectedLabelColor: Colors.white70,
                      indicatorColor: TutorSetuTheme.saffronOrange,
                      tabs: const [
                        Tab(text: 'Batches & Playlists'),
                        Tab(text: 'Demo Classes'),
                        Tab(text: 'Notes & Syllabus'),
                        Tab(text: 'Test Series'),
                        Tab(text: 'Live Classes'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabCtrl,
                      children: [
                        _buildBatchesTab(),
                        _buildDemoClassesTab(),
                        _buildNotesTab(),
                        _buildTestSeriesTab(),
                        _buildLiveClassesTab(),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildBatchesTab() {
    final batches = _tutor['batches'] as List<dynamic>? ?? [];
    if (batches.isEmpty) {
      return const EmptyStateIllustration(
        icon: Icons.layers_outlined,
        title: 'No Active Batches Yet',
        subtitle: 'Book a 1-on-1 Free Demo with this tutor above.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: batches.length,
      itemBuilder: (ctx, i) {
        final b = Map<String, dynamic>.from(batches[i] as Map);
        final folders = (b['folders'] as List<dynamic>? ?? []);
        final fee = ((b['monthlyFee'] ?? 0) as num).toDouble();
        final bid = ((b['id'] ?? 1) as num).toInt();
        final isFreeBatch = fee <= 0 || b['isFree'] == true;
        final isEnrolled = isFreeBatch || _enrolledBatchIds.contains(bid);

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((b['title'] ?? 'Course Batch').toString(), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
                const SizedBox(height: 4),
                Text('${b['subject']} • ${b['classGrade']} • ${b['scheduleText'] ?? ''}', style: const TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted)),
                const SizedBox(height: 10),
                if (folders.isNotEmpty) ...[
                  const Text('Subject Folders & Playlists:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: TutorSetuTheme.navyBlue)),
                  const SizedBox(height: 6),
                  ...folders.map((f) {
                    final fMap = Map<String, dynamic>.from(f as Map);
                    final items = (fMap['items'] as List<dynamic>? ?? []);
                    return ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text((fMap['folderName'] ?? 'Folder').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      subtitle: Text((fMap['description'] ?? '').toString(), style: const TextStyle(fontSize: 11.5)),
                      children: items.map((it) {
                        final item = Map<String, dynamic>.from(it as Map);
                        final isVideo = (item['itemType'] ?? 'Video') == 'Video';
                        final isPreview = item['isFreePreview'] == true;
                        final isUnlocked = isEnrolled || isPreview;
                        final itemTitle = (item['title'] ?? '').toString();
                        final resourceUrl = ApiService.resolveMediaUrl((item['youtubeUrl'] ?? item['fileUrl'] ?? '').toString());

                        return Material(
                          color: Colors.transparent,
                          child: ListTile(
                            dense: true,
                            leading: TutorSetuThumbBox(
                              customThumb: item['thumbnailUrl']?.toString(),
                              videoUrl: isVideo ? (item['youtubeUrl'] ?? '').toString() : null,
                              width: 72,
                              height: 44,
                              fallbackIcon: isVideo ? Icons.play_circle_fill : Icons.picture_as_pdf,
                              showPlayOverlay: isVideo && isUnlocked,
                              badgeText: isVideo ? '${item['durationMinutes'] ?? 45}m' : 'PDF',
                            ),
                            title: Text(itemTitle, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              !isUnlocked
                                  ? 'Buy Batch to Unlock'
                                  : (isVideo ? '${item['durationMinutes'] ?? 45} mins' : 'PDF Resource'),
                              style: TextStyle(color: !isUnlocked ? TutorSetuTheme.saffronOrange : null, fontWeight: !isUnlocked ? FontWeight.w600 : null),
                            ),
                            trailing: isUnlocked
                                ? IconButton(
                                    icon: const Icon(Icons.download_for_offline_outlined, color: TutorSetuTheme.successGreen),
                                    tooltip: 'Save to In-App Downloads',
                                    onPressed: () async {
                                      await ApiService.saveInAppDownload(
                                        category: isVideo ? 'Videos' : 'Notes',
                                        title: itemTitle.isEmpty ? 'Item' : itemTitle,
                                        fileUrl: resourceUrl,
                                        teacherName: _tutor['fullName']?.toString(),
                                      );
                                      if (mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved to In-App Downloads!')));
                                      }
                                    },
                                  )
                                : const Icon(Icons.lock_outline, size: 18, color: TutorSetuTheme.textMuted),
                            onTap: !isUnlocked
                                ? () => _buyItem('Batch', bid, (b['title'] ?? 'Batch').toString(), fee)
                                : () {
                                    if (isVideo) {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => LecturePlayerScreen(
                                            title: itemTitle.isEmpty ? 'Playlist Video' : itemTitle,
                                            videoUrlOrId: (item['youtubeUrl'] ?? '').toString(),
                                            teacherName: (_tutor['fullName'] ?? 'Verified Tutor').toString(),
                                            teacherPhotoUrl: _tutor['photoUrl']?.toString(),
                                            teacherId: widget.teacherId,
                                            batchId: bid,
                                            notesPdfUrl: (item['notesPdfUrl'] ?? '').toString(),
                                            playlistItems: items.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
                                            initialIndex: items.indexOf(item),
                                          ),
                                        ),
                                      );
                                    } else if (resourceUrl.isNotEmpty) {
                                      showInAppPdfDialog(context, url: resourceUrl, title: itemTitle.isEmpty ? 'Batch Note' : itemTitle);
                                    }
                                  },
                          ),
                        );
                      }).toList(),
                    );
                  }),
                ],
                const Divider(),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      isFreeBatch ? 'FREE' : '₹$fee/mo',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: isFreeBatch ? TutorSetuTheme.successGreen : TutorSetuTheme.navyBlue),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => showCommentsBottomSheet(context, itemType: 'Batch', itemId: bid, title: (b['title'] ?? 'Batch').toString()),
                          icon: const Icon(Icons.comment_outlined, size: 15),
                          label: const Text('Comments'),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: _enrolledBatchIds.contains(bid)
                              ? null
                              : () => _buyItem('Batch', bid, (b['title'] ?? 'Batch').toString(), fee),
                          child: Text(_enrolledBatchIds.contains(bid) ? 'Enrolled ✓' : (isFreeBatch ? 'Enroll Free' : 'Buy Batch')),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDemoClassesTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const VerifiedTrustBadge(label: 'FREE TRIAL'),
                    const SizedBox(width: 8),
                    Expanded(child: Text('1-on-1 Live Demo with ${_tutor['fullName']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: TutorSetuTheme.navyBlue))),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Subjects: ${_tutor['subjects']} • Mode: ${_tutor['teachingMode']}'),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    ElevatedButton.icon(onPressed: _openDemoBookingModal, icon: const Icon(Icons.calendar_today, size: 15), label: const Text('Book Free Demo')),
                    OutlinedButton.icon(
                      onPressed: () => showCommentsBottomSheet(context, itemType: 'DemoClass', itemId: widget.teacherId, title: 'Demo Class Feedback'),
                      icon: const Icon(Icons.comment_outlined, size: 15),
                      label: const Text('Comments'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNotesTab() {
    final notes = _tutor['studyMaterials'] as List<dynamic>? ?? [];
    if (notes.isEmpty) {
      return const EmptyStateIllustration(icon: Icons.menu_book_outlined, title: 'No Notes Uploaded Yet', subtitle: 'Check the Learning Hub for all platform notes & PYQs.');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: notes.length,
      itemBuilder: (_, i) {
        final n = Map<String, dynamic>.from(notes[i] as Map);
        final nid = ((n['id'] ?? 1) as num).toInt();
        final price = ((n['price'] ?? 0) as num).toDouble();
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(color: TutorSetuTheme.orangeLight, borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.picture_as_pdf_rounded, color: TutorSetuTheme.saffronOrange, size: 28),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text((n['title'] ?? 'Notes').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: TutorSetuTheme.navyBlue)),
                          Text('${n['subject'] ?? ''} • ${n['classGrade'] ?? ''} • ${price == 0 ? 'FREE' : '₹$price'}', style: const TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton(
                      onPressed: () => _buyItem('StudyMaterial', nid, (n['title'] ?? 'Notes').toString(), price),
                      child: Text(price == 0 ? 'Unlock Free' : 'Buy ₹$price'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await ApiService.saveInAppDownload(
                          category: 'Notes',
                          title: (n['title'] ?? 'Notes').toString(),
                          fileUrl: (n['fileUrl'] ?? 'https://tutorsetu.in').toString(),
                          teacherName: _tutor['fullName']?.toString(),
                        );
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved to In-App Downloads!')));
                      },
                      icon: const Icon(Icons.download_for_offline_outlined, size: 15),
                      label: const Text('Save In-App'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => showCommentsBottomSheet(context, itemType: 'Notes', itemId: nid, title: (n['title'] ?? 'Notes').toString()),
                      icon: const Icon(Icons.comment_outlined, size: 15),
                      label: const Text('Comment'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTestSeriesTab() {
    final tests = _tutor['mockTests'] as List<dynamic>? ?? [];
    if (tests.isEmpty) {
      return const EmptyStateIllustration(icon: Icons.quiz_outlined, title: 'No Test Series Yet', subtitle: 'Visit Learning Hub -> Mock Tests for all platform tests.');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: tests.length,
      itemBuilder: (_, i) {
        final t = Map<String, dynamic>.from(tests[i] as Map);
        final tid = ((t['id'] ?? 1) as num).toInt();
        final price = ((t['price'] ?? 0) as num).toDouble();
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((t['title'] ?? 'Mock Test').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: TutorSetuTheme.navyBlue)),
                const SizedBox(height: 4),
                Text('${t['subject']} • ${t['durationMinutes'] ?? 30} mins • ${t['totalMarks'] ?? 50} Marks • ${price == 0 ? 'FREE' : '₹$price'}', style: const TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MockTestQuizScreen(
                            testId: tid,
                            title: (t['title'] ?? 'Mock Test').toString(),
                            durationMinutes: ((t['durationMinutes'] ?? 30) as num).toInt(),
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.timer_outlined, size: 15),
                      label: const Text('Take Digital Test'),
                    ),
                    if ((t['testPdfUrl'] ?? '').toString().isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => launchUrl(
                          Uri.parse(t['testPdfUrl'].toString()),
                          mode: LaunchMode.externalApplication,
                        ),
                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
                        label: const Text('Download / View Test PDF'),
                      ),
                    if (price > 0)
                      OutlinedButton(
                        onPressed: () => _buyItem('MockTest', tid, (t['title'] ?? 'Test Series').toString(), price),
                        child: Text('Buy ₹$price'),
                      ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await ApiService.saveInAppDownload(
                          category: 'TestSeries',
                          title: (t['title'] ?? 'Test Series').toString(),
                          fileUrl: 'https://tutorsetu.in/tests/$tid',
                          teacherName: _tutor['fullName']?.toString(),
                        );
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Test Series saved to In-App Downloads!')));
                      },
                      icon: const Icon(Icons.download_for_offline_outlined, size: 15),
                      label: const Text('Save In-App'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => showCommentsBottomSheet(context, itemType: 'TestSeries', itemId: tid, title: (t['title'] ?? 'Test').toString()),
                      icon: const Icon(Icons.comment_outlined, size: 15),
                      label: const Text('Comment'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLiveClassesTab() {
    final sessions = _tutor['liveSessions'] as List<dynamic>? ?? [];
    if (sessions.isEmpty) {
      return const EmptyStateIllustration(icon: Icons.live_tv_outlined, title: 'No Live Classes Scheduled', subtitle: 'Check the Live Batches tab for all ongoing live streams.');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: sessions.length,
      itemBuilder: (_, i) {
        final s = Map<String, dynamic>.from(sessions[i] as Map);
        final sid = ((s['id'] ?? 1) as num).toInt();
        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ((s['youtubeUnlistedUrl'] ?? '').toString().trim().isNotEmpty)
                  SafeYoutubePlayerBox(
                    videoUrlOrId: s['youtubeUnlistedUrl'].toString(),
                    title: (s['sessionTitle'] ?? 'Live Class').toString(),
                  ),
                const SizedBox(height: 10),
                Text((s['sessionTitle'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: TutorSetuTheme.navyBlue)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DigitalClassroomScreen(
                              sessionId: sid,
                              batchId: ((s['batchId'] ?? 1) as num).toInt(),
                              teacherId: widget.teacherId,
                              classTitle: (s['sessionTitle'] ?? 'Live Class').toString(),
                              subject: (_tutor['subjects'] ?? 'Live Class').toString(),
                              meetingPlatform: (s['meetingPlatform'] ?? 'InAppClassroom').toString(),
                              zoomMeetingUrl: (s['zoomMeetingUrl'] ?? '').toString(),
                              zoomPasscode: (s['zoomPasscode'] ?? '').toString(),
                              youtubeUrl: (s['youtubeUnlistedUrl'] ?? '').toString(),
                              notesPdfUrl: (s['notesPdfUrl'] ?? '').toString(),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.cast_for_education, size: 16),
                      label: const Text('Enter Digital Classroom'),
                    ),
                    OutlinedButton(
                      onPressed: () => _buyItem('Batch', sid, (s['sessionTitle'] ?? 'Live Class').toString(), 499),
                      child: const Text('Buy Subscription'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => showCommentsBottomSheet(context, itemType: 'LiveClass', itemId: sid, title: (s['sessionTitle'] ?? 'Live Class').toString()),
                      icon: const Icon(Icons.comment_outlined, size: 15),
                      label: const Text('Comment'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
