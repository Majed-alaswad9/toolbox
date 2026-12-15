import 'package:file_selector/file_selector.dart';
import 'package:injectable/injectable.dart';

import 'errors.dart';

final class SelectedFile {
  const SelectedFile(this.source, this.bytes);
  final XFile source;
  final int bytes;
  String get name => source.name;
  Stream<List<int>> openRead() => source.openRead();
}

@lazySingleton
class FileSelection {
  Future<SelectedFile?> pick() async {
    try {
      final file = await openFile();
      return file == null ? null : SelectedFile(file, await file.length());
    } catch (error) {
      throw AppFailure.from(error);
    }
  }
}
