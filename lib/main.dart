import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'health_api.dart';
import 'employee_auth.dart';

void main() {
  const configuredBase = String.fromEnvironment('API_BASE_URL');
  try {
    final base = HealthApi.parseBase(
      configuredBase,
      allowDebugHttp: kDebugMode,
    );
    if (base == null && !kDebugMode) {
      throw const FormatException('Set API_BASE_URL to connect to Markora.');
    }
    runApp(MarkoraApp(base: base));
  } on FormatException catch (error) {
    runApp(MarkoraApp(configurationError: error.message));
  }
}

class MarkoraApp extends StatelessWidget {
  const MarkoraApp({super.key, this.base, this.configurationError});

  final Uri? base;
  final String? configurationError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Markora',
      home: EmployeeAuth(base: base, configurationError: configurationError),
    );
  }
}
