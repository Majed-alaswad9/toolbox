import 'package:flutter/painting.dart';
import 'package:intl/intl.dart' show Bidi;

import '../../core/design/tokens.dart';
import 'domain/watermark.dart';

/// Fixed design units so system text scaling affects controls, not image pixels.
TextSpan markSpan(Watermark mark) => TextSpan(
  text: mark.text.trim(),
  style: TextStyle(
    fontFamily: AppTypography.family,
    fontSize: 64,
    fontWeight: FontWeight.w700,
    color: mark.dark ? AppColors.night : AppColors.paper,
  ),
);

TextDirection markDirection(String text) =>
    Bidi.detectRtlDirectionality(text) ? TextDirection.rtl : TextDirection.ltr;

const markPadding = 6.0;
const markInset = .03;
