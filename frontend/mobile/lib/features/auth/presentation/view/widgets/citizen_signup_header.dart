import 'package:clean_ops/features/auth/presentation/view/widgets/auth_page_heading.dart';
import 'package:clean_ops/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class CitizenSignupHeader extends StatelessWidget {
  const CitizenSignupHeader({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: InkResponse(
            onTap: onBack,
            radius: 20,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: SvgPicture.asset(
                'assets/images/figma/icon_back_arrow.svg',
                width: 24,
                height: 24,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        AuthPageHeading(
          title: l10n.signupTitle,
          subtitle: l10n.signupSubtitle,
        ),
      ],
    );
  }
}
