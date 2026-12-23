import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../domain/pdf_unlock.dart';
import 'images_to_pdf_cubit.dart' show PdfPhase;
import 'unlock_pdf_cubit.dart';

class UnlockPdfScreen extends StatelessWidget {
  const UnlockPdfScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.unlockPdf,
    body: BlocBuilder<UnlockPdfCubit, UnlockPdfState>(
      buildWhen: (a, b) =>
          (a.file == null) != (b.file == null) ||
          (a.copy == null) != (b.copy == null) ||
          (a.phase == PdfPhase.loading) != (b.phase == PdfPhase.loading),
      builder: (context, state) {
        if (state.phase == PdfPhase.loading) return const AppLoading();
        const gap = SizedBox(height: AppSpacing.lg);
        return AppPinnedAction(
          action: state.file == null || state.copy != null
              ? null
              : const _Action(),
          child: ListView(
            padding: AppSpacing.gutter,
            children: state.file == null
                ? const [_Empty(), _Messages(), gap, _Recent()]
                : const [_Result(), _File(), gap, _Password(), gap, _Recent()],
          ),
        );
      },
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final picking = context.select(
      (UnlockPdfCubit c) => c.state.phase == PdfPhase.picking,
    );
    return AppCard(
      child: AppEmptyView(
        message: s.unlockPdfHelp,
        icon: Icons.lock_open_rounded,
        action: picking
            ? const AppLoading()
            : AppButton(
                s.pdfChoose,
                icon: Icons.file_open_outlined,
                onPressed: context.read<UnlockPdfCubit>().pick,
              ),
      ),
    );
  }
}

class _File extends StatelessWidget {
  const _File();

  static String _cipher(AppLocalizations s, PdfUnlockFile file) =>
      switch (file.cipher) {
        PdfLockCipher.aes256 => 'AES-256',
        PdfLockCipher.aes128 => 'AES-128',
        PdfLockCipher.rc4 => s.pdfUnlockRc4(file.bits),
      };

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final (file, phase) = context.select(
      (UnlockPdfCubit c) => (c.state.file, c.state.phase),
    );
    if (file == null) return const SizedBox.shrink();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          AppFilePreview(
            name: file.name,
            bytes: file.bytes,
            detail: switch (file.pages) {
              final pages? => s.pdfSummary(pages),
              null => null,
            },
            thumbnail: const AppGlyph(Icons.lock_outline_rounded),
          ),
          AppText(
            file.needsPassword
                ? s.pdfUnlockNeedsPassword(_cipher(s, file))
                : s.pdfUnlockRestricted(_cipher(s, file)),
            role: TextRole.hint,
          ),
          if (file.signed)
            AppText(s.pdfUnlockSigned, color: context.colors.error),
          if (phase == PdfPhase.picking)
            const AppLoading()
          else
            AppTextButton(
              s.pdfChooseAnother,
              onPressed: phase == PdfPhase.idle
                  ? context.read<UnlockPdfCubit>().pick
                  : null,
            ),
        ],
      ),
    );
  }
}

/// The password, for files that need one. Owns its controller, which
/// follows the Cubit when it forgets the password, and whether it shows.
class _Password extends StatelessWidget {
  const _Password();

  @override
  Widget build(BuildContext context) {
    final needed = context.select(
      (UnlockPdfCubit c) => c.state.file?.needsPassword ?? false,
    );
    return needed ? const _PasswordField() : const _Restricted();
  }
}

class _Restricted extends StatelessWidget {
  const _Restricted();

  @override
  Widget build(BuildContext context) =>
      AppCard(child: AppText(context.l10n.pdfUnlockNoPassword));
}

class _PasswordField extends StatefulWidget {
  const _PasswordField();

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  late final _password = TextEditingController(
    text: context.read<UnlockPdfCubit>().state.password,
  );
  final _hidden = ValueNotifier(true);

