import 'package:clean_ops/core/widgets/clean_ops_map_picker.dart';
import 'package:clean_ops/features/ops/shared/presentation/widgets/ops_offline_tile_provider.dart';
import 'package:flutter/material.dart';

/// The mock dashboard has coordinates but no offline basemap. Supplying a
/// local tile prevents the shared preview from requesting network tiles.
class DashboardOfflineMap extends StatelessWidget {
  const DashboardOfflineMap({
    required this.latitude,
    required this.longitude,
    super.key,
  });
  final double latitude;
  final double longitude;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        image: true,
        label: 'Offline location map, latitude $latitude, longitude $longitude',
        child: ExcludeSemantics(
          child: CleanOpsMapPreview(
            latitude: latitude,
            longitude: longitude,
            tileProvider: OpsOfflineTileProvider(),
          ),
        ),
      ),
      Text(
        'Location pin · ${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)} · Offline map',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}
