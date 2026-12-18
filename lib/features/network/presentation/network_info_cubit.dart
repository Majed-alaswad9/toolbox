import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../domain/network_info.dart';
import '../domain/speed_test.dart';

final class NetworkInfoState extends Equatable {
  const NetworkInfoState({
    this.snapshot,
    this.readFailed = false,
    this.wifiName,
    this.askingName = false,
    this.nameFailure,
    this.public,
    this.lookingUp = false,
    this.publicFailure,
  });

  /// Null until the first read.
  final NetworkSnapshot? snapshot;
  final bool readFailed;
  final String? wifiName;
  final bool askingName;

  /// Why the name is missing after the user asked for it.
  final WifiNameFailure? nameFailure;
  final PublicAddress? public;
  final bool lookingUp;
  final SpeedFailure? publicFailure;

  bool get loading => snapshot == null && !readFailed;

  NetworkInfoState copyWith({
    NetworkSnapshot? snapshot,
    bool? readFailed,
    String? Function()? wifiName,
    bool? askingName,
    WifiNameFailure? Function()? nameFailure,
    PublicAddress? Function()? public,
    bool? lookingUp,
    SpeedFailure? Function()? publicFailure,
  }) => NetworkInfoState(
    snapshot: snapshot ?? this.snapshot,
    readFailed: readFailed ?? this.readFailed,
    wifiName: wifiName == null ? this.wifiName : wifiName(),
    askingName: askingName ?? this.askingName,
    nameFailure: nameFailure == null ? this.nameFailure : nameFailure(),
    public: public == null ? this.public : public(),
    lookingUp: lookingUp ?? this.lookingUp,
    publicFailure: publicFailure == null ? this.publicFailure : publicFailure(),
  );

  @override
  List<Object?> get props => [
    snapshot,
    readFailed,
    wifiName,
    askingName,
    nameFailure,
    public,
    lookingUp,
    publicFailure,
  ];
}

/// Shows the device's connections and follows their changes while open.
@injectable
class NetworkInfoCubit extends Cubit<NetworkInfoState> {
  NetworkInfoCubit(this._network) : super(const NetworkInfoState());

  final NetworkRepository _network;

  /// Bursts of change events, such as while Wi-Fi joins, settle first.
  static const settle = Duration(milliseconds: 400);

  StreamSubscription<void>? _changes;
  AppLifecycleListener? _lifecycle;
  Timer? _pause;
  int _reads = 0;
  int _lookups = 0;

  Future<void> initialize() async {
    _changes = _network.changes().listen(
      (_) => _scheduleRead(),
      onError: (Object _) {},
    );
    // Returning from Settings may have changed the location permission.
    _lifecycle = AppLifecycleListener(onResume: refresh);
    await refresh();
  }

  Future<void> refresh() async {
    final read = ++_reads;
    final NetworkSnapshot snapshot;
    try {
      snapshot = await _network.read();
    } catch (_) {
      if (read == _reads && !isClosed && state.snapshot == null) {
        emit(state.copyWith(readFailed: true));
      }
      return;
    }
    if (read != _reads || isClosed) return;
    final previous = state.snapshot;
    final moved =
        previous != null &&
        (previous.connection != snapshot.connection ||
            previous.vpn != snapshot.vpn ||
            previous.local != snapshot.local);
    // A lookup still running would describe the old route.
    if (moved) _lookups++;
    emit(
      state.copyWith(
        snapshot: snapshot,
        readFailed: false,
        lookingUp: moved ? false : null,
        // Another route to the internet may show another public address.
        public: moved ? () => null : null,
        publicFailure: moved ? () => null : null,
        wifiName: snapshot.wifi == null ? () => null : null,
      ),
    );
    if (snapshot.wifi != null) await _readName(ask: false);
  }

  /// Asks for location if needed, then shows the Wi-Fi name.
  Future<void> showWifiName() async {
    if (state.askingName) return;
    emit(state.copyWith(askingName: true, nameFailure: () => null));
    await _readName(ask: true);
  }

  Future<void> _readName({required bool ask}) async {
    try {
      final name = await _network.wifiName(ask: ask);
      if (isClosed) return;
      emit(
        state.copyWith(
          wifiName: () => name,
          askingName: false,
          nameFailure: () => null,
        ),
      );
    } on WifiNameFailure catch (failure) {
      if (isClosed) return;
      emit(
        state.copyWith(
          wifiName: () => null,
          askingName: false,
          // A quiet check only updates a reason the user has already seen.
          nameFailure: ask || state.nameFailure != null ? () => failure : null,
        ),
      );
    } catch (_) {
      if (!isClosed) emit(state.copyWith(askingName: false));
    }
  }

  Future<void> openSettings() async {
    try {
      await _network.openSettings();
    } catch (_) {
      // Nothing to show: the user stays on this screen.
    }
  }

  /// Asks Cloudflare which address it sees. Only runs when tapped.
  Future<void> lookUpPublic() async {
    if (state.lookingUp) return;
    final lookup = ++_lookups;
    emit(state.copyWith(lookingUp: true, publicFailure: () => null));
    try {
      final address = await _network.publicAddress();
      if (lookup != _lookups || isClosed) return;
      emit(state.copyWith(public: () => address, lookingUp: false));
    } on SpeedFailure catch (failure) {
      if (lookup != _lookups || isClosed) return;
      emit(state.copyWith(lookingUp: false, publicFailure: () => failure));
    } catch (_) {
      if (lookup != _lookups || isClosed) return;
      emit(
        state.copyWith(
          lookingUp: false,
          publicFailure: () => SpeedFailure.server,
        ),
      );
    }
  }

  void _scheduleRead() {
    _pause?.cancel();
    _pause = Timer(settle, refresh);
  }

  @override
  Future<void> close() async {
    _pause?.cancel();
    _lifecycle?.dispose();
    await _changes?.cancel();
    return super.close();
  }
}
