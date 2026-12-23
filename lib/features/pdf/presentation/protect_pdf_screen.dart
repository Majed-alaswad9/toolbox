import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../domain/pdf_protect.dart';
import 'images_to_pdf_cubit.dart' show PdfPhase;
import 'protect_pdf_cubit.dart';

class ProtectPdfScreen extends StatelessWidget {
  const ProtectPdfScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: context.l10n.protectPdf,
    body: BlocBuilder<ProtectPdfCubit, ProtectPdfState>(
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
      (ProtectPdfCubit c) => c.state.phase == PdfPhase.picking,
    );
    return AppCard(
      child: AppEmptyView(
        message: s.protectPdfHelp,
        icon: Icons.lock_outline_rounded,
        action: picking
            ? const AppLoading()
            : AppButton(
                s.pdfChoose,
                icon: Icons.file_open_outlined,
                onPressed: context.read<ProtectPdfCubit>().pick,
              ),
      ),
    );
  }
}

class _File extends StatelessWidget {
  const _File();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final (file, phase) = context.select(
      (ProtectPdfCubit c) => (c.state.file, c.state.phase),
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
            detail: s.pdfSummary(file.pages),
            thumbnail: const AppGlyph(Icons.picture_as_pdf_outlined),
          ),
          if (file.signed)
            AppText(s.pdfProtectSigned, color: context.colors.error),
          if (phase == PdfPhase.picking)
            const AppLoading()
          else
            AppTextButton(
              s.pdfChooseAnother,
              onPressed: phase == PdfPhase.idle
                  ? context.read<ProtectPdfCubit>().pick
                  : null,
            ),
        ],
      ),
    );
  }
}

/// The password and its confirmation. Owns their controllers, which follow
/// the Cubit when it forgets the password, and whether the text shows.
class _Password extends StatefulWidget {
  const _Password();

  @override
  State<_Password> createState() => _PasswordState();
}

class _PasswordState extends State<_Password> {
  late final _password = TextEditingController(
    text: context.read<ProtectPdfCubit>().state.password,
  );
  late final _confirmation = TextEditingController(
    text: context.read<ProtectPdfCubit>().state.confirmation,
  );
  final _hidden = ValueNotifier(true);

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    _hidden.dispose();
    super.dispose();
  }

  static void _follow(TextEditingController controller, String text) {
    if (controller.text != text) controller.text = text;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ProtectPdfCubit>();
    final (problem, mismatch, canEdit) = context.select(
      (ProtectPdfCubit c) =>
          (c.state.passwordProblem, c.state.mismatch, c.state.canEdit),
    );
    return BlocListener<ProtectPdfCubit, ProtectPdfState>(
      listenWhen: (a, b) =>
          a.password != b.password || a.confirmation != b.confirmation,
      listener: (context, state) {
        _follow(_password, state.password);
        _follow(_confirmation, state.confirmation);
      },
      child: AppCard(
        child: ValueListenableBuilder(
          valueListenable: _hidden,
          builder: (context, hidden, _) {
            final toggle = IconButton(
              tooltip: hidden ? s.pdfPasswordShow : s.pdfPasswordHide,
              onPressed: () => _hidden.value = !hidden,
              icon: Icon(
                hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                AppTextField(
                  label: s.pdfPassword,
                  controller: _password,
                  onChanged: cubit.typePassword,
                  enabled: canEdit,
                  obscure: hidden,
                  autocorrect: false,
                  keyboardType: TextInputType.visiblePassword,
                  action: TextInputAction.next,
                  trailing: toggle,
                  error: switch (problem) {
                    null || PdfPasswordProblem.mismatch => null,
                    PdfPasswordProblem.tooShort => s.pdfPasswordTooShort(
                      pdfPasswordMinLength,
                    ),
                    PdfPasswordProblem.tooLong => s.pdfPasswordTooLong,
                    PdfPasswordProblem.invisible => s.pdfPasswordInvisible,
                  },
                ),
                AppTextField(
                  label: s.pdfPasswordConfirm,
                  controller: _confirmation,
                  onChanged: cubit.typeConfirmation,
                  enabled: canEdit,
                  obscure: hidden,
                  autocorrect: false,
                  keyboardType: TextInputType.visiblePassword,
                  action: TextInputAction.done,
                  error: mismatch ? s.pdfPasswordMismatch : null,
                ),
                AppText(
                  s.pdfPasswordRules(pdfPasswordMinLength),
                  role: TextRole.hint,
                ),
                AppText(s.pdfPasswordWarning, role: TextRole.label),
              ],
            );
          },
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
    final cubit = context.read<ProtectPdfCubit>();
    final copy = context.select((ProtectPdfCubit c) => c.state.copy);
    if (copy == null) return const SizedBox.shrink();
    final (:pdf, :pages) = copy;
    final failed = context.select(
      (ProtectPdfCubit c) => c.state.failure != null,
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
                  AppTextButton(s.pdfProtectNew, onPressed: cubit.clear),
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
                    thumbnail: const AppGlyph(Icons.lock_outline_rounded),
                  ),
                  AppText(s.pdfProtectDone, role: TextRole.hint),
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
    final cubit = context.read<ProtectPdfCubit>();
    final (phase, progress, canProtect, failed) = context.select(
      (ProtectPdfCubit c) => (
        c.state.phase,
        c.state.progress,
        c.state.canProtect,
        c.state.failure != null,
      ),
    );
    if (phase
        case PdfPhase.creating || PdfPhase.cancelling || PdfPhase.committing) {
      return ProcessingProgress(
        label: switch (phase) {
          PdfPhase.cancelling => s.cancellingPhoto,
          PdfPhase.committing => s.savingPhoto,
          _ => s.pdfProtectSaving,
        },
        value: progress,
        onCancel: phase == PdfPhase.creating ? cubit.cancel : null,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        if (failed) const _Messages(),
        AppButton(
          s.pdfProtectSave,
          icon: Icons.lock_outline_rounded,
          onPressed: canProtect ? cubit.protect : null,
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
    final failure = context.select((ProtectPdfCubit c) => c.state.failure);
    if (failure == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.md),
      child: Semantics(
        liveRegion: true,
        child: switch (failure) {
          PdfProtectFailure.cancelled => AppText(
            s.cancelledPhoto,
            role: TextRole.hint,
          ),
          PdfProtectFailure.history => AppText(
            s.photoHistoryFailed,
            role: TextRole.hint,
          ),
          final failure => AppErrorView(message: _reason(s, failure)),
        },
      ),
    );
  }

  static String _reason(AppLocalizations s, PdfProtectFailure failure) =>
      switch (failure) {
        PdfProtectFailure.locked => s.pdfProtectLocked,
        PdfProtectFailure.unsupported => s.pdfUnsupported,
        PdfProtectFailure.empty => s.pdfEmpty,
        PdfProtectFailure.tooBig => s.pdfProtectTooBig(
          s.fileSize(pdfProtectFileBytes),
        ),
        PdfProtectFailure.tooLarge => s.pdfReorderTooLarge,
        PdfProtectFailure.read => s.fileFailed,
        PdfProtectFailure.storageFull => s.storageFull,
        PdfProtectFailure.busy => s.photoBusy,
        PdfProtectFailure.cancelled => s.cancelledPhoto,
        PdfProtectFailure.save => s.pdfProtectFailed,
        PdfProtectFailure.history => s.photoHistoryFailed,
      };
}

class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<ProtectPdfCubit>();
    final recent = context.select((ProtectPdfCubit c) => c.state.recent);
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
                    thumbnail: const AppGlyph(Icons.lock_outline_rounded),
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
