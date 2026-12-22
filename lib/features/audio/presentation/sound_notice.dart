import 'package:equatable/equatable.dart';

/// Which of the picked files were left out, and why.
final class SoundNotice extends Equatable {
  const SoundNotice({this.failure, this.failed = 0, this.limited = false});
  final Exception? failure;
  final int failed;
  final bool limited;

  @override
  List<Object?> get props => [failure, failed, limited];
}
