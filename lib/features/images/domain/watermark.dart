import 'dart:typed_data';

import 'package:equatable/equatable.dart';

/// Only the bounded, orientation-corrected preview survives the logo picker.
final class Logo {
  const Logo(this.bytes, this.aspect);
  final Uint8List bytes;
  final double aspect;
}

enum MarkPosition {
  topLeft,
  top,
  topRight,
  left,
  center,
  right,
  bottomLeft,
  bottom,
  bottomRight;

  double get x => (index % 3) / 2;
  double get y => (index ~/ 3) / 2;
}

final class Watermark extends Equatable {
  const Watermark({
    this.text = '',
    this.logo,
    this.useLogo = false,
    this.dark = false,
    this.size = 35,
    this.opacity = 70,
    this.position = MarkPosition.bottomRight,
  });

  final String text;
  final Logo? logo;
  final bool useLogo;
  final bool dark;
  final int size;
  final int opacity;
  final MarkPosition position;

  bool get ready => useLogo ? logo != null : text.trim().isNotEmpty;

  Watermark copyWith({
    String? text,
    Logo? logo,
    bool? useLogo,
    bool? dark,
    int? size,
    int? opacity,
    MarkPosition? position,
  }) => Watermark(
    text: text ?? this.text,
    logo: logo ?? this.logo,
    useLogo: useLogo ?? this.useLogo,
    dark: dark ?? this.dark,
    size: size ?? this.size,
    opacity: opacity ?? this.opacity,
    position: position ?? this.position,
  );

  @override
  List<Object?> get props => [
    text,
    logo,
    useLogo,
    dark,
    size,
    opacity,
    position,
  ];
}
