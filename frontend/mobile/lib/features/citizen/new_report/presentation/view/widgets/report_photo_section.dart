import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/shared/presentation/widgets/citizen_image.dart';
import 'package:flutter/material.dart';

class ReportPhotoSection extends StatelessWidget {
  const ReportPhotoSection({
    required this.photo,
    required this.uploading,
    required this.enabled,
    required this.onSelect,
    required this.onRemove,
    super.key,
  });

  final String? photo;
  final bool uploading;
  final bool enabled;
  final ValueChanged<String> onSelect;
  final VoidCallback onRemove;

  static const samples = [
    'assets/images/figma/citizen_report_nasr.png',
    'assets/images/figma/citizen_report_makram.png',
    'assets/images/figma/citizen_report_tahrir.png',
  ];

  Future<void> _choose(BuildContext context, String action) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text('$action · local sample')),
            for (final asset in samples)
              ListTile(
                leading: Image.asset(
                  asset,
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                ),
                title: Text('Sample ${samples.indexOf(asset) + 1}'),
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
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.orange.withValues(alpha: .55)),
          ),
          child: Column(
            children: [
              const CircleAvatar(
                backgroundColor: AppColors.orangeBadgeFill,
                child: Icon(Icons.camera_alt_outlined, color: AppColors.orange),
              ),
              const SizedBox(height: 6),
              Text(
                'Add a photo of the waste',
                style: AppTextStyles.secondaryButton,
              ),
              Text('Required · JPG or PNG', style: AppTextStyles.caption),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.orange,
                      ),
                      onPressed: enabled
                          ? () => _choose(context, 'Take Photo')
                          : null,
                      child: const Text('Take Photo'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: enabled
                          ? () => _choose(context, 'From Gallery')
                          : null,
                      child: const Text('From Gallery'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        )
      else
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CitizenImage(
                  source: photo!,
                  width: double.infinity,
                  height: 126,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox(
                    height: 126,
                    width: double.infinity,
                    child: ColoredBox(
                      color: AppColors.inputBorder,
                      child: Icon(Icons.image_outlined, color: AppColors.muted),
                    ),
                  ),
                ),
              ),
              if (uploading)
                const LinearProgressIndicator()
              else
                Text('Photo ready', style: AppTextStyles.caption),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: enabled
                        ? () => _choose(context, 'Change Photo')
                        : null,
                    child: const Text('Change'),
                  ),
                  TextButton(
                    onPressed: enabled ? onRemove : null,
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ],
          ),
        ),
      if (uploading && photo == null) const LinearProgressIndicator(),
    ],
  );
}
