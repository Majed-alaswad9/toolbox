import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';
import '../domain/url_text.dart';
import 'code_cubit.dart';
import 'code_page.dart';
import 'url_cubit.dart';

class UrlScreen extends StatelessWidget {
  const UrlScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return CodePage<UrlCubit, UrlFailure>(
      title: s.urlTool,
      notes: [s.urlRules, s.base64Local],
      codeLabel: s.urlCode,
      option: (mode) => switch (mode) {
        CodeMode.encode => s.urlWhole,
        CodeMode.decode => s.urlPlus,
      },
      failure: (failure) => switch (failure) {
        UrlFailure.percent => s.urlPercent,
        UrlFailure.notText => s.urlNotText,
      },
    );
  }
}