  @override
  void dispose() {
    _password.dispose();
    _hidden.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<UnlockPdfCubit>();
    final (wrong, canEdit) = context.select(
      (UnlockPdfCubit c) => (c.state.wrongPassword, c.state.canEdit),
    );
    return BlocListener<UnlockPdfCubit, UnlockPdfState>(
      listenWhen: (a, b) => a.password != b.password,
      listener: (context, state) {
        if (_password.text != state.password) _password.text = state.password;
      },
      child: AppCard(
        child: ValueListenableBuilder(
          valueListenable: _hidden,
          builder: (context, hidden, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              AppTextField(
                label: s.pdfPassword,
                controller: _password,
                onChanged: cubit.typePassword,
                onSubmitted: (_) => cubit.unlock(),
                enabled: canEdit,
                obscure: hidden,
                autocorrect: false,
                keyboardType: TextInputType.visiblePassword,
                action: TextInputAction.done,
                trailing: IconButton(
                  tooltip: hidden ? s.pdfPasswordShow : s.pdfPasswordHide,
                  onPressed: () => _hidden.value = !hidden,
                  icon: Icon(
                    hidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
                error: wrong ? s.pdfUnlockWrong : null,
              ),
              AppText(s.pdfUnlockPasswordHint, role: TextRole.hint),
            ],
          ),
        ),
      ),
    );
  }
}

/// The saved file, at the top of the page.
class _Result extends StatelessWidget {
  const _Result();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<UnlockPdfCubit>();
    final copy = context.select((UnlockPdfCubit c) => c.state.copy);
    if (copy == null) return const SizedBox.shrink();
    final (:pdf, :pages) = copy;
    final failed = context.select(
      (UnlockPdfCubit c) => c.state.failure != null,
    );
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          AppCard(
            child: ProcessingResultView(
              title: s.savedInApp,
              action: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.sm,
                children: [
                  Builder(
                    builder: (context) => AppButton(
                      s.pdfShare,
                      icon: Icons.ios_share_rounded,
                      onPressed: () => shareFrom(
                        context,
                        (origin) => cubit.share(pdf, origin),
                      ),
                    ),
                  ),
                  AppTextButton(s.pdfUnlockNew, onPressed: cubit.clear),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.sm,
                children: [
                  AppFilePreview(
                    name: pdf.name,
                    bytes: pdf.bytes,
                    detail: s.pdfSummary(pages),
                    thumbnail: const AppGlyph(Icons.lock_open_rounded),
                  ),
                  AppText(s.pdfUnlockDone, role: TextRole.hint),
                ],
              ),
            ),
          ),
          if (failed) const _Messages(),
        ],
      ),
    );
  }
}

/// The main button, or the progress it started, below the last failure.
class _Action extends StatelessWidget {
  const _Action();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<UnlockPdfCubit>();
    final (phase, progress, canUnlock, failed) = context.select(
      (UnlockPdfCubit c) => (
        c.state.phase,
        c.state.progress,
        c.state.canUnlock,
        c.state.failure != null,
      ),
    );
    if (phase
        case PdfPhase.creating || PdfPhase.cancelling || PdfPhase.committing) {
      return ProcessingProgress(
        label: switch (phase) {
          PdfPhase.cancelling => s.cancellingPhoto,
          PdfPhase.committing => s.savingPhoto,
          _ => s.pdfUnlockSaving,
        },
        value: progress,
        onCancel: phase == PdfPhase.creating ? cubit.cancel : null,
      );
    }
    final needsPassword = context.select(
      (UnlockPdfCubit c) => c.state.file?.needsPassword ?? true,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        if (failed) const _Messages(),
        AppButton(
          needsPassword ? s.pdfUnlockSave : s.pdfUnlockSaveRestricted,
          icon: Icons.lock_open_rounded,
          onPressed: canUnlock ? cubit.unlock : null,
        ),
      ],
    );
  }
}

class _Messages extends StatelessWidget {
  const _Messages();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final failure = context.select((UnlockPdfCubit c) => c.state.failure);
    // A wrong password shows under its field.
    if (failure == null || failure == PdfUnlockFailure.wrongPassword) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.md),
      child: Semantics(
        liveRegion: true,
        child: switch (failure) {
          PdfUnlockFailure.cancelled => AppText(
            s.cancelledPhoto,
            role: TextRole.hint,
          ),
          PdfUnlockFailure.history => AppText(
            s.photoHistoryFailed,
            role: TextRole.hint,
          ),
          final failure => AppErrorView(message: _reason(s, failure)),
        },
      ),
    );
  }

  static String _reason(AppLocalizations s, PdfUnlockFailure failure) =>
      switch (failure) {
        PdfUnlockFailure.notProtected => s.pdfUnlockNotProtected,
        PdfUnlockFailure.unsupported => s.pdfUnlockUnsupported,
        PdfUnlockFailure.empty => s.pdfEmpty,
        PdfUnlockFailure.tooBig => s.pdfUnlockTooBig(
          s.fileSize(pdfUnlockFileBytes),
        ),
        PdfUnlockFailure.wrongPassword => s.pdfUnlockWrong,
        PdfUnlockFailure.tooLarge => s.pdfReorderTooLarge,
        PdfUnlockFailure.read => s.fileFailed,
        PdfUnlockFailure.storageFull => s.storageFull,
        PdfUnlockFailure.busy => s.photoBusy,
        PdfUnlockFailure.cancelled => s.cancelledPhoto,
        PdfUnlockFailure.save => s.pdfUnlockFailed,
        PdfUnlockFailure.history => s.photoHistoryFailed,
      };
}

class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<UnlockPdfCubit>();
    final recent = context.select((UnlockPdfCubit c) => c.state.recent);
    if (recent.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        AppText(s.pdfRecent, role: TextRole.title),
        for (final pdf in recent)
          AppCard(
            key: ValueKey(pdf.path),
            child: Row(
              children: [
                Expanded(
                  child: AppFilePreview(
                    name: pdf.name,
                    bytes: pdf.bytes,
                    thumbnail: const AppGlyph(Icons.lock_open_rounded),
                  ),
                ),
                Builder(
                  builder: (context) => AppIconButton(
                    Icons.ios_share_rounded,
                    tooltip: s.pdfShare,
                    onPressed: () => shareFrom(
                      context,
                      (origin) => cubit.share(pdf, origin),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
