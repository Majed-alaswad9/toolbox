import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../home/presentation/tool_views.dart' show TileGrid;
import '../domain/monitor.dart';
import '../domain/network_info.dart';
import 'monitor_cubit.dart';
import 'network_info_screen.dart' show NetworkText;
import 'speed_screen.dart' show SpeedText;

const _accent = AppCategoryColors.network;

class MonitorScreen extends StatelessWidget {
  const MonitorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return AppScaffold(
      title: s.connectionMonitor,
      body: ListView(
        padding: AppSpacing.gutter,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.lg,
            children: [
              const _Status(),
              const _Chart(),
              const _Stats(),
              const _Timeline(),
              const _Sessions(),
              AppText(
                s.monPrivacy(s.fileSize(monitorBytesPerHour)),
                role: TextRole.hint,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

extension MonitorText on AppLocalizations {
  /// "0:42", "12:05" or "1:02:03".
  String clock(Duration duration) {
    final seconds = duration.inSeconds;
    final h = seconds ~/ 3600, m = seconds ~/ 60 % 60, sec = seconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(sec)}' : '$m:${two(sec)}';
  }

  String percent(double share) => NumberFormat.decimalPercentPattern(
    locale: localeName,
    decimalDigits: share > .999 || share < .001 ? 0 : 1,
  ).format(share);

  String latency(Duration value) =>
      '${millis(value.inMicroseconds / 1000)} $speedMs';

  String reason(ProbeFailure failure) => switch (failure) {
    ProbeFailure.offline => monReasonOffline,
    ProbeFailure.timeout => monReasonTimeout,
    ProbeFailure.blocked => monReasonBlocked,
  };

  String event(MonitorEvent event) => switch (event.kind) {
    MonitorEventKind.started => monEventStarted(
      connectionName(event.connection ?? Connection.none),
    ),
    MonitorEventKind.connection => monEventConnection(
      connectionName(event.connection ?? Connection.none),
    ),
    MonitorEventKind.lost => switch (event.failure) {
      null => monEventLost,
      final failure => monEventLostReason(reason(failure)),
    },
    MonitorEventKind.restored => monEventRestored(
      clock(event.duration ?? Duration.zero),
    ),
    MonitorEventKind.paused => monEventPaused,
    MonitorEventKind.resumed => monEventResumed,
  };
}

/// Where the monitor stands, with the latest latency and the main control.
class _Status extends StatelessWidget {
  const _Status();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<MonitorCubit>();
    return BlocBuilder<MonitorCubit, MonitorState>(
      builder: (context, state) {
        final session = state.session;
        if (session == null) {
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.lg,
              children: [
                const _Pulse(
                  color: _accent,
                  icon: Icons.monitor_heart_outlined,
                ),
                AppText(s.monIdle, align: TextAlign.center),
                AppButton(
                  s.monStart,
                  icon: Icons.play_arrow_rounded,
                  onPressed: cubit.start,
                ),
              ],
            ),
          );
        }
        final now = state.now ?? session.started;
        final last = session.samples.lastOrNull;
        final (label, color, icon) = switch (state) {
          MonitorState(active: false) => (
            s.monStopped,
            context.colors.onSurfaceVariant,
            Icons.stop_circle_outlined,
          ),
          MonitorState(paused: true) => (
            s.monPaused,
            context.colors.onSurfaceVariant,
            Icons.pause_circle_outline_rounded,
          ),
          _ when session.down => (
            s.monDown,
            context.colors.error,
            Icons.cloud_off_rounded,
          ),
          _ when last == null => (s.monChecking, _accent, Icons.sync_rounded),
          _ => (s.monOnline, context.palette.success, Icons.cloud_done_rounded),
        };
        return Semantics(
          container: true,
          liveRegion: true,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                Row(
                  spacing: AppSpacing.md,
                  children: [
                    _Pulse(color: color, icon: icon),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(label, role: TextRole.headline, color: color),
                          AppText(
                            [
                              s.connectionName(session.connection),
                              s.monFor(s.clock(session.monitoredAt(now))),
                            ].join(' · '),
                            role: TextRole.hint,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (last?.latency case final latency?)
                  MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(s.monLatency, role: TextRole.hint),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          spacing: AppSpacing.sm,
                          children: [
                            Flexible(
                              child: AppText(
                                s.millis(latency.inMicroseconds / 1000),
                                role: TextRole.display,
                                maxLines: 1,
                              ),
                            ),
                            AppText(
                              s.speedMs,
                              role: TextRole.title,
                              heading: false,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                if (state.active)
                  AppButton(
                    s.monStop,
                    icon: Icons.stop_rounded,
                    onPressed: cubit.stop,
                  )
                else
                  AppButton(
                    s.monStart,
                    icon: Icons.play_arrow_rounded,
                    onPressed: cubit.start,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The status icon in a soft ring of its color, cross-fading on change.
class _Pulse extends StatelessWidget {
  const _Pulse({required this.color, required this.icon});
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final ring = Container(
      width: AppSpacing.iconTile + AppSpacing.md,
      height: AppSpacing.iconTile + AppSpacing.md,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: .24), color.withValues(alpha: .04)],
        ),
        border: Border.all(color: color.withValues(alpha: .4)),
      ),
      child: Icon(icon, color: color),
    );
    return Center(
      child: AnimatedSwitcher(
        duration: still ? Duration.zero : AppDurations.change,
        child: KeyedSubtree(key: ValueKey((icon, color)), child: ring),
      ),
    );
  }
}

class _Chart extends StatelessWidget {
  const _Chart();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return BlocSelector<MonitorCubit, MonitorState, List<ProbeResult>?>(
      selector: (state) => state.session?.samples,
      builder: (context, samples) {
        if (samples == null || samples.isEmpty) return const SizedBox.shrink();
        final missed = samples.where((r) => !r.ok).length;
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              AppText(s.monChart, role: TextRole.title),
              Semantics(
                label: s.monChartLabel(
                  s.millis((samples.length - missed).toDouble()),
                  s.millis(missed.toDouble()),
                ),
                excludeSemantics: true,
                child: SizedBox(
                  height: AppSpacing.preview / 3,
                  // Time runs left to right in both languages.
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _LatencyPainter(
                      samples,
                      line: _accent,
                      miss: context.colors.error,
                      grid: context.colors.outlineVariant,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LatencyPainter extends CustomPainter {
  _LatencyPainter(
    this.samples, {
    required this.line,
    required this.miss,
    required this.grid,
  });
  final List<ProbeResult> samples;
  final Color line;
  final Color miss;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    const slots = MonitorSession.sampleLimit;
    final step = size.width / (slots - 1);
    final start = slots - samples.length;
    final peak = samples
        .map((r) => r.latency?.inMicroseconds ?? 0)
        .fold(100000, max);
    final top = peak * 1.15;
    double x(int i) => (start + i) * step;
    double y(Duration d) => size.height * (1 - d.inMicroseconds / top);

    final rule = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final f in [0.0, .5, 1.0]) {
      canvas.drawLine(
        Offset(0, size.height * f),
        Offset(size.width, size.height * f),
        rule,
      );
    }
    final missed = Paint()..color = miss.withValues(alpha: .35);
    final stroke = Paint()
      ..color = line
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [line.withValues(alpha: .28), line.withValues(alpha: 0)],
      ).createShader(Offset.zero & size);

    // Each unbroken run of answers is one line.
    var run = <Offset>[];
    void flush() {
      if (run.isEmpty) return;
      final path = Path()..addPolygon(run, false);
      final area = Path.from(path)
        ..lineTo(run.last.dx, size.height)
        ..lineTo(run.first.dx, size.height)
        ..close();
      canvas
        ..drawPath(area, fill)
        ..drawPath(path, stroke);
      // A lone answer between misses still shows as a dot.
      if (run.length == 1) {
        canvas.drawCircle(run.single, 2, Paint()..color = line);
      }
      run = [];
    }

    for (var i = 0; i < samples.length; i++) {
      final latency = samples[i].latency;
      if (latency == null) {
        flush();
        canvas.drawRect(
          Rect.fromLTWH(x(i) - step / 2, 0, max(step, 2), size.height),
          missed,
        );
      } else {
        run.add(Offset(x(i), y(latency)));
      }
    }
    flush();
  }

  @override
  bool shouldRepaint(_LatencyPainter old) =>
      old.samples != samples ||
      old.line != line ||
      old.miss != miss ||
      old.grid != grid;
}

class _Stats extends StatelessWidget {
  const _Stats();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return BlocBuilder<MonitorCubit, MonitorState>(
      buildWhen: (a, b) => a.session != b.session || a.now != b.now,
      builder: (context, state) {
        final session = state.session;
        if (session == null || session.probes == 0) {
          return const SizedBox.shrink();
        }
        final now = state.now ?? session.started;
        final uptime = session.uptimeAt(now);
        final loss = session.loss;
        final longest = session.longestAt(now);
        return TileGrid(
          columns: 2,
          children: [
            _Stat(
              Icons.timelapse_rounded,
              s.monUptime,
              uptime == null ? '–' : s.percent(uptime),
            ),
            _Stat(
              Icons.report_gmailerrorred_rounded,
              s.monLoss,
              loss == null ? '–' : s.percent(loss),
            ),
            _Stat(
              Icons.speed_rounded,
              s.monAverage,
              session.averageLatency == null
                  ? '–'
                  : s.latency(session.averageLatency!),
            ),
            _Stat(
              Icons.multiline_chart_rounded,
              s.speedJitter,
              session.jitter == null ? '–' : s.latency(session.jitter!),
            ),
            _Stat(
              Icons.cloud_off_rounded,
              s.monOutages,
              s.millis(session.outages.length.toDouble()),
            ),
            _Stat(
              Icons.hourglass_bottom_rounded,
              s.monLongest,
              longest == null ? '–' : s.clock(longest),
            ),
          ],
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xs,
        children: [
          Row(
            spacing: AppSpacing.xs,
            children: [
              Icon(icon, size: AppSpacing.iconSmall, color: _accent),
              Expanded(child: AppText(label, role: TextRole.hint, maxLines: 2)),
            ],
          ),
          AppText(value, role: TextRole.title, heading: false),
        ],
      ),
    ),
  );
}

class _Timeline extends StatelessWidget {
  const _Timeline();

  /// Events shown, newest first.
  static const shown = 30;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return BlocSelector<MonitorCubit, MonitorState, List<MonitorEvent>?>(
      selector: (state) => state.session?.events,
      builder: (context, events) {
        if (events == null || events.isEmpty) return const SizedBox.shrink();
        // Western digits, like every other figure in the app.
        final time = DateFormat.jms(s.localeName)..useNativeDigits = false;
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              AppText(s.monTimeline, role: TextRole.title),
              for (final event in events.reversed.take(shown))
                MergeSemantics(
                  child: Row(
                    spacing: AppSpacing.sm,
                    children: [
                      Icon(
                        switch (event.kind) {
                          MonitorEventKind.started => Icons.play_arrow_rounded,
                          MonitorEventKind.connection =>
                            Icons.swap_horiz_rounded,
                          MonitorEventKind.lost => Icons.cloud_off_rounded,
                          MonitorEventKind.restored => Icons.cloud_done_rounded,
                          MonitorEventKind.paused => Icons.pause_rounded,
                          MonitorEventKind.resumed => Icons.play_arrow_rounded,
                        },
                        size: AppSpacing.iconSmall,
                        color: switch (event.kind) {
                          MonitorEventKind.lost => context.colors.error,
                          MonitorEventKind.restored => context.palette.success,
                          _ => context.colors.onSurfaceVariant,
                        },
                      ),
                      Expanded(child: AppText(s.event(event))),
                      AppText(
                        time.format(event.at.toLocal()),
                        role: TextRole.hint,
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
}

class _Sessions extends StatelessWidget {
  const _Sessions();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return BlocSelector<MonitorCubit, MonitorState, List<MonitorSummary>>(
      selector: (state) => state.history,
      builder: (context, history) {
        if (history.isEmpty) return const SizedBox.shrink();
        final dates = MaterialLocalizations.of(context);
        final clock = MediaQuery.alwaysUse24HourFormatOf(context);
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              Row(
                children: [
                  Expanded(child: AppText(s.monSessions, role: TextRole.title)),
                  AppTextButton(
                    s.monClear,
                    onPressed: context.read<MonitorCubit>().clearHistory,
                  ),
                ],
              ),
              for (final summary in history)
                MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        [
                          dates.formatShortDate(summary.started.toLocal()),
                          dates.formatTimeOfDay(
                            TimeOfDay.fromDateTime(summary.started.toLocal()),
                            alwaysUse24HourFormat: clock,
                          ),
                          s.clock(summary.duration),
                        ].join(' · '),
                        role: TextRole.hint,
                      ),
                      AppText(
                        [
                          if (summary.uptime case final uptime?)
                            s.monUptimeShort(s.percent(uptime)),
                          s.monOutageCount(summary.outages),
                          if (summary.latency case final latency?)
                            s.latency(latency),
                        ].join(' · '),
                        role: TextRole.label,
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
}
