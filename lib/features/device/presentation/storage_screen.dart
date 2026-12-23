import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../domain/device_details.dart';
import 'detail_cubit.dart';
import 'detail_page.dart';

class StorageScreen extends StatelessWidget {
  const StorageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return DetailPage<StorageCubit, StorageFacts>(
      title: s.storageInfo,
      builder: (context, storage) {
        final share = NumberFormat.percentPattern(s.localeName)
            .format(storage.share);
        return [
          DetailHeadline(
            icon: Icons.storage_rounded,
            title: s.storageFree(isolated(s.fileSize(storage.available))),
            subtitle: s.storageShare(share),
            share: storage.share,
            shareLabel: s.storageUsed,
          ),
          DetailCard([
            (s.storageTotal, s.fileSize(storage.total)),
            (s.storageUsed, s.fileSize(storage.used)),
            (s.storageAvailable, s.fileSize(storage.available)),
          ]),
          AppText(s.storageRules, role: TextRole.hint),
        ];
      },
    );
  }
}
