import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../data/device_values.dart';
import '../data/secret_clipboard.dart';
import '../domain/password.dart';

final class PasswordState extends Equatable {
  const PasswordState(this.options, this.password);
  final PasswordOptions options;
  final String password;

  /// Leaves the password out of logs and crash reports.
  @override
  bool get stringify => false;

  @override
  List<Object?> get props => [options, password];
}

/// Keeps the password in memory only, for as long as its page is open.
@injectable
class PasswordCubit extends Cubit<PasswordState> {
  PasswordCubit(this._device, this._clipboard)
    : super(_next(const PasswordOptions(), _device));

  final DeviceValues _device;
  final SecretClipboard _clipboard;

  static PasswordState _next(PasswordOptions options, DeviceValues device) =>
      PasswordState(options, options.generate(device.random));

  void renew() => emit(_next(state.options, _device));

  void setLength(int length) {
    if (length != state.options.length) {
      emit(_next(state.options.copyWith(length: length), _device));
    }
  }

  /// The last set stays on, because a password needs characters.
  void setSet(CharacterSet set, bool used) {
    final sets = {...state.options.sets};
    if (used ? !sets.add(set) : !sets.remove(set)) return;
    if (sets.isEmpty) return;
    emit(_next(state.options.copyWith(sets: sets), _device));
  }

  void avoidLookalikes(bool avoid) =>
      emit(_next(state.options.copyWith(avoidLookalikes: avoid), _device));

  /// Whether the password reached the clipboard.
  Future<bool> copy() async {
    try {
      await _clipboard.copy(state.password);
      return true;
    } catch (_) {
      return false;
    }
  }
}
