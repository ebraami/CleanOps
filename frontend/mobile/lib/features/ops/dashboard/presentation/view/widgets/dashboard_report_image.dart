import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:flutter/material.dart';

/// Renders report preview photos from either bundled assets or remote https URLs.
class DashboardReportImage extends StatelessWidget {
  const DashboardReportImage({
    required this.source,
    required this.width,
    required this.height,
    super.key,
  });
  final String source;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fallback = SizedBox(
      width: width,
      height: height,
      child: const Center(child: Icon(Icons.image_not_supported_outlined)),
    );
    if (source.trim().isEmpty) return fallback;
    return CitizenImage(
      source: source,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
