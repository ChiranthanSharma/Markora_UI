import 'dart:convert';
import 'dart:io';

class HealthResult {
  const HealthResult(this.ok, {this.status, this.code, this.requestId});

  final bool ok;
  final int? status;
  final String? code;
  final String? requestId;

  factory HealthResult.fromResponse(
    int status,
    String body, {
    String? requestId,
  }) {
    if (requestId?.isNotEmpty != true) requestId = null;
    Object? envelope;
    try {
      envelope = jsonDecode(body);
    } on FormatException {
      return HealthResult(false, status: status, requestId: requestId);
    }
    if (envelope is Map<String, dynamic>) {
      final receipt = envelope['request_id'];
      if (receipt is String && receipt.isNotEmpty) requestId ??= receipt;
      final data = envelope['data'];
      if (status == 200 && data is Map && data['status'] == 'OK') {
        return HealthResult(true, status: status, requestId: requestId);
      }
      final error = envelope['error'];
      final code = error is Map ? error['code'] : null;
      return HealthResult(
        false,
        status: status,
        code: code is String ? code : null,
        requestId: requestId,
      );
    }
    return HealthResult(false, status: status, requestId: requestId);
  }
}

class HealthApi {
  HealthApi(this.base);

  final Uri? base;
  bool get isMock => base == null;

  static Uri? parseBase(String input, {required bool allowDebugHttp}) {
    if (input.isEmpty) return null;
    final uri = Uri.tryParse(input);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path != '/api/v1' && uri.path != '/api/v1/')) {
      throw const FormatException(
        'Set API_BASE_URL to a URL ending in /api/v1.',
      );
    }
    final debugHost = const {'10.0.2.2', '127.0.0.1', 'localhost'};
    if (uri.scheme != 'https' &&
        !(allowDebugHttp &&
            uri.scheme == 'http' &&
            debugHost.contains(uri.host))) {
      throw const FormatException('Use HTTPS for API_BASE_URL.');
    }
    return uri.replace(path: '/api/v1');
  }

  Future<HealthResult> live() => _probe('live');
  Future<HealthResult> ready() => _probe('ready');

  Future<HealthResult> _probe(String endpoint) async {
    final base = this.base;
    if (base == null) {
      return HealthResult.fromResponse(
        200,
        '{"data":{"status":"OK"},"request_id":"mock-$endpoint"}',
      );
    }

    final client = HttpClient();
    try {
      return await (() async {
        final request = await client.getUrl(
          base.replace(path: '${base.path}/health/$endpoint'),
        );
        request.followRedirects = false;
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        final response = await request.close();
        final body = await response
            .transform(const Utf8Decoder(allowMalformed: true))
            .join();
        return HealthResult.fromResponse(
          response.statusCode,
          body,
          requestId: response.headers.value('x-request-id'),
        );
      })().timeout(const Duration(seconds: 8));
    } on Exception {
      return const HealthResult(false, code: 'CONNECTION_FAILED');
    } finally {
      client.close(force: true);
    }
  }
}
