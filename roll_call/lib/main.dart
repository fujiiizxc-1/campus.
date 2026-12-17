import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;

import 'api.dart';

part 'portals.dart';
part 'admin.dart';

const _navy = Color(0xff03045e);
const _teal = Color(0xff0077b6);
const _paper = Color(0xfff2f8fa);
const _rule = Color(0xffd9e8ef);

void main() => runApp(const RollCallApp());

class RollCallApp extends StatefulWidget {
  const RollCallApp({super.key, this.client, this.isWeb = kIsWeb});

  final http.Client? client;
  final bool isWeb;

  @override
  State<RollCallApp> createState() => _RollCallAppState();
}

class _RollCallAppState extends State<RollCallApp> {
  late final _api = RollCallApi(
    widget.client ?? http.Client(),
    isWeb: widget.isWeb,
  );
  RecordData? _session;
  bool _signingOut = false;

  @override
  void dispose() {
    if (widget.client == null) _api.client.close();
    super.dispose();
  }

  Future<void> _signOut(BuildContext context) async {
    setState(() => _signingOut = true);
    try {
      await _api.request('POST', '/logout');
    } catch (error) {
      if (context.mounted) {
        _notice(
          context,
          'Signed out here. The server could not confirm sign-out.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _api.token = null;
          _session = null;
          _signingOut = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.fromSeed(
      seedColor: _teal,
      primary: _navy,
      secondary: _teal,
      surface: Colors.white,
      onSurface: _navy,
    );
    final session = _session;
    return MaterialApp(
      title: 'campus.',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colors,
        fontFamily: 'Inter',
        scaffoldBackgroundColor: _paper,
        appBarTheme: const AppBarTheme(
          backgroundColor: _navy,
          foregroundColor: Colors.white,
        ),
        dividerColor: _rule,
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(),
        ),
      ),
      home: session == null
          ? _Access(
              api: _api,
              web: widget.isWeb,
              onSession: (data) => setState(() => _session = data),
            )
          : Builder(
              builder: (context) {
                final signOut = _signingOut ? null : () => _signOut(context);
                if (session['role'] == 'admin') {
                  return _AdminPortal(
                    api: _api,
                    session: session,
                    signOut: signOut,
                  );
                }
                return _Portal(api: _api, session: session, signOut: signOut);
              },
            ),
    );
  }
}

void _notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Widget _page(
  BuildContext context,
  List<Widget> contents, {
  double width = 960,
}) {
  final padding = MediaQuery.sizeOf(context).width < 600 ? 20.0 : 40.0;
  return SafeArea(
    child: ListView(
      padding: EdgeInsets.all(padding),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: contents,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Fields extends StatefulWidget {
  const _Fields({
    super.key,
    required this.labels,
    required this.action,
    required this.onSave,
    this.initial = const {},
    this.hints = const {},
    this.passwordNew = false,
    this.numeric = false,
    this.passwordToggle = false,
    this.auth = false,
    this.mobileAuth = false,
  });

  final Map<String, String> labels;
  final Map<String, String> initial;
  final Map<String, Iterable<String>> hints;
  final String action;
  final Future<void> Function(RecordData) onSave;
  final bool passwordNew;
  final bool numeric;
  final bool passwordToggle;
  final bool auth;
  final bool mobileAuth;

  @override
  State<_Fields> createState() => _FieldsState();
}

class _FieldsState extends State<_Fields> {
  final _key = GlobalKey<FormState>();
  final RecordData _values = {};
  bool _busy = false;
  String? _error;
  final _passwordField = GlobalKey<FormFieldState<String>>();
  final _visiblePasswords = <String>{};

  Future<void> _save() async {
    if (_busy || !_key.currentState!.validate()) return;
    _key.currentState!.save();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave(_values);
      TextInput.finishAutofillContext();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AutofillGroup(
      child: Form(
        key: _key,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final field in widget.labels.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.auth) ...[
                      Text(
                        field.value,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 7),
                    ],
                    Semantics(
                      label: widget.auth ? field.value : null,
                      child: TextFormField(
                        key: field.key == 'password' && widget.passwordNew
                            ? _passwordField
                            : null,
                        initialValue: widget.initial[field.key],
                        enabled: !_busy,
                        obscureText:
                            (field.key == 'password' ||
                                field.key == 'confirm_password') &&
                            !_visiblePasswords.contains(field.key),
                        decoration: InputDecoration(
                          labelText: widget.auth ? null : field.value,
                          hintText: widget.auth
                              ? switch (field.key) {
                                  'username' =>
                                    'Enter your username or school ID',
                                  'name' => 'Your name',
                                  'student_id' => 'Enter your school ID',
                                  'course' => 'Enter your program',
                                  'password' =>
                                    widget.passwordNew
                                        ? 'Create a password'
                                        : 'Enter your password',
                                  'confirm_password' =>
                                    'Re-enter your password',
                                  _ => null,
                                }
                              : null,
                          filled: true,
                          fillColor: widget.mobileAuth ? _paper : Colors.white,
                          enabledBorder: widget.auth
                              ? OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    widget.mobileAuth ? 18 : 9,
                                  ),
                                  borderSide: const BorderSide(color: _rule),
                                )
                              : null,
                          focusedBorder: widget.auth
                              ? OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    widget.mobileAuth ? 18 : 9,
                                  ),
                                  borderSide: const BorderSide(
                                    color: _teal,
                                    width: 2,
                                  ),
                                )
                              : null,
                          suffixIcon:
                              widget.passwordToggle &&
                                  (field.key == 'password' ||
                                      field.key == 'confirm_password')
                              ? Tooltip(
                                  message: field.key == 'password'
                                      ? (_visiblePasswords.contains(field.key)
                                            ? 'Hide password'
                                            : 'Show password')
                                      : (_visiblePasswords.contains(field.key)
                                            ? 'Hide password confirmation'
                                            : 'Show password confirmation'),
                                  child: TextButton(
                                    style: TextButton.styleFrom(
                                      foregroundColor: _teal,
                                    ),
                                    onPressed: _busy
                                        ? null
                                        : () => setState(() {
                                            if (!_visiblePasswords.remove(
                                              field.key,
                                            )) {
                                              _visiblePasswords.add(field.key);
                                            }
                                          }),
                                    child: Text(
                                      _visiblePasswords.contains(field.key)
                                          ? 'Hide'
                                          : 'Show',
                                    ),
                                  ),
                                )
                              : null,
                        ),
                        autofillHints: widget.hints[field.key],
                        keyboardType: widget.numeric
                            ? const TextInputType.numberWithOptions(
                                decimal: true,
                              )
                            : null,
                        textInputAction: field.key == widget.labels.keys.last
                            ? TextInputAction.done
                            : TextInputAction.next,
                        onFieldSubmitted: field.key == widget.labels.keys.last
                            ? (_) => _save()
                            : null,
                        validator: (value) {
                          final raw = value ?? '';
                          if (raw.trim().isEmpty) {
                            return '${field.value} is required.';
                          }
                          if (field.key == 'password' &&
                              widget.passwordNew &&
                              raw.length < 8) {
                            return 'Use at least 8 characters.';
                          }
                          if (field.key == 'confirm_password' &&
                              raw != _passwordField.currentState?.value) {
                            return 'Passwords do not match.';
                          }
                          if (widget.numeric) {
                            final grade = double.tryParse(raw.trim());
                            if (grade == null ||
                                !grade.isFinite ||
                                grade < 0 ||
                                grade > 100) {
                              return 'Enter a grade from 0 to 100.';
                            }
                          }
                          return null;
                        },
                        onSaved: (value) {
                          if (field.key == 'confirm_password') return;
                          final raw = value!;
                          _values[field.key] = widget.numeric
                              ? double.parse(raw.trim())
                              : field.key == 'password'
                              ? raw
                              : raw.trim();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            FilledButton(
              onPressed: _busy ? null : _save,
              style: FilledButton.styleFrom(
                minimumSize: Size(0, widget.mobileAuth ? 58 : 54),
                shape: widget.auth && !widget.mobileAuth
                    ? RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      )
                    : null,
              ),
              child: Text(_busy ? 'Working...' : widget.action),
            ),
          ],
        ),
      ),
    );
  }
}

