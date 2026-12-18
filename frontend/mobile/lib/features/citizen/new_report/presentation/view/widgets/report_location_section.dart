import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/new_report/presentation/cubit/new_report_state.dart';
import 'package:clean_ops/features/citizen/shared/data/datasources/citizen_reports_mock_data_source.dart';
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
    super.key,
  });

  final double? latitude;
  final double? longitude;
  final String? areaName;
  final bool enabled;
  final ReportLocationSelected onSelect;

  static Future<({double lat, double lng, String? area})?> showSelection(
    BuildContext context, {
    double? latitude,
    double? longitude,
    String? areaName,
  }) => showModalBottomSheet<({double lat, double lng, String? area})>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _LocationSheet(
      latitude: latitude,
      longitude: longitude,
      areaName: areaName,
    ),
  );

  Future<void> _open(BuildContext context) async {
    final location = await showSelection(
      context,
      latitude: latitude,
      longitude: longitude,
      areaName: areaName,
    );
    if (location != null && context.mounted) {
      onSelect(location.lat, location.lng, location.area);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('LOCATION · REQUIRED', style: AppTextStyles.sectionLabel),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          color: const Color(0xFFE3E9ED),
          child: InkWell(
            onTap: enabled ? () => _open(context) : null,
            child: CustomPaint(
              painter: const _MapSketch(),
              child: SizedBox(
                height: 130,
                child: Stack(
                  children: [
                    if (latitude != null && longitude != null)
                      const Center(
                        child: Icon(
                          Icons.location_on,
                          color: AppColors.orange,
                          size: 32,
                        ),
                      ),
                    Positioned(
                      left: 12,
                      bottom: 12,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.my_location,
                                size: 15,
                                color: AppColors.orange,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                latitude == null
                                    ? 'Choose Location'
                                    : 'Change Location',
                                style: AppTextStyles.caption,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      if (latitude != null && longitude != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            areaName ?? '$latitude, $longitude',
            style: AppTextStyles.caption,
          ),
        ),
    ],
  );
}

class _MapSketch extends CustomPainter {
  const _MapSketch();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFF8FAFB);
    canvas.drawRect(Rect.fromLTWH(0, size.height * .47, size.width, 14), paint);
    canvas.drawRect(Rect.fromLTWH(size.width * .53, 0, 14, size.height), paint);
    canvas.drawLine(
      Offset(size.width * .12, size.height * .4),
      Offset(size.width * .62, size.height * 1.1),
      paint..strokeWidth = 10,
    );
    canvas.drawOval(
      Rect.fromLTWH(
        size.width * .61,
        size.height * .59,
        size.width * .27,
        size.height * .47,
      ),
      Paint()..color = const Color(0xFFD4E4CF),
    );
  }

  @override
  bool shouldRepaint(_MapSketch oldDelegate) => false;
}

class _LocationSheet extends StatefulWidget {
  const _LocationSheet({this.latitude, this.longitude, this.areaName});

  final double? latitude;
  final double? longitude;
  final String? areaName;

  @override
  State<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends State<_LocationSheet> {
  late final _lat = TextEditingController(text: widget.latitude?.toString());
  late final _lng = TextEditingController(text: widget.longitude?.toString());
  late String? _area = widget.areaName;
  String? _error;

  void _preset(bool outside) {
    setState(() {
      _area = outside ? null : 'Nasr City';
      _lat.text = outside
          ? CitizenReportsMockDataSource.demoUnservedLatitude.toString()
          : '30.0567';
      _lng.text = outside
          ? CitizenReportsMockDataSource.demoUnservedLongitude.toString()
          : '31.3308';
      _error = null;
    });
  }

  void _confirm() {
    final lat = double.tryParse(_lat.text);
    final lng = double.tryParse(_lng.text);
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
          Text('Select Location', style: AppTextStyles.modalTitle),
          const SizedBox(height: 8),
          Text(
            'Choose a local demo location or enter coordinates.',
            style: AppTextStyles.subtitle,
          ),
          Wrap(
            spacing: 8,
            children: [
              ActionChip(
                label: const Text('Nasr City'),
                onPressed: () => _preset(false),
              ),
              ActionChip(
                label: const Text('Unserved demo location'),
                onPressed: () => _preset(true),
              ),
            ],
          ),
          TextField(
            controller: _lat,
            onChanged: _manualChange,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration: const InputDecoration(labelText: 'Latitude'),
          ),
          TextField(
            controller: _lng,
            onChanged: _manualChange,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration: const InputDecoration(labelText: 'Longitude'),
          ),
          if (_error != null) Text(_error!, style: AppTextStyles.helperError),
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
