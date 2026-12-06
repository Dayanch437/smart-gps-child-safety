import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const _kBaseUrl = 'base_url';
  static const _kLanguage = 'language';
  static const _kMode = 'app_mode'; // 'parent' | 'child'
  static const _kAccessToken = 'access_token';
  static const _kRefreshToken = 'refresh_token';
  static const _kDeviceToken = 'device_token';
  static const _kChildName = 'child_name';
  static const _kParentName = 'parent_name';

  // Default: 127.0.0.1 for iOS simulator/macOS; on Android Emulator use http://10.0.2.2:8000
  static const defaultBaseUrl = 'http://127.0.0.1:8000';

  final SharedPreferences _prefs;

  StorageService(this._prefs);

  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  String get baseUrl => _prefs.getString(_kBaseUrl) ?? defaultBaseUrl;
  Future<void> setBaseUrl(String url) =>
      _prefs.setString(_kBaseUrl, url.trim().replaceAll(RegExp(r'/$'), ''));

  String get language => _prefs.getString(_kLanguage) ?? 'tk';
  Future<void> setLanguage(String lang) => _prefs.setString(_kLanguage, lang);

  String? get mode => _prefs.getString(_kMode);
  Future<void> setMode(String? mode) async {
    if (mode == null) {
      await _prefs.remove(_kMode);
    } else {
      await _prefs.setString(_kMode, mode);
    }
  }

  String? get accessToken => _prefs.getString(_kAccessToken);
  String? get refreshToken => _prefs.getString(_kRefreshToken);

  Future<void> saveParentTokens(String access, String refresh) async {
    await _prefs.setString(_kAccessToken, access);
    await _prefs.setString(_kRefreshToken, refresh);
    await _prefs.setString(_kMode, 'parent');
  }

  Future<void> clearParentSession() async {
    await _prefs.remove(_kAccessToken);
    await _prefs.remove(_kRefreshToken);
    await _prefs.remove(_kMode);
  }

  String? get deviceToken => _prefs.getString(_kDeviceToken);
  String get pairedChildName => _prefs.getString(_kChildName) ?? '';
  String get pairedParentName => _prefs.getString(_kParentName) ?? '';

  Future<void> saveChildSession({
    required String deviceToken,
    required String childName,
    required String parentName,
  }) async {
    await _prefs.setString(_kDeviceToken, deviceToken);
    await _prefs.setString(_kChildName, childName);
    await _prefs.setString(_kParentName, parentName);
    await _prefs.setString(_kMode, 'child');
  }

  Future<void> clearChildSession() async {
    await _prefs.remove(_kDeviceToken);
    await _prefs.remove(_kChildName);
    await _prefs.remove(_kParentName);
    await _prefs.remove(_kMode);
  }

  List<Map<String, dynamic>> loadMapNotes(int childId) {
    final raw = _prefs.getString('map_notes_$childId');
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMapNotes(
      int childId, List<Map<String, dynamic>> notes) async {
    await _prefs.setString('map_notes_$childId', jsonEncode(notes));
  }
}
