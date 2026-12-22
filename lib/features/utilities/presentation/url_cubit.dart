import 'package:injectable/injectable.dart';

import '../domain/url_text.dart';
import 'code_cubit.dart';

/// The option of encoding takes a whole link, and that of decoding reads + as
/// a space.
@injectable
class UrlCubit extends CodeCubit<UrlFailure> {
  @override
  String convert(CodeMode mode, String input, {required bool option}) =>
      switch (mode) {
        CodeMode.encode => encodeUrl(input, link: option),
        CodeMode.decode => decodeUrl(input, plus: option),
      };
}
