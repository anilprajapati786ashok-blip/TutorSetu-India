import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/web_iframe_stub.dart' if (dart.library.html) '../widgets/web_iframe_web.dart';

class MockTestQuizScreen extends StatefulWidget {
  final int testId;
  final String title;
  final int durationMinutes;

  const MockTestQuizScreen({
    super.key,
    required this.testId,
    required this.title,
    required this.durationMinutes,
  });

  @override
  State<MockTestQuizScreen> createState() => _MockTestQuizScreenState();
}

class _MockTestQuizScreenState extends State<MockTestQuizScreen> {
  bool _isLoading = true;
  List<dynamic> _questions = [];
  int _currentIndex = 0;
  final Map<String, String> _selectedAnswers = {};
  final Set<String> _markedForReview = {};
  final Set<String> _visited = {};
  Timer? _timer;
  int _secondsRemaining = 1800;
  bool _isSubmitted = false;
  Map<String, dynamic>? _result;
  String _testPdfUrl = '';
  int _omrQuestionCount = 20;
  final Map<int, String> _omrAnswers = {};
  bool _omrSubmitted = false;

  String get _timeTakenFormatted {
    final totalSecs = (widget.durationMinutes > 0 ? widget.durationMinutes : 30) * 60;
    final used = (totalSecs - _secondsRemaining).clamp(0, totalSecs);
    final m = (used ~/ 60).toString().padLeft(2, '0');
    final s = (used % 60).toString().padLeft(2, '0');
    return '${m}m ${s}s';
  }

