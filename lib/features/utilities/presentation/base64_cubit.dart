import 'package:injectable/injectable.dart';

import '../domain/base64_text.dart';
import 'code_cubit.dart';

/// The option of encoding gives the alphabet for links.
@injectable
class Base64Cubit extends CodeCubit<Base64Failure> {
  @override
  String convert(CodeMode mode, String input, {required bool option}) =>
      switch (mode) {
        CodeMode.encode => encodeBase64(input, url: option),
        CodeMode.decode => decodeBase64(input),
      };
}
