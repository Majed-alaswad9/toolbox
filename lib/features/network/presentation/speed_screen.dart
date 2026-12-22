import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../home/presentation/tool_views.dart' show TileGrid;
import '../domain/speed_test.dart';
import 'speed_cubit.dart';
import 'speed_gauge.dart';

/// Updates in one direction's trace when it runs to its time limit.
final _slots =
    const SpeedBudget().phase.inMilliseconds ~/
    const SpeedBudget().tick.inMilliseconds;

class SpeedScreen extends StatelessWidget {
  const SpeedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return AppScaffold(
      title: s.speedTest,
      body: ListView(
        padding: AppSpacing.gutter,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.lg,
            children: [
              const _Dial(),
              const _Status(),
              const _Metrics(),
              const _Uses(),
              const _Recent(),
              AppText(
                s.speedPrivacy(s.fileSize(const SpeedBudget().bytes)),
                role: TextRole.hint,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

extension SpeedText on AppLocalizations {
  /// Two decimals below 10 Mbps, one below 100 and none above.
  String mbps(double bitsPerSecond) {
    final value = bitsPerSecond / 1e6;
    final digits = value < 10
        ? 2
        : value < 100
        ? 1
        : 0;
    return _number(digits).format(value);
  }

  String millis(double value, {int digits = 0}) =>
      _number(digits).format(value);

  NumberFormat _number(int digits) => _formats.putIfAbsent(
    (localeName, digits),
    () => NumberFormat.decimalPatternDigits(
      locale: localeName,
      decimalDigits: digits,
    ),
  );

  static final _formats = <(String, int), NumberFormat>{};

  String useName(ConnectionUse use) => switch (use) {
    ConnectionUse.browsing => useBrowsing,
    ConnectionUse.hdVideo => useHdVideo,
    ConnectionUse.uhdVideo => useUhdVideo,
    ConnectionUse.videoCalls => useVideoCalls,
    ConnectionUse.gaming => useGaming,
  };
}

/// The dial, with the start button or the live reading in its middle.
class _Dial extends StatelessWidget {
  const _Dial();

  @override
  Widget build(BuildContext context) => BlocBuilder<SpeedTestCubit, SpeedState>(
    buildWhen: (a, b) =>
        a.stage != b.stage ||
        a.gauge != b.gauge ||
        a.ping != b.ping ||
        a.download != b.download,
    builder: (context, state) {
      final s = context.l10n;
      final upload = state.stage == SpeedStage.upload;
      return SpeedGauge(
        rate: state.gauge,
        color: upload ? AppSpeedColors.upload : AppSpeedColors.download,
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : AppDurations.change,
          child: switch (state.stage) {
            SpeedStage.idle => SpeedStartButton(
              key: const ValueKey(SpeedStage.idle),
              label: s.speedStart,
              semanticLabel: s.speedStartLabel,
              onPressed: context.read<SpeedTestCubit>().start,
            ),
            SpeedStage.latency => _Reading(
              value: switch (state.ping) {
                final ping? => s.millis(ping),
                null => '–',
              },
              unit: s.speedMs,
              label: s.speedPing,
              icon: Icons.timer_outlined,
            ),
            SpeedStage.download || SpeedStage.done => _Reading(
              value: s.mbps(state.gauge),
              unit: s.speedMbps,
              label: s.speedDownload,
              icon: Icons.arrow_downward_rounded,
              color: AppSpeedColors.download,
            ),
            SpeedStage.upload => _Reading(
              value: s.mbps(state.gauge),
              unit: s.speedMbps,
              label: s.speedUpload,
              icon: Icons.arrow_upward_rounded,
              color: AppSpeedColors.upload,
            ),
          },
        ),
      );
    },
  );
}

class _Reading extends StatelessWidget {
  const _Reading({
    required this.value,
    required this.unit,
    required this.label,
    required this.icon,
    this.color,
  });
  final String value;
  final String unit;
  final String label;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    widthFactor: .6,
    child: MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: AppText(value, role: TextRole.display),
          ),
          AppText(unit, role: TextRole.hint),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.xs,
            children: [
              Icon(
                icon,
                size: AppSpacing.iconSmall,
                color: color ?? context.colors.onSurfaceVariant,
              ),
              Flexible(child: AppText(label, role: TextRole.label)),
            ],
          ),
        ],
      ),
    ),
  );
}

