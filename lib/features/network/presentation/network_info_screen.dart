import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../domain/network_info.dart';
import '../domain/speed_test.dart';
import 'network_info_cubit.dart';
import 'speed_screen.dart' show SpeedText;

class NetworkInfoScreen extends StatelessWidget {
  const NetworkInfoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<NetworkInfoCubit>();
    return AppScaffold(
      title: s.networkInfo,
      actions: [
        IconButton(
          tooltip: s.netRefresh,
          onPressed: cubit.refresh,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      body: BlocBuilder<NetworkInfoCubit, NetworkInfoState>(
        buildWhen: (a, b) =>
            a.loading != b.loading ||
            (a.snapshot == null) != (b.snapshot == null),
        builder: (context, state) {
          if (state.loading) return AppLoading(label: s.netChecking);
          if (state.snapshot == null) {
            return Center(
              child: AppErrorView(
                message: s.netReadFailed,
                onRetry: cubit.refresh,
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: cubit.refresh,
            child: ListView(
              padding: AppSpacing.gutter,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.lg,
                  children: [
                    const _Overview(),
                    const _Addresses(),
                    const _Wifi(),
                    const _Cellular(),
                    AppText(s.netPrivacy, role: TextRole.hint),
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

extension NetworkText on AppLocalizations {
  String connectionName(Connection connection) => switch (connection) {
    Connection.wifi => netWifi,
    Connection.cellular => netCellular,
    Connection.ethernet => netEthernet,
    Connection.other => netOther,
    Connection.none => netNone,
  };

  String qualityName(SignalQuality quality) => switch (quality) {
    SignalQuality.excellent => netExcellent,
    SignalQuality.good => netGood,
    SignalQuality.fair => netFair,
    SignalQuality.weak => netWeak,
  };

  String bandName(WifiBand band) => netGhz(switch (band) {
    WifiBand.ghz2 => millis(2.4, digits: 1),
    WifiBand.ghz5 => millis(5),
    WifiBand.ghz6 => millis(6),
  });

  String? nameFailure(WifiNameFailure? failure) => switch (failure) {
    null => null,
    WifiNameFailure.denied => netNameDenied,
    WifiNameFailure.blocked => netNameBlocked,
    WifiNameFailure.imprecise => netNameImprecise,
    WifiNameFailure.locationOff => netNameLocationOff,
    WifiNameFailure.unavailable => netNameUnavailable,
  };
}

extension on Connection {
  IconData get icon => switch (this) {
    Connection.wifi => Icons.wifi_rounded,
    Connection.cellular => Icons.signal_cellular_alt_rounded,
    Connection.ethernet => Icons.settings_ethernet_rounded,
    Connection.other => Icons.lan_outlined,
    Connection.none => Icons.signal_wifi_off_rounded,
  };
}

/// The connection in use, with what the system says about it.
class _Overview extends StatelessWidget {
  const _Overview();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return BlocSelector<
      NetworkInfoCubit,
      NetworkInfoState,
      (NetworkSnapshot, String?)
    >(
      selector: (state) => (state.snapshot!, state.wifiName),
      builder: (context, value) {
        final (snapshot, name) = value;
        final connection = snapshot.connection;
        final wifi = snapshot.wifi;
        final cellular = snapshot.cellular;
        final (subtitle, quality) = switch (connection) {
          Connection.wifi => (
            name ?? (wifi?.band == null ? null : s.bandName(wifi!.band!)),
            wifi?.quality,
          ),
          Connection.cellular => (
            [?cellular?.carrier, ?cellular?.technology?.name].join(' · '),
            cellular?.quality,
          ),
          _ => (null, null),
        };
        final online = connection != Connection.none;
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
                    _Halo(connection.icon, active: online),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(s.netConnection, role: TextRole.hint),
                          AppText(
                            s.connectionName(connection),
                            role: TextRole.headline,
                          ),
                          if (subtitle != null && subtitle.isNotEmpty)
                            AppText(subtitle, maxLines: 1),
                        ],
                      ),
                    ),
                    if (quality != null) _Bars(quality),
                  ],
                ),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    if (snapshot.online == true)
                      _Badge(
                        s.netOnline,
                        Icons.check_circle_rounded,
                        context.palette.success,
                      ),
                    if (online && snapshot.online == false)
                      _Badge(
                        s.netNoInternet,
                        Icons.error_outline_rounded,
                        context.colors.error,
                      ),
                    if (snapshot.vpn)
                      _Badge(s.netVpn, Icons.vpn_lock_rounded, _accent),
                    if (online && snapshot.metered == true)
                      _Badge(
                        s.netMetered,
                        Icons.data_usage_rounded,
                        context.colors.onSurfaceVariant,
                      ),
                    if (snapshot.lowData == true)
                      _Badge(
                        s.netLowData,
                        Icons.data_saver_on_rounded,
                        context.colors.onSurfaceVariant,
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

const _accent = AppCategoryColors.network;

/// The connection's icon in a soft ring of the network color.
class _Halo extends StatelessWidget {
  const _Halo(this.icon, {required this.active});
  final IconData icon;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? _accent : context.colors.onSurfaceVariant;
    return Container(
      width: AppSpacing.iconTile + AppSpacing.sm,
      height: AppSpacing.iconTile + AppSpacing.sm,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: .22), color.withValues(alpha: .06)],
        ),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Icon(icon, color: color),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: AppRadius.control,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        Icon(icon, size: AppSpacing.lg, color: color),
        AppText(label, role: TextRole.label, color: color),
      ],
    ),
  );
}

/// Four signal bars, filled up to [quality]. The label says the same.
class _Bars extends StatelessWidget {
  const _Bars(this.quality);
  final SignalQuality quality;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.netBars(quality.index + 1),
    excludeSemantics: true,
    child: SizedBox.square(
      dimension: AppSpacing.xl,
      child: CustomPaint(
        painter: _BarsPainter(
          filled: quality.index + 1,
          on: _accent,
          off: context.colors.outlineVariant,
        ),
      ),
    ),
  );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({required this.filled, required this.on, required this.off});
  final int filled;
  final Color on;
  final Color off;

  @override
  void paint(Canvas canvas, Size size) {
    const count = 4;
    final gap = size.width / 10;
    final width = (size.width - gap * (count - 1)) / count;
    for (var i = 0; i < count; i++) {
      final height = size.height * (i + 1) / count;
      final left = i * (width + gap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, size.height - height, width, height),
          Radius.circular(width / 3),
        ),
        Paint()..color = i < filled ? on : off,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.filled != filled || old.on != on || old.off != off;
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.children,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        Semantics(
          header: true,
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              Icon(icon, color: _accent, size: AppSpacing.iconSmall),
              Expanded(child: AppText(title, role: TextRole.title)),
            ],
          ),
        ),
        ...children,
      ],
    ),
  );
}

