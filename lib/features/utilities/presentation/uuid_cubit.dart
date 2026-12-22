import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../data/device_values.dart';
import '../domain/uuid.dart';

/// How many IDs can be made at once.
const uuidCounts = [1, 5, 10, 25];

final class UuidState extends Equatable {
  const UuidState({
    this.version = UuidVersion.v4,
    this.count = 1,
    this.upper = false,
    this.created = const [],
  });
  final UuidVersion version;
  final int count;
  final bool upper;

  /// In small letters, as RFC 9562 writes them.
  final List<String> created;

  List<String> get ids =>
      upper ? [for (final id in created) id.toUpperCase()] : created;

  @override
  List<Object?> get props => [version, count, upper, created];
}

@injectable
class UuidCubit extends Cubit<UuidState> {
  UuidCubit(this._device) : super(const UuidState()) {
    renew();
  }

  final DeviceValues _device;

  void renew() => _create(state.version, state.count);

  void setVersion(UuidVersion version) {
    if (version != state.version) _create(version, state.count);
  }

  void setCount(int count) {
    if (count != state.count) _create(state.version, count);
  }

  /// Rewrites the same IDs.
  void setUpper(bool upper) => emit(
    UuidState(
      version: state.version,
      count: state.count,
      upper: upper,
      created: state.created,
    ),
  );

  void _create(UuidVersion version, int count) => emit(
    UuidState(
      version: version,
      count: count,
      upper: state.upper,
      created: createUuids(
        version,
        count,
        random: _device.random,
        now: _device.now(),
      ),
    ),
  );
}