/// What the test is doing, where it measures and what can be done next.
class _Status extends StatelessWidget {
  const _Status();

  @override
  Widget build(BuildContext context) => BlocBuilder<SpeedTestCubit, SpeedState>(
    buildWhen: (a, b) =>
        a.stage != b.stage ||
        a.server != b.server ||
        a.failure != b.failure ||
        a.bytes != b.bytes && b.stage == SpeedStage.done,
    builder: (context, state) {
      final s = context.l10n;
      final cubit = context.read<SpeedTestCubit>();
      final server = state.server;
      return Column(
        spacing: AppSpacing.sm,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: AppSpacing.xs,
            children: [
              Icon(
                Icons.dns_outlined,
                size: AppSpacing.iconSmall,
                color: context.colors.onSurfaceVariant,
              ),
              AppText(
                server == null ? s.speedServerUnknown : s.speedServer(server),
                role: TextRole.hint,
              ),
            ],
          ),
          Semantics(
            liveRegion: true,
            child: AppText(switch (state.stage) {
              SpeedStage.idle => s.speedIdle,
              SpeedStage.latency => s.speedMeasuringPing,
              SpeedStage.download => s.speedMeasuringDownload,
              SpeedStage.upload => s.speedMeasuringUpload,
              SpeedStage.done => [
                s.speedFinished,
                s.speedDataUsed(s.fileSize(state.bytes)),
              ].join(' · '),
            }, align: TextAlign.center),
          ),
          if (state.running)
            AppTextButton(s.speedStop, onPressed: cubit.cancel)
          else if (state.stage == SpeedStage.done)
            AppButton(
              s.speedAgain,
              icon: Icons.refresh_rounded,
              onPressed: cubit.start,
            ),
          if (state.failure case final failure?)
            AppErrorView(
              message: switch (failure) {
                SpeedFailure.offline => s.speedOffline,
                SpeedFailure.server => s.speedInterrupted,
              },
              onRetry: cubit.start,
            ),
        ],
      );
    },
  );
}

/// The four measurements, the running one outlined in its color.
class _Metrics extends StatelessWidget {
  const _Metrics();

  @override
  Widget build(BuildContext context) => BlocBuilder<SpeedTestCubit, SpeedState>(
    builder: (context, state) {
      final s = context.l10n;
      final stage = state.stage;
      final measuring = stage == SpeedStage.latency;
      String? live(SpeedStage running, double? result) => switch (result) {
        final value? => s.mbps(value),
        null when stage == running => s.mbps(state.rate),
        _ => null,
      };
      return TileGrid(
        columns: 2,
        children: [
          _Metric(
            label: s.speedDownload,
            unit: s.speedMbps,
            icon: Icons.arrow_downward_rounded,
            color: AppSpeedColors.download,
            value: live(SpeedStage.download, state.download),
            done: stage == SpeedStage.download ? state.done : null,
            trace: state.downloadTrace,
          ),
          _Metric(
            label: s.speedUpload,
            unit: s.speedMbps,
            icon: Icons.arrow_upward_rounded,
            color: AppSpeedColors.upload,
            value: live(SpeedStage.upload, state.upload),
            done: stage == SpeedStage.upload ? state.done : null,
            trace: state.uploadTrace,
          ),
          _Metric(
            label: s.speedPing,
            unit: s.speedMs,
            icon: Icons.timer_outlined,
            color: context.colors.primary,
            value: switch (state.ping) {
              final ping? => s.millis(ping),
              null => null,
            },
            done: measuring ? state.done : null,
          ),
          _Metric(
            label: s.speedJitter,
            unit: s.speedMs,
            icon: Icons.ssid_chart_rounded,
            color: context.colors.primary,
            value: switch (state.jitter) {
              final jitter? => s.millis(jitter, digits: 1),
              null => null,
            },
            done: measuring ? state.done : null,
          ),
        ],
      );
    },
  );
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.unit,
    required this.icon,
    required this.color,
    required this.value,
    required this.done,
    this.trace,
  });
  final String label;
  final String unit;
  final IconData icon;
  final Color color;

  /// Null until measured.
  final String? value;

  /// Progress while this measurement runs, otherwise null.
  final double? done;

  /// Live rates, for the measurements that have them.
  final List<double>? trace;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final active = done != null;
    final reading = value;
    return Semantics(
      container: true,
      label: reading == null
          ? label
          : context.l10n.speedReading(label, reading, unit),
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppDurations.change,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadius.card,
          border: Border.all(
            color: active ? color : colors.outlineVariant,
            width: active ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xs,
                children: [
                  Row(
                    spacing: AppSpacing.xs,
                    children: [
                      Icon(icon, size: AppSpacing.iconSmall, color: color),
                      Expanded(
                        child: AppText(label, role: TextRole.hint, maxLines: 1),
                      ),
                    ],
                  ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: AppSpacing.xs,
                    children: [
                      AppText(reading ?? '–', role: TextRole.headline),
                      if (reading != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: AppText(unit, role: TextRole.hint),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            // The trace fills across its phase, so it also shows progress.
            SizedBox(
              height: AppSpacing.xxl,
              child: trace == null
                  ? Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: done == null
                          ? null
                          : AppProgressIndicator(label: label, value: done),
                    )
                  : SpeedTrace(trace!, color: color, slots: _slots),
            ),
          ],
        ),
      ),
    );
  }
}