/// One labelled value. Addresses keep left-to-right order in Arabic.
class _Detail extends StatelessWidget {
  const _Detail(
    this.label,
    this.value, {
    this.note,
    this.address = false,
    this.trailing,
  });
  final String label;
  final String value;
  final String? note;
  final bool address;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = AppText(value, role: TextRole.label, align: TextAlign.end);
    return MergeSemantics(
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(label, role: TextRole.hint),
                if (note != null) AppText(note!, role: TextRole.hint),
              ],
            ),
          ),
          Flexible(
            flex: 2,
            child: address
                ? Directionality(textDirection: TextDirection.ltr, child: text)
                : text,
          ),
          if (address) _Copy(label, value),
          ?trailing,
        ],
      ),
    );
  }
}

class _Copy extends StatelessWidget {
  const _Copy(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return IconButton(
      tooltip: s.netCopy(label),
      icon: const Icon(Icons.copy_rounded, size: AppSpacing.iconSmall),
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: value));
        if (context.mounted) AppSnackbar.show(context, s.netCopied(label));
      },
    );
  }
}

/// IPv4 first, then the first reachable IPv6 address.
List<Widget> _addressRows(AppLocalizations s, LocalAddresses addresses) => [
  for (final ip in addresses.ipv4.take(1))
    _Detail(s.netLocalIp, ip, address: true),
  for (final ip in addresses.ipv6.take(1))
    _Detail(s.netLocalIpv6, ip, address: true),
];

class _Addresses extends StatelessWidget {
  const _Addresses();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return BlocBuilder<NetworkInfoCubit, NetworkInfoState>(
      buildWhen: (a, b) =>
          a.snapshot?.local != b.snapshot?.local ||
          a.snapshot?.active != b.snapshot?.active ||
          a.snapshot?.vpn != b.snapshot?.vpn ||
          a.public != b.public ||
          a.lookingUp != b.lookingUp ||
          a.publicFailure != b.publicFailure,
      builder: (context, state) {
        final snapshot = state.snapshot!;
        final local = snapshot.local;
        final tunnel = snapshot.vpn && snapshot.active != local
            ? snapshot.active.ipv4.firstOrNull
            : null;
        final public = state.public;
        return _Section(
          title: s.netAddresses,
          icon: Icons.lan_outlined,
          children: [
            if (local.isEmpty)
              _Detail(s.netLocalIp, s.netNone)
            // Only the tunnel is visible, as in the iOS simulator.
            else if (snapshot.vpn && local == snapshot.active)
              for (final ip in local.ipv4.take(1))
                _Detail(s.netVpnIp, ip, address: true)
            else
              ..._addressRows(s, local),
            if (tunnel != null) _Detail(s.netVpnIp, tunnel, address: true),
            const Divider(height: 1),
            if (public != null) ...[
              _Detail(s.netPublicIp, public.ip, address: true),
              if (public.country case final country?)
                _Detail(s.netCountry, country),
            ] else if (state.lookingUp)
              AppProgressIndicator(label: s.netLookingUp)
            else ...[
              if (state.publicFailure case final failure?)
                Semantics(
                  liveRegion: true,
                  child: AppText(
                    failure == SpeedFailure.offline
                        ? s.netPublicOffline
                        : s.netPublicFailed,
                    color: context.colors.error,
                  ),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton(
                  state.publicFailure == null ? s.netShowPublic : s.retry,
                  icon: Icons.public_rounded,
                  onPressed: context.read<NetworkInfoCubit>().lookUpPublic,
                ),
              ),
              AppText(s.netPublicNote, role: TextRole.hint),
            ],
          ],
        );
      },
    );
  }
}

