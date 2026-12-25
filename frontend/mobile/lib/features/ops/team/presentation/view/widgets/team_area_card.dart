import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/core/widgets/clean_ops_map_picker.dart';
import 'package:clean_ops/core/widgets/status_badge.dart';
import 'package:clean_ops/core/widgets/status_badge_tone.dart';
import 'package:clean_ops/shared/domain/models/shared_models.dart';
import 'package:clean_ops/features/ops/shared/presentation/widgets/ops_offline_tile_provider.dart';
import 'package:flutter/material.dart';

/// A local tile keeps the shared map preview offline in the mock flow.
class TeamAreaCard extends StatelessWidget {
  const TeamAreaCard({required this.area, super.key});
  final SharedArea area;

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
          Text('GPS center · ${area.centerLatitude}, ${area.centerLongitude}'),
          const SizedBox(height: 12),
          Semantics(
            label: 'Area coverage map, offline preview',
            child: ExcludeSemantics(
              child: CleanOpsMapPreview(
                latitude: area.centerLatitude,
                longitude: area.centerLongitude,
                radiusKm: area.coverageRadiusKm,
                tileProvider: OpsOfflineTileProvider(),
              ),
            ),
          ),
          Text('Offline map preview', style: AppTextStyles.caption),
        ],
      ),
    ),
  );
}
