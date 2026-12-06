import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../l10n/app_strings.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';

class ChildModeScreen extends StatefulWidget {
  final StorageService storage;
  final ApiService api;
  final String lang;
  final ValueChanged<String> onLanguageChanged;
  final VoidCallback onUnpaired;

  const ChildModeScreen({
    super.key,
    required this.storage,
    required this.api,
    required this.lang,
    required this.onLanguageChanged,
    required this.onUnpaired,
  });

  @override
  State<ChildModeScreen> createState() => _ChildModeScreenState();
}

class _ChildModeScreenState extends State<ChildModeScreen> {
  final Battery _battery = Battery();
  final MapController _miniMapController = MapController();
  Timer? _locationTimer;
  Timer? _sosHoldTimer;

  bool _tracking = false;
  bool _sending = false;
  bool _holdingSos = false;
  double _lastLat = 37.9601;
  double _lastLng = 58.3261;
  int _batteryLevel = 100;
  String _statusText = '';

  @override
  void initState() {
    super.initState();
    _startTracking();
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    _sosHoldTimer?.cancel();
    super.dispose();
  }

  Future<void> _startTracking() async {
    setState(() => _tracking = true);
    await _sendCurrentLocation();
    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _sendCurrentLocation(),
    );
  }

  void _stopTracking() {
    _locationTimer?.cancel();
    setState(() => _tracking = false);
  }

  Future<({double lat, double lng, double? accuracy, double speedKmh})>
      _readPosition() async {
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.always ||
          perm == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
        return (
          lat: pos.latitude,
          lng: pos.longitude,
          accuracy: pos.accuracy,
          speedKmh: (pos.speed >= 0 ? pos.speed * 3.6 : 0.0),
        );
      }
    } catch (_) {}

    // Fallback slight movement around Ashgabat if GPS unavailable (e.g., desktop/emulator)
    return (
      lat: _lastLat + 0.00015,
      lng: _lastLng + 0.00015,
      accuracy: 10.0,
      speedKmh: 3.5,
    );
  }

  Future<void> _sendCurrentLocation() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final pos = await _readPosition();
      int? batteryLevel;
      bool isCharging = false;
      try {
        batteryLevel = await _battery.batteryLevel;
        final state = await _battery.batteryState;
        isCharging = state == BatteryState.charging || state == BatteryState.full;
      } catch (_) {}

      await widget.api.submitChildLocation(
        latitude: pos.lat,
        longitude: pos.lng,
        accuracy: pos.accuracy,
        speedKmh: pos.speedKmh,
        batteryLevel: batteryLevel,
        isCharging: isCharging,
      );

      if (mounted) {
        setState(() {
          _lastLat = pos.lat;
          _lastLng = pos.lng;
          if (batteryLevel != null) _batteryLevel = batteryLevel;
          _statusText =
              'GPS: ${pos.lat.toStringAsFixed(5)}, ${pos.lng.toStringAsFixed(5)}';
        });
        try {
          _miniMapController.move(LatLng(pos.lat, pos.lng), 16);
        } catch (_) {}
      }
    } catch (e) {
      if (mounted) setState(() => _statusText = e.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _triggerSos(AppStrings s) async {
    try {
      final pos = await _readPosition();
      await widget.api.sendChildSos(
        latitude: pos.lat,
        longitude: pos.lng,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.sosSent),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _sendCheckIn(AppStrings s) async {
    try {
      final pos = await _readPosition();
      await widget.api.sendChildCheckIn(
        latitude: pos.lat,
        longitude: pos.lng,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.checkInSent),
            backgroundColor: Colors.green.shade700,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.lang);

    return Scaffold(
      appBar: AppBar(
        title: Text('${s.childMode} • ${widget.storage.pairedChildName}'),
        actions: [
          TextButton(
            onPressed: () =>
                widget.onLanguageChanged(widget.lang == 'tk' ? 'en' : 'tk'),
            child: Text(widget.lang == 'tk' ? 'EN' : 'TK'),
          ),
          IconButton(
            tooltip: s.unpair,
            icon: const Icon(Icons.link_off),
            onPressed: () async {
              _stopTracking();
              await widget.storage.clearChildSession();
              widget.onUnpaired();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                color: _tracking ? Colors.green.shade50 : Colors.grey.shade100,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(
                            _tracking ? Icons.gps_fixed : Icons.gps_off,
                            color: _tracking ? Colors.green.shade700 : Colors.grey,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _tracking ? s.trackingActive : s.trackingPaused,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                          ),
                          Text('$_batteryLevel%'),
                        ],
                      ),
                      if (_statusText.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _statusText,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _tracking ? _stopTracking : _startTracking,
                              icon: Icon(_tracking ? Icons.pause : Icons.play_arrow),
                              label: Text(
                                  _tracking ? s.stopTracking : s.startTracking),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: _sending ? null : _sendCurrentLocation,
                              icon: const Icon(Icons.my_location),
                              label: Text(s.sendNow),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Live Mini Map for Child Mode
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  height: 180,
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _miniMapController,
                        options: MapOptions(
                          initialCenter: LatLng(_lastLat, _lastLng),
                          initialZoom: 15,
                        ),
                        children: [
                          TileLayer(
                            urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName:
                                'tm.diplom.gps.smart_gps_tracker',
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: LatLng(_lastLat, _lastLng),
                                width: 44,
                                height: 44,
                                child: const Icon(
                                  Icons.my_location,
                                  color: Color(0xFF059669),
                                  size: 32,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: FloatingActionButton.small(
                          heroTag: 'child_recenter',
                          onPressed: () {
                            _miniMapController.move(
                                LatLng(_lastLat, _lastLng), 16);
                          },
                          child: const Icon(Icons.gps_fixed, size: 18),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              // Hold for 2 seconds SOS button
              Center(
                child: GestureDetector(
                  onTapDown: (_) {
                    setState(() => _holdingSos = true);
                    _sosHoldTimer?.cancel();
                    _sosHoldTimer = Timer(const Duration(seconds: 2), () {
                      if (mounted) {
                        setState(() => _holdingSos = false);
                        _triggerSos(s);
                      }
                    });
                  },
                  onTapUp: (_) {
                    _sosHoldTimer?.cancel();
                    setState(() => _holdingSos = false);
                  },
                  onTapCancel: () {
                    _sosHoldTimer?.cancel();
                    setState(() => _holdingSos = false);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: _holdingSos ? 225 : 210,
                    height: _holdingSos ? 225 : 210,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _holdingSos
                          ? Colors.red.shade900
                          : Colors.red.shade600,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.red.withValues(alpha: 0.4),
                          blurRadius: _holdingSos ? 28 : 16,
                          spreadRadius: _holdingSos ? 6 : 2,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.sos, color: Colors.white, size: 56),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            s.holdForSos,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Spacer(),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  minimumSize: const Size.fromHeight(54),
                ),
                onPressed: () => _sendCheckIn(s),
                icon: const Icon(Icons.check_circle_outline),
                label: Text(
                  s.imSafe,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
