import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markora_attendance/employee_auth.dart';

void main() {
  testWidgets(
    'activation rejects a different origin and clears secrets on return',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: EmployeeAuth(base: Uri.parse('https://markora.example/api/v1')),
        ),
      );
      await tester.tap(find.text('Activate my account'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      await tester.enterText(
        fields.first,
        'https://other.example/admin/activate#token=${'a' * 43}',
      );
      await tester.enterText(fields.last, 'disposable-password');
      await tester.tap(find.widgetWithText(FilledButton, 'Activate account'));
      await tester.pumpAndSettle();
      expect(
        find.text('Paste the full activation link issued for this server.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Back to sign-in'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(fields.first).controller!.text, isEmpty);
      expect(tester.widget<TextField>(fields.last).controller!.text, isEmpty);
    },
  );
}
