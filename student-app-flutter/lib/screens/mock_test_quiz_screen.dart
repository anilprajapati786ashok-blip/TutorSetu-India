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
  Timer? _timer;
  int _secondsRemaining = 1800; // 30 min default
  bool _isSubmitted = false;
  Map<String, dynamic>? _result;
  String _testPdfUrl = '';

  @override
  void initState() {
    super.initState();
    _secondsRemaining = widget.durationMinutes * 60;
    _fetchQuestions();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        if (mounted) setState(() => _secondsRemaining--);
      } else {
        _timer?.cancel();
        if (!_isSubmitted) _submitQuiz();
      }
    });
  }

  Future<void> _fetchQuestions() async {
    try {
      final data = await ApiService.getMockTestDetail(widget.testId);
      final qList = data['questions'] as List<dynamic>? ?? [];
      final testMap = (data['test'] as Map?) ?? {};
      final pdfUrl = (testMap['testPdfUrl'] ?? testMap['TestPdfUrl'] ?? '').toString();
      setState(() {
        _questions = qList;
        _testPdfUrl = pdfUrl;
        _isLoading = false;
      });
      if (qList.isNotEmpty) {
        _startTimer();
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _submitQuiz() async {
    _timer?.cancel();
    setState(() => _isLoading = true);
    try {
      final res = await ApiService.submitMockTest(widget.testId, _selectedAnswers);
      setState(() {
        _result = res;
        _isSubmitted = true;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Submission error: $e')));
      }
    }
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
      final total = _result!['totalMarks'] ?? 0;
      final correct = _result!['correctAnswers'] ?? 0;
      final wrong = _result!['wrongAnswers'] ?? 0;
      final pct = _result!['percentage'] ?? 0;

      return Scaffold(
        appBar: AppBar(title: const Text('Quiz Results & Analytics')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: const BoxDecoration(color: TutorSetuTheme.orangeLight, shape: BoxShape.circle),
                child: const Icon(Icons.emoji_events, size: 64, color: TutorSetuTheme.saffronOrange),
              ),
              const SizedBox(height: 18),
              const Text('Weekly Mock Test Completed!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: TutorSetuTheme.navyBlue)),
              const SizedBox(height: 8),
              Text('Your Score: $score / $total ($pct%)', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: TutorSetuTheme.saffronOrange)),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(children: [const Icon(Icons.check_circle, color: TutorSetuTheme.successGreen), const SizedBox(height: 4), Text('$correct Correct', style: const TextStyle(fontWeight: FontWeight.bold))]),
                      Column(children: [const Icon(Icons.cancel, color: Colors.red), const SizedBox(height: 4), Text('$wrong Wrong', style: const TextStyle(fontWeight: FontWeight.bold))]),
                      Column(children: [const Icon(Icons.stars, color: Colors.amber), const SizedBox(height: 4), Text('+${(score as num) * 5} Streak Pts', style: const TextStyle(fontWeight: FontWeight.bold))]),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to Learning Hub'),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      );
    }

    if (_questions.isEmpty) {
      final resolvedPdf = ApiService.resolveMediaUrl(_testPdfUrl);
      if (resolvedPdf.isNotEmpty) {
        return Scaffold(
          appBar: AppBar(title: Text(widget.title)),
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
                          'This test uses an uploaded Question Paper PDF. View or download the paper below.',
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
                      height: 520,
                      child: WebIframeBox(embedUrl: resolvedPdf, aspectRatio: 4 / 3),
                    ),
                  ),
                ],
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
    final qId = q['Id']?.toString() ?? q['id']?.toString() ?? '1';
    final currentChoice = _selectedAnswers[qId];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 6)]),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (_currentIndex > 0)
              OutlinedButton(onPressed: () => setState(() => _currentIndex--), child: const Text('Previous'))
            else
              const SizedBox(width: 80),
            Text('Q ${_currentIndex + 1} of ${_questions.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
            if (_currentIndex < _questions.length - 1)
              ElevatedButton(onPressed: () => setState(() => _currentIndex++), child: const Text('Next'))
            else
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: TutorSetuTheme.successGreen),
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Submit Test?'),
                      content: Text('You have answered ${_selectedAnswers.length} of ${_questions.length} questions.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Review')),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _submitQuiz();
                          },
                          child: const Text('Submit Now'),
                        ),
                      ],
                    ),
                  );
                },
                child: const Text('Submit Test'),
              ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Question ${_currentIndex + 1}', style: const TextStyle(fontWeight: FontWeight.bold, color: TutorSetuTheme.saffronOrange)),
                      Text('${q['marks'] ?? 1.0} Mark', style: const TextStyle(color: TutorSetuTheme.textMuted, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(q['questionText'] ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: TutorSetuTheme.navyBlue)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _optionTile('A', q['optionA'] ?? '', qId, currentChoice),
          _optionTile('B', q['optionB'] ?? '', qId, currentChoice),
          _optionTile('C', q['optionC'] ?? '', qId, currentChoice),
          _optionTile('D', q['optionD'] ?? '', qId, currentChoice),
        ],
      ),
    );
  }

  Widget _optionTile(String key, String text, String qId, String? selectedKey) {
    final bool isSelected = selectedKey == key;
    return Card(
      color: isSelected ? TutorSetuTheme.orangeLight : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: isSelected ? TutorSetuTheme.saffronOrange : Colors.grey.shade200, width: isSelected ? 1.8 : 1),
      ),
      margin: const EdgeInsets.only(bottom: 10),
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
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? TutorSetuTheme.saffronOrange : Colors.grey.shade100,
                ),
                child: Text(
                  key,
                  style: TextStyle(fontWeight: FontWeight.bold, color: isSelected ? Colors.white : TutorSetuTheme.navyBlue),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: TextStyle(fontSize: 14, fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal))),
            ],
          ),
        ),
      ),
    );
  }
}