class _Wifi extends StatelessWidget {
  const _Wifi();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return BlocBuilder<NetworkInfoCubit, NetworkInfoState>(
      buildWhen: (a, b) =>
          a.snapshot?.wifi != b.snapshot?.wifi ||
          a.wifiName != b.wifiName ||
          a.askingName != b.askingName ||
          a.nameFailure != b.nameFailure,
      builder: (context, state) {
        final wifi = state.snapshot!.wifi;
        if (wifi == null) {
          return _Section(
            title: s.netWifi,
            icon: Icons.wifi_rounded,
            children: [AppText(s.netNoWifi, role: TextRole.hint)],
          );
        }
        final band = wifi.band;
        final channel = wifi.channel;
        final limited =
            wifi.rssi == null &&
            wifi.frequency == null &&
            wifi.linkSpeed == null;
        return _Section(
          title: s.netWifi,
          icon: Icons.wifi_rounded,
          children: [
            _WifiName(state),
            if (wifi.quality case final quality?)
              _Detail(
                s.netSignal,
                '${s.qualityName(quality)} · ${s.netDbm(s.millis(wifi.rssi!.toDouble()))}',
                trailing: _Bars(quality),
              ),
            if (band != null)
              _Detail(
                s.netBand,
                [
                  s.bandName(band),
                  if (channel != null)
                    s.netChannel(s.millis(channel.toDouble())),
                ].join(' · '),
              ),
            if (wifi.linkSpeed case final speed?)
              _Detail(
                s.netLinkSpeed,
                '${s.millis(speed.toDouble())} ${s.speedMbps}',
                note: s.netLinkNote,
              ),
            if (wifi.standardName case final standard?)
              _Detail(s.netStandard, standard),
            ..._addressRows(s, wifi.addresses),
            if (wifi.gateway case final gateway?)
              _Detail(s.netGateway, gateway, address: true),
            for (final dns in wifi.dns.take(2))
              _Detail(s.netDns, dns, address: true),
            if (limited) AppText(s.netLimited, role: TextRole.hint),
          ],
        );
      },
    );
  }
}

/// The Wi-Fi name, or the way to reveal it.
class _WifiName extends StatelessWidget {
  const _WifiName(this.state);
  final NetworkInfoState state;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final cubit = context.read<NetworkInfoCubit>();
    if (state.wifiName case final name?) return _Detail(s.netWifiName, name);
    final failure = state.nameFailure;
    final settings =
        failure == WifiNameFailure.blocked ||
        failure == WifiNameFailure.imprecise;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xs,
      children: [
        Row(
          children: [
            Expanded(child: AppText(s.netWifiName, role: TextRole.hint)),
            if (state.askingName)
              SizedBox.square(
                dimension: AppSpacing.xl,
                child: CircularProgressIndicator(
                  strokeWidth: AppSpacing.xs / 2,
                  semanticsLabel: s.netShowName,
                ),
              )
            else
              AppTextButton(
                settings ? s.netOpenSettings : s.netShowName,
                onPressed: settings ? cubit.openSettings : cubit.showWifiName,
              ),
          ],
        ),
        if (s.nameFailure(failure) case final message?)
          Semantics(
            liveRegion: true,
            child: AppText(message, color: context.colors.error),
          )
        else
          AppText(s.netNameWhy, role: TextRole.hint),
      ],
    );
  }
}

class _Cellular extends StatelessWidget {
  const _Cellular();

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return BlocSelector<NetworkInfoCubit, NetworkInfoState, CellularDetails?>(
      selector: (state) => state.snapshot!.cellular,
      builder: (context, cellular) {
        final technology = cellular?.technology;
        return _Section(
          title: s.netCellular,
          icon: Icons.signal_cellular_alt_rounded,
          children: [
            if (cellular == null)
              AppText(s.netNoCellular, role: TextRole.hint)
            else if (cellular.sim == false)
              AppText(s.netNoSim, role: TextRole.hint)
            else ...[
              if (cellular.carrier case final carrier?)
                _Detail(s.netCarrier, carrier),
              if (technology != null) _Detail(s.netTechnology, technology.name),
              if (cellular.quality case final quality?)
                _Detail(
                  s.netSignal,
                  s.qualityName(quality),
                  trailing: _Bars(quality),
                ),
              if (cellular.dataEnabled case final enabled?)
                _Detail(s.netDataSwitch, enabled ? s.netOn : s.netOff),
              if (cellular.roaming case final roaming?)
                _Detail(s.netRoaming, roaming ? s.netYes : s.netNo),
              ..._addressRows(s, cellular.addresses),
              if (cellular.carrier == null ||
                  technology == null ||
                  cellular.signal == null)
                AppText(s.netLimited, role: TextRole.hint),
            ],
          ],
        );
      },
    );
  }
}
