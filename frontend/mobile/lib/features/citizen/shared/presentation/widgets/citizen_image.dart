import 'package:flutter/material.dart';

/// Displays either a remote HTTP(S) image URL or a bundled asset path.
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

  @override
  Widget build(BuildContext context) {
    if (isNetworkUrl(source)) {
      return Image.network(
        source.trim(),
        width: width,
        height: height,
        fit: fit,
        cacheWidth: cacheWidth,
        filterQuality: filterQuality,
        errorBuilder: errorBuilder,
      );
    }
    return Image.asset(
      source,
      width: width,
      height: height,
      fit: fit,
      cacheWidth: cacheWidth,
      filterQuality: filterQuality,
      errorBuilder: errorBuilder,
    );
  }
}
