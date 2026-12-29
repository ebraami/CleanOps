import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/photo_picker_service.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:flutter/material.dart';

class ReportPhotoSection extends StatelessWidget {
  const ReportPhotoSection({
    required this.photo,
    required this.uploading,
    required this.enabled,
    required this.onSelect,
    required this.onRemove,
    this.onPickSource,
    this.errorMessage,
    super.key,
  });

  final String? photo;
  final bool uploading;
  final bool enabled;
  final ValueChanged<String> onSelect;
  final ValueChanged<PhotoSource>? onPickSource;
  final VoidCallback onRemove;
  final String? errorMessage;

  Future<void> _handleSource(BuildContext context, PhotoSource source) async {
    if (onPickSource != null) {
      onPickSource!(source);
      return;
    }
    // Fallback dialog only when a native picker is not wired (e.g. legacy tests).
    const samples = [
      'assets/images/figma/citizen_report_nasr.png',
      'assets/images/figma/citizen_report_makram.png',
      'assets/images/figma/citizen_report_tahrir.png',
    ];
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Select Photo')),
            for (final asset in samples)
              ListTile(
                leading: Image.asset(
                  asset,
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                ),
                title: Text('Photo ${samples.indexOf(asset) + 1}'),
                onTap: () => Navigator.pop(context, asset),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
    if (selected != null && context.mounted) onSelect(selected);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('WASTE PHOTO · REQUIRED', style: AppTextStyles.sectionLabel),
      const SizedBox(height: 8),
      if (photo == null)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: errorMessage != null
                  ? AppColors.error
                  : AppColors.orange.withValues(alpha: .55),
            ),
          ),
          child: Column(
            children: [
              const CircleAvatar(
                backgroundColor: AppColors.orangeBadgeFill,
                child: Icon(Icons.camera_alt_outlined, color: AppColors.orange),
              ),
              const SizedBox(height: 8),
              Text(
                'Capture or choose a photo',
                style: AppTextStyles.secondaryButton,
              ),
              const SizedBox(height: 2),
              Text('Required · JPG or PNG', style: AppTextStyles.caption),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.orange,
                        foregroundColor: AppColors.navyDeep,
                      ),
                      onPressed: enabled
                          ? () => _handleSource(context, PhotoSource.camera)
                          : null,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: const Text('Take Photo'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: enabled
                          ? () => _handleSource(context, PhotoSource.gallery)
                          : null,
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('From Gallery'),
                    ),
                  ),
                ],
              ),
              if (uploading) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(color: AppColors.orange),
              ],
            ],
          ),
        )
      else
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.inputBorder),
          ),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CitizenImage(
                  source: photo!,
                  width: double.infinity,
                  height: 180,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox(
                    height: 180,
                    width: double.infinity,
                    child: ColoredBox(
                      color: AppColors.inputBorder,
                      child: Icon(Icons.image_outlined, color: AppColors.muted),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (uploading)
                const LinearProgressIndicator(color: AppColors.orange)
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      size: 16,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      CitizenImage.isNetworkUrl(photo!)
                          ? 'Current report photo'
                          : 'Photo ready to upload',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: enabled
                        ? () => _handleSource(context, PhotoSource.camera)
                        : null,
                    icon: const Icon(Icons.photo_camera_outlined, size: 16),
                    label: const Text('Retake'),
                  ),
                  TextButton.icon(
                    onPressed: enabled
                        ? () => _handleSource(context, PhotoSource.gallery)
                        : null,
                    icon: const Icon(Icons.photo_library_outlined, size: 16),
                    label: const Text('Gallery'),
                  ),
                  TextButton(
                    onPressed: enabled ? onRemove : null,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                    ),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ],
          ),
        ),
      if (errorMessage != null) ...[
        const SizedBox(height: 8),
        Text(errorMessage!, style: AppTextStyles.helperError),
      ],
    ],
  );
}
