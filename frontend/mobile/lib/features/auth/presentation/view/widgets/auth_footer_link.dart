import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    required this.prefix,
    required this.linkLabel,
    required this.onTap,
    super.key,
  });

  final String prefix;
  final String linkLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(prefix, style: AppTextStyles.footerText),
          GestureDetector(
            onTap: onTap,
            child: Text(linkLabel, style: AppTextStyles.footerLink),
          ),
        ],
      ),
    );
  }
}
