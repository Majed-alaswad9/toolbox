import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../utilities/presentation/utility_views.dart' show copyText;
import '../domain/device_details.dart';
import 'detail_cubit.dart';
import 'detail_page.dart';

class DeviceInfoScreen extends StatelessWidget {
  const DeviceInfoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return DetailPage<DeviceInfoCubit, DeviceFacts>(
      title: s.deviceInfo,
      builder: (context, device) {
        final facts = [
          (s.deviceModel, device.model),
          (s.deviceCode, device.code),
          (s.deviceMaker, device.manufacturer),
          (s.deviceSystem, device.system),
          (s.deviceApi, device.api?.toString()),
          (
            s.devicePatch,
            switch (device.patch) {
              final patch? => DateFormat.yMMMMd(s.localeName).format(patch),
              null => null,
            },
          ),
          (s.deviceBuild, device.build),
        ];
        return [
          DetailHeadline(
            icon: Icons.smartphone_rounded,
            title: device.model,
            subtitle: '${device.manufacturer} · ${device.system}',
          ),
          DetailCard(
            facts,
            action: AppButton(
              s.deviceCopy,
              icon: Icons.copy_rounded,
              onPressed: () => copyText(
                context,
                [
                  for (final (label, value) in facts)
                    if (value != null) '$label: $value',
                ].join('\n'),
                s.deviceCopied,
              ),
            ),
          ),
        ];
      },
    );
  }
}
