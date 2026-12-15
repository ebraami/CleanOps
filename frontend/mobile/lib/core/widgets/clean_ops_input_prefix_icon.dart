import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class CleanOpsInputPrefixIcon extends StatelessWidget {
  const CleanOpsInputPrefixIcon({required this.iconAsset, super.key});

  final String iconAsset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 17, right: 16),
      child: SvgPicture.asset(
        'assets/images/figma/$iconAsset',
        width: 20,
        height: 20,
      ),
    );
  }
}
