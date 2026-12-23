import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../utilities/presentation/utility_views.dart' show FactRow;
import 'detail_cubit.dart';

/// A device tool's page: loading, an error to retry, or the details.
class DetailPage<C extends DetailCubit<T>, T extends Object>
    extends StatelessWidget {
  const DetailPage({super.key, required this.title, required this.builder});
  final String title;

  /// The cards and notes for what was read.
  final List<Widget> Function(BuildContext context, T value) builder;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<C>();
    return AppScaffold(
      title: title,
      actions: [
        IconButton(
          tooltip: s.netRefresh,
          onPressed: cubit.refresh,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      body: BlocBuilder<C, DetailState<T>>(
        builder: (context, state) {
          final value = state.value;
          if (value == null) {
            return state.failed
                ? Center(
                    child: AppErrorView(
                      message: s.deviceReadFailed,
                      onRetry: cubit.refresh,
                    ),
                  )
                : const AppLoading();
          }
          return RefreshIndicator(
            onRefresh: cubit.refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: AppSpacing.gutter,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.lg,
                  children: [
                    ...builder(context, value),
                    AppText(s.deviceLocal, role: TextRole.hint),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The main figure of a page, with a bar below when it is a share.
class DetailHeadline extends StatelessWidget {
  const DetailHeadline({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.share,
    this.shareLabel,
  });
  final IconData icon;
  final String title;
  final String? subtitle;

  /// From 0 to 1.
  final double? share;
  final String? shareLabel;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        MergeSemantics(
          child: Row(
            spacing: AppSpacing.md,
            children: [
              ExcludeSemantics(child: AppGlyph(icon)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(isolated(title), role: TextRole.headline),
                    if (subtitle case final subtitle?)
                      AppText(isolated(subtitle)),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (share case final share?)
          AppProgressIndicator(value: share, label: shareLabel ?? title),
      ],
    ),
  );
}

/// Labelled values in one card. Values that are null are left out.
class DetailCard extends StatelessWidget {
  const DetailCard(this.facts, {super.key, this.action});
  final List<(String, String?)> facts;
  final Widget? action;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        for (final (label, value) in facts)
          if (value != null) FactRow(label, [isolated(value)]),
        ?action,
      ],
    ),
  );
}

/// Gives [text] its own direction, so names, codes and sizes keep their order
/// inside Arabic text.
String isolated(String text) => '\u2068$text\u2069';
