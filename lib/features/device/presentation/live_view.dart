import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import 'live_cubit.dart';

/// Shows a sensor's readings, or why there are none.
class LiveView<C extends LiveCubit<T>, T extends Object>
    extends StatelessWidget {
  const LiveView({super.key, required this.missing, required this.builder});

  /// Says that the device doesn't have the sensor.
  final String missing;
  final Widget Function(BuildContext context, T value) builder;

  @override
  Widget build(BuildContext context) => BlocBuilder<C, LiveState<T>>(
    builder: (context, state) => switch (state) {
      LiveState(:final value?) => builder(context, value),
      LiveState(status: LiveStatus.missing) => Center(
        child: AppEmptyView(message: missing, icon: Icons.sensors_off_rounded),
      ),
      LiveState(status: LiveStatus.silent) => Center(
        child: AppErrorView(
          message: context.l10n.sensorSilent,
          onRetry: context.read<C>().listen,
        ),
      ),
      _ => const Padding(padding: AppSpacing.gutter, child: AppLoading()),
    },
  );
}

/// The page around a sensor tool, with its notes below.
class LivePage extends StatelessWidget {
  const LivePage({
    super.key,
    required this.title,
    required this.children,
    required this.note,
  });
  final String title;
  final List<Widget> children;
  final String note;

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: title,
    body: ListView(
      padding: AppSpacing.gutter,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.lg,
          children: [
            ...children,
            AppText(note, role: TextRole.hint),
            AppText(context.l10n.deviceLocal, role: TextRole.hint),
          ],
        ),
      ],
    ),
  );
}
