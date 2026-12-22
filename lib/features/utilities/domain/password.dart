import 'dart:math';

import 'package:equatable/equatable.dart';

enum CharacterSet {
  upper('ABCDEFGHIJKLMNOPQRSTUVWXYZ'),
  lower('abcdefghijklmnopqrstuvwxyz'),
  digits('0123456789'),

  /// Symbols that sites commonly accept. No quotes, spaces or backslash.
  symbols('!@#\$%^&*-_=+?.');

  const CharacterSet(this.characters);
  final String characters;
}

/// Characters that are easy to confuse when read or typed by hand.
const lookalikes = 'Il1O0o';

enum PasswordStrength { weak, fair, strong, excellent }

final class PasswordOptions extends Equatable {
  const PasswordOptions({
    this.length = 20,
    this.sets = const {...CharacterSet.values},
    this.avoidLookalikes = false,
  });

  static const minLength = 8, maxLength = 64;

  final int length;

  /// Never empty. Each set appears at least once in a password.
  final Set<CharacterSet> sets;
  final bool avoidLookalikes;

  List<String> get _pools => [
    for (final set in CharacterSet.values)
      if (sets.contains(set))
        avoidLookalikes
            ? set.characters.replaceAll(RegExp('[$lookalikes]'), '')
            : set.characters,
  ];

  /// Draws whole passwords until one has every set, so all passwords that
  /// qualify stay equally likely.
  String generate(Random random) {
    final pools = _pools, all = pools.join();
    while (true) {
      final password = String.fromCharCodes([
        for (var i = 0; i < length; i++)
          all.codeUnitAt(random.nextInt(all.length)),
      ]);
      if (pools.every((pool) => password.split('').any(pool.contains))) {
        return password;
      }
    }
  }

  /// The base-2 logarithm of how many different passwords can come out.
  double get bits {
    final sizes = [for (final pool in _pools) pool.length];
    final total = sizes.fold(0, (sum, size) => sum + size);
    // Inclusion and exclusion over the sets that could be missing.
    var count = 0.0;
    for (var missing = 0; missing < 1 << sizes.length; missing++) {
      var left = total, sign = 1;
      for (var i = 0; i < sizes.length; i++) {
        if (missing & 1 << i == 0) continue;
        left -= sizes[i];
        sign = -sign;
      }
      count += sign * pow(left.toDouble(), length);
    }
    return log(count) / ln2;
  }

  PasswordStrength get strength => switch (bits) {
    < 50 => PasswordStrength.weak,
    < 75 => PasswordStrength.fair,
    < 110 => PasswordStrength.strong,
    _ => PasswordStrength.excellent,
  };

  PasswordOptions copyWith({
    int? length,
    Set<CharacterSet>? sets,
    bool? avoidLookalikes,
  }) => PasswordOptions(
    length: length ?? this.length,
    sets: sets ?? this.sets,
    avoidLookalikes: avoidLookalikes ?? this.avoidLookalikes,
  );

  @override
  List<Object?> get props => [length, sets, avoidLookalikes];
}
