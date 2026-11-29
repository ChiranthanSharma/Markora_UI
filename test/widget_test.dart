import 'package:flutter_test/flutter_test.dart';
import 'package:markora_attendance/health_api.dart';
import 'package:markora_attendance/main.dart';

void main() {
  testWidgets('launch opens employee sign-in with access to activation', (
    tester,
  ) async {
    await tester.pumpWidget(
      MarkoraApp(base: Uri.parse('https://markora.example/api/v1')),
    );
    expect(find.text('Employee sign-in'), findsOneWidget);
    expect(find.text('Backend connection'), findsNothing);
    await tester.tap(find.text('Activate my account'));
    await tester.pumpAndSettle();
    expect(find.text('Paste your activation link'), findsOneWidget);
  });

  test('readiness failure preserves the error code and request ID', () {
    final result = HealthResult.fromResponse(
      503,
      '{"error":{"code":"DEPENDENCY_UNAVAILABLE"},"request_id":"reference"}',
    );
    expect(result.ok, isFalse);
    expect(result.code, 'DEPENDENCY_UNAVAILABLE');
    expect(result.requestId, 'reference');
  });

  test('HTTP bases require debug mode and a local host', () {
    const emulator = 'http://10.0.2.2:3000/api/v1';
    expect(
      HealthApi.parseBase(emulator, allowDebugHttp: true).toString(),
      emulator,
    );
    expect(
      () => HealthApi.parseBase(emulator, allowDebugHttp: false),
      throwsFormatException,
    );
    expect(
      () => HealthApi.parseBase(
        'http://example.com/api/v1',
        allowDebugHttp: true,
      ),
      throwsFormatException,
    );
  });
}
