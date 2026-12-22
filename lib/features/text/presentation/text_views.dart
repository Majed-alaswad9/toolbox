import 'package:material_ui/material_ui.dart';

import '../../../core/design/design.dart';
import '../../../l10n/l10n.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../../images/presentation/photo_tool_view.dart' show shareFrom;
import '../../utilities/presentation/utility_views.dart' show copyText;
import '../domain/image_text.dart';

/// The text a tool found, in a field to correct. Every action uses what the
/// field shows.
class FoundText extends StatefulWidget {
  const FoundText({
    super.key,
    required this.text,
    required this.source,
    required this.hint,
    required this.onSave,
    required this.onShare,
    required this.actions,
  });
  final String text;

  /// What the text was taken from.
  final Widget source;
  final String hint;

  /// Returns the message to show.
  final Future<String> Function(String text) onSave;
  final Future<bool> Function(String text, ShareOrigin origin) onShare;

  /// Ways to go on, below the actions for the text.
  final List<Widget> actions;

  @override
  State<FoundText> createState() => _FoundTextState();
}

class _FoundTextState extends State<FoundText> {
  late final _text = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final message = await widget.onSave(_text.text);
    if (mounted) AppSnackbar.show(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return AppCard(
      child: ProcessingResultView(
        title: s.imageTextFound,
        action: ValueListenableBuilder(
          valueListenable: _text,
          builder: (context, value, _) {
            final empty = value.text.trim().isEmpty;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.sm,
              children: [
                AppButton(
                  s.imageTextCopy,
                  icon: Icons.copy_rounded,
                  onPressed: empty
                      ? null
                      : () => copyText(context, _text.text, s.imageTextCopied),
                ),
                Builder(
                  builder: (context) => AppTextButton(
                    s.imageTextShare,
                    onPressed: empty
                        ? null
                        : () => shareFrom(
                            context,
                            (origin) => widget.onShare(_text.text, origin),
                          ),
                  ),
                ),
                AppTextButton(s.imageTextSave, onPressed: empty ? null : _save),
                ...widget.actions,
              ],
            );
          },
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            widget.source,
            AppText(widget.hint, role: TextRole.hint),
            AppTextField(
              label: s.imageTextLabel,
              controller: _text,
              keyboardType: TextInputType.multiline,
              autocorrect: false,
              textDirection: (readsRightToLeft(widget.text) ?? false)
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              minLines: 3,
              maxLines: null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Text files that a tool saved earlier.
class RecentTexts extends StatelessWidget {
  const RecentTexts(this.files, {super.key, required this.onShare});
  final List<SavedText> files;
  final Future<bool> Function(SavedText file, ShareOrigin origin) onShare;

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) return const SizedBox.shrink();
    final s = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        AppText(s.imageTextRecent, role: TextRole.title),
        for (final file in files)
          AppCard(
            key: ValueKey(file.path),
            child: Row(
              children: [
                Expanded(
                  child: AppFilePreview(
                    name: file.name,
                    bytes: file.bytes,
                    thumbnail: const AppGlyph(Icons.description_outlined),
                  ),
                ),
                Builder(
                  builder: (context) => AppIconButton(
                    Icons.ios_share_rounded,
                    tooltip: s.shareCopy,
                    onPressed: () =>
                        shareFrom(context, (origin) => onShare(file, origin)),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
