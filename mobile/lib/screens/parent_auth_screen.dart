import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/api_service.dart';

class ParentAuthScreen extends StatefulWidget {
  final ApiService api;
  final String lang;
  final VoidCallback onAuthenticated;

  const ParentAuthScreen({
    super.key,
    required this.api,
    required this.lang,
    required this.onAuthenticated,
  });

  @override
  State<ParentAuthScreen> createState() => _ParentAuthScreenState();
}

class _ParentAuthScreenState extends State<ParentAuthScreen> {
  bool _isRegister = false;
  bool _loading = false;
  String? _error;

  final _usernameCtrl = TextEditingController(text: 'demo_parent');
  final _passwordCtrl = TextEditingController(text: 'demo1234');
  final _fullNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _fullNameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_isRegister) {
        await widget.api.register(
          username: _usernameCtrl.text.trim(),
          password: _passwordCtrl.text,
          fullName: _fullNameCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
        );
      } else {
        await widget.api.login(
          _usernameCtrl.text.trim(),
          _passwordCtrl.text,
        );
      }
      if (mounted) widget.onAuthenticated();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.lang);

    return Scaffold(
      appBar: AppBar(title: Text(_isRegister ? s.register : s.login)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text(s.login)),
                ButtonSegment(value: true, label: Text(s.register)),
              ],
              selected: {_isRegister},
              onSelectionChanged: (v) {
                setState(() {
                  _isRegister = v.first;
                  _error = null;
                  if (_isRegister && _usernameCtrl.text == 'demo_parent') {
                    _usernameCtrl.clear();
                    _passwordCtrl.clear();
                  }
                });
              },
            ),
            const SizedBox(height: 20),
            if (!_isRegister)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  s.demoHint,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
              ),
            TextField(
              controller: _usernameCtrl,
              decoration: InputDecoration(
                labelText: s.username,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 14),
            if (_isRegister) ...[
              TextField(
                controller: _fullNameCtrl,
                decoration: InputDecoration(
                  labelText: s.fullName,
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: s.email,
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: s.phone,
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 14),
            ],
            TextField(
              controller: _passwordCtrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: s.password,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.lock_outline),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _loading ? null : _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              child: _loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_isRegister ? s.register : s.login),
            ),
          ],
        ),
      ),
    );
  }
}
