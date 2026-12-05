import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/api_service.dart';

class ChildPairScreen extends StatefulWidget {
  final ApiService api;
  final String lang;
  final VoidCallback onPaired;

  const ChildPairScreen({
    super.key,
    required this.api,
    required this.lang,
    required this.onPaired,
  });

  @override
  State<ChildPairScreen> createState() => _ChildPairScreenState();
}

class _ChildPairScreenState extends State<ChildPairScreen> {
  final _codeCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _pair() async {
    final code = _codeCtrl.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Please enter a 6-digit code / 6 belgili kod giriziň');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.api.pairChildDevice(code);
      if (mounted) widget.onPaired();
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
      appBar: AppBar(title: Text(s.childMode)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              const Icon(Icons.qr_code_2, size: 72, color: Color(0xFF059669)),
              const SizedBox(height: 16),
              Text(
                s.enterPairingCode,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _codeCtrl,
                maxLength: 6,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  letterSpacing: 8,
                  fontWeight: FontWeight.bold,
                ),
                decoration: InputDecoration(
                  hintText: '123456',
                  labelText: s.pairingCode,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _loading ? null : _pair,
                icon: const Icon(Icons.link),
                label: Text(s.pairDevice),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: const Color(0xFF059669),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
