import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../domain/download.dart';
import 'download_cubit.dart';

/// Both download tools. The Cubit's kind decides which one.
class DownloadScreen extends StatelessWidget {
  const DownloadScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final video = context.read<DownloadCubit>().kind == DownloadKind.video;
    return AppScaffold(
      title: video ? s.videoDownloader : s.fileDownloader,
      body: ListView(
        padding: AppSpacing.gutter,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.lg,
            children: [
              const _Link(),
              const _Outcome(),
              const _Active(),
              const _Recent(),
              AppText(s.dlPrivacy, role: TextRole.hint),
            ],
          ),
        ],
      ),
    );
  }
}

extension DownloadText on AppLocalizations {
  String linkError(LinkError error) => switch (error) {
    LinkError.empty => dlEmptyLink,
    LinkError.invalid => dlInvalidLink,
    LinkError.restricted => dlRestricted,
  };

  String downloadFailure(DownloadFailure failure) => switch (failure) {
    DownloadFailure.offline => dlOffline,
    DownloadFailure.insecure => dlInsecure,
    DownloadFailure.notFound => dlNotFound,
    DownloadFailure.denied => dlDenied,
    DownloadFailure.server => dlServer,
    DownloadFailure.webPage => dlWebPage,
    DownloadFailure.noVideo => dlNoVideo,
    DownloadFailure.streaming => dlStreaming,
    DownloadFailure.restricted => dlRestricted,
    DownloadFailure.notVideo => dlNotVideo,
    DownloadFailure.storageFull => storageFull,
    DownloadFailure.incomplete => dlIncomplete,
    DownloadFailure.failed => dlFailed,
  };

  String downloadStatus(DownloadStatus status) => switch (status) {
    DownloadStatus.waiting => dlWaiting,
    DownloadStatus.running => dlRunning,
    DownloadStatus.paused => dlPaused,
    DownloadStatus.retrying => dlRetrying,
    DownloadStatus.saving => dlSaving,
    DownloadStatus.failed => dlFailed,
  };

  /// Such as "12 MB of 40 MB · 3 MB/s · 0:09 left", with what is known.
  String downloadProgress(Download download) => [
    if (download.bytes case final total?)
      if (download.progress case final progress?)
        dlOf(fileSize((total * progress).round()), fileSize(total))
      else
        fileSize(total),
    if (download.speed case final speed? when speed > 0)
      dlSpeed(fileSize(speed.round())),
    if (download.remaining case final left?) dlLeft(_clock(left)),
  ].join(' · ');

  DownloadNotices get downloadNotices => (
    running: dlNoticeRunning,
    left: dlLeft(noticeTime),
    complete: dlNoticeComplete,
    failed: dlNoticeFailed,
    paused: dlNoticePaused,
    cancel: cancel,
    pause: dlPause,
    resume: dlResume,
  );

  static String _clock(Duration time) {
    String two(int value) => value.toString().padLeft(2, '0');
    final minutes = time.inMinutes % 60, seconds = two(time.inSeconds % 60);
    return time.inHours > 0
        ? '${time.inHours}:${two(minutes)}:$seconds'
        : '$minutes:$seconds';
  }
}

IconData _icon(DownloadKind kind) => switch (kind) {
  DownloadKind.file => Icons.insert_drive_file_outlined,
  DownloadKind.video => Icons.video_file_outlined,
};

class _Link extends StatefulWidget {
  const _Link();

  @override
  State<_Link> createState() => _LinkState();
}

/// Owns only the field's controller.
class _LinkState extends State<_Link> {
  final _link = TextEditingController();

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _check() {
    FocusManager.instance.primaryFocus?.unfocus();
    context.read<DownloadCubit>().check(_link.text);
  }

  /// Reads the clipboard only on a tap.
  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      AppSnackbar.show(context, context.l10n.dlPasteEmpty);
      return;
    }
    _link.text = text;
    context.read<DownloadCubit>().edited();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<DownloadCubit>();
    final video = cubit.kind == DownloadKind.video;
    final (checking, error) = context.select(
      (DownloadCubit c) => (c.state.checking, c.state.linkError),
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          AppText(video ? s.dlHelpVideo : s.dlHelpFile, role: TextRole.hint),
          AppTextField(
            label: s.dlLink,
            controller: _link,
            error: error == null ? null : s.linkError(error),
            enabled: !checking,
            leading: const Icon(Icons.link_rounded),
            trailing: IconButton(
              tooltip: s.dlPaste,
              onPressed: checking ? null : _paste,
              icon: const Icon(Icons.content_paste_rounded),
            ),
            action: TextInputAction.go,
            keyboardType: TextInputType.url,
            autocorrect: false,
            textDirection: TextDirection.ltr,
            onChanged: (_) => cubit.edited(),
            onSubmitted: (_) => _check(),
          ),
          if (checking)
            ProcessingProgress(
              label: video ? s.dlCheckingVideo : s.dlCheckingFile,
              onCancel: cubit.stopChecking,
            )
          else
            AppButton(
              video ? s.dlCheckVideo : s.dlCheckFile,
              icon: Icons.search_rounded,
              onPressed: _check,
            ),
        ],
      ),
    );
  }
}

