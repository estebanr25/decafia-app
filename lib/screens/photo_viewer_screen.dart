import 'package:flutter/material.dart';

import '../copy/strings.dart';
import '../models/diagnosis.dart';
import '../services/photo_store.dart';
import '../theme/tokens.dart';
import '../widgets/detection_overlay.dart';

/// Full-screen photo with pinch-to-zoom; boxes carry "Clase 0,87" labels and
/// keep a constant on-screen size while zooming.
class PhotoViewerScreen extends StatefulWidget {
  const PhotoViewerScreen({super.key, required this.diagnosis});

  final Diagnosis diagnosis;

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  final _transform = TransformationController();
  double _zoom = 1;
  bool _boxes = true;

  @override
  void initState() {
    super.initState();
    _transform.addListener(() {
      final z = _transform.value.getMaxScaleOnAxis();
      if ((z - _zoom).abs() > 0.01) setState(() => _zoom = z);
    });
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.diagnosis;
    final hasBoxes = d.detections.isNotEmpty;
    final size =
        (d.imageWidth != null && d.imageHeight != null)
            ? Size(d.imageWidth!.toDouble(), d.imageHeight!.toDouble())
            : null;
    return Scaffold(
      backgroundColor: Tokens.ink,
      appBar: AppBar(
        backgroundColor: Tokens.ink,
        foregroundColor: Tokens.paper,
        iconTheme: const IconThemeData(color: Tokens.paper),
        titleTextStyle: Theme.of(context).textTheme.titleLarge?.copyWith(color: Tokens.paper),
        title: const Text(S.viewerTitle),
        actions: [
          if (hasBoxes)
            IconButton(
              color: Tokens.paper,
              tooltip: _boxes ? S.viewerHideBoxes : S.viewerShowBoxes,
              onPressed: () => setState(() => _boxes = !_boxes),
              icon: Icon(_boxes ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            ),
        ],
      ),
      body: InteractiveViewer(
        transformationController: _transform,
        minScale: 1,
        maxScale: 8,
        child: SizedBox.expand(
          child: Hero(
            tag: 'photo-${d.id}',
            child: DetectionImage(
              file: PhotoStore.instance.fileFor(d.imagePath),
              detections: d.detections,
              imageSize: size,
              showBoxes: _boxes,
              showLabels: true,
              zoom: _zoom,
            ),
          ),
        ),
      ),
    );
  }
}
