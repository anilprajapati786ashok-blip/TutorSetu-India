import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class DoubtChatScreen extends StatefulWidget {
  final int teacherId;
  final String teacherName;
  final int? connectionId;

  const DoubtChatScreen({
    super.key,
    required this.teacherId,
    required this.teacherName,
    this.connectionId,
  });

  @override
  State<DoubtChatScreen> createState() => _DoubtChatScreenState();
}

class _DoubtChatScreenState extends State<DoubtChatScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  final TextEditingController _doubtCtrl = TextEditingController();
  final TextEditingController _subjectCtrl = TextEditingController(text: 'Mathematics');
  final ScrollController _scrollCtrl = ScrollController();

  Timer? _pollTimer;
  List<dynamic> _messages = [];
  bool _isLoading = true;
  bool _isBlocked = false;
  String? _uploadedDoubtUrl;
  String? _uploadedDoubtName;
  bool _uploadingFile = false;

  @override
  void initState() {
    super.initState();
    _fetchChat();
    // Auto-polling every 5 seconds while chat screen is open
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && !_isBlocked) {
        _fetchChat(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _msgCtrl.dispose();
    _doubtCtrl.dispose();
    _subjectCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchChat({bool silent = false}) async {
    try {
      final res = await ApiService.getChat(widget.teacherId);
      if (!mounted) return;
      final newMessages = res['messages'] as List<dynamic>? ?? [];
      final shouldScroll = newMessages.length != _messages.length;
      setState(() {
        _isBlocked = res['isBlocked'] == true;
        _messages = newMessages;
        _isLoading = false;
      });
      if (shouldScroll) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollCtrl.hasClients) {
            _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
          }
        });
      }
    } catch (_) {
      if (!silent && mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;

    _msgCtrl.clear();
    try {
      final res = await ApiService.sendMessage(widget.teacherId, widget.connectionId, text);
      if (res['limitReached'] == true && mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Free Chat Limit Reached', style: TextStyle(color: TutorSetuTheme.navyBlue, fontWeight: FontWeight.w800)),
            content: Text((res['message'] ?? 'Upgrade to TutorSetu App Premium for unlimited chat with any teacher!').toString()),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ],
          ),
        );
        return;
      }
      await _fetchChat();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _pickAndUploadDoubtFile(StateSetter setModalState) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final file = picked.files.first;
    if (file.bytes == null) return;

    setModalState(() => _uploadingFile = true);
    final res = await ApiService.uploadFile(file.bytes!, file.name, 'doubts');
    setModalState(() {
      _uploadingFile = false;
      _uploadedDoubtUrl = res['url']?.toString();
      _uploadedDoubtName = file.name;
    });
  }

  void _showDoubtTicketModal() {
    _uploadedDoubtUrl = null;
    _uploadedDoubtName = null;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Submit Doubt Ticket', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _subjectCtrl,
                decoration: const InputDecoration(labelText: 'Subject'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _doubtCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Your Question / Problem Statement'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: _uploadingFile
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.upload_file),
                label: Text(
                  _uploadedDoubtName != null
                      ? 'Attached: $_uploadedDoubtName'
                      : 'Attach Question Photo or PDF (Max 5 MB)',
                ),
                onPressed: _uploadingFile ? null : () => _pickAndUploadDoubtFile(setModalState),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.send),
                  label: const Text('Send Doubt to Mentor'),
                  onPressed: () async {
                    if (_doubtCtrl.text.trim().isEmpty) return;
                    Navigator.pop(ctx);
                    await ApiService.submitDoubt(
                      widget.teacherId,
                      _subjectCtrl.text.trim(),
                      _doubtCtrl.text.trim(),
                      _uploadedDoubtUrl,
                    );
                    _doubtCtrl.clear();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          backgroundColor: TutorSetuTheme.successGreen,
                          content: Text('Doubt ticket submitted! Tutor will reply with text/voice/video.'),
                        ),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSafetyDialog() {
    final reasonCtrl = TextEditingController();
    String category = 'Harassment / Misconduct';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Safety: Report or Block User'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Reporting notifies TutorSetu Trust & Safety. Blocking immediately disables chat and hides contact info.',
                style: TextStyle(fontSize: 12.5, color: TutorSetuTheme.textMuted),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Safety Category', isDense: true),
                items: const [
                  DropdownMenuItem(value: 'Harassment / Misconduct', child: Text('Harassment / Misconduct')),
                  DropdownMenuItem(value: 'Off-Platform Solicitation', child: Text('Off-Platform Payment Solicitation')),
                  DropdownMenuItem(value: 'Inappropriate Content', child: Text('Inappropriate Content')),
                ],
                onChanged: (v) => setDlgState(() => category = v ?? category),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Describe the issue'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            OutlinedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await ApiService.reportUser(
                  widget.teacherId,
                  category,
                  reasonCtrl.text.trim().isEmpty ? 'Safety concern reported from chat' : reasonCtrl.text.trim(),
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Safety report submitted to TutorSetu Operations.')),
                  );
                }
              },
              child: const Text('Report Only'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () async {
                Navigator.pop(ctx);
                final reason = reasonCtrl.text.trim().isEmpty ? category : reasonCtrl.text.trim();
                await ApiService.blockUser(widget.teacherId, reason);
                await ApiService.reportUser(widget.teacherId, category, reason);
                if (mounted) {
                  setState(() => _isBlocked = true);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User blocked & reported.')));
                }
              },
              child: const Text('Block & Report'),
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
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.teacherName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const Text('Live Auto-Sync (5s) • Secure Channel', style: TextStyle(fontSize: 11, color: Colors.white70)),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.help_outline),
              tooltip: 'Submit Doubt Ticket',
              onPressed: _showDoubtTicketModal,
            ),
            IconButton(
              icon: const Icon(Icons.shield_outlined),
              tooltip: 'Report / Block User',
              onPressed: _showSafetyDialog,
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _isBlocked
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('You have blocked this contact. Chat is disabled.', textAlign: TextAlign.center, style: TextStyle(color: Colors.red)),
                    ),
                  )
                : Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        color: const Color(0xFFEFF6FF),
                        child: Row(
                          children: [
                            const Icon(Icons.verified_user, size: 15, color: TutorSetuTheme.navyBlue),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Safety Guidelines: Keep communication & payments inside TutorSetu. Exact home address stays hidden until confirmed.',
                                style: TextStyle(fontSize: 11.5, color: Colors.blue.shade900),
                              ),
                            ),
                            TextButton(
                              onPressed: _showSafetyDialog,
                              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: Size.zero),
                              child: const Text('Report/Block', style: TextStyle(fontSize: 11.5, color: Colors.red, fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: _messages.isEmpty
                            ? EmptyStateIllustration(
                                icon: Icons.chat_bubble_outline,
                                title: 'Say hello to ${widget.teacherName}!',
                                subtitle: 'Ask about demo timings, syllabus, or upload a doubt photo.',
                                actionLabel: 'Ask a Doubt with Photo',
                                onAction: _showDoubtTicketModal,
                              )
                            : ListView.builder(
                                controller: _scrollCtrl,
                                padding: const EdgeInsets.all(16),
                                itemCount: _messages.length,
                                itemBuilder: (context, i) {
                                  final m = _messages[i];
                                  final bool isMe = (m['senderId'] ?? 0) == 5;
                                  return Align(
                                    alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                                      decoration: BoxDecoration(
                                        color: isMe ? TutorSetuTheme.navyBlue : Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4)],
                                      ),
                                      child: Text(
                                        m['messageText'] ?? '',
                                        style: TextStyle(color: isMe ? Colors.white : Colors.black87, fontSize: 13.5),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: const BoxDecoration(color: Colors.white),
                        child: SafeArea(
                          child: Row(
                            children: [
                              IconButton(
                                icon: const Icon(Icons.photo_camera_outlined, color: TutorSetuTheme.saffronOrange),
                                tooltip: 'Ask Doubt with Photo/PDF',
                                onPressed: _showDoubtTicketModal,
                              ),
                              Expanded(
                                child: TextField(
                                  controller: _msgCtrl,
                                  onSubmitted: (_) => _sendMessage(),
                                  decoration: InputDecoration(
                                    hintText: 'Type a message to tutor...',
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(Icons.send, color: TutorSetuTheme.navyBlue),
                                onPressed: _sendMessage,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
