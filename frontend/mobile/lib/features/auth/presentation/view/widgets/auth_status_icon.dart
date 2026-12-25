import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class AuthStatusIcon extends StatelessWidget {
  const AuthStatusIcon({required this.pending, this.warning = false, super.key});

  final bool pending;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final isAmber = pending || warning;
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: isAmber ? const Color(0xFFFFE2AC) : const Color(0xFFFFCACA),
        shape: BoxShape.circle,
      ),
      child: pending
          ? const Icon(
              Icons.access_time_rounded,
              color: Color(0xFFB77817),
              size: 19,
            )
          : warning
          ? const Icon(
              Icons.info_outline_rounded,
              color: Color(0xFFB77817),
              size: 19,
            )
          : Padding(
              padding: const EdgeInsets.all(9),
              child: SvgPicture.asset('assets/images/figma/icon_x.svg'),
            ),
    );
  }
}
