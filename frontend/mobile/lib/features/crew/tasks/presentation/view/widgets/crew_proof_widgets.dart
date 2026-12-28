import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/photo_picker_service.dart';
import 'package:clean_ops/features/crew/tasks/presentation/view/widgets/crew_photo_viewer.dart';
import 'package:flutter/material.dart';
import 'task_detail_sections.dart';

class CrewProofUploader extends StatefulWidget {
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
    this.isUploading = false,
    this.uploadProgress,
    this.uploadError,
    this.isUploaded = false,
    this.fileSizeBytes,
    this.onRetryUpload,
    super.key,
  });
  final String beforePhoto;
  final String? photoPath;
  final String notes;
  final bool busy;
  final bool submitting;
  final bool pickingPhoto;
  final bool isUploading;
  final double? uploadProgress;
  final String? uploadError;
  final bool isUploaded;
  final int? fileSizeBytes;
  final String? pickerError;
  final Future<bool> Function(PhotoSource source) onPick;
  final VoidCallback onRetake;
  final VoidCallback? onRetryUpload;
  final ValueChanged<String> onNotesChanged;
  final VoidCallback onSubmit;

  @override
  State<CrewProofUploader> createState() => _CrewProofUploaderState();
}

class _CrewProofUploaderState extends State<CrewProofUploader> {
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController(text: widget.notes);
  }

  @override
  void didUpdateWidget(covariant CrewProofUploader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.notes != _notesController.text) {
      _notesController.value = TextEditingValue(
        text: widget.notes,
        selection: TextSelection.collapsed(offset: widget.notes.length),
      );
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _showSourceSheet() async {
    if (widget.busy) return;
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined, color: AppColors.orange),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(sheetContext, PhotoSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: AppColors.navy),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(sheetContext, PhotoSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source != null && mounted) {
      await widget.onPick(source);
    }
  }

  String _formatSize(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).round()} KB';
  }

  @override
  Widget build(BuildContext context) {
    final canSubmit =
        widget.photoPath != null &&
        widget.isUploaded &&
        !widget.busy &&
        !widget.isUploading;
    final percent = ((widget.uploadProgress ?? 0) * 100).round();
    return CrewSectionCard(
      title: 'Cleanup Proof',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: CrewPhotoViewer(
                  source: widget.beforePhoto,
                  label: 'BEFORE',
                  height: 122,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: widget.photoPath == null
                    ? InkWell(
                        onTap: widget.busy ? null : _showSourceSheet,
                        borderRadius: BorderRadius.circular(12),
                        child: const _EmptyPhoto(),
                      )
                    : CrewPhotoViewer(
                        source: widget.photoPath!,
                        label: 'AFTER',
                        height: 122,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (widget.photoPath == null)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: widget.busy
                        ? null
                        : () => widget.onPick(PhotoSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Camera'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: widget.busy
                        ? null
                        : () => widget.onPick(PhotoSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Gallery'),
                  ),
                ),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        CrewPhotoViewer.fileName(widget.photoPath!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: crewMutedStyle,
                      ),
                    ),
                    if (widget.fileSizeBytes != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        _formatSize(widget.fileSizeBytes!),
                        style: crewMutedStyle,
                      ),
                    ],
                    if (widget.isUploaded) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.successFill,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Uploaded',
                          style: TextStyle(
                            color: AppColors.successTitle,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (widget.isUploading) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: widget.uploadProgress != null &&
                            widget.uploadProgress! > 0
                        ? widget.uploadProgress
                        : null,
                    color: AppColors.orange,
                    backgroundColor: const Color(0xFFEEF2F8),
                  ),
                  const SizedBox(height: 4),
                  Text('Uploading photo… $percent%', style: crewMutedStyle),
                ],
                if (widget.uploadError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    widget.uploadError!,
                    style: const TextStyle(color: AppColors.error, fontSize: 12),
                  ),
                  if (widget.onRetryUpload != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: widget.busy ? null : widget.onRetryUpload,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Retry upload'),
                      ),
                    ),
                ],
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: widget.busy
                        ? null
                        : () {
                            widget.onRetake();
                            _showSourceSheet();
                          },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retake'),
                  ),
                ),
              ],
            ),
          if (widget.pickerError != null) ...[
            const SizedBox(height: 5),
            Text(
              widget.pickerError!,
              style: const TextStyle(color: AppColors.error, fontSize: 12),
            ),
          ],
          if (widget.pickingPhoto) ...[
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
            controller: _notesController,
            enabled: !widget.busy,
            maxLength: 5000,
            minLines: 2,
            maxLines: 4,
            onChanged: widget.onNotesChanged,
            decoration: const InputDecoration(
              labelText: 'Completion notes (optional)',
              hintText: 'Add cleanup notes or observations (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: canSubmit ? widget.onSubmit : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.orange,
              minimumSize: const Size.fromHeight(58),
            ),
            child: Text(
              widget.submitting ? 'Submitting…' : 'Submit Cleanup Proof',
            ),
          ),
          if (!canSubmit && !widget.submitting) ...[
            const SizedBox(height: 6),
            Text(
              widget.photoPath == null
                  ? 'Add an AFTER cleanup photo to enable submission.'
                  : (widget.isUploading
                        ? 'Wait for the photo upload to finish.'
                        : 'Retry the photo upload before submitting.'),
              textAlign: TextAlign.center,
              style: crewMutedStyle,
            ),
          ],
        ],
      ),
    );
  }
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
