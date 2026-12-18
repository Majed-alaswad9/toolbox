import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../domain/dns.dart';

final class DnsState extends Equatable {
  const DnsState({
    this.type = DnsType.a,
    this.resolver = DnsResolver.cloudflare,
    this.loading = false,
    this.answer,
    this.failure,
    this.nameError,
    this.recent = const [],
  });

  final DnsType type;
  final DnsResolver resolver;
  final bool loading;
  final DnsAnswer? answer;

  /// Why the last lookup got no answer, and from which resolver.
  final DnsFailure? failure;
  final DnsNameError? nameError;

  /// Names as typed, newest first.
  final List<String> recent;

  DnsState copyWith({
    DnsType? type,
    DnsResolver? resolver,
    bool? loading,
    DnsAnswer? Function()? answer,
    DnsFailure? Function()? failure,
    DnsNameError? Function()? nameError,
    List<String>? recent,
  }) => DnsState(
    type: type ?? this.type,
    resolver: resolver ?? this.resolver,
    loading: loading ?? this.loading,
    answer: answer == null ? this.answer : answer(),
    failure: failure == null ? this.failure : failure(),
    nameError: nameError == null ? this.nameError : nameError(),
    recent: recent ?? this.recent,
  );

  @override
  List<Object?> get props => [
    type,
    resolver,
    loading,
    answer,
    failure,
    nameError,
    recent,
  ];
}

/// Looks up one record type at a time. Changing the type or resolver repeats
/// the last lookup.
@injectable
class DnsCubit extends Cubit<DnsState> {
  DnsCubit(this._lookup, this._history) : super(const DnsState());

  final DnsLookup _lookup;
  final DnsHistory _history;
  String? _input;
  int _runs = 0;

  Future<void> initialize() async {
    try {
      final saved = await _history.load();
      if (isClosed) return;
      emit(
        state.copyWith(
          recent: saved.names,
          resolver: saved.resolver ?? state.resolver,
        ),
      );
    } catch (_) {
      // Lookups work without history.
    }
  }

  Future<void> selectType(DnsType type) async {
    if (type == state.type) return;
    emit(state.copyWith(type: type));
    await _repeat();
  }

  Future<void> selectResolver(DnsResolver resolver) async {
    if (resolver == state.resolver) return;
    emit(state.copyWith(resolver: resolver));
    try {
      await _history.saveResolver(resolver);
    } catch (_) {
      // The choice still applies to this visit.
    }
    await _repeat();
  }

  Future<void> _repeat() async {
    if (_input case final input?) await lookUp(input);
  }

  /// Clears a name error once the user edits the field.
  void edited() {
    if (state.nameError != null) emit(state.copyWith(nameError: () => null));
  }

  Future<void> lookUp(String input) async {
    final DnsQuery query;
    try {
      query = DnsQuery.parse(input);
    } on DnsNameError catch (error) {
      emit(state.copyWith(nameError: () => error));
      return;
    }
    final run = ++_runs;
    _input = input.trim();
    // An IP address only makes sense as a reverse lookup.
    final type = query.reverse ? DnsType.ptr : state.type;
    emit(
      state.copyWith(
        type: type,
        loading: true,
        nameError: () => null,
        failure: () => null,
      ),
    );
    try {
      final answer = await _lookup.lookup(query, type, state.resolver);
      if (run != _runs || isClosed) return;
      final recent = [
        _input!,
        ...state.recent.where((name) => name != _input),
      ].take(dnsHistoryLimit).toList();
      emit(
        state.copyWith(loading: false, answer: () => answer, recent: recent),
      );
      await _save(recent);
    } on DnsFailure catch (failure) {
      if (run != _runs || isClosed) return;
      emit(
        state.copyWith(
          loading: false,
          answer: () => null,
          failure: () => failure,
        ),
      );
    } catch (_) {
      if (run != _runs || isClosed) return;
      emit(
        state.copyWith(
          loading: false,
          answer: () => null,
          failure: () => DnsFailure.server,
        ),
      );
    }
  }

  Future<void> clearRecent() async {
    emit(state.copyWith(recent: const []));
    await _save(const []);
  }

  Future<void> _save(List<String> names) async {
    try {
      await _history.saveNames(names);
    } catch (_) {
      // The list still shows for this visit.
    }
  }
}
