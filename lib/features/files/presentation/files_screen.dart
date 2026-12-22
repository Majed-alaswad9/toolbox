import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../domain/saved_file.dart';
import 'file_views.dart';
import 'files_cubit.dart';

/// Every copy the tools saved, with ways to open, share and delete it.
class FilesScreen extends StatelessWidget {
  const FilesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<FilesCubit>();
    // The rows watch their own selection.
    return BlocBuilder<FilesCubit, FilesState>(
      builder: (context, state) => PopScope(
        canPop: !state.selecting,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) cubit.stopSelecting();
        },
        child: AppScaffold(
          title: state.selecting
              ? s.filesSelected(state.selected!.length)
              : s.navFiles,
          actions: state.files.isEmpty
              ? null
              : state.selecting
              ? _selectionActions(context, state)
              : [
                  const _Sort(),
                  AppIconButton(
                    Icons.checklist_rounded,
                    tooltip: s.filesSelect,
                    onPressed: cubit.select,
                  ),
                ],
          body: switch (state.phase) {
            FilesPhase.loading => const AppLoading(),
            FilesPhase.failed => Center(
              child: AppErrorView(
                message: s.filesLoadFailed,
                onRetry: cubit.retry,
              ),
            ),
            FilesPhase.ready when state.files.isEmpty => Center(
              child: SingleChildScrollView(
                child: AppEmptyView(
                  icon: Icons.folder_open_rounded,
                  message: s.filesEmpty,
                  action: AppButton(
                    s.filesBrowse,
                    onPressed: () => context.go('/tools'),
                  ),
                ),
              ),
            ),
            FilesPhase.ready => _Files(state),
          },
        ),
      ),
    );
  }

  static List<Widget> _selectionActions(
    BuildContext context,
    FilesState state,
  ) {
    final s = context.l10n;
    final cubit = context.read<FilesCubit>();
    final chosen = state.chosen;
    final ready = chosen.isNotEmpty && !state.deleting;
    return [
      AppIconButton(
        Icons.select_all_rounded,
        tooltip: s.filesSelectAll,
        onPressed: state.deleting ? null : cubit.selectAll,
      ),
      Builder(
        builder: (context) => AppIconButton(
          Icons.ios_share_rounded,
          tooltip: s.filesShare,
          onPressed: ready
              ? () =>
                    shareFrom(context, (origin) => cubit.share(chosen, origin))
              : null,
        ),
      ),
      AppIconButton(
        Icons.delete_outline_rounded,
        tooltip: s.filesDelete,
        onPressed: ready ? () => _delete(context, chosen) : null,
      ),
      AppIconButton(
        Icons.close_rounded,
        tooltip: s.filesSelectStop,
        onPressed: state.deleting ? null : cubit.stopSelecting,
      ),
    ];
  }
}

/// Asks first, because nothing brings the files back.
Future<void> _delete(BuildContext context, List<SavedFile> files) async {
  final s = context.l10n;
  final cubit = context.read<FilesCubit>();
  // Outlives the row of a deleted file.
  final page = Scaffold.of(context).context;
  final sure = await AppDialog.show<bool>(
    context,
    title: s.filesDeleteTitle(files.length),
    content: AppText(s.filesDeleteInfo),
    actions: [
      Builder(
        builder: (context) => AppTextButton(
          s.cancel,
          onPressed: () => Navigator.pop(context, false),
        ),
      ),
      Builder(
        builder: (context) => AppTextButton(
          s.filesDelete,
          onPressed: () => Navigator.pop(context, true),
        ),
      ),
    ],
  );
  if (sure != true || cubit.isClosed) return;
  final failed = await cubit.delete(files);
  if (!page.mounted) return;
  AppSnackbar.show(
    page,
    failed == 0 ? s.filesDeleted(files.length) : s.filesDeleteFailed(failed),
  );
}

