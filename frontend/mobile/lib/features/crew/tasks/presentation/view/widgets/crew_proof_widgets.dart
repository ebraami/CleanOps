import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/photo_picker_service.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_photo_viewer.dart';
import 'package:flutter/material.dart';
import 'task_detail_sections.dart';

class CrewProofUploader extends StatelessWidget {
  const CrewProofUploader({
    required this.beforePhoto,
    required this.photoPath,
    required this.notes,
    required this.busy,
    required this.submitting,
    required this.pickingPhoto,
    required this.pickerError,
    required this.onPick,
    required this.onRetake,
    required this.onNotesChanged,
    required this.onSubmit,
    super.key,
  });
  final String beforePhoto;
  final String? photoPath;
  final String notes;
  final bool busy;
  final bool submitting;
  final bool pickingPhoto;
  final String? pickerError;
  final Future<bool> Function(PhotoSource source) onPick;
  final VoidCallback onRetake;
  final ValueChanged<String> onNotesChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) => CrewSectionCard(
    title: 'Cleanup Proof',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: CrewPhotoViewer(
                source: beforePhoto,
                label: 'BEFORE',
                height: 122,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: photoPath == null
                  ? const _EmptyPhoto()
                  : CrewPhotoViewer(
                      source: photoPath!,
                      label: 'AFTER',
                      height: 122,
                    ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (photoPath == null)
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => onPick(PhotoSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Camera'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : () => onPick(PhotoSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Gallery'),
                ),
              ),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  CrewPhotoViewer.fileName(photoPath!),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: crewMutedStyle,
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: busy ? null : onRetake,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retake'),
                ),
              ),
            ],
          ),
        if (pickerError != null) ...[
          const SizedBox(height: 5),
          Text(
            pickerError!,
            style: const TextStyle(color: AppColors.error, fontSize: 12),
          ),
        ],
        if (pickingPhoto) ...[
          const SizedBox(height: 8),
          const Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 8),
              Expanded(child: Text('Opening photo source…')),
            ],
          ),
        ],
        const SizedBox(height: 10),
        TextFormField(
          enabled: !busy,
          minLines: 2,
          maxLines: 4,
          initialValue: notes,
          onChanged: onNotesChanged,
          decoration: const InputDecoration(
            labelText: 'Completion notes (optional)',
            hintText: 'Add cleanup notes or observations',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: photoPath == null || busy ? null : onSubmit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.orange,
            minimumSize: const Size.fromHeight(54),
          ),
          child: Text(submitting ? 'Submitting…' : 'Submit Cleanup Proof'),
        ),
      ],
    ),
  );
}

class _EmptyPhoto extends StatelessWidget {
  const _EmptyPhoto();
  @override
  Widget build(BuildContext context) => Container(
    height: 122,
    decoration: BoxDecoration(
      color: const Color(0xFFF5F7FA),
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.add_a_photo_outlined, color: AppColors.orange),
        SizedBox(height: 5),
        Text('AFTER photo', style: TextStyle(fontSize: 11)),
      ],
    ),
  );
}
