import 'package:flutter/material.dart';

import 'screens/child_mode_screen.dart';
import 'screens/parent_home_screen.dart';
import 'screens/role_selector_screen.dart';
import 'services/api_service.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await StorageService.init();
  final api = ApiService(storage);
  runApp(SmartGpsApp(storage: storage, api: api));
}

class SmartGpsApp extends StatefulWidget {
  final StorageService storage;
  final ApiService api;

  const SmartGpsApp({
    super.key,
    required this.storage,
    required this.api,
  });

  @override
  State<SmartGpsApp> createState() => _SmartGpsAppState();
}

class _SmartGpsAppState extends State<SmartGpsApp> {
  late String _lang;

  @override
  void initState() {
    super.initState();
    _lang = widget.storage.language;
  }

  Future<void> _setLanguage(String lang) async {
    await widget.storage.setLanguage(lang);
    setState(() => _lang = lang);
  }

  void _refreshSession() => setState(() {});

  @override
  Widget build(BuildContext context) {
    Widget home;
    if (widget.storage.mode == 'parent' && widget.storage.accessToken != null) {
      home = ParentHomeScreen(
        storage: widget.storage,
        api: widget.api,
        lang: _lang,
        onLanguageChanged: _setLanguage,
        onLoggedOut: _refreshSession,
      );
    } else if (widget.storage.mode == 'child' &&
        widget.storage.deviceToken != null) {
      home = ChildModeScreen(
        storage: widget.storage,
        api: widget.api,
        lang: _lang,
        onLanguageChanged: _setLanguage,
        onUnpaired: _refreshSession,
      );
    } else {
      home = RoleSelectorScreen(
        storage: widget.storage,
        api: widget.api,
        lang: _lang,
        onLanguageChanged: _setLanguage,
        onSessionChanged: _refreshSession,
      );
    }

    return MaterialApp(
      title: 'Akylly GPS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF2563EB),
      ),
      home: home,
    );
  }
}
