import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/clean_ops_map_picker.dart';
import 'package:clean_ops/core/widgets/status_badge.dart';
import 'package:clean_ops/core/widgets/status_badge_tone.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

/// Area coverage preview card. Uses live OpenStreetMap tiles by default; tests
/// or offline callers may supply an explicit [tileProvider].
class TeamAreaCard extends StatelessWidget {
  const TeamAreaCard({
    required this.area,
    this.tileProvider,
    super.key,
  });

  final SharedArea area;
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(area.name, style: AppTextStyles.secondaryButton),
          if (area.zoneCode?.trim().isNotEmpty == true)
            Text('Zone · ${area.zoneCode}'),
          const SizedBox(height: 8),
          StatusBadge(
            label: area.active ? 'ACTIVE' : 'INACTIVE',
            tone: area.active ? StatusBadgeTone.green : StatusBadgeTone.neutral,
          ),
          const SizedBox(height: 8),
          Text('Coverage radius · ${area.coverageRadiusKm} km'),
          Text(
            'GPS center · ${area.centerLatitude.toStringAsFixed(4)}, ${area.centerLongitude.toStringAsFixed(4)}',
          ),
          const SizedBox(height: 12),
          Semantics(
            label: 'Area coverage map',
            child: ExcludeSemantics(
              child: CleanOpsMapPreview(
                latitude: area.centerLatitude,
                longitude: area.centerLongitude,
                radiusKm: area.coverageRadiusKm,
                tileProvider: tileProvider,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
