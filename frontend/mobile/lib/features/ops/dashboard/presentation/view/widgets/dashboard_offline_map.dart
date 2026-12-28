import 'package:clean_ops/core/widgets/clean_ops_map_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

/// Location map preview. Uses live OpenStreetMap tiles by default; tests or
/// offline callers may pass an explicit [tileProvider].
class DashboardOfflineMap extends StatelessWidget {
  const DashboardOfflineMap({
    required this.latitude,
    required this.longitude,
    this.tileProvider,
    super.key,
  });

  final double latitude;
  final double longitude;
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        image: true,
        label: 'Location map, latitude $latitude, longitude $longitude',
        child: ExcludeSemantics(
          child: CleanOpsMapPreview(
            latitude: latitude,
            longitude: longitude,
            tileProvider: tileProvider,
          ),
        ),
      ),
      Text(
        'Location pin · ${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}