class _Access extends StatefulWidget {
  const _Access({
    required this.api,
    required this.web,
    required this.onSession,
  });

  final RollCallApi api;
  final bool web;
  final ValueChanged<RecordData> onSession;

  @override
  State<_Access> createState() => _AccessState();
}

class _AccessState extends State<_Access> {
  bool _registering = false;
  bool _authenticating = false;

  Future<void> _authenticate(RecordData fields) async {
    setState(() => _authenticating = true);
    try {
      await _openSession(fields);
    } finally {
      if (mounted) setState(() => _authenticating = false);
    }
  }

  Future<void> _openSession(RecordData fields) async {
    final registering = _registering;
    final session = await widget.api.request(
      'POST',
      registering ? '/register' : '/login',
      fields,
    );
    if (!mounted) return;
    final role = session['role'];
    final token = session['token'];
    if (token is! String || token.isEmpty) {
      throw const ApiError('The school server did not return a session.');
    }
    widget.api.token = token;
    final allowed = widget.web
        ? role == 'admin' || role == 'student' || role == 'teacher'
        : role == 'student' || role == 'teacher';
    if (!allowed) {
      try {
        await widget.api.request('POST', '/logout');
      } on ApiError {
        // The local app still needs to discard a session for the other portal.
      } finally {
        widget.api.token = null;
      }
      throw ApiError(
        widget.web
            ? 'This account cannot sign in to the campus portal.'
            : 'Use the web portal for administrator accounts.',
      );
    }
    widget.onSession(session);
    if (registering) _notice(context, 'Registration complete.');
  }

  @override
  Widget build(BuildContext context) => _CampusAuth(
    web: widget.web,
    registering: _registering,
    toggle: _authenticating
        ? null
        : () => setState(() => _registering = !_registering),
    form: _Fields(
      key: ValueKey(_registering),
      labels: _registering
          ? const {
              'name': 'Full name',
              'student_id': 'School ID',
              'course': 'Program',
              'password': 'Password',
              'confirm_password': 'Confirm password',
            }
          : const {
              'username': 'Username or school ID',
              'password': 'Password',
            },
      hints: {
        'username': const [AutofillHints.username],
        'name': const [AutofillHints.name],
        'password': [
          _registering ? AutofillHints.newPassword : AutofillHints.password,
        ],
      },
      passwordNew: _registering,
      passwordToggle: true,
      auth: true,
      mobileAuth: !widget.web,
      action: _registering ? 'Sign up' : 'Sign in',
      onSave: _authenticate,
    ),
  );
}
