import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/widgets.dart';

class CustomBrandMark extends StatelessWidget {
  const CustomBrandMark({
    required this.width,
    required this.height,
    this.assetPath = 'assets/images/figma/auth_logo_icon.svg',
    super.key,
  });

  final double width;
  final double height;
  final String assetPath;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    assetPath,
    width: width,
    height: height,
    fit: BoxFit.contain,
  );
}
