import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PhoneSetup extends StatefulWidget {
  const PhoneSetup({super.key, required this.base, required this.session});
  final Uri base;
  final Map<String, dynamic> session;
  @override
  State<PhoneSetup> createState() => _PhoneSetupState();
}

class _PhoneSetupState extends State<PhoneSetup> with WidgetsBindingObserver {
  static const bridge = MethodChannel('markora/phone');
  final input = TextEditingController();
  String state = 'loading', error = '', attendance = '';
  bool busy = false;
  Map<String, dynamic>? bound;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    run();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    input.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState value) {
    if (value == AppLifecycleState.resumed && mounted) run();
  }

  Future<Map<String, dynamic>> request(
    String path, {
    Map<String, dynamic>? body,
    bool public = false,
  }) async {
    final client = HttpClient();
    try {
      return await (() async {
        final req = await client.openUrl(
          body == null ? 'GET' : 'POST',
          widget.base.replace(path: '${widget.base.path}/$path'),
        );
        req.followRedirects = false;
        if (!public) {
          req.headers.set(
            'Authorization',
            'Bearer ${widget.session['access_token']}',
          );
        }
        if (body != null) {
          req.headers.contentType = ContentType.json;
          req.add(utf8.encode(jsonEncode(body)));
        }
        final res = await req.close();
        final json = jsonDecode(await utf8.decoder.bind(res).join());
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw StateError(json['error']?['code'] ?? 'Request failed');
        }
        return json['data'] as Map<String, dynamic>;
      })().timeout(const Duration(seconds: 12));
    } finally {
      client.close(force: true);
    }
  }

  Future<void> run([String action = 'check']) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final user = widget.session['user'];
      final key = await bridge.invokeMapMethod<String, dynamic>(
        action == 'register' ? 'create' : 'lookup',
        {'scope': '${widget.base}|${user['id']}'},
      );
      if (!mounted) return;
      if (key == null) {
        state = 'new';
        return;
      }
      if (action == 'register') await request('me/devices', body: key);
      if (action == 'replace') {
        final reason = input.text.trim();
        if (reason.length < 10) {
          error = 'Enter a reason of at least 10 characters.';
          return;
        }
        await request(
          'me/device-change-requests',
          body: {'pending_device_id': key['id'], 'reason': reason},
        );
        if (!mounted) return;
        input.clear();
      }
      Map<String, dynamic>? own;
      bool otherActive = false;
      String? cursor;
      do {
        final page = await request(
          'me/devices${cursor == null ? '' : '?cursor=${Uri.encodeQueryComponent(cursor)}'}',
        );
        for (final device in page['items']) {
          if (device['id'] == key['id']) {
            own = Map<String, dynamic>.from(device);
          } else if (device['status'] == 'ACTIVE') {
            otherActive = true;
          }
        }
        cursor = page['next_cursor'];
      } while (cursor != null && mounted);
      if (!mounted) return;
      state = own?['status'] ?? 'new';
      if (state == 'PENDING' &&
          otherActive &&
          own?['replacement_requested_at'] == null) {
        state = 'replacement';
      }
      if (state == 'ACTIVE') {
        if (action == 'bind') {
          final session = await request(
            'auth/login',
            public: true,
            body: {
              'login': user['login'],
              'password': input.text,
              'channel': 'NATIVE',
              'device_id': key['id'],
            },
          );
          if (!mounted) return;
          input.clear();
          widget.session.addAll(session);
          if (session['scope'] == 'FULL') bound = session;
        }
        if (bound != null) {
          attendance = (await request('me/state'))['state'];
        }
      }
    } catch (e) {
      error = e is StateError
          ? 'Request failed: ${e.message}. Check your details or sign in again.'
          : 'Could not check this phone. Try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final approved = state == 'ACTIVE' && bound != null;
    final title = switch (state) {
      'new' => 'Set up this phone',
      'PENDING' => 'Waiting for approval',
      'replacement' => 'Request phone replacement',
      'ACTIVE' => approved ? 'Attendance' : 'Phone approved',
      'REJECTED' => 'Phone registration rejected',
      'REVOKED' => 'Phone access revoked',
      _ => 'Checking phone registration',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        Text('Signed in as ${widget.session['user']['name']}'),
        const SizedBox(height: 16),
        if (state == 'new')
          const Text(
            'Register this phone so your admin can approve it for attendance.',
          ),
        if (state == 'PENDING')
          const Text('Your request was sent to your admin.'),
        if (state == 'REJECTED' || state == 'REVOKED')
          const Text('Contact your admin about phone access.'),
        if (state == 'replacement' || (state == 'ACTIVE' && !approved))
          TextField(
            key: ValueKey(state),
            controller: input,
            obscureText: state == 'ACTIVE',
            maxLength: state == 'replacement' ? 1000 : null,
            decoration: InputDecoration(
              labelText: state == 'replacement'
                  ? 'Reason for replacing the approved phone'
                  : 'Confirm password for this phone',
            ),
          ),
        if (approved && attendance.isNotEmpty)
          Text('Current status: $attendance'),
        if (error.isNotEmpty) Text(error),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: busy
              ? null
              : () => run(switch (state) {
                  'new' => 'register',
                  'replacement' => 'replace',
                  'ACTIVE' when !approved => 'bind',
                  _ => 'check',
                }),
          child: Text(
            busy
                ? 'Checking…'
                : switch (state) {
                    'new' => 'Register this phone',
                    'replacement' => 'Request replacement',
                    'ACTIVE' when !approved => 'Continue to attendance',
                    _ => 'Refresh status',
                  },
          ),
        ),
      ],
    );
  }
}
