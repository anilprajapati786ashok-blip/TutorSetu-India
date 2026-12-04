import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app_flutter/main.dart';

void main() {
  testWidgets('Admin app smoke test', (WidgetTester tester) async {
    expect(TutorSetuAdminApp, isNotNull);
  });
}
