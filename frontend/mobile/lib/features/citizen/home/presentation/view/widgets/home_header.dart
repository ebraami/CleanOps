import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class HomeHeader extends StatelessWidget {
  const HomeHeader({required this.fullName, required this.areaName, super.key});

  final String? fullName;
  final String? areaName;

  @override
  Widget build(BuildContext context) {
    final name = fullName?.trim() ?? '';
    final firstName = name.isEmpty ? '' : name.split(RegExp(r'\s+')).first;
    final area = areaName?.trim() ?? '';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                firstName.isEmpty ? 'Hello' : 'Hello, $firstName',
                style: AppTextStyles.screenTitle,
              ),
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(minHeight: 30),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2F8),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      'assets/images/figma/citizen_pin.svg',
                      width: 16,
                      height: 16,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        area.isEmpty ? 'Area Overview' : area,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.navy,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        const HomeNotificationIndicator(),
      ],
    );
  }
}

// The bell is a static indicator until notifications are in scope.
class HomeNotificationIndicator extends StatelessWidget {
  const HomeNotificationIndicator({this.unreadCount = 0, super.key});

  final int unreadCount;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: unreadCount > 0 ? '$unreadCount notifications' : 'Notifications coming soon',
    child: Semantics(
      label: unreadCount > 0 ? '$unreadCount notifications' : 'Notifications coming soon',
      child: Opacity(
      opacity: unreadCount > 0 ? 1 : 0.6,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.inputBorder),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(
              color: AppColors.shadow,
              blurRadius: 6,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            Center(
              child: SvgPicture.asset(
                'assets/images/figma/citizen_bell.svg',
                width: 24,
                height: 24,
              ),
            ),
            if (unreadCount > 0)
              Positioned(
                top: 7,
                right: 7,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: AppColors.orange,
                    border: Border.all(color: AppColors.surface, width: 2),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
    ),
  );
}
