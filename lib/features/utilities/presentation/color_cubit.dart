import 'package:equatable/equatable.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../core/design/design.dart';
import '../domain/color_codes.dart';

final class ColorState extends Equatable {
  const ColorState(this.hsv, {this.invalid = false});

  /// The one source of the color. It keeps its hue while the color is gray.
  final HSVColor hsv;

  /// Whether the submitted text wasn't a color.
  final bool invalid;

  Color get color => Color(hsv.toColor().toARGB32());

  @override
  List<Object?> get props => [hsv, invalid];
}

@injectable
class ColorCubit extends Cubit<ColorState> {
  ColorCubit()
    : super(ColorState(HSVColor.fromColor(AppCategoryColors.images)));

  /// Follows the text while it is typed. Unfinished text changes nothing.
  void typed(String text) {
    final color = parseColor(text);
    if (color != null) {
      _choose(color);
    } else if (state.invalid) {
      emit(ColorState(state.hsv));
    }
  }

  void submitted(String text) {
    final color = parseColor(text);
    color == null ? emit(ColorState(state.hsv, invalid: true)) : _choose(color);
  }

  void _choose(Color color) {
    final hsv = HSVColor.fromColor(color);
    // Grays have no hue, so the sliders keep the last one.
    emit(ColorState(hsv.saturation == 0 ? hsv.withHue(state.hsv.hue) : hsv));
  }

  void adjust({double? hue, double? saturation, double? brightness}) => emit(
    ColorState(
      HSVColor.fromAHSV(
        1,
        (hue ?? state.hsv.hue).clamp(0, 360),
        (saturation ?? state.hsv.saturation).clamp(0, 1),
        (brightness ?? state.hsv.value).clamp(0, 1),
      ),
    ),
  );
}