/// Everyday uses the finished result can carry.
class _Uses extends StatelessWidget {
  const _Uses();

  @override
  Widget build(BuildContext context) =>
      BlocSelector<SpeedTestCubit, SpeedState, SpeedResult?>(
        selector: (state) =>
            state.stage == SpeedStage.done ? state.result : null,
        builder: (context, result) {
          if (result == null) return const SizedBox.shrink();
          final s = context.l10n;
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                AppText(s.speedUses, role: TextRole.title),
                for (final use in ConnectionUse.values)
                  _Use(s.useName(use), fits: use.fits(result)),
                AppText(s.speedUsesNote, role: TextRole.hint),
              ],
            ),
          );
        },
      );
}

class _Use extends StatelessWidget {
  const _Use(this.name, {required this.fits});
  final String name;
  final bool fits;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final color = fits
        ? context.palette.success
        : context.colors.onSurfaceVariant;
    return MergeSemantics(
      child: Row(
        spacing: AppSpacing.md,
        children: [
          Icon(
            fits
                ? Icons.check_circle_rounded
                : Icons.do_not_disturb_on_outlined,
            color: color,
          ),
          Expanded(child: AppText(name)),
          AppText(fits ? s.speedFits : s.speedStruggles, color: color),
        ],
      ),
    );
  }
}

/// Earlier results on this device, newest first.
class _Recent extends StatelessWidget {
  const _Recent();

  @override
  Widget build(BuildContext context) =>
      BlocSelector<SpeedTestCubit, SpeedState, List<SpeedResult>>(
        selector: (state) => state.history,
        builder: (context, history) {
          if (history.isEmpty) return const SizedBox.shrink();
          final s = context.l10n;
          final dates = MaterialLocalizations.of(context);
          final clock = MediaQuery.alwaysUse24HourFormatOf(context);
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                AppText(s.speedRecent, role: TextRole.title),
                for (final result in history)
                  MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(
                          [
                            dates.formatShortDate(result.created.toLocal()),
                            dates.formatTimeOfDay(
                              TimeOfDay.fromDateTime(result.created.toLocal()),
                              alwaysUse24HourFormat: clock,
                            ),
                          ].join(' · '),
                          role: TextRole.hint,
                        ),
                        Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.xs,
                          children: [
                            _Figure(
                              Icons.arrow_downward_rounded,
                              AppSpeedColors.download,
                              label: s.speedDownload,
                              value: s.mbps(result.download),
                              unit: s.speedMbps,
                            ),
                            _Figure(
                              Icons.arrow_upward_rounded,
                              AppSpeedColors.upload,
                              label: s.speedUpload,
                              value: s.mbps(result.upload),
                              unit: s.speedMbps,
                            ),
                            _Figure(
                              Icons.timer_outlined,
                              context.colors.onSurfaceVariant,
                              label: s.speedPing,
                              value: s.millis(result.ping),
                              unit: s.speedMs,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      );
}

class _Figure extends StatelessWidget {
  const _Figure(
    this.icon,
    this.color, {
    required this.label,
    required this.value,
    required this.unit,
  });
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String unit;

  /// The icon names the measurement on screen. Screen readers hear its name.
  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.speedReading(label, value, unit),
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        Icon(icon, size: AppSpacing.iconSmall, color: color),
        Flexible(child: AppText('$value $unit', role: TextRole.label)),
      ],
    ),
  );
}
