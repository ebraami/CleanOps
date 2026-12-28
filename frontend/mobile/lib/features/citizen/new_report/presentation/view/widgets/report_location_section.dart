import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/clean_ops_map_picker.dart';
import 'package:clean_ops/features/citizen/new_report/data/services/location_service.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/cubit/new_report_state.dart';
import 'package:flutter/material.dart';

typedef ReportLocationSelected =
    void Function(double latitude, double longitude, String? area);

class ReportLocationSection extends StatelessWidget {
  const ReportLocationSection({
    required this.latitude,
    required this.longitude,
    required this.areaName,
    required this.enabled,
    required this.onSelect,
    this.locating = false,
    this.accuracyMeters,
    this.errorMessage,
    this.failureKind,
    this.onDetectGps,
    this.onPickOnMap,
    this.onOpenSettings,
    this.showMapPreview = false,
    super.key,
  });

  final double? latitude;
  final double? longitude;
  final String? areaName;
  final bool enabled;
  final ReportLocationSelected onSelect;
  final bool locating;
  final double? accuracyMeters;
  final String? errorMessage;
  final LocationFailureKind? failureKind;
  final VoidCallback? onDetectGps;
  final VoidCallback? onPickOnMap;
  final VoidCallback? onOpenSettings;
  final bool showMapPreview;

  static Future<({double lat, double lng, String? area})?> showSelection(
    BuildContext context, {
    double? latitude,
    double? longitude,
    String? areaName,
    Future<void> Function()? onDetectGps,
  }) => showModalBottomSheet<({double lat, double lng, String? area})>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _LocationSheet(
      latitude: latitude,
      longitude: longitude,
      areaName: areaName,
      onDetectGps: onDetectGps,
    ),
  );

  Future<void> _openManual(BuildContext context) async {
    final location = await showSelection(
      context,
      latitude: latitude,
      longitude: longitude,
      areaName: areaName,
      onDetectGps: onDetectGps == null ? null : () async => onDetectGps!(),
    );
    if (location != null && context.mounted) {
      onSelect(location.lat, location.lng, location.area);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasFix = latitude != null && longitude != null;
    final canOpenSettings =
        failureKind == LocationFailureKind.serviceDisabled ||
        failureKind == LocationFailureKind.permissionDeniedForever;
    final coordText = hasFix
        ? '${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}'
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('GPS LOCATION · REQUIRED', style: AppTextStyles.sectionLabel),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: errorMessage != null
                  ? AppColors.error
                  : hasFix
                  ? AppColors.success.withValues(alpha: .5)
                  : AppColors.inputBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: hasFix
                        ? AppColors.successFill
                        : locating
                        ? AppColors.orangeBadgeFill
                        : const Color(0xFFEEF2F8),
                    child: locating
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.orange,
                            ),
                          )
                        : Icon(
                            hasFix ? Icons.gps_fixed : Icons.location_searching,
                            color: hasFix
                                ? AppColors.success
                                : AppColors.navy,
                            size: 20,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          locating
                              ? 'Detecting your precise GPS…'
                              : hasFix
                              ? (areaName?.trim().isNotEmpty == true
                                    ? areaName!.trim()
                                    : (accuracyMeters != null
                                          ? 'GPS location locked'
                                          : 'Pinned location'))
                              : 'Location not captured yet',
                          style: AppTextStyles.inputText.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          locating
                              ? 'Please wait while we acquire a high-accuracy fix.'
                              : hasFix
                              ? [
                                  coordText!,
                                  if (accuracyMeters != null)
                                    '±${accuracyMeters!.round()} m',
                                ].join(' · ')
                              : 'Grant location permission to detect the exact waste spot automatically.',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (errorMessage != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.errorFill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    errorMessage!,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.errorTitle,
                    ),
                  ),
                ),
              ],
              if (showMapPreview && hasFix) ...[
                const SizedBox(height: 12),
                CleanOpsMapPreview(
                  key: ValueKey((latitude, longitude)),
                  latitude: latitude!,
                  longitude: longitude!,
                  onTap: enabled && !locating ? onPickOnMap : null,
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onDetectGps != null)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: hasFix
                            ? AppColors.navy
                            : AppColors.orange,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: enabled && !locating ? onDetectGps : null,
                      icon: Icon(
                        hasFix ? Icons.refresh : Icons.my_location,
                        size: 16,
                      ),
                      label: Text(
                        locating
                            ? 'Locating…'
                            : hasFix
                            ? 'GPS'
                            : 'Use GPS',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  if (onPickOnMap != null)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: enabled && !locating ? onPickOnMap : null,
                      icon: const Icon(Icons.map_outlined, size: 16),
                      label: const Text(
                        'Map',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: enabled && !locating
                        ? () => _openManual(context)
                        : null,
                    child: const Text(
                      'Manual',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (canOpenSettings && onOpenSettings != null) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: onOpenSettings,
                    icon: const Icon(Icons.settings_outlined, size: 16),
                    label: const Text('Open Device Settings'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _LocationSheet extends StatefulWidget {
  const _LocationSheet({
    this.latitude,
    this.longitude,
    this.areaName,
    this.onDetectGps,
  });

  final double? latitude;
  final double? longitude;
  final String? areaName;
  final Future<void> Function()? onDetectGps;

  @override
  State<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends State<_LocationSheet> {
  late final _lat = TextEditingController(text: widget.latitude?.toString());
  late final _lng = TextEditingController(text: widget.longitude?.toString());
  late String? _area = widget.areaName;
  String? _error;

  void _confirm() {
    final lat = double.tryParse(_lat.text.trim());
    final lng = double.tryParse(_lng.text.trim());
    if (!NewReportState.validCoordinates(lat, lng)) {
      setState(() => _error = 'Enter valid latitude and longitude.');
      return;
    }
    final unchanged = lat == widget.latitude && lng == widget.longitude;
    Navigator.pop(context, (
      lat: lat!,
      lng: lng!,
      area: unchanged ? widget.areaName : _area,
    ));
  }

  @override
  void dispose() {
    _lat.dispose();
    _lng.dispose();
    super.dispose();
  }

  void _manualChange(String _) {
    setState(() {
      _area = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Adjust Coordinates', style: AppTextStyles.modalTitle),
          const SizedBox(height: 6),
          Text(
            'Enter exact GPS coordinates or use automatic device GPS.',
            style: AppTextStyles.subtitle,
          ),
          if (widget.onDetectGps != null) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
              onPressed: () {
                Navigator.pop(context);
                widget.onDetectGps!();
              },
              icon: const Icon(Icons.my_location, size: 18),
              label: const Text('Detect Automatically via GPS'),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _lat,
            onChanged: _manualChange,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration: const InputDecoration(labelText: 'Latitude'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _lng,
            onChanged: _manualChange,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration: const InputDecoration(labelText: 'Longitude'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: AppTextStyles.helperError),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _confirm,
            child: const Text('Confirm Location'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    ),
  );
}
