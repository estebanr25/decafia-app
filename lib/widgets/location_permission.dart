import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart' show openAppSettings;

import '../copy/strings.dart';
import '../services/location_service.dart';

/// In-app explanation shown before the first system location prompt.
Future<bool> showLocationRationale(BuildContext context) async {
  final allow = await showDialog<bool>(
    context: context,
    builder:
        (ctx) => AlertDialog(
          icon: const Icon(Icons.location_on_outlined),
          title: const Text(S.locRationaleTitle),
          content: const Text(S.locRationaleBody),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text(S.locRationaleNo)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text(S.locRationaleYes)),
          ],
        ),
  );
  await LocationService.markRationaleShown();
  return allow == true;
}

/// For automatic use (each analysis): explains once, asks once, never nags.
Future<bool> locationAllowedQuietly(BuildContext context) async {
  final access = await LocationService.access();
  if (access == LocationAccess.granted) return true;
  if (access != LocationAccess.denied || await LocationService.rationaleShown()) return false;
  if (!context.mounted) return false;
  if (!await showLocationRationale(context)) return false;
  return await LocationService.request() == LocationAccess.granted;
}

/// For an explicit user action (e.g. "Mi ubicación" on the map).
Future<bool> locationAllowedOnRequest(BuildContext context) async {
  final access = await LocationService.access();
  switch (access) {
    case LocationAccess.granted:
      return true;
    case LocationAccess.serviceDisabled:
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(S.locGpsOff)));
      }
      return false;
    case LocationAccess.deniedForever:
      if (context.mounted) await _showOpenSettings(context);
      return false;
    case LocationAccess.denied:
      if (!await LocationService.rationaleShown()) {
        if (!context.mounted || !await showLocationRationale(context)) return false;
      }
      return await LocationService.request() == LocationAccess.granted;
  }
}

Future<void> _showOpenSettings(BuildContext context) => showDialog<void>(
  context: context,
  builder:
      (ctx) => AlertDialog(
        icon: const Icon(Icons.location_off_outlined),
        title: const Text(S.locBlockedTitle),
        content: const Text(S.locBlockedBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text(S.cancel)),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              openAppSettings();
            },
            child: const Text(S.locBlockedOpen),
          ),
        ],
      ),
);
