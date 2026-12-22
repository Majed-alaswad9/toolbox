import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../core/services/errors.dart';
import '../../../core/services/file_selection.dart';
import '../../../l10n/l10n.dart';

final class SelectionState extends Equatable {
  const SelectionState({this.file, this.busy = false, this.error});
  final SelectedFile? file;
  final bool busy;
  final AppFailure? error;
  @override
  List<Object?> get props => [file, busy, error];
}

class SelectionCubit extends Cubit<SelectionState> {
  SelectionCubit(this._files) : super(const SelectionState());
  final FileSelection _files;

  Future<void> pick() async {
    if (state.busy) return;
    final previous = state.file;
    emit(SelectionState(file: previous, busy: true));
    try {
      final result = await _files.pick();
      if (!isClosed) emit(SelectionState(file: result ?? previous));
    } catch (error) {
      if (!isClosed) {
        emit(SelectionState(file: previous, error: AppFailure.from(error)));
      }
    }
  }

  void clear() => emit(const SelectionState());
}

class FileExample extends StatelessWidget {
  const FileExample({super.key});
  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<SelectionCubit>();
    return BlocBuilder<SelectionCubit, SelectionState>(
      builder: (context, state) {
        final file = state.file;
        return Column(
          spacing: AppSpacing.md,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText(strings.fileHint, role: TextRole.hint),
            if (file != null)
              AppFileCard(
                preview: AppFilePreview(name: file.name, bytes: file.bytes),
                onRemove: state.busy ? null : cubit.clear,
              )
            else if (!state.busy && state.error == null)
              AppEmptyView(message: strings.empty),
            if (state.error != null)
              AppErrorView(
                message: switch (state.error) {
                  AppFailure.storageFull => strings.storageFull,
                  AppFailure.unsupported => strings.unsupported,
                  _ => strings.fileFailed,
                },
              ),
            AppFilePicker(onPick: cubit.pick, busy: state.busy),
          ],
        );
      },
    );
  }
}
