import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design/design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../l10n/l10n.dart';
import '../../images/domain/metadata.dart';
import '../../images/presentation/photo_batch_view.dart';
import 'metadata_cubit.dart';

class MetadataScreen extends StatelessWidget {
  const MetadataScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final cubit = context.read<MetadataCubit>();
    return PhotoBatchView(
      cubit: cubit,
      title: strings.imageMetadata,
      help: strings.metadataHelp,
      action: strings.metadataAction,
      actionIcon: Icons.location_off_outlined,
      options: (_) => AppText(strings.metadataInfo, role: TextRole.hint),
      describe: (source) => switch (cubit.state.settings[source]) {
        null => strings.metadataUnreadable,
        final kinds when kinds.isEmpty => strings.metadataNone,
        final kinds => strings.metadataFound(strings.metadataKinds(kinds)),
      },
      outcome: (source, copy) => strings.metadataRemoved(
        strings.metadataKinds(cubit.state.settings[source] ?? const {}),
      ),
      skipped: (_) => strings.metadataNone,
    );
  }
}

extension on AppLocalizations {
  String metadataKinds(Set<MetadataKind> kinds) => [
    for (final kind in MetadataKind.values)
      if (kinds.contains(kind))
        switch (kind) {
          MetadataKind.location => metadataLocation,
          MetadataKind.device => metadataDevice,
          MetadataKind.date => metadataDate,
          MetadataKind.author => metadataAuthor,
          MetadataKind.software => metadataSoftware,
          MetadataKind.other => metadataOther,
        },
  ].join(listSeparator);
}
