import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Pixel width to decode a network image at, for a [width] x [height] box
/// (logical pixels) painted with [BoxFit.cover].
///
/// Without this, Flutter decodes the original upload (often 2000–4000 px) into
/// memory even for a 52 px thumbnail, which causes scroll jank and out-of-memory
/// kills on low-end phones. Only the width is constrained so the aspect ratio is
/// kept; `max(width, 2 × height)` leaves room for landscape images up to 2:1 to
/// still cover a box without upscaling. An infinite [width] means full screen.
int coverCacheWidth(BuildContext context, double width, [double height = 0]) {
  final dpr = MediaQuery.devicePixelRatioOf(context);
  final boxWidth = width.isFinite ? width : MediaQuery.sizeOf(context).width;
  final boxHeight = height.isFinite ? height : MediaQuery.sizeOf(context).height;
  final needed = math.max(boxWidth, 2 * boxHeight) * dpr;
  return needed.clamp(64, 2048).round();
}
