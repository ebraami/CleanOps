import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:flutter/material.dart';

/// Renders cleanup proof photos from local assets, files, or remote https URLs.
class ProofPhoto extends StatelessWidget {
  const ProofPhoto({
    required this.source,
    required this.label,
    this.caption,
    super.key,
  });

  final String source;
  final String label;
  final String? caption;

  bool get _available => source.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: AppColors.border,
      child: Center(
        child: Text('$label photo unavailable', textAlign: TextAlign.center),
      ),
    );
    final photo = _available
        ? CitizenImage(
            source: source,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => placeholder,
          )
        : placeholder;

    return AspectRatio(
      aspectRatio: 155 / 188,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: AppColors.background, child: photo),
            if (_available)
              Material(
                color: Colors.transparent,
                child: Semantics(
                  button: true,
                  label: 'Open $label photo fullscreen',
                  child: InkWell(
                    onTap: () => _openFullscreen(context),
                  ),
                ),
              ),
            Positioned(
              left: 8,
              bottom: 8,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openFullscreen(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ProofPhotoFullscreen(
          source: source,
          label: label,
          caption: caption,
        ),
      ),
    );
  }
}

class _ProofPhotoFullscreen extends StatefulWidget {
  const _ProofPhotoFullscreen({
    required this.source,
    required this.label,
    required this.caption,
  });

  final String source;
  final String label;
  final String? caption;

  @override
  State<_ProofPhotoFullscreen> createState() => _ProofPhotoFullscreenState();
}

class _ProofPhotoFullscreenState extends State<_ProofPhotoFullscreen> {
  final _transformationController = TransformationController();

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: SafeArea(
      child: Stack(
        children: [
          Positioned.fill(
            top: 56,
            bottom: 84,
            child: Center(
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  transformationController: _transformationController,
                  child: CitizenImage(
                    source: widget.source,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => const Center(
                      child: Text(
                        'Photo unavailable',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 8,
            left: 16,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(18),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(
                widget.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 8,
            child: IconButton(
              tooltip: 'Close photo',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close, color: Colors.white),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.caption?.trim().isNotEmpty == true
                      ? widget.caption!
                      : '${widget.label} photo preview',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Pinch to zoom · Tap to close',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
