import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/tracker_models.dart';
import 'storage_service.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiService {
  final StorageService storage;

  ApiService(this.storage);

  String get _apiBase => '${storage.baseUrl}/api/v1';

  Uri get familyWebSocketUri {
    final base = storage.baseUrl;
    final wsBase = base.startsWith('https://')
        ? base.replaceFirst('https://', 'wss://')
        : base.replaceFirst('http://', 'ws://');
    final token = storage.accessToken ?? '';
    return Uri.parse('$wsBase/ws/family/?token=$token');
  }

  Map<String, String> _parentHeaders() => {
        'Content-Type': 'application/json',
        if (storage.accessToken != null)
          'Authorization': 'Bearer ${storage.accessToken}',
      };

  Map<String, String> _deviceHeaders() => {
        'Content-Type': 'application/json',
        if (storage.deviceToken != null)
          'X-Device-Token': storage.deviceToken!,
      };

  dynamic _decodeResponse(http.Response response) {
    final body = response.body.isNotEmpty ? jsonDecode(response.body) : null;
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }
    String errorMsg = 'Request failed (${response.statusCode})';
    if (body is Map<String, dynamic>) {
      if (body['detail'] != null) {
        errorMsg = body['detail'].toString();
      } else if (body.isNotEmpty) {
        final firstVal = body.values.first;
        errorMsg = firstVal is List ? firstVal.first.toString() : firstVal.toString();
      }
    }
    throw ApiException(errorMsg, statusCode: response.statusCode);
  }

  // --- Parent Auth ---

  Future<void> login(String username, String password) async {
    final resp = await http.post(
      Uri.parse('$_apiBase/auth/login/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username, 'password': password}),
    );
    final data = _decodeResponse(resp) as Map<String, dynamic>;
    await storage.saveParentTokens(
      data['access'] as String,
      data['refresh'] as String,
    );
  }

  Future<void> register({
    required String username,
    required String password,
    required String fullName,
    String email = '',
    String phone = '',
  }) async {
    final resp = await http.post(
      Uri.parse('$_apiBase/auth/register/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'username': username,
        'password': password,
        'full_name': fullName,
        'email': email,
        'phone': phone,
        'language': storage.language,
      }),
    );
    final data = _decodeResponse(resp) as Map<String, dynamic>;
    await storage.saveParentTokens(
      data['access'] as String,
      data['refresh'] as String,
    );
  }

  // --- Children ---

  Future<List<ChildProfile>> getChildren() async {
    final resp = await http.get(
      Uri.parse('$_apiBase/children/'),
      headers: _parentHeaders(),
    );
    final data = _decodeResponse(resp) as List<dynamic>;
    return data
        .map((e) => ChildProfile.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ChildProfile> createChild({required String name, int? age}) async {
    final resp = await http.post(
      Uri.parse('$_apiBase/children/'),
      headers: _parentHeaders(),
      body: jsonEncode({
        'name': name,
        'age': ?age,
      }),
    );
    final data = _decodeResponse(resp) as Map<String, dynamic>;
    return ChildProfile.fromJson(data);
  }

  Future<void> deleteChild(int childId) async {
    final resp = await http.delete(
      Uri.parse('$_apiBase/children/$childId/'),
      headers: _parentHeaders(),
    );
    _decodeResponse(resp);
  }

  // --- Safe Zones ---

  Future<List<SafeZone>> getSafeZones(int childId) async {
    final resp = await http.get(
      Uri.parse('$_apiBase/children/$childId/safe-zones/'),
      headers: _parentHeaders(),
    );
    final data = _decodeResponse(resp) as List<dynamic>;
    return data
        .map((e) => SafeZone.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SafeZone> createSafeZone({
    required int childId,
    required String name,
    required double lat,
    required double lng,
    required int radiusMeters,
  }) async {
    final resp = await http.post(
      Uri.parse('$_apiBase/children/$childId/safe-zones/'),
      headers: _parentHeaders(),
      body: jsonEncode({
        'name': name,
        'center_latitude': lat,
        'center_longitude': lng,
        'radius_meters': radiusMeters,
      }),
    );
    final data = _decodeResponse(resp) as Map<String, dynamic>;
    return SafeZone.fromJson(data);
  }

  Future<void> deleteSafeZone(int zoneId) async {
    final resp = await http.delete(
      Uri.parse('$_apiBase/safe-zones/$zoneId/'),
      headers: _parentHeaders(),
    );
    _decodeResponse(resp);
  }

  // --- Route History ---

  Future<List<LocationPoint>> getHistory(int childId, {String? date}) async {
    final query = date != null ? '?date=$date' : '';
    final resp = await http.get(
      Uri.parse('$_apiBase/children/$childId/history/$query'),
      headers: _parentHeaders(),
    );
    final data = _decodeResponse(resp) as Map<String, dynamic>;
    final points = data['points'] as List<dynamic>? ?? [];
    return points
        .map((e) => LocationPoint.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // --- Alerts ---

  Future<List<AlertItem>> getAlerts({int? childId}) async {
    final query = childId != null ? '?child_id=$childId' : '';
    final resp = await http.get(
      Uri.parse('$_apiBase/alerts/$query'),
      headers: _parentHeaders(),
    );
    final data = _decodeResponse(resp) as List<dynamic>;
    return data
        .map((e) => AlertItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> markAlertRead(int alertId) async {
    final resp = await http.post(
      Uri.parse('$_apiBase/alerts/$alertId/read/'),
      headers: _parentHeaders(),
    );
    _decodeResponse(resp);
  }

  Future<void> markAllAlertsRead() async {
    final resp = await http.post(
      Uri.parse('$_apiBase/alerts/read-all/'),
      headers: _parentHeaders(),
    );
    _decodeResponse(resp);
  }

  // --- Demo Simulation (Parent Trigger) ---

  Future<void> simulateStep(int childId, {bool sos = false}) async {
    final resp = await http.post(
      Uri.parse('$_apiBase/demo/simulate/$childId/'),
      headers: _parentHeaders(),
      body: jsonEncode({'action': sos ? 'sos' : 'move'}),
    );
    _decodeResponse(resp);
  }

  // --- Child Device Endpoints ---

  Future<void> pairChildDevice(String pairingCode) async {
    final resp = await http.post(
      Uri.parse('$_apiBase/device/pair/'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'pairing_code': pairingCode.trim()}),
    );
    final data = _decodeResponse(resp) as Map<String, dynamic>;
    await storage.saveChildSession(
      deviceToken: data['device_token'] as String,
      childName: data['child_name'] as String? ?? '',
      parentName: data['parent_name'] as String? ?? '',
    );
  }

  Future<void> submitChildLocation({
    required double latitude,
    required double longitude,
    double? accuracy,
    double speedKmh = 0.0,
    int? batteryLevel,
    bool isCharging = false,
  }) async {
    final resp = await http.post(
      Uri.parse('$_apiBase/device/location/'),
      headers: _deviceHeaders(),
      body: jsonEncode({
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'speed_kmh': speedKmh,
        'battery_level': batteryLevel,
        'is_charging': isCharging,
      }),
    );
    _decodeResponse(resp);
  }

  Future<void> sendChildSos({double? latitude, double? longitude, String note = ''}) async {
    final resp = await http.post(
      Uri.parse('$_apiBase/device/sos/'),
      headers: _deviceHeaders(),
      body: jsonEncode({
        'latitude': latitude,
        'longitude': longitude,
        'note': note,
      }),
    );
    _decodeResponse(resp);
  }

  Future<void> sendChildCheckIn({double? latitude, double? longitude}) async {
    final resp = await http.post(
      Uri.parse('$_apiBase/device/check-in/'),
      headers: _deviceHeaders(),
      body: jsonEncode({
        'latitude': latitude,
        'longitude': longitude,
      }),
    );
    _decodeResponse(resp);
  }
}
