import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import '../api/api_client.dart';
import '../../config/app_config.dart';

class LocationController with WidgetsBindingObserver {
  final ApiClient api;
  final String vendorId;

  Timer? _timer;
  bool _running = false;
  DateTime? _lastSentUtc;

  LocationController({required this.api, required this.vendorId});

  bool get isRunning => _running;
  DateTime? get lastSentUtc => _lastSentUtc;

  Future<bool> _ensurePermission() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) return false;

    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      return false;
    }
    return true;
  }

  Future<void> start() async {
    if (_running) return;
    _running = true;
    WidgetsBinding.instance.addObserver(this);

    final ok = await _ensurePermission();
    if (!ok) {
      _running = false;
      WidgetsBinding.instance.removeObserver(this);
      return;
    }

    await _sendOnce();

    _timer?.cancel();
    _timer = Timer.periodic(AppConfig.locationInterval, (_) async {
      await _sendOnce();
    });
  }

  Future<void> stop() async {
    _running = false;
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  Future<void> _sendOnce() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 12),
      );

      await api.postVendorLocation(vendorId, {
        'lat': pos.latitude,
        'lng': pos.longitude,
        'accuracy': pos.accuracy,
        'captured_at': DateTime.now().toUtc().toIso8601String(),
      });

      _lastSentUtc = DateTime.now().toUtc();
    } catch (_) {
      // silencioso (no spamear la UI)
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_running) return;

    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _timer?.cancel();
      _timer = null;
    } else if (state == AppLifecycleState.resumed) {
      _timer?.cancel();
      _timer = Timer.periodic(AppConfig.locationInterval, (_) async {
        await _sendOnce();
      });
      _sendOnce();
    }
  }
}
