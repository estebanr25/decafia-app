import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../app_info.dart';
import '../content/leaf_classes.dart';
import '../copy/strings.dart';
import '../models/diagnosis.dart';
import '../providers/diagnosis_provider.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/legacy_badge.dart';
import '../widgets/links.dart';
import '../widgets/location_permission.dart';
import 'result_screen.dart';

// Colombia, before there is any analysis with a location.
const LatLng _kDefaultCenter = LatLng(4.5709, -74.2973);
const double _kDefaultZoom = 6;
const double _kDiagnosisZoom = 12;

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _mapController = MapController();
  LatLng? _me;
  bool _locating = false;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    // This tab is built at app start, so it must never trigger a permission
    // prompt: it only shows the position if location is already allowed.
    WidgetsBinding.instance.addPostFrameCallback((_) => _locate());
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() => _locating = true);
    final pos = await LocationService.currentPosition(timeout: const Duration(seconds: 10));
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (pos != null) _me = LatLng(pos.latitude, pos.longitude);
    });
  }

  Future<void> _centerOnMe() async {
    if (_me == null) {
      if (!await locationAllowedOnRequest(context)) return;
      await _locate();
    }
    if (_me != null && mounted) _mapController.move(_me!, 15);
  }

  void _fit(List<Diagnosis> points) {
    if (points.isEmpty) return;
    if (points.length == 1) {
      _mapController.move(LatLng(points.first.latitude!, points.first.longitude!), 15);
      return;
    }
    _mapController.fitCamera(
      CameraFit.coordinates(
        coordinates: [for (final d in points) LatLng(d.latitude!, d.longitude!)],
        padding: const EdgeInsets.fromLTRB(48, 48, 48, 140),
        maxZoom: 17,
      ),
    );
  }

  void _showSheet(Diagnosis d) {
    final tt = Theme.of(context).textTheme;
    final best = d.maxConfByClass;
    final keys = best.keys.toList()..sort((a, b) => best[b]!.compareTo(best[a]!));
    showModalBottomSheet<void>(
      context: context,
      builder:
          (ctx) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Tokens.s4, 0, Tokens.s4, Tokens.s4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (!d.isNoDetection) ...[
                        for (final k in keys) ...[ClassSwatch(k, size: 14), const SizedBox(width: 4)],
                      ],
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          d.isNoDetection ? S.noneName : keys.map(className).join(' · '),
                          style: tt.titleLarge,
                        ),
                      ),
                      if (!d.isNoDetection) Text(fmtConf(d.confidence), style: monoStyle(17)),
                      if (d.isLegacy) ...[const SizedBox(width: Tokens.s2), const LegacyBadge()],
                    ],
                  ),
                  const SizedBox(height: Tokens.s2),
                  Text(
                    '${d.latitude!.toStringAsFixed(5)}, ${d.longitude!.toStringAsFixed(5)}',
                    style: monoStyle(13, color: Tokens.ink2),
                  ),
                  if (d.hasLegacyFallbackLocation)
                    Padding(
                      padding: const EdgeInsets.only(top: Tokens.s1),
                      child: Text(S.mapFake, style: tt.bodyMedium?.copyWith(color: Tokens.ink2)),
                    ),
                  const SizedBox(height: Tokens.s4),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResultScreen(diagnosis: d)));
                      },
                      child: const Text(S.mapDetail),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DiagnosisProvider>();
    final points = provider.historyWithLocation;
    final tt = Theme.of(context).textTheme;
    final center = points.isNotEmpty ? LatLng(points.first.latitude!, points.first.longitude!) : _me ?? _kDefaultCenter;

    return Scaffold(
      appBar: AppBar(
        title: const Text(S.mapTitle),
        actions: [
          if (points.isNotEmpty)
            IconButton(tooltip: S.mapFit, icon: const Icon(Icons.fit_screen_outlined), onPressed: () => _fit(points)),
          IconButton(
            tooltip: S.mapMe,
            onPressed: _centerOnMe,
            icon:
                _locating
                    ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.my_location),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: center,
              initialZoom: points.isNotEmpty ? _kDiagnosisZoom : _kDefaultZoom,
              backgroundColor: Tokens.paper2,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: kApplicationId,
                errorTileCallback: (_, __, ___) {
                  if (!_offline && mounted) setState(() => _offline = true);
                },
              ),
              if (_me != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _me!,
                      width: 22,
                      height: 22,
                      child: Semantics(
                        label: S.mapMe,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Tokens.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Tokens.white, width: 3),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  for (final d in points)
                    Marker(
                      point: LatLng(d.latitude!, d.longitude!),
                      width: Tokens.touch,
                      height: Tokens.touch,
                      child: _Pin(diagnosis: d, onTap: () => _showSheet(d)),
                    ),
                ],
              ),
              RichAttributionWidget(
                alignment: AttributionAlignment.bottomLeft,
                showFlutterMapAttribution: false,
                attributions: [
                  TextSourceAttribution(
                    '© OpenStreetMap',
                    onTap: () => openExternal('https://www.openstreetmap.org/copyright'),
                  ),
                ],
              ),
            ],
          ),
          if (_offline)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Material(
                color: Tokens.ink,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Tokens.s4, vertical: Tokens.s3),
                  child: Text(S.mapOffline, style: tt.bodyMedium?.copyWith(color: Tokens.paper)),
                ),
              ),
            ),
          if (points.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(Tokens.s5),
                child: Panel(
                  child: EmptyState(icon: Icons.location_off_outlined, title: S.mapEmptyTitle, body: S.mapEmptyBody),
                ),
              ),
            ),
          if (points.isNotEmpty) const Positioned(top: Tokens.s3, right: Tokens.s3, child: _Legend()),
        ],
      ),
    );
  }
}

/// Square pin in the class colour (multi-class: strongest class); "Sin
/// detecciones" in ink; legacy fallback points faded with a "?".
class _Pin extends StatelessWidget {
  const _Pin({required this.diagnosis, required this.onTap});

  final Diagnosis diagnosis;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = diagnosis;
    final key = d.displayKey;
    final fake = d.hasLegacyFallbackLocation;
    final c = leafClass(key);
    final fill = c?.color ?? Tokens.ink2;
    final label = d.isNoDetection ? S.noneName : className(key);
    return Semantics(
      button: true,
      label: fake ? '$label. ${S.mapFake}' : label,
      child: GestureDetector(
        onTap: onTap,
        child: Center(
          child: Opacity(
            opacity: fake ? 0.5 : 1,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(Tokens.radius),
                border: Border.all(color: Tokens.white, width: 2),
                boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 3, offset: Offset(0, 1))],
              ),
              alignment: Alignment.center,
              child: fake ? Icon(Icons.question_mark, size: 14, color: c?.onColor ?? Tokens.white) : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    Widget row(Widget swatch, String name) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [swatch, const SizedBox(width: 6), Text(name, style: tt.bodySmall)],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Tokens.s2, vertical: Tokens.s1),
      decoration: BoxDecoration(
        color: Tokens.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(Tokens.radius),
        border: Border.all(color: Tokens.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final c in kLeafClasses) row(ClassSwatch(c.key), c.name),
          row(Container(width: 12, height: 12, color: Tokens.ink2), S.noneName),
        ],
      ),
    );
  }
}
