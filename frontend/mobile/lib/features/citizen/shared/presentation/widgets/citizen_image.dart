import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Displays a remote HTTP(S) URL, a local device file path, or a bundled asset.
class CitizenImage extends StatelessWidget {
  const CitizenImage({
    required this.source,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.filterQuality = FilterQuality.medium,
    this.errorBuilder,
    super.key,
  });

  final String source;
  final double? width;
  final double? height;
  final BoxFit fit;
  final int? cacheWidth;
  final FilterQuality filterQuality;
  final ImageErrorWidgetBuilder? errorBuilder;

  static bool isNetworkUrl(String value) {
    final trimmed = value.trim().toLowerCase();
    return trimmed.startsWith('https://') || trimmed.startsWith('http://');
  }

  static bool isAssetPath(String value) {
    final trimmed = value.trim();
    return trimmed.startsWith('assets/') || trimmed.startsWith('packages/');
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = source.trim();
    if (isNetworkUrl(trimmed)) {
      return Image.network(
        trimmed,
        width: width,
        height: height,
        fit: fit,
        cacheWidth: cacheWidth,
        filterQuality: filterQuality,
        errorBuilder: errorBuilder,
      );
    }
    if (!isAssetPath(trimmed) && !kIsWeb) {
      return Image.file(
        File(trimmed),
        width: width,
        height: height,
        fit: fit,
        cacheWidth: cacheWidth,
        filterQuality: filterQuality,
        errorBuilder: errorBuilder,
      );
    }
    return Image.asset(
      trimmed,
      width: width,
      height: height,
      fit: fit,
      cacheWidth: cacheWidth,
      filterQuality: filterQuality,
      errorBuilder: errorBuilder,
    );
  }
}
