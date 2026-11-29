import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';

class EmployeeAuth extends StatefulWidget {
  const EmployeeAuth({super.key, required this.base});
  final Uri base;
  @override
  State<EmployeeAuth> createState() => _EmployeeAuthState();
}

class _EmployeeAuthState extends State<EmployeeAuth> {
  final identity = TextEditingController();
  final password = TextEditingController();
  bool activation = false;
  bool busy = false;
  String message = '';
  Map<String, dynamic>? session;

  @override
  void dispose() {
    identity.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      message = '';
    });
    final client = HttpClient();
    try {
      final login = identity.text.trim();
      final signingOut = session != null;
      final route = signingOut
          ? 'logout'
          : activation
          ? 'activate'
          : 'login';
      Map<String, String> fields;
      if (signingOut) {
        fields = {
          'channel': 'NATIVE',
          'refresh_token': session!['refresh_token'] as String,
        };
      } else if (activation) {
        final link = Uri.tryParse(login);
        if (link == null ||
            !link.hasAuthority ||
            link.scheme != widget.base.scheme ||
            link.userInfo.isNotEmpty ||
            link.origin != widget.base.origin ||
            link.path != '/admin/activate' ||
            !RegExp(r'^token=[A-Za-z0-9_-]{43}$').hasMatch(link.fragment)) {
          throw const FormatException(
            'Enter the activation link issued for this server.',
          );
        }
        if (password.text.length < 12 || password.text.length > 128) {
          throw const FormatException('Use a password of 12–128 characters.');
        }
        fields = {
          'token': link.fragment.substring(6),
          'password': password.text,
        };
      } else {
        if (!RegExp(r'^[A-Za-z0-9@._+-]{3,120}$').hasMatch(login) ||
            password.text.isEmpty ||
            password.text.length > 128) {
          throw const FormatException(
            'Enter your employee login and password.',
          );
        }
        fields = {
          'channel': 'NATIVE',
          'login': login,
          'password': password.text,
        };
      }
      final response = await (() async {
        final req = await client.postUrl(
          widget.base.replace(path: '${widget.base.path}/auth/$route'),
        );
        req.followRedirects = false;
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode(fields)));
        final res = await req.close();
        return (res.statusCode, await utf8.decoder.bind(res).join());
      })().timeout(const Duration(seconds: 12));
      if (!mounted) return;
      if (signingOut && (response.$1 == 204 || response.$1 == 401)) {
        session = null;
        message = 'Signed out.';
      } else {
        final envelope = jsonDecode(response.$2);
        final data = envelope['data'];
        if (response.$1 != 200) {
          message = switch (envelope['error']?['code']) {
            'AUTH_FAILED' => 'Check your login and password.',
            'ACTIVATION_INVALID' =>
              'Ask your admin for a fresh activation link.',
            'RATE_LIMITED' => 'Too many attempts. Try again later.',
            _ => 'Request failed (HTTP ${response.$1}).',
          };
        } else if (activation && data?['status'] == 'PASSWORD_SET') {
          activation = false;
          identity.clear();
          password.clear();
          message = 'Account activated. Sign in with your employee login.';
        } else if (!activation &&
            !signingOut &&
            data is Map<String, dynamic> &&
            data['access_token'] is String &&
            data['refresh_token'] is String &&
            data['user']?['name'] is String) {
          session = data;
          password.clear();
        } else {
          message = 'Unexpected response from Markora.';
        }
      }
    } on FormatException catch (e) {
      message = e.source == null
          ? e.message
          : 'Unexpected response from Markora.';
    } catch (_) {
      message = 'Could not complete the request. Check your connection.';
    } finally {
      client.close(force: true);
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = activation ? 'Activate account' : 'Employee sign-in';
    return PopScope(
      canPop: !busy && session == null,
      child: Scaffold(
        appBar: AppBar(
          title: Text(session == null ? title : 'Employee account'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (session == null) ...[
              TextField(
                controller: identity,
                enabled: !busy,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: activation ? 'Activation link' : 'Employee login',
                ),
              ),
              TextField(
                controller: password,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => submit(),
                enabled: !busy,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: activation ? 'New password' : 'Password',
                ),
              ),
            ] else
              Text('Signed in as ${session!['user']['name']}'),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: busy ? null : submit,
              child: Text(
                busy
                    ? 'Please wait…'
                    : session != null
                    ? 'Sign out'
                    : activation
                    ? 'Activate account'
                    : 'Sign in',
              ),
            ),
            if (session == null)
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        activation = !activation;
                        identity.clear();
                        password.clear();
                        message = '';
                      }),
                child: Text(
                  activation ? 'Back to sign-in' : 'Activate my account',
                ),
              ),
            if (message.isNotEmpty)
              Semantics(liveRegion: true, child: Text(message)),
          ],
        ),
      ),
    );
  }
}