  @override
  void initState() {
    super.initState();
    _secondsRemaining = (widget.durationMinutes > 0 ? widget.durationMinutes : 30) * 60;
    _fetchQuestions();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        if (mounted) setState(() => _secondsRemaining--);
      } else {
        _timer?.cancel();
        if (!_isSubmitted && _questions.isNotEmpty) _submitQuiz();
      }
    });
  }

  String _qIdOf(dynamic q, int index) => (q['Id'] ?? q['id'] ?? '${index + 1}').toString();

  Future<void> _fetchQuestions() async {
    try {
      final data = await ApiService.getMockTestDetail(widget.testId);
      final qList = data['questions'] as List<dynamic>? ?? [];
      final testMap = (data['test'] as Map?) ?? {};
      final pdfUrl = (testMap['testPdfUrl'] ?? testMap['TestPdfUrl'] ?? '').toString();
      if (mounted) {
        setState(() {
          _questions = qList;
          _testPdfUrl = pdfUrl;
          if (qList.isNotEmpty) {
            _visited.add(_qIdOf(qList.first, 0));
          }
          _isLoading = false;
        });
        if (qList.isNotEmpty || pdfUrl.isNotEmpty) {
          _startTimer();
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitQuiz() async {
    _timer?.cancel();
    setState(() => _isLoading = true);
    try {
      final res = await ApiService.submitMockTest(widget.testId, _selectedAnswers);
      if (mounted) {
        setState(() {
          _result = res;
          _isSubmitted = true;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Submission error: $e')));
      }
    }
  }

  void _confirmSubmit() {
    final answeredCount = _selectedAnswers.length;
    final reviewCount = _markedForReview.length;
    final unattempted = _questions.length - answeredCount;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Submit Mock Test?', style: TextStyle(fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
        content: Text(
          'Answered: $answeredCount\nMarked for Review: $reviewCount\nNot Answered: $unattempted\n\nAre you sure you want to submit?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Continue Test')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTheme.successGreen, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              _submitQuiz();
            },
            child: const Text('Submit Now'),
          ),
        ],
      ),
    );
  }

  void _goToQuestion(int index) {
    if (index < 0 || index >= _questions.length) return;
    setState(() {
      _currentIndex = index;
      _visited.add(_qIdOf(_questions[index], index));
    });
  }

  Color _paletteColor(int index) {
    final qId = _qIdOf(_questions[index], index);
    if (_markedForReview.contains(qId)) return const Color(0xFF7C3AED);
    if (_selectedAnswers.containsKey(qId)) return TutorSetuTheme.successGreen;
    if (_visited.contains(qId)) return TutorSetuTheme.saffronOrange;
    return Colors.grey.shade400;
  }

  void _openPaletteSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Question Palette', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _legendChip('Answered', TutorSetuTheme.successGreen),
                    _legendChip('Marked for Review', const Color(0xFF7C3AED)),
                    _legendChip('Not Answered', TutorSetuTheme.saffronOrange),
                    _legendChip('Not Visited', Colors.grey.shade400),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(_questions.length, (i) {
                    final bg = _paletteColor(i);
                    final isCurr = i == _currentIndex;
                    return InkWell(
                      onTap: () {
                        Navigator.pop(ctx);
                        _goToQuestion(i);
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(10),
                          border: isCurr ? Border.all(color: TutorSetuTheme.navyBlue, width: 2.5) : null,
                        ),
                        child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _legendChip(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
      ],
    );
  }

  String _formatTime(int sec) {
    final m = sec ~/ 60;
    final s = sec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_isSubmitted && _result != null) {
      final score = _result!['scoreObtained'] ?? 0;
      final total = _result!['totalMarks'] ?? _questions.length;
      final correct = ((_result!['correctAnswers'] ?? 0) as num).toInt();
      final wrong = ((_result!['wrongAnswers'] ?? 0) as num).toInt();
      final skipped = (_questions.length - correct - wrong).clamp(0, _questions.length);
      final attempted = correct + wrong;
      final accuracy = attempted > 0 ? ((correct / attempted) * 100).toStringAsFixed(1) : '0.0';
      final pct = _result!['percentage'] ?? 0;

      return Scaffold(
        appBar: AppBar(title: const Text('Test Scorecard & Solutions')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: TutorSetuTheme.navyBlue,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(Icons.emoji_events, size: 48, color: TutorSetuTheme.saffronOrange),
                    const SizedBox(height: 10),
                    Text(widget.title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text('Score: $score / $total ($pct%)', style: const TextStyle(color: TutorSetuTheme.saffronOrange, fontSize: 20, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Text('Accuracy: $accuracy% • Time: $_timeTakenFormatted • +${(score as num) * 5} Streak Pts', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _statCol(Icons.check_circle, '$correct', 'Correct', TutorSetuTheme.successGreen),
                    _statCol(Icons.cancel, '$wrong', 'Wrong', Colors.red),
                    _statCol(Icons.remove_circle_outline, '$skipped', 'Skipped', Colors.orange),
                    _statCol(Icons.track_changes, '$accuracy%', 'Accuracy', TutorSetuTheme.navyBlue),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Question-wise Answer Review', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
            const SizedBox(height: 8),
            ...List.generate(_questions.length, (i) {
              final q = _questions[i];
              final qId = _qIdOf(q, i);
              final chosen = _selectedAnswers[qId];
              final correctOpt = (q['correctOption'] ?? q['CorrectOption'] ?? '').toString().toUpperCase();
              final isRight = chosen != null && chosen == correctOpt;
              final explanation = (q['explanation'] ?? q['Explanation'] ?? '').toString();
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor: chosen == null
                                ? Colors.orange
                                : (isRight ? TutorSetuTheme.successGreen : Colors.red),
                            child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            chosen == null ? 'Skipped' : (isRight ? 'Correct' : 'Wrong'),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: chosen == null ? Colors.orange : (isRight ? TutorSetuTheme.successGreen : Colors.red),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text((q['questionText'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      const SizedBox(height: 6),
                      Text('Your Answer: ${chosen ?? 'Not Attempted'}   •   Correct Answer: $correctOpt', style: const TextStyle(fontSize: 12.5, color: TutorSetuTheme.navyBlue, fontWeight: FontWeight.w600)),
                      if (explanation.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('Explanation: $explanation', style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted)),
                      ],
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              icon: const Icon(Icons.arrow_back),
              label: const Text('Back to Learning Hub'),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      );
    }

    if (_questions.isEmpty) {
      final resolvedPdf = ApiService.resolveMediaUrl(_testPdfUrl);
      if (resolvedPdf.isNotEmpty) {
        return Scaffold(
          appBar: AppBar(
            title: Text(widget.title, overflow: TextOverflow.ellipsis),
            actions: [
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(10)),
                child: Row(
                  children: [
                    const Icon(Icons.timer_outlined, size: 16, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(_formatTime(_secondsRemaining), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.picture_as_pdf, color: TutorSetuTheme.saffronOrange, size: 28),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${widget.title} — Test Paper PDF',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Solve this Question Paper PDF within the countdown timer above. You can view it inline or download it.',
                          style: TextStyle(fontSize: 13, color: TutorSetuTheme.textMuted),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () => launchUrl(Uri.parse(resolvedPdf), mode: LaunchMode.externalApplication),
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text('View / Download Test Paper PDF'),
                        ),
                      ],
                    ),
                  ),
                ),
                if (kIsWeb) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      height: 440,
                      child: WebPdfCanvasBox(pdfUrl: resolvedPdf),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.grid_on_rounded, color: TutorSetuTheme.navyBlue, size: 22),
                                SizedBox(width: 8),
                                Text('Digital OMR Bubble Sheet', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: TutorSetuTheme.navyBlue)),
                              ],
                            ),
                            DropdownButton<int>(
                              value: _omrQuestionCount,
                              underline: const SizedBox.shrink(),
                              items: const [10, 20, 30, 50, 100]
                                  .map((c) => DropdownMenuItem(value: c, child: Text('$c Qs', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))))
                                  .toList(),
                              onChanged: _omrSubmitted
                                  ? null
                                  : (v) {
                                      if (v != null) setState(() => _omrQuestionCount = v);
                                    },
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Answered: ${_omrAnswers.length} / $_omrQuestionCount • Time Taken: $_timeTakenFormatted',
                          style: const TextStyle(fontSize: 12, color: TutorSetuTheme.textMuted, fontWeight: FontWeight.w600),
                        ),
                        const Divider(height: 20),
                        ...List.generate(_omrQuestionCount, (idx) {
                          final qNum = idx + 1;
                          final picked = _omrAnswers[qNum];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 42,
                                  child: Text('Q$qNum.', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: TutorSetuTheme.navyBlue)),
                                ),
                                ...['A', 'B', 'C', 'D'].map((opt) {
                                  final sel = picked == opt;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(20),
                                      onTap: _omrSubmitted
                                          ? null
                                          : () => setState(() {
                                                if (sel) {
                                                  _omrAnswers.remove(qNum);
                                                } else {
                                                  _omrAnswers[qNum] = opt;
                                                }
                                              }),
                                      child: Container(
                                        width: 34,
                                        height: 34,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: sel ? TutorSetuTheme.saffronOrange : Colors.transparent,
                                          border: Border.all(
                                            color: sel ? TutorSetuTheme.saffronOrange : TutorSetuTheme.navyBlue.withValues(alpha: 0.4),
                                            width: 1.6,
                                          ),
                                        ),
                                        child: Text(
                                          opt,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12.5,
                                            color: sel ? Colors.white : TutorSetuTheme.navyBlue,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                                const Spacer(),
                                if (picked != null)
                                  Text(picked, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: TutorSetuTheme.successGreen)),
                              ],
                            ),
                          );
                        }),
                        const SizedBox(height: 16),
                        if (_omrSubmitted)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: TutorSetuTheme.successGreen.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: TutorSetuTheme.successGreen),
                            ),
                            child: Text(
                              'OMR Submitted! Marked ${_omrAnswers.length} of $_omrQuestionCount questions in $_timeTakenFormatted.',
                              style: const TextStyle(color: TutorSetuTheme.successGreen, fontWeight: FontWeight.w700),
                            ),
                          )
                        else
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                _timer?.cancel();
                                final payload = _omrAnswers.map((k, v) => MapEntry('OMR_$k', v));
                                try {
                                  await ApiService.submitMockTest(widget.testId, payload);
                                } catch (_) {}
                                if (mounted) {
                                  setState(() => _omrSubmitted = true);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: TutorSetuTheme.successGreen,
                                      content: Text('OMR Sheet submitted (${_omrAnswers.length}/$_omrQuestionCount answered)!'),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.check_circle_outline),
                              label: const Text('Submit Digital OMR Sheet'),
                            ),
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
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('No questions available for this test yet.'),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Back')),
            ],
          ),
        ),
      );
    }

    final q = _questions[_currentIndex];
    final qId = _qIdOf(q, _currentIndex);
    final currentChoice = _selectedAnswers[qId];
    final isMarked = _markedForReview.contains(qId);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1565C0),
        foregroundColor: Colors.white,
        titleSpacing: 6,
        title: Text(widget.title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(color: const Color(0xFF0D47A1), borderRadius: BorderRadius.circular(14)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.timer_outlined, size: 14, color: Colors.white),
                const SizedBox(width: 4),
                Text(_formatTime(_secondsRemaining), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.grid_view_rounded),
            tooltip: 'Question Palette',
            onPressed: _openPaletteSheet,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(
              style: TextButton.styleFrom(
                backgroundColor: TutorSetuTheme.successGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: _confirmSubmit,
              child: const Text('Submit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 6)]),
          child: Row(
            children: [
              TextButton(
                onPressed: currentChoice == null
                    ? null
                    : () => setState(() => _selectedAnswers.remove(qId)),
                child: const Text('Clear', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.red)),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isMarked ? Colors.white : const Color(0xFF7C3AED),
                    backgroundColor: isMarked ? const Color(0xFF7C3AED) : null,
                    side: const BorderSide(color: Color(0xFF7C3AED), width: 1.4),
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    setState(() {
                      if (isMarked) {
                        _markedForReview.remove(qId);
                      } else {
                        _markedForReview.add(qId);
                      }
                    });
                    if (_currentIndex < _questions.length - 1) {
                      _goToQuestion(_currentIndex + 1);
                    }
                  },
                  child: const Text('Mark for Review & Next', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _currentIndex < _questions.length - 1 ? const Color(0xFF1565C0) : TutorSetuTheme.successGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () {
                  if (_currentIndex < _questions.length - 1) {
                    _goToQuestion(_currentIndex + 1);
                  } else {
                    _confirmSubmit();
                  }
                },
                child: Text(_currentIndex < _questions.length - 1 ? 'Save & Next' : 'Finish', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          // Horizontal Question Palette Strip
          Container(
            height: 46,
            color: const Color(0xFFF4F7FC),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _questions.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final bg = _paletteColor(i);
                final isCurr = i == _currentIndex;
                return InkWell(
                  onTap: () => _goToQuestion(i),
                  child: Container(
                    width: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(8),
                      border: isCurr ? Border.all(color: TutorSetuTheme.navyBlue, width: 2.2) : null,
                    ),
                    child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 3))],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Question ${_currentIndex + 1} of ${_questions.length}',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: Color(0xFF1565C0)),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: TutorSetuTheme.successGreen.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '+${q['marks'] ?? 1} / -0',
                              style: const TextStyle(color: TutorSetuTheme.successGreen, fontSize: 11.5, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            tooltip: 'Bookmark / Mark for Review',
                            icon: Icon(
                              isMarked ? Icons.bookmark : Icons.bookmark_border,
                              color: isMarked ? const Color(0xFF7C3AED) : Colors.grey,
                            ),
                            onPressed: () {
                              setState(() {
                                if (isMarked) {
                                  _markedForReview.remove(qId);
                                } else {
                                  _markedForReview.add(qId);
                                }
                              });
                            },
                          ),
                        ],
                      ),
                      const Divider(height: 18),
                      Text(
                        q['questionText'] ?? '',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF0F172A), height: 1.4),
                      ),
                      const SizedBox(height: 16),
                      _optionTile('A', q['optionA'] ?? '', qId, currentChoice),
                      _optionTile('B', q['optionB'] ?? '', qId, currentChoice),
                      _optionTile('C', q['optionC'] ?? '', qId, currentChoice),
                      _optionTile('D', q['optionD'] ?? '', qId, currentChoice),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCol(IconData icon, String val, String label, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 4),
        Text(val, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: color)),
        Text(label, style: const TextStyle(fontSize: 11, color: TutorSetuTheme.textMuted)),
      ],
    );
  }

  Widget _optionTile(String key, String text, String qId, String? selectedKey) {
    final bool isSelected = selectedKey == key;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFFE3F2FD) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isSelected ? const Color(0xFF1565C0) : Colors.grey.shade300, width: isSelected ? 1.8 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          setState(() {
            _selectedAnswers[qId] = key;
          });
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? const Color(0xFF1565C0) : Colors.white,
                  border: Border.all(color: isSelected ? const Color(0xFF1565C0) : Colors.grey.shade400),
                ),
                child: Text(
                  key,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: isSelected ? Colors.white : const Color(0xFF334155)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? const Color(0xFF0D47A1) : const Color(0xFF1E293B),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
