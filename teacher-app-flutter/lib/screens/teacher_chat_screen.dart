import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/api_service.dart';

class TeacherChatScreen extends StatefulWidget {
  final int studentId;
  final String studentName;
  final int? connectionId;

  const TeacherChatScreen({
    super.key,
    required this.studentId,
    required this.studentName,
    this.connectionId,
  });

  @override
  State<TeacherChatScreen> createState() => _TeacherChatScreenState();
}

class _TeacherChatScreenState extends State<TeacherChatScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  Timer? _pollTimer;
  List<dynamic> _messages = [];
  bool _loading = true;
  bool _isBlocked = false;

  @override
  void initState() {
    super.initState();
    _fetchChat();
    // Auto-poll every 5 seconds while chat screen is open
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && !_isBlocked) _fetchChat(silent: true);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchChat({bool silent = false}) async {
    final list = await TeacherApiService.getChat(widget.studentId);
    if (!mounted) return;
    final shouldScroll = list.length != _messages.length;
    setState(() {
      _messages = list;
      _loading = false;
    });
    if (shouldScroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
      });
    }
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    _msgCtrl.clear();
    await TeacherApiService.sendMessage(widget.studentId, widget.connectionId, text);
    await _fetchChat();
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
            children: [
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Reason Category', isDense: true),
                items: const [
                  DropdownMenuItem(value: 'Harassment / Misconduct', child: Text('Harassment / Misconduct')),
                  DropdownMenuItem(value: 'Off-Platform Solicitation', child: Text('Off-Platform Fee Request')),
                  DropdownMenuItem(value: 'Spam / Fake Lead', child: Text('Spam / Fake Lead')),
                ],
                onChanged: (v) => setDlgState(() => category = v ?? category),
              ),
              const SizedBox(height: 10),
              TextField(controller: reasonCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Details')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            OutlinedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await TeacherApiService.reportUser(widget.studentId, category, reasonCtrl.text.trim().isEmpty ? category : reasonCtrl.text.trim());
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report submitted to Trust & Safety.')));
              },
              child: const Text('Report Only'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () async {
                Navigator.pop(ctx);
                final reason = reasonCtrl.text.trim().isEmpty ? category : reasonCtrl.text.trim();
                await TeacherApiService.blockUser(widget.studentId, reason);
                await TeacherApiService.reportUser(widget.studentId, category, reason);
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
              Text(widget.studentName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const Text('Live Auto-Sync (5s) • Parent-Teacher Chat', style: TextStyle(fontSize: 11, color: Colors.white70)),
            ],
          ),
          actions: [
            IconButton(icon: const Icon(Icons.shield_outlined), onPressed: _showSafetyDialog, tooltip: 'Report / Block'),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _isBlocked
                ? const Center(child: Text('Contact blocked. Messaging is disabled.', style: TextStyle(color: Colors.red)))
                : Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        color: const Color(0xFFEFF6FF),
                        child: Row(
                          children: [
                            const Icon(Icons.verified_user, size: 15, color: TutorSetuTeacherTheme.navyBlue),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Safety Guidelines: All tuition fees & schedules are protected when kept inside TutorSetu.',
                                style: TextStyle(fontSize: 11.5, color: TutorSetuTeacherTheme.navyBlue),
                              ),
                            ),
                            TextButton(
                              onPressed: _showSafetyDialog,
                              child: const Text('Report/Block', style: TextStyle(color: Colors.red, fontSize: 11.5, fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: _messages.isEmpty
                            ? const Center(child: Text('No messages yet. Start coordinating class timings!'))
                            : ListView.builder(
                                controller: _scrollCtrl,
                                padding: const EdgeInsets.all(16),
                                itemCount: _messages.length,
                                itemBuilder: (context, i) {
                                  final m = _messages[i];
                                  final isMe = (m['senderId'] ?? 0) == 2;
                                  return Align(
                                    alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: isMe ? TutorSetuTeacherTheme.navyBlue : Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                        boxShadow: TutorSetuTeacherTheme.softShadow,
                                      ),
                                      child: Text(m['messageText'] ?? '', style: TextStyle(color: isMe ? Colors.white : Colors.black87)),
                                    ),
                                  );
                                },
                              ),
                      ),
                      Container(
                        color: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: SafeArea(
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _msgCtrl,
                                  onSubmitted: (_) => _send(),
                                  decoration: InputDecoration(
                                    hintText: 'Message parent / student...',
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(icon: const Icon(Icons.send, color: TutorSetuTeacherTheme.navyBlue), onPressed: _send),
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