/// What the link offers, or why it offers nothing.
class _Outcome extends StatelessWidget {
  const _Outcome();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<DownloadCubit>();
    final (found, failure, permitted) = context.select(
      (DownloadCubit c) => (c.state.found, c.state.failure, c.state.permitted),
    );
    final video = cubit.kind == DownloadKind.video;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        if (failure != null) AppErrorView(message: s.downloadFailure(failure)),
        if (found.isNotEmpty)
          Semantics(
            liveRegion: true,
            container: true,
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.md,
                children: [
                  if (video) ...[
                    AppText(
                      s.dlFound(found.length),
                      role: TextRole.title,
                      heading: false,
                    ),
                    AppCheckbox(
                      label: s.dlPermission,
                      value: permitted,
                      onChanged: cubit.permit,
                    ),
                  ],
                  for (final file in found)
                    _Offer(
                      file,
                      kind: cubit.kind,
                      onDownload: video && !permitted
                          ? null
                          : () => cubit.download(file),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Offer extends StatelessWidget {
  const _Offer(this.file, {required this.kind, required this.onDownload});
  final RemoteFile file;
  final DownloadKind kind;
  final VoidCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        _Named(
          icon: _icon(kind),
          name: file.name,
          detail: [
            switch (file.bytes) {
              final bytes? => s.fileSize(bytes),
              null => s.dlUnknownSize,
            },
            ?file.format?.label,
            file.url.host,
          ].join(' · '),
        ),
        if (!file.resumable) AppText(s.dlNoResume, role: TextRole.hint),
        Semantics(
          label: s.dlDownloadNamed(file.name),
          button: true,
          enabled: onDownload != null,
          onTap: onDownload,
          excludeSemantics: true,
          child: AppButton(
            s.dlDownload,
            icon: Icons.download_rounded,
            onPressed: onDownload,
          ),
        ),
      ],
    );
  }
}

/// A file with an icon, its name and one line about it.
class _Named extends StatelessWidget {
  const _Named({required this.icon, required this.name, required this.detail});
  final IconData icon;
  final String name;
  final String detail;

  @override
  Widget build(BuildContext context) => Row(
    spacing: AppSpacing.md,
    children: [
      AppGlyph(icon),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(name, role: TextRole.label, maxLines: 2),
            if (detail.isNotEmpty) AppText(detail, role: TextRole.hint),
          ],
        ),
      ),
    ],
  );
}

class _Active extends StatelessWidget {
  const _Active();

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<DownloadCubit, DownloadState>(
        buildWhen: (a, b) => a.active != b.active,
        builder: (context, state) {
          if (state.active.isEmpty) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              AppText(context.l10n.dlActive, role: TextRole.title),
              for (final download in state.active)
                _Transfer(download, key: ValueKey(download.id)),
            ],
          );
        },
      );
}

class _Transfer extends StatelessWidget {
  const _Transfer(this.download, {super.key});
  final Download download;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<DownloadCubit>();
    final status = download.status;
    final failed = status == DownloadStatus.failed;
    final id = download.id;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          _Named(
            icon: _icon(download.kind),
            name: download.name,
            detail: s.downloadProgress(download),
          ),
          if (failed)
            Semantics(
              liveRegion: true,
              child: AppText(
                s.downloadFailure(download.failure ?? DownloadFailure.failed),
                color: context.colors.error,
              ),
            )
          else
            ProcessingProgress(
              label: s.downloadStatus(status),
              // A paused bar must not look busy.
              value:
                  download.progress ??
                  (status == DownloadStatus.paused ? 0 : null),
            ),
          if (status != DownloadStatus.saving)
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              children: [
                AppTextButton(
                  failed ? s.dlDismiss : s.cancel,
                  onPressed: () => cubit.cancel(id),
                ),
                if (failed)
                  AppTextButton(s.retry, onPressed: () => cubit.resume(id))
                else if (status == DownloadStatus.paused)
                  AppTextButton(s.dlResume, onPressed: () => cubit.resume(id))
                else if (download.resumable)
                  AppTextButton(
                    s.dlPause,
                    onPressed: status.canPause ? () => cubit.pause(id) : null,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<DownloadCubit>();
    final recent = context.select((DownloadCubit c) => c.state.recent);
    if (recent.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        AppText(s.dlRecent, role: TextRole.title),
        for (final file in recent)
          AppCard(
            key: ValueKey(file.path),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.sm,
              children: [
                AppFilePreview(
                  name: file.name,
                  bytes: file.bytes,
                  thumbnail: AppGlyph(_icon(cubit.kind)),
                ),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.sm,
                  children: [
                    AppTextButton(
                      s.dlSaveToDevice,
                      onPressed: () => _save(context, file),
                    ),
                    Builder(
                      builder: (context) => AppTextButton(
                        s.dlShare,
                        onPressed: () => shareFrom(
                          context,
                          (origin) => cubit.share(file, origin),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  static Future<void> _save(BuildContext context, SavedDownload file) async {
    final saved = await context.read<DownloadCubit>().saveToDevice(file);
    if (saved == false || !context.mounted) return;
    AppSnackbar.show(
      context,
      saved == null ? context.l10n.dlSaveFailed : context.l10n.dlSavedToDevice,
    );
  }
}
