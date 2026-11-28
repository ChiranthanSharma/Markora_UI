import 'package:flutter_test/flutter_test.dart';
import 'package:markora_attendance/health_api.dart';
import 'package:markora_attendance/main.dart';

void main() {
  testWidgets('mock health probes display their results', (tester) async {
    await tester.pumpWidget(MarkoraApp(api: HealthApi(null)));
    expect(find.textContaining('MOCK'), findsOneWidget);
    await tester.tap(find.text('Check connection'));
    await tester.pumpAndSettle();
    expect(find.text('OK'), findsNWidgets(2));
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
