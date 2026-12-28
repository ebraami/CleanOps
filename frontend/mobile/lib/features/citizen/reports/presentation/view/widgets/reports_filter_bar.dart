import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/features/citizen/reports/presentation/cubit/citizen_reports_state.dart';
import 'package:clean_ops/features/citizen/shared/data/models/citizen_report.dart';
import 'package:flutter/material.dart';

class ReportsFilterBar extends StatefulWidget {
  const ReportsFilterBar({
    required this.selected,
    required this.horizontalPadding,
    required this.onSelected,
    super.key,
  });

  final CitizenReportStatus? selected;
  final double horizontalPadding;
  final ValueChanged<CitizenReportStatus?> onSelected;

  @override
  State<ReportsFilterBar> createState() => _ReportsFilterBarState();
}

class _ReportsFilterBarState extends State<ReportsFilterBar> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(covariant ReportsFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != null && widget.selected == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _scroll,
    scrollDirection: Axis.horizontal,
    padding: EdgeInsets.symmetric(horizontal: widget.horizontalPadding),
    child: Row(
      children: [
        for (final (index, filter) in citizenReportsFilters.indexed) ...[
          if (index > 0) const SizedBox(width: 8),
          Semantics(
            button: true,
            selected: widget.selected == filter,
            child: Material(
              color: widget.selected == filter
                  ? AppColors.orange
                  : AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: widget.selected == filter
                      ? AppColors.orange
                      : AppColors.border,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => widget.onSelected(filter),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  child: Text(
                    filter?.displayLabel ?? 'All',
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: widget.selected == filter
                          ? AppColors.surface
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
