import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';

import '../common.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.api,
    required this.onSignedIn,
    required this.onToggleLanguage,
    required this.onToggleTheme,
  });

  final Api api;
  final Future<void> Function(String token) onSignedIn;
  final VoidCallback onToggleLanguage;
  final VoidCallback onToggleTheme;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final answer =
          await widget.api.post('/api/auth/login', {'username': _username.text, 'password': _password.text})
              as Map<String, dynamic>;
      await widget.onSignedIn(answer['token'] as String);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = errorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colours = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: BarqBolt(size: 88)),
                const SizedBox(height: 16),
                Text(
                  tr(context, 'Barq', 'برق'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 8),
                Text(
                  S.of(context).tagline,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  tr(context, 'Administration', 'لوحة الإدارة'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colours.outline),
                ),
                const SizedBox(height: 32),
                // The sign-in screen shows its messages here rather than in a dialog.
                if (_error != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    color: colours.errorContainer,
                    child: Text(_error!, style: TextStyle(color: colours.onErrorContainer)),
                  ),
                TextField(
                  controller: _username,
                  autofocus: true,
                  decoration: InputDecoration(labelText: tr(context, 'Username', 'اسم المستخدم')),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  obscureText: true,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(labelText: tr(context, 'Password', 'كلمة المرور')),
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: _busy ? null : _submit, child: Text(tr(context, 'Sign in', 'دخول'))),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(onPressed: widget.onToggleLanguage, child: Text(S.of(context).language)),
                    IconButton(
                      tooltip: tr(context, 'Dark mode', 'الوضع الداكن'),
                      onPressed: widget.onToggleTheme,
                      icon: Icon(Theme.of(context).brightness == Brightness.dark ? Icons.light_mode : Icons.dark_mode),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
