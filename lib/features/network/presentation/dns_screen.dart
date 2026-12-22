import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../domain/dns.dart';
import 'dns_cubit.dart';
import 'speed_screen.dart' show SpeedText;

const _accent = AppCategoryColors.network;

class DnsScreen extends StatefulWidget {
  const DnsScreen({super.key});

  @override
  State<DnsScreen> createState() => _DnsScreenState();
}

/// Owns only the field's controller. Everything else lives in [DnsCubit].
class _DnsScreenState extends State<DnsScreen> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _lookUp([String? name]) {
    if (name != null) _name.text = name;
    FocusManager.instance.primaryFocus?.unfocus();
    context.read<DnsCubit>().lookUp(_name.text);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return AppScaffold(
      title: s.dnsLookup,
      body: ListView(
        padding: AppSpacing.gutter,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.lg,
            children: [
              _Query(controller: _name, onLookUp: _lookUp),
              _Recent(onPick: _lookUp),
              const _Result(),
              AppText(s.dnsPrivacy, role: TextRole.hint),
            ],
          ),
        ],
      ),
    );
  }
}

extension DnsText on AppLocalizations {
  /// The largest unit that fits, such as "5 min" for 300 seconds.
  String ttl(int seconds) {
    final (value, unit) = switch (seconds) {
      >= 86400 => (seconds / 86400, dnsDays),
      >= 3600 => (seconds / 3600, dnsHours),
      >= 60 => (seconds / 60, dnsMinutes),
      _ => (seconds.toDouble(), dnsSeconds),
    };
    // One decimal only below 10, as in "1.5 min".
    final digits = value % 1 == 0 || value >= 10 ? 0 : 1;
    return dnsTtl(unit(millis(value, digits: digits)));
  }

  String? nameError(DnsNameError? error) => switch (error) {
    null => null,
    DnsNameError.empty => dnsEmptyName,
    DnsNameError.invalid => dnsInvalidName,
    DnsNameError.tooLong => dnsLongName,
  };
}

class _Query extends StatelessWidget {
  const _Query({required this.controller, required this.onLookUp});
  final TextEditingController controller;
  final VoidCallback onLookUp;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<DnsCubit>();
    return AppCard(
      child: BlocBuilder<DnsCubit, DnsState>(
        buildWhen: (a, b) =>
            a.type != b.type ||
            a.resolver != b.resolver ||
            a.loading != b.loading ||
            a.nameError != b.nameError,
        builder: (context, state) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            AppTextField(
              label: s.dnsField,
              controller: controller,
              error: s.nameError(state.nameError),
              leading: const Icon(Icons.dns_outlined),
              action: TextInputAction.search,
              keyboardType: TextInputType.url,
              autocorrect: false,
              textDirection: TextDirection.ltr,
              onChanged: (_) => cubit.edited(),
              onSubmitted: (_) => onLookUp(),
            ),
            AppText(s.dnsType, role: TextRole.label),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final type in DnsType.values)
                  ChoiceChip(
                    label: Text(type.label),
                    selected: state.type == type,
                    onSelected: (_) => cubit.selectType(type),
                  ),
              ],
            ),
            AppText(s.dnsResolver, role: TextRole.label),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final resolver in DnsResolver.values)
                  ChoiceChip(
                    label: Text(resolver.label),
                    selected: state.resolver == resolver,
                    onSelected: (_) => cubit.selectResolver(resolver),
                  ),
              ],
            ),
            if (state.loading)
              AppProgressIndicator(label: s.dnsLooking)
            else
              AppButton(
                s.dnsLookUp,
                icon: Icons.search_rounded,
                onPressed: onLookUp,
              ),
          ],
        ),
      ),
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent({required this.onPick});
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return BlocSelector<DnsCubit, DnsState, List<String>>(
      selector: (state) => state.recent,
      builder: (context, recent) {
        if (recent.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: AppText(s.dnsRecent, role: TextRole.title)),
                AppTextButton(
                  s.dnsClear,
                  onPressed: context.read<DnsCubit>().clearRecent,
                ),
              ],
            ),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final name in recent)
                  ActionChip(
                    avatar: const Icon(Icons.history_rounded),
                    label: Text(name, textDirection: TextDirection.ltr),
                    onPressed: () => onPick(name),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Result extends StatelessWidget {
  const _Result();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return BlocBuilder<DnsCubit, DnsState>(
      buildWhen: (a, b) =>
          a.answer != b.answer ||
          a.failure != b.failure ||
          (a.answer == null && a.failure == null && a.loading != b.loading),
      builder: (context, state) {
        final resolver = state.resolver.label;
        if (state.failure case final failure?) {
          return AppErrorView(
            message: failure == DnsFailure.offline
                ? s.dnsOffline(resolver)
                : s.dnsServerError(resolver),
          );
        }
        final answer = state.answer;
        if (answer == null) {
          if (state.loading) return const SizedBox.shrink();
          return AppEmptyView(message: s.dnsIdle, icon: Icons.dns_outlined);
        }
        final message = switch (answer.status) {
          DnsStatus.found => null,
          DnsStatus.empty => s.dnsEmpty(answer.query, answer.type.label),
          DnsStatus.missing => s.dnsMissing(answer.query),
          DnsStatus.failed => s.dnsFailed(answer.resolver.label),
          DnsStatus.refused => s.dnsRefused(answer.resolver.label),
        };
        return Semantics(
          liveRegion: true,
          container: true,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                _Summary(answer),
                if (message != null)
                  AppText(
                    message,
                    color:
                        answer.status == DnsStatus.failed ||
                            answer.status == DnsStatus.refused
                        ? context.colors.error
                        : context.colors.onSurfaceVariant,
                  ),
                for (final record in answer.ordered) ...[
                  const Divider(height: 1),
                  _RecordRow(record, query: answer.query),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.answer);
  final DnsAnswer answer;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final found = answer.records.where((r) => r.type == answer.type.code);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.xs,
      children: [
        Directionality(
          textDirection: TextDirection.ltr,
          child: AppText(answer.query, role: TextRole.title, maxLines: 2),
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppText(
              [
                s.dnsRecords(found.length),
                '${s.millis(answer.elapsed.inMicroseconds / 1000)} ${s.speedMs}',
                answer.resolver.label,
              ].join(' · '),
              role: TextRole.hint,
            ),
            if (answer.authenticated)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.xs,
                children: [
                  Icon(
                    Icons.verified_user_rounded,
                    size: AppSpacing.lg,
                    color: context.palette.success,
                  ),
                  AppText(
                    s.dnsDnssec,
                    role: TextRole.label,
                    color: context.palette.success,
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow(this.record, {required this.query});
  final DnsRecord record;
  final String query;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final label = record.typeLabel;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.md,
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: AppSpacing.iconTile),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: .12),
              borderRadius: AppRadius.control,
            ),
            child: AppText(
              label,
              role: TextRole.label,
              color: _accent,
              align: TextAlign.center,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.xs,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: AppText(record.value, role: TextRole.label),
                ),
                AppText(
                  [
                    // A CNAME chain answers for other names.
                    if (record.name != query) record.name,
                    s.ttl(record.ttl),
                  ].join(' · '),
                  role: TextRole.hint,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: s.netCopy(label),
            icon: const Icon(Icons.copy_rounded, size: AppSpacing.iconSmall),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: record.value));
              if (!context.mounted) return;
              AppSnackbar.show(context, s.netCopied(label));
            },
          ),
        ],
      ),
    );
  }
}
