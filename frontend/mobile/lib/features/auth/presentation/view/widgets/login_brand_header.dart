import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/core/widgets/custom_brand_mark.dart';
import 'package:clean_ops/core/widgets/custom_brand_wordmark.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class LoginBrandHeader extends StatelessWidget {
  const LoginBrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const CustomBrandMark(width: 84, height: 77),
            const SizedBox(width: 4),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const CustomBrandWordmark(width: 124, height: 24),
                const SizedBox(height: 2),
                Text(
                  l10n.brandTagline,
                  style: const TextStyle(
                    color: AppColors.navyDeep,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
