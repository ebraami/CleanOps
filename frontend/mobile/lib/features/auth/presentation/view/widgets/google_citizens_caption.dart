import 'package:clean_ops/core/theme/app_text_styles.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

class GoogleCitizensCaption extends StatelessWidget {
  const GoogleCitizensCaption({super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      AppLocalizations.of(context).googleCitizensOnly,
      textAlign: TextAlign.center,
      style: AppTextStyles.caption,
    );
  }
}
