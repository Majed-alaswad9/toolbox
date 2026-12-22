import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../images/domain/photo.dart';
import '../../images/presentation/photo_tool_view.dart'
    show PhotoFailureView, PhotoImage, photoFailureMessage;
import 'image_text_cubit.dart';
import 'text_views.dart';

class ImageTextScreen extends StatelessWidget {
  const ImageTextScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.imageText,
    // Progress and saved files have their own selectors further down.
    body: BlocBuilder<ImageTextCubit, ImageTextState>(
      buildWhen: (a, b) =>
          a.phase != b.phase || a.photo != b.photo || a.failure != b.failure,
      builder: (context, state) => switch (state.phase) {
        ImageTextPhase.loading => const AppLoading(),
        ImageTextPhase.done => _Page(
          // A new scroll position keeps the result's title on screen.
          key: const ValueKey(ImageTextPhase.done),
          children: [_Result(photo: state.photo!, text: state.text!)],
        ),
        _ => _Page(
          children: [
            if (state.photo case final photo?)
              _Preview(photo)
            else
              const _Choose(),
            if (state.failure case final failure?)
              PhotoFailureView(failure, anyFormat: true),
            if (state.reading)
              const _Progress()
            else if (state.photo != null)
              _Retry(
                picking: state.phase == ImageTextPhase.picking,
                // Reading the same photo again would find nothing again.
                readable: state.failure != PhotoFailure.noText,
              )
            else
              const _Recent(),
          ],
        ),
      },
    ),
  );
}

class _Page extends StatelessWidget {
  const _Page({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: AppSpacing.gutter,
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: children,
    ),
  );
}

class _Choose extends StatelessWidget {
  const _Choose();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final picking = context.select(
      (ImageTextCubit cubit) => cubit.state.phase == ImageTextPhase.picking,
    );
    return AppCard(
      child: AppEmptyView(
        icon: Icons.document_scanner_outlined,
        message: s.imageTextHelp,
        action: picking ? const AppLoading() : const _Sources(),
      ),
    );
  }
}

class _Sources extends StatelessWidget {
  const _Sources();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ImageTextCubit>();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppButton(
          s.choosePhoto,
          icon: Icons.photo_library_outlined,
          onPressed: () => cubit.pick(PhotoOrigin.library),
        ),
        AppTextButton(
          s.takePhoto,
          onPressed: () => cubit.pick(PhotoOrigin.camera),
        ),
        AppTextButton(
          s.chooseImageFile,
          onPressed: () => cubit.pick(PhotoOrigin.files),
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview(this.photo);
  final Photo photo;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: AppSpacing.preview),
      child: AspectRatio(
        aspectRatio: photo.size.width / photo.size.height,
        child: ClipRRect(
          borderRadius: AppRadius.control,
          child: PhotoImage(MemoryImage(photo.preview)),
        ),
      ),
    ),
  );
}

class _Progress extends StatelessWidget {
  const _Progress();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ImageTextCubit>();
    return AppCard(
      child:
          BlocSelector<
            ImageTextCubit,
            ImageTextState,
            (ImageTextPhase, double?)
          >(
            selector: (state) => (state.phase, state.progress),
            builder: (context, status) {
              final (phase, progress) = status;
              final cancelling = phase == ImageTextPhase.cancelling;
              return ProcessingProgress(
                label: cancelling ? s.cancellingPhoto : s.imageTextReading,
                value: progress,
                onCancel: cancelling ? null : cubit.cancel,
              );
            },
          ),
    );
  }
}

/// After cancelling or a failure.
class _Retry extends StatelessWidget {
  const _Retry({required this.picking, required this.readable});
  final bool picking;
  final bool readable;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ImageTextCubit>();
    if (!readable) {
      return AppButton(
        s.anotherPhoto,
        icon: Icons.photo_library_outlined,
        onPressed: picking ? null : cubit.clear,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        AppButton(
          s.imageTextRead,
          icon: Icons.document_scanner_outlined,
          onPressed: picking ? null : cubit.read,
        ),
        AppTextButton(s.anotherPhoto, onPressed: picking ? null : cubit.clear),
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.photo, required this.text});
  final Photo photo;
  final String text;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ImageTextCubit>();
    return FoundText(
      text: text,
      source: _Preview(photo),
      hint: s.imageTextCheck,
      onSave: (text) async {
        final failure = await cubit.save(text);
        return failure == null ? s.savedInApp : photoFailureMessage(s, failure);
      },
      onShare: cubit.shareText,
      actions: [AppTextButton(s.anotherPhoto, onPressed: cubit.clear)],
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) => RecentTexts(
    context.select((ImageTextCubit c) => c.state.recent),
    onShare: context.read<ImageTextCubit>().share,
  );
}
