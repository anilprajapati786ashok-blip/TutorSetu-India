import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

void showCommentsBottomSheet(
  BuildContext context, {
  required String itemType,
  required int itemId,
  required String title,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => _CommentsSheetBody(itemType: itemType, itemId: itemId, title: title),
  );
}

class _CommentsSheetBody extends StatefulWidget {
  final String itemType;
  final int itemId;
  final String title;

  const _CommentsSheetBody({required this.itemType, required this.itemId, required this.title});

  @override
  State<_CommentsSheetBody> createState() => _CommentsSheetBodyState();
}

class _CommentsSheetBodyState extends State<_CommentsSheetBody> {
  final TextEditingController _ctrl = TextEditingController();
  List<dynamic> _comments = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await ApiService.getComments(widget.itemType, widget.itemId);
    if (mounted) {
      setState(() {
        _comments = list;
        _loading = false;
      });
    }
  }

  Future<void> _post() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    _ctrl.clear();
    final created = await ApiService.postComment(widget.itemType, widget.itemId, text);
    if (mounted) {
      setState(() => _comments.insert(0, created));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SizedBox(
        height: 380,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.comment_outlined, color: TutorSetuTheme.navyBlue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Comments: ${widget.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue),
                  ),
                ),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ],
            ),
            const Divider(),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _comments.isEmpty
                      ? const Center(child: Text('No comments yet. Be the first to share feedback!', style: TextStyle(color: TutorSetuTheme.textMuted)))
                      : ListView.builder(
                          itemCount: _comments.length,
                          itemBuilder: (_, i) {
                            final c = _comments[i];
                            return Material(
                              color: Colors.transparent,
                              child: ListTile(
                                dense: true,
                                leading: TutorAvatar(name: (c['userName'] ?? 'S').toString(), radius: 16),
                                title: Text((c['userName'] ?? 'Student').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                subtitle: Text((c['commentText'] ?? '').toString(), style: const TextStyle(fontSize: 13)),
                              ),
                            );
                          },
                        ),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    onSubmitted: (_) => _post(),
                    decoration: const InputDecoration(hintText: 'Write a comment or feedback...', isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(onPressed: _post, child: const Text('Post')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
