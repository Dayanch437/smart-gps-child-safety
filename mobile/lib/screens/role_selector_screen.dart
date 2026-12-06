import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import 'child_pair_screen.dart';
import 'parent_auth_screen.dart';

class RoleSelectorScreen extends StatefulWidget {
  final StorageService storage;
  final ApiService api;
  final String lang;
  final ValueChanged<String> onLanguageChanged;
  final VoidCallback onSessionChanged;

  const RoleSelectorScreen({
    super.key,
    required this.storage,
    required this.api,
    required this.lang,
    required this.onLanguageChanged,
    required this.onSessionChanged,
  });

  @override
  State<RoleSelectorScreen> createState() => _RoleSelectorScreenState();
}

class _RoleSelectorScreenState extends State<RoleSelectorScreen> {
  Future<void> _editServerUrl(AppStrings s) async {
    final controller = TextEditingController(text: widget.storage.baseUrl);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.serverUrl),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                hintText: 'http://192.168.1.5:8000',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 8),
            Text(
              'Default Wi-Fi: http://192.168.1.5:8000\nAndroid Emulator: http://10.0.2.2:8000',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: Text(s.save),
          ),
        ],
      ),
    );
    if (saved != null && saved.trim().isNotEmpty) {
      await widget.storage.setBaseUrl(saved);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.lang);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.appTitle),
        actions: [
          TextButton(
            onPressed: () => widget.onLanguageChanged(widget.lang == 'tk' ? 'en' : 'tk'),
            child: Text(
              widget.lang == 'tk' ? 'EN' : 'TK',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            tooltip: s.serverUrl,
            icon: const Icon(Icons.settings_ethernet),
            onPressed: () => _editServerUrl(s),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 12),
            Center(
              child: CircleAvatar(
                radius: 42,
                backgroundColor: cs.primaryContainer,
                child: Icon(Icons.shield_outlined, size: 46, color: cs.primary),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              s.appSubtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              s.chooseMode,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 28),
            _ModeCard(
              icon: Icons.family_restroom,
              color: const Color(0xFF2563EB),
              title: s.parentMode,
              description: s.parentModeDesc,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ParentAuthScreen(
                      api: widget.api,
                      lang: widget.lang,
                      onAuthenticated: () {
                        Navigator.pop(context);
                        widget.onSessionChanged();
                      },
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            _ModeCard(
              icon: Icons.child_care,
              color: const Color(0xFF059669),
              title: s.childMode,
              description: s.childModeDesc,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChildPairScreen(
                      api: widget.api,
                      lang: widget.lang,
                      onPaired: () {
                        Navigator.pop(context);
                        widget.onSessionChanged();
                      },
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            Center(
              child: Text(
                '${s.serverUrl}: ${widget.storage.baseUrl}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _ModeCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 32, color: color),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
