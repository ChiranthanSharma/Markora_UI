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
    runApp(MarkoraApp(api: HealthApi(base)));
  } on FormatException catch (error) {
    runApp(MarkoraApp(configurationError: error.message));
  }
}

class MarkoraApp extends StatelessWidget {
  const MarkoraApp({super.key, this.api, this.configurationError});

  final HealthApi? api;
  final String? configurationError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Markora',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176352)),
      ),
      home: Scaffold(
        appBar: AppBar(title: const Text('Markora')),
        body: SafeArea(
          child: api == null
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    configurationError ?? 'API configuration required.',
                  ),
                )
              : HealthScreen(api: api!),
        ),
      ),
    );
  }
}

class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key, required this.api});

  final HealthApi api;

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  HealthResult? _live;
  HealthResult? _ready;
  bool _loading = false;

  Future<void> _check() async {
    setState(() => _loading = true);
    final results = await Future.wait([widget.api.live(), widget.api.ready()]);
    if (!mounted) return;
    setState(() {
      _live = results[0];
      _ready = results[1];
      _loading = false;
    });
  }

  Widget _status(String label, HealthResult? result) {
    final details = [
      if (result?.status case final status?) 'HTTP $status',
      ?result?.code,
      if (result?.requestId case final id?) 'Request $id',
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: details.isEmpty ? null : Text(details.join(' · ')),
      trailing: Text(switch (result?.ok) {
        true => 'OK',
        false => 'Unavailable',
        null => 'Unchecked',
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Backend connection', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(api.isMock ? 'MOCK · Local test responses' : api.base.toString()),
        const SizedBox(height: 16),
        if (api.base case final base?)
          FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => EmployeeAuth(base: base)),
            ),
            child: const Text('Employee sign-in'),
          ),
        _status('API service', _live),
        _status('Database readiness', _ready),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _loading ? null : _check,
          child: Text(_loading ? 'Checking…' : 'Check connection'),
        ),
      ],
    );
  }
}
