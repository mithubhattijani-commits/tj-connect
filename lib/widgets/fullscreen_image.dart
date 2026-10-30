import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Tap-to-open fullscreen photo viewer with pinch-to-zoom.
class FullscreenImage extends StatelessWidget {
  const FullscreenImage({super.key, required this.imageUrl, this.heroTag});

  final String imageUrl;
  final String? heroTag;

  static void open(BuildContext context, String imageUrl, {String? heroTag}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FullscreenImage(
          imageUrl: imageUrl,
          heroTag: heroTag,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final image = InteractiveViewer(
      minScale: 0.5,
      maxScale: 4,
      child: Center(
        child: CachedNetworkImage(
          imageUrl: imageUrl,
          fit: BoxFit.contain,
          placeholder: (_, _) => const CircularProgressIndicator(),
          errorWidget: (_, _, _) => const Icon(
            Icons.broken_image,
            color: Colors.white54,
            size: 64,
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: heroTag == null
          ? image
          : Hero(tag: heroTag!, child: image),
    );
  }
}
