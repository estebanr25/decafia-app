import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/log.dart';

/// Coordinates of one fix.
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);
  final double latitude;
  final double longitude;
}

enum LocationAccess { granted, denied, deniedForever, serviceDisabled }

/// GPS access that never blocks an analysis and never shows the system
/// permission prompt without the app's own explanation first.
class LocationService {
  static const _rationaleKey = 'location_rationale_shown';

  static Future<LocationAccess> access() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.serviceDisabled;
    return switch (await Geolocator.checkPermission()) {
      LocationPermission.always || LocationPermission.whileInUse => LocationAccess.granted,
      LocationPermission.deniedForever => LocationAccess.deniedForever,
      _ => LocationAccess.denied,
    };
  }

  /// Whether the in-app explanation was already shown (Android cannot tell
  /// "never asked" from "denied once", so the app remembers it).
  static Future<bool> rationaleShown() async =>
      (await SharedPreferences.getInstance()).getBool(_rationaleKey) ?? false;

  static Future<void> markRationaleShown() async =>
      (await SharedPreferences.getInstance()).setBool(_rationaleKey, true);

  /// Shows the system prompt. Call only after the in-app explanation.
  static Future<LocationAccess> request() async {
    final result = await Geolocator.requestPermission();
    return switch (result) {
      LocationPermission.always || LocationPermission.whileInUse => LocationAccess.granted,
      LocationPermission.deniedForever => LocationAccess.deniedForever,
      _ => LocationAccess.denied,
    };
  }

  /// One fix, or null on any failure or after [timeout]. Never requests
  /// permission.
  static Future<GeoPoint?> currentPosition(
      {Duration timeout = const Duration(seconds: 15)}) async {
    try {
      if (await access() != LocationAccess.granted) return null;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(accuracy: LocationAccuracy.high, timeLimit: timeout),
      );
      return GeoPoint(pos.latitude, pos.longitude);
    } catch (e) {
      appLog('GPS', 'no fix: $e');
      return null;
    }
  }
}