class _Sort extends StatelessWidget {
  const _Sort();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<FilesCubit>();
    return PopupMenuButton<FileOrder>(
      tooltip: s.filesSort,
      icon: const Icon(Icons.sort_rounded),
      // Matches the icon buttons beside it.
      style: IconButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
      ),
      onSelected: cubit.sort,
      itemBuilder: (_) => [
        for (final order in FileOrder.values)
          CheckedPopupMenuItem(
            value: order,
            checked: order == cubit.state.order,
            child: Text(switch (order) {
              FileOrder.newest => s.filesNewest,
              FileOrder.largest => s.filesLargest,
            }),
          ),
      ],
    );
  }
}

class _Files extends StatelessWidget {
  const _Files(this.state);
  final FilesState state;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final shown = state.shown;
    final bytes = shown.fold(0, (sum, file) => sum + file.bytes);
    return RefreshIndicator(
      onRefresh: context.read<FilesCubit>().load,
      child: ListView.separated(
        padding: AppSpacing.gutter,
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: shown.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) => index == 0
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.md,
                children: [
                  if (state.deleting)
                    AppProgressIndicator(label: s.filesDelete),
                  if (state.kinds.length > 1) _Kinds(state),
                  AppText(
                    s.filesSummary(shown.length, s.fileSize(bytes)),
                    role: TextRole.hint,
                  ),
                ],
              )
            : _Row(
                shown[index - 1],
                key: ValueKey(shown[index - 1].path),
                selected: state.selected?.contains(shown[index - 1].path),
              ),
      ),
    );
  }
}

class _Kinds extends StatelessWidget {
  const _Kinds(this.state);
  final FilesState state;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<FilesCubit>();
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        for (final kind in <FileKind?>[null, ...state.kinds])
          ChoiceChip(
            label: Text(kind == null ? s.filesAll : s.fileKind(kind)),
            selected: kind == state.kind,
            onSelected: state.deleting ? null : (_) => cubit.show(kind),
          ),
      ],
    );
  }
}

enum _FileAction { open, share, save, delete }

class _Row extends StatelessWidget {
  const _Row(this.file, {super.key, required this.selected});
  final SavedFile file;

  /// Null outside selection.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<FilesCubit>();
    final row = AppFilePreview(
      name: file.name,
      bytes: file.bytes,
      detail: context.l10n.fileOrigin(file),
      thumbnail: FileThumbnail(file),
    );
    final selected = this.selected;
    return AppCard(
      onTap: selected == null ? () => _menu(context) : () => cubit.toggle(file),
      onLongPress: selected == null ? () => cubit.select(file) : null,
      child: selected == null
          ? row
          : MergeSemantics(
              child: Row(
                children: [
                  Expanded(child: row),
                  Checkbox(
                    value: selected,
                    onChanged: (_) => cubit.toggle(file),
                  ),
                ],
              ),
            ),
    );
  }

  Future<void> _menu(BuildContext context) async {
    final s = context.l10n;
    final cubit = context.read<FilesCubit>();
    final action = await AppBottomSheet.show<_FileAction>(
      context,
      (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppText(file.name, role: TextRole.title),
          const SizedBox(height: AppSpacing.sm),
          for (final (action, icon, label) in [
            (_FileAction.open, Icons.open_in_new_rounded, s.filesOpen),
            (_FileAction.share, Icons.ios_share_rounded, s.filesShare),
            (_FileAction.save, Icons.save_alt_rounded, s.dlSaveToDevice),
            (_FileAction.delete, Icons.delete_outline_rounded, s.filesDelete),
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon),
              title: Text(label),
              onTap: () => Navigator.pop(context, action),
            ),
        ],
      ),
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case _FileAction.open:
        final failure = await cubit.open(file);
        if (failure == null || !context.mounted) return;
        AppSnackbar.show(context, switch (failure) {
          OpenFailure.noApp => s.filesNoApp,
          OpenFailure.failed => s.filesOpenFailed,
        });
      case _FileAction.share:
        await shareFrom(context, (origin) => cubit.share([file], origin));
      case _FileAction.save:
        final saved = await cubit.saveToDevice(file);
        if (saved == false || !context.mounted) return;
        AppSnackbar.show(
          context,
          saved == null ? s.dlSaveFailed : s.dlSavedToDevice,
        );
      case _FileAction.delete:
        await _delete(context, [file]);
    }
  }
}
