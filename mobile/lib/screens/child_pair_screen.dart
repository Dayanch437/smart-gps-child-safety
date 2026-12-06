import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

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

  Future<void> _pairWithCode(String code, {String? serverUrl}) async {
    final trimmed = code.trim();
    if (trimmed.length != 6) {
      setState(
          () => _error = 'Please enter a 6-digit code / 6 belgili kod giriziň');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (serverUrl != null && serverUrl.trim().isNotEmpty) {
        await widget.api.storage.setBaseUrl(serverUrl.trim());
      }
      await widget.api.pairChildDevice(trimmed);
      if (mounted) widget.onPaired();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openQrScanner(AppStrings s) async {
    final scanned = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => _QrScannerPage(title: s.scanQr),
      ),
    );
    if (scanned == null || scanned.trim().isEmpty) return;

    String code = scanned.trim();
    String? serverUrl;
    try {
      final decoded = jsonDecode(code);
      if (decoded is Map<String, dynamic>) {
        code = (decoded['code'] ?? '').toString().trim();
        final url = decoded['url']?.toString().trim();
        if (url != null && url.isNotEmpty) {
          serverUrl = url;
        }
      }
    } catch (_) {
      // Plain 6-digit string QR code
    }

    _codeCtrl.text = code;
    await _pairWithCode(code, serverUrl: serverUrl);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.lang);

    return Scaffold(
      appBar: AppBar(title: Text(s.childMode)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 16),
            const Icon(Icons.qr_code_scanner, size: 76, color: Color(0xFF059669)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _loading ? null : () => _openQrScanner(s),
              icon: const Icon(Icons.qr_code_scanner, size: 24),
              label: Text(
                s.scanQr,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                backgroundColor: const Color(0xFF059669),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    s.orEnterCode,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 20),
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
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _loading ? null : () => _pairWithCode(_codeCtrl.text),
              icon: const Icon(Icons.link),
              label: _loading
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(s.pairDevice),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QrScannerPage extends StatefulWidget {
  final String title;

  const _QrScannerPage({required this.title});

  @override
  State<_QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<_QrScannerPage> {
  bool _handled = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: MobileScanner(
        onDetect: (capture) {
          if (_handled) return;
          for (final barcode in capture.barcodes) {
            final value = barcode.rawValue;
            if (value != null && value.trim().isNotEmpty) {
              _handled = true;
              Navigator.pop(context, value);
              break;
            }
          }
        },
      ),
    );
  }
}
