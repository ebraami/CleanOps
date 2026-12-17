import 'dart:math' as math;

import 'package:flutter/widgets.dart';

extension ResponsiveSpacing on BuildContext {
  /// Baseline screen size is 390x844 from the Figma specification.
  double get spacingScale =>
      (MediaQuery.sizeOf(this).height / 844).clamp(0.75, 1.05).toDouble();

  double get widthScale =>
      (MediaQuery.sizeOf(this).width / 390).clamp(0.85, 1.15).toDouble();

  double get layoutScale => math.min(widthScale, spacingScale);

  double gap(double designValue) => designValue * spacingScale;
}
