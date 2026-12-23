import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../domain/device_details.dart';
import 'detail_cubit.dart';
import 'detail_page.dart';

class BatteryScreen extends StatelessWidget {
  const BatteryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return DetailPage<BatteryCubit, BatteryFacts>(
      title: s.batteryInfo,
      builder: (context, battery) {
        final level = battery.level, state = battery.state;
        final plugged = state != null && state != ChargeState.unplugged;
        final facts = [
          (
            s.batterySource,
            switch (battery.source) {
              final source? => s.sourceName(source),
              null => null,
            },
          ),
          (
            s.batteryUntilFull,
            switch (battery.untilFull) {
              final time? => s.aboutTime(time),
              null => null,
            },
          ),
          (
            s.batterySaver,
            switch (battery.saver) {
              true => s.batteryOn,
              false => s.batteryOff,
              null => null,
            },
          ),
          (
            s.batteryHealth,
            switch (battery.health) {
              final health? => s.healthName(health),
              null => null,
            },
          ),
          (
            s.batteryTemperature,
            switch (battery.temperature) {
              final degrees? => s.batteryCelsius(degrees),
              null => null,
            },
          ),
        ];
        return [
          DetailHeadline(
            icon: plugged
                ? Icons.battery_charging_full_rounded
                : Icons.battery_std_rounded,
            title: level == null
                ? s.batteryUnknown
                : NumberFormat.percentPattern(s.localeName).format(level / 100),
            subtitle: state == null ? null : s.chargeName(state),
            share: level == null ? null : level / 100,
            shareLabel: s.batteryLevel,
          ),
          if (facts.any((fact) => fact.$2 != null)) DetailCard(facts),
          if (level == null)
            AppText(s.batteryMissing, role: TextRole.hint)
          else if (battery.rounded)
            AppText(s.batteryRounded, role: TextRole.hint),
        ];
      },
    );
  }
}

extension BatteryText on AppLocalizations {
  String chargeName(ChargeState state) => switch (state) {
    ChargeState.charging => batteryCharging,
    ChargeState.full => batteryFull,
    ChargeState.unplugged => batteryUnplugged,
    ChargeState.idle => batteryIdle,
  };

  String sourceName(PowerSource source) => switch (source) {
    PowerSource.ac => batteryAc,
    PowerSource.usb => 'USB',
    PowerSource.wireless => batteryWireless,
    PowerSource.dock => batteryDock,
  };

  String healthName(BatteryHealth health) => switch (health) {
    BatteryHealth.good => batteryGood,
    BatteryHealth.hot => batteryHot,
    BatteryHealth.cold => batteryCold,
    BatteryHealth.dead => batteryDead,
    BatteryHealth.voltage => batteryVoltage,
    BatteryHealth.failure => batteryFailure,
  };

  /// In whole minutes, as "about 1 h 5 min".
  String aboutTime(Duration time) {
    final minutes = (time.inSeconds / 60).ceil();
    return minutes < 60
        ? batteryMinutes(minutes)
        : batteryHours(minutes ~/ 60, minutes % 60);
  }
}
