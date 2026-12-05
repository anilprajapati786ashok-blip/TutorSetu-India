import 'package:flutter_test/flutter_test.dart';
import 'package:student_shell_flutter/main.dart';

void main() {
  testWidgets('App widget constructs', (WidgetTester tester) async {
    expect(const TutorSetuStudentShellApp(), isNotNull);
  });
}
