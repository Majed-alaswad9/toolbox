import 'package:material_ui/material_ui.dart';

import '../../../l10n/l10n.dart';
import '../domain/base64_text.dart';
import 'base64_cubit.dart';
import 'code_cubit.dart';
import 'code_page.dart';

class Base64Screen extends StatelessWidget {
  const Base64Screen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return CodePage<Base64Cubit, Base64Failure>(
      title: s.base64Tool,
      notes: [s.base64Open, s.base64Local],
      codeLabel: s.base64Code,
      option: (mode) => mode == CodeMode.encode ? s.base64Url : null,
      failure: (failure) => switch (failure) {
        Base64Failure.character => s.base64Character,
        Base64Failure.damaged => s.base64Damaged,
        Base64Failure.notText => s.base64NotText,
      },
    );
  }
}
