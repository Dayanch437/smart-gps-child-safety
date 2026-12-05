import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../l10n/app_strings.dart';
import '../models/tracker_models.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';

const LatLng _ashgabatCenter = LatLng(37.9601, 58.3261);

class ParentHomeScreen extends StatefulWidget {
  final StorageService storage;
  final ApiService api;
  final String lang;
  final ValueChanged<String> onLanguageChanged;
  final VoidCallback onLoggedOut;

  const ParentHomeScreen({
    super.key,
    required this.storage,
    required this.api,
    required this.lang,
    required this.onLanguageChanged,
    required this.onLoggedOut,
  });

  @override
  State<ParentHomeScreen> createState() => _ParentHomeScreenState();
}

class _ParentHomeScreenState extends State<ParentHomeScreen> {
  int _tabIndex = 0;
  bool _loading = true;
  String? _error;

  List<ChildProfile> _children = [];
  int? _selectedChildId;
  List<SafeZone> _safeZones = [];
  List<LocationPoint> _history = [];
  List<AlertItem> _alerts = [];

  final MapController _liveMapController = MapController();
  WebSocketChannel? _wsChannel;
  StreamSubscription? _wsSub;

  ChildProfile? get _selectedChild {
    if (_children.isEmpty) return null;
    for (final c in _children) {
      if (c.id == _selectedChildId) return c;
    }
    return _children.first;
  }

  @override
  void initState() {
    super.initState();
    _loadAll();
    _connectWebSocket();
  }

  @override
  void dispose() {
    _wsSub?.cancel();
    _wsChannel?.sink.close();
    super.dispose();
  }

  void _connectWebSocket() {
    try {
      _wsChannel = WebSocketChannel.connect(widget.api.familyWebSocketUri);
      _wsSub = _wsChannel!.stream.listen(
        (raw) {
          final decoded = jsonDecode(raw as String) as Map<String, dynamic>;
          final event = decoded['event'] as String?;
          final data = decoded['data'] as Map<String, dynamic>? ?? {};

          if (event == 'location_update') {
            final childId = data['child_id'] as int?;
            final lat = (data['latitude'] as num?)?.toDouble();
            final lng = (data['longitude'] as num?)?.toDouble();
            if (childId != null && lat != null && lng != null && mounted) {
              setState(() {
                _children = _children.map((c) {
                  if (c.id != childId) return c;
                  return c.copyWithLocation(
                    latitude: lat,
                    longitude: lng,
                    speedKmh: (data['speed_kmh'] as num?)?.toDouble(),
                    batteryLevel: data['battery_level'] as int?,
                    isCharging: data['is_charging'] as bool?,
                  );
                }).toList();
              });
            }
          } else if (event == 'alert_created') {
            final alert = AlertItem.fromJson(data);
            if (mounted) {
              setState(() {
                _alerts = [alert, ..._alerts];
              });
              if (alert.alertType == 'SOS') {
                _showSosDialog(alert);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(alert.titleFor(widget.lang)),
                    backgroundColor: alert.severity == 'WARNING'
                        ? Colors.orange.shade800
                        : Colors.blue.shade700,
                  ),
                );
              }
            }
          }
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  void _showSosDialog(AlertItem alert) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.red.shade50,
        icon: const Icon(Icons.sos, color: Colors.red, size: 48),
        title: Text(
          alert.titleFor(widget.lang),
          style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
        ),
        content: Text(alert.messageFor(widget.lang)),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(ctx);
              widget.api.markAlertRead(alert.id).catchError((_) {});
              if (alert.latitude != null && alert.longitude != null) {
                setState(() => _tabIndex = 0);
                _liveMapController.move(
                  LatLng(alert.latitude!, alert.longitude!),
                  16,
                );
              }
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final children = await widget.api.getChildren();
      final alerts = await widget.api.getAlerts();
      int? selectedId = _selectedChildId;
      if (children.isNotEmpty && !children.any((c) => c.id == selectedId)) {
        selectedId = children.first.id;
      }

      List<SafeZone> zones = [];
      List<LocationPoint> history = [];
      if (selectedId != null) {
        zones = await widget.api.getSafeZones(selectedId);
        history = await widget.api.getHistory(selectedId);
      }

      if (mounted) {
        setState(() {
          _children = children;
          _selectedChildId = selectedId;
          _safeZones = zones;
          _history = history;
          _alerts = alerts;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectChild(int childId) async {
    setState(() => _selectedChildId = childId);
    try {
      final zones = await widget.api.getSafeZones(childId);
      final history = await widget.api.getHistory(childId);
      if (mounted) {
        setState(() {
          _safeZones = zones;
          _history = history;
        });
      }
    } catch (_) {}
  }

  Future<void> _showAddChildDialog(AppStrings s) async {
    final nameCtrl = TextEditingController();
    final ageCtrl = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.addChild),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: s.childName,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ageCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: s.childAge,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              await widget.api.createChild(
                name: nameCtrl.text.trim(),
                age: int.tryParse(ageCtrl.text.trim()),
              );
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: Text(s.save),
          ),
        ],
      ),
    );
    if (created == true) {
      await _loadAll();
    }
  }

