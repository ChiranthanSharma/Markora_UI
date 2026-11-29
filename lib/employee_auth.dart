import 'phone_setup.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class EmployeeAuth extends StatefulWidget {
  const EmployeeAuth({super.key, required this.base, this.configurationError});
  final Uri? base;
  final String? configurationError;
  @override
  State<EmployeeAuth> createState() => _EmployeeAuthState();
}

class _EmployeeAuthState extends State<EmployeeAuth> {
  final identity = TextEditingController();
  final password = TextEditingController();
  bool activation = false;
  bool showPassword = false;
  bool darkMode = true;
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
    final base = widget.base;
    if (base == null) {
      setState(
        () => message =
            widget.configurationError ??
            "Set API_BASE_URL to connect to Markora.",
      );
      return;
    }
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
        const localHosts = {'127.0.0.1', 'localhost', '10.0.2.2'};
        final localPreviewLink =
            kDebugMode &&
            base.scheme == 'http' &&
            localHosts.contains(base.host) &&
            link?.scheme == 'http' &&
            localHosts.contains(link?.host);
        if (link == null ||
            !link.hasAuthority ||
            link.scheme != base.scheme ||
            link.userInfo.isNotEmpty ||
            (link.origin != base.origin && !localPreviewLink) ||
            link.path != '/admin/activate' ||
            !RegExp(r'^token=[A-Za-z0-9_-]{43}$').hasMatch(link.fragment)) {
          throw const FormatException(
            'Paste the full activation link issued for this server.',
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
          base.replace(path: '${base.path}/auth/$route'),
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
          showPassword = false;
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
    final colors =
        ColorScheme.fromSeed(
          seedColor: const Color(0xffb41030),
          brightness: darkMode ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: darkMode ? const Color(0xffffaabd) : const Color(0xffa0132c),
          surface: darkMode ? const Color(0xff242424) : const Color(0xfffafafa),
        );
    final theme = ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: colors.surface,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkMode ? const Color(0xff303030) : Colors.white,
        hintStyle: TextStyle(color: colors.onSurfaceVariant),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: Color(0xff525252)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xffae1230),
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
    );
    return Theme(
      data: theme,
      child: PopScope(
        canPop: !busy && session == null,
        child: Scaffold(
          appBar: AppBar(
            title: Text(session == null ? title : 'Employee account'),
            actions: [
              IconButton(
                tooltip: darkMode
                    ? 'Switch to light mode'
                    : 'Switch to dark mode',
                icon: Icon(
                  darkMode
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                ),
                onPressed: () => setState(() => darkMode = !darkMode),
              ),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 48).clamp(
                    0.0,
                    double.infinity,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: session == null
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (session == null) ...[
                      _label(
                        colors,
                        activation ? "Activation link" : "Employee login",
                      ),
                      TextField(
                        controller: identity,
                        enabled: !busy,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          prefixIcon: Icon(
                            activation ? Icons.link : Icons.person_outline,
                          ),
                          hintText: activation
                              ? 'Paste your activation link'
                              : 'Enter your employee login',
                        ),
                      ),
                      const SizedBox(height: 24),
                      _label(colors, activation ? "New password" : "Password"),
                      TextField(
                        controller: password,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => submit(),
                        enabled: !busy,
                        obscureText: !showPassword,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.lock_outline),
                          hintText: activation
                              ? 'Create a password'
                              : 'Enter your password',
                          suffixIcon: IconButton(
                            tooltip: showPassword
                                ? 'Hide password'
                                : 'Show password',
                            icon: Icon(
                              showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () =>
                                setState(() => showPassword = !showPassword),
                          ),
                        ),
                      ),
                    ] else
                      PhoneSetup(base: widget.base!, session: session!),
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
                                showPassword = false;
                                identity.clear();
                                password.clear();
                                message = '';
                              }),
                        child: Text(
                          activation
                              ? 'Back to sign-in'
                              : 'Activate my account',
                        ),
                      ),
                    if (message.isNotEmpty)
                      Semantics(liveRegion: true, child: Text(message)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(ColorScheme colors, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text.rich(
      TextSpan(
        text: value,
        style: TextStyle(
          color: colors.onSurface,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        children: [
          TextSpan(
            text: " *",
            style: TextStyle(color: colors.error),
          ),
        ],
      ),
    ),
  );
}