  Future<void> _showAddSafeZoneDialog(AppStrings s, LatLng point) async {
    final child = _selectedChild;
    if (child == null) return;

    final nameCtrl = TextEditingController();
    double radius = 150;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(s.addSafeZone),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: s.safeZoneName,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(s.radiusMeters),
                  Text('${radius.round()} m',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              Slider(
                value: radius,
                min: 50,
                max: 1000,
                divisions: 19,
                onChanged: (v) => setDialogState(() => radius = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                await widget.api.createSafeZone(
                  childId: child.id,
                  name: nameCtrl.text.trim(),
                  lat: point.latitude,
                  lng: point.longitude,
                  radiusMeters: radius.round(),
                );
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: Text(s.save),
            ),
          ],
        ),
      ),
    );
    if (created == true) {
      await _selectChild(child.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.lang);
    final unreadCount = _alerts.where((a) => !a.isRead).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.appTitle),
        actions: [
          IconButton(
            tooltip: s.refresh,
            icon: const Icon(Icons.refresh),
            onPressed: _loadAll,
          ),
          TextButton(
            onPressed: () =>
                widget.onLanguageChanged(widget.lang == 'tk' ? 'en' : 'tk'),
            child: Text(widget.lang == 'tk' ? 'EN' : 'TK'),
          ),
          IconButton(
            tooltip: s.logout,
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await widget.storage.clearParentSession();
              widget.onLoggedOut();
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _loadAll, child: Text(s.refresh)),
                      ],
                    ),
                  ),
                )
              : IndexedStack(
                  index: _tabIndex,
                  children: [
                    _buildLiveMapTab(s),
                    _buildSafeZonesTab(s),
                    _buildHistoryTab(s),
                    _buildAlertsTab(s),
                    _buildChildrenTab(s),
                  ],
                ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.map_outlined), label: s.tabMap),
          NavigationDestination(
              icon: const Icon(Icons.radar_outlined), label: s.tabSafeZones),
          NavigationDestination(icon: const Icon(Icons.route), label: s.tabHistory),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text('$unreadCount'),
              child: const Icon(Icons.notifications_outlined),
            ),
            label: s.tabAlerts,
          ),
          NavigationDestination(icon: const Icon(Icons.people_outline), label: s.tabChildren),
        ],
      ),
    );
  }

  Widget _buildChildChips() {
    if (_children.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        itemCount: _children.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final c = _children[i];
          final selected = c.id == _selectedChild?.id;
          return ChoiceChip(
            label: Text(c.name),
            selected: selected,
            avatar: Icon(
              Icons.circle,
              size: 12,
              color: c.isOnline ? Colors.green : Colors.grey,
            ),
            onSelected: (_) => _selectChild(c.id),
          );
        },
      ),
    );
  }

  Widget _buildLiveMapTab(AppStrings s) {
    final child = _selectedChild;
    if (child == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s.noChildren),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _showAddChildDialog(s),
              icon: const Icon(Icons.add),
              label: Text(s.addChild),
            ),
          ],
        ),
      );
    }

    final center = (child.lastLatitude != null && child.lastLongitude != null)
        ? LatLng(child.lastLatitude!, child.lastLongitude!)
        : _ashgabatCenter;

    return Column(
      children: [
        _buildChildChips(),
        Expanded(
          child: Stack(
            children: [
              FlutterMap(
                mapController: _liveMapController,
                options: MapOptions(
                  initialCenter: center,
                  initialZoom: 15,
                  onTap: (_, latLng) => _showAddSafeZoneDialog(s, latLng),
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'tm.diplom.gps.smart_gps_tracker',
                  ),
                  CircleLayer(
                    circles: _safeZones
                        .map(
                          (z) => CircleMarker(
                            point: LatLng(z.centerLatitude, z.centerLongitude),
                            radius: z.radiusMeters.toDouble(),
                            useRadiusInMeter: true,
                            color: Colors.green.withValues(alpha: 0.18),
                            borderColor: Colors.green.shade700,
                            borderStrokeWidth: 2,
                          ),
                        )
                        .toList(),
                  ),
                  if (child.lastLatitude != null && child.lastLongitude != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: center,
                          width: 90,
                          height: 64,
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.blue.shade700,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  child.name,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              const Icon(Icons.location_pin,
                                  color: Colors.red, size: 36),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              Positioned(
                top: 8,
                left: 12,
                right: 12,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        Icon(
                          child.isOnline ? Icons.wifi : Icons.wifi_off,
                          color: child.isOnline ? Colors.green : Colors.grey,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${child.name} • ${child.isOnline ? s.online : s.offline} • '
                            '${child.lastSpeedKmh.toStringAsFixed(1)} km/h',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (child.batteryLevel != null) ...[
                          Icon(
                            child.batteryLevel! <= 15
                                ? Icons.battery_alert
                                : Icons.battery_std,
                            color: child.batteryLevel! <= 15
                                ? Colors.red
                                : Colors.green,
                            size: 20,
                          ),
                          Text('${child.batteryLevel}%'),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 12,
                left: 12,
                right: 12,
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () async {
                          await widget.api.simulateStep(child.id);
                          await _loadAll();
                        },
                        icon: const Icon(Icons.directions_walk),
                        label: Text(s.simulateStep),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: Colors.red),
                        onPressed: () async {
                          await widget.api.simulateStep(child.id, sos: true);
                          await _loadAll();
                        },
                        icon: const Icon(Icons.sos),
                        label: Text(s.simulateSos),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSafeZonesTab(AppStrings s) {
    final child = _selectedChild;
    return Column(
      children: [
        _buildChildChips(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  s.tapMapForZone,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              if (child != null)
                FilledButton.icon(
                  onPressed: () {
                    final pt = (child.lastLatitude != null &&
                            child.lastLongitude != null)
                        ? LatLng(child.lastLatitude!, child.lastLongitude!)
                        : _ashgabatCenter;
                    _showAddSafeZoneDialog(s, pt);
                  },
                  icon: const Icon(Icons.add),
                  label: Text(s.addSafeZone),
                ),
            ],
          ),
        ),
        Expanded(
          child: _safeZones.isEmpty
              ? Center(child: Text(s.noSafeZones))
              : ListView.builder(
                  itemCount: _safeZones.length,
                  itemBuilder: (_, i) {
                    final z = _safeZones[i];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: z.isChildInside == true
                            ? Colors.green.shade100
                            : Colors.orange.shade100,
                        child: Icon(
                          Icons.shield,
                          color: z.isChildInside == true
                              ? Colors.green.shade800
                              : Colors.orange.shade800,
                        ),
                      ),
                      title: Text(z.name),
                      subtitle: Text(
                        '${z.radiusMeters}m • '
                        '${z.isChildInside == true ? s.insideZone : s.outsideZone}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () async {
                          await widget.api.deleteSafeZone(z.id);
                          if (child != null) await _selectChild(child.id);
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildHistoryTab(AppStrings s) {
    final points = _history.map((p) => LatLng(p.latitude, p.longitude)).toList();
    return Column(
      children: [
        _buildChildChips(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${points.length} ${s.pointsRecorded}'),
              TextButton.icon(
                onPressed: _loadAll,
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(s.refresh),
              ),
            ],
          ),
        ),
        Expanded(
          child: points.isEmpty
              ? Center(child: Text(s.noHistory))
              : FlutterMap(
                  options: MapOptions(
                    initialCenter: points.last,
                    initialZoom: 15,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'tm.diplom.gps.smart_gps_tracker',
                    ),
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: points,
                          strokeWidth: 4,
                          color: Colors.blue.shade700,
                        ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: points.first,
                          width: 30,
                          height: 30,
                          child: const Icon(Icons.play_circle, color: Colors.green),
                        ),
                        Marker(
                          point: points.last,
                          width: 32,
                          height: 32,
                          child: const Icon(Icons.flag, color: Colors.red),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildAlertsTab(AppStrings s) {
    return Column(
      children: [
        if (_alerts.any((a) => !a.isRead))
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () async {
                await widget.api.markAllAlertsRead();
                await _loadAll();
              },
              icon: const Icon(Icons.done_all),
              label: Text(s.markAllRead),
            ),
          ),
        Expanded(
          child: _alerts.isEmpty
              ? Center(child: Text(s.noAlerts))
              : ListView.separated(
                  itemCount: _alerts.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final a = _alerts[i];
                    final color = a.severity == 'CRITICAL'
                        ? Colors.red
                        : a.severity == 'WARNING'
                            ? Colors.orange.shade800
                            : Colors.blue.shade700;
                    return ListTile(
                      tileColor: a.isRead ? null : color.withValues(alpha: 0.06),
                      leading: CircleAvatar(
                        backgroundColor: color.withValues(alpha: 0.15),
                        child: Icon(
                          a.alertType == 'SOS'
                              ? Icons.sos
                              : a.alertType == 'LOW_BATTERY'
                                  ? Icons.battery_alert
                                  : a.alertType == 'HIGH_SPEED'
                                      ? Icons.speed
                                      : Icons.notifications_active,
                          color: color,
                        ),
                      ),
                      title: Text(
                        a.titleFor(widget.lang),
                        style: TextStyle(
                          fontWeight:
                              a.isRead ? FontWeight.normal : FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(a.messageFor(widget.lang)),
                      onTap: () async {
                        if (!a.isRead) {
                          await widget.api.markAlertRead(a.id);
                          await _loadAll();
                        }
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildChildrenTab(AppStrings s) {
    return Scaffold(
      body: _children.isEmpty
          ? Center(child: Text(s.noChildren))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _children.length,
              itemBuilder: (_, i) {
                final c = _children[i];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Text(c.name.isNotEmpty ? c.name[0].toUpperCase() : '?'),
                    ),
                    title: Text(c.name),
                    subtitle: Text(
                      '${s.pairingCode}: ${c.pairingCode} • '
                      '${c.isPaired ? s.paired : s.notPaired}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        await widget.api.deleteChild(c.id);
                        await _loadAll();
                      },
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddChildDialog(s),
        icon: const Icon(Icons.person_add),
        label: Text(s.addChild),
      ),
    );
  }
}
