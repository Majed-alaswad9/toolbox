import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Rect;

import 'package:file_picker/file_picker.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/local_files.dart';
import '../../images/domain/photo.dart' show ShareOrigin;
import '../domain/workflow.dart';
import '../domain/workflow_json.dart';

/// Keeps workflows in SharedPreferences, each in the format it is shared in.
@LazySingleton(as: WorkflowRepository)
class LocalWorkflows implements WorkflowRepository {
  LocalWorkflows(this._files);
  final LocalFiles _files;
  static const _key = 'toolix.workflows.v1';
  late final _store = SharedPreferencesAsync();

  /// The path the system picker hands over; replaced in tests. Any file can
  /// be chosen, because messengers often drop the JSON type.
  Future<({String? path})?> Function() choose = () async {
    final picked = await FilePicker.pickFile();
    return picked == null ? null : (path: picked.path);
  };

  @override
  Future<List<Workflow>> all() async {
    final entries = await _store.getStringList(_key) ?? const [];
    // The id comes first and never holds a line break.
    return List.unmodifiable([
      for (final entry in entries)
        if (entry.indexOf('\n') case final end when end > 0)
          decodeWorkflow(entry.substring(end + 1))
              .withId(entry.substring(0, end)),
    ]);
  }

  Future<void> _write(List<Workflow> workflows) => _store.setStringList(_key, [
    for (final workflow in workflows)
      '${workflow.id}\n${encodeWorkflow(workflow)}',
  ]);

  @override
  Future<Workflow> save(Workflow workflow) async {
    final workflows = [...await all()];
    final index = workflows.indexWhere((other) => other.id == workflow.id);
    if (index >= 0) {
      workflows[index] = workflow;
      await _write(workflows);
      return workflow;
    }
    if (workflows.length >= workflowLimit) throw WorkflowFailure.full;
    final added = workflow.withId('${DateTime.now().microsecondsSinceEpoch}');
    await _write([...workflows, added]);
    return added;
  }

  @override
  Future<void> remove(Workflow workflow) async => _write([
    for (final other in await all())
      if (other.id != workflow.id) other,
  ]);

  @override
  Future<Workflow?> open() async {
    String? path;
    try {
      final picked = await choose();
      if (picked == null) return null;
      path = picked.path;
      if (path == null) throw WorkflowFailure.read;
      final file = File(path);
      if (await file.length() > workflowFileLimit) {
        throw WorkflowFailure.invalid;
      }
      final text = utf8.decode(await file.readAsBytes());
      // Some editors start a file with a byte order mark.
      return decodeWorkflow(text.replaceFirst('\ufeff', ''));
    } on WorkflowFailure {
      rethrow;
    } on FormatException {
      throw WorkflowFailure.invalid;
    } catch (_) {
      throw WorkflowFailure.read;
    } finally {
      if (path != null) await _files.discardPicked(path);
    }
  }

  @override
  Future<void> share(Workflow workflow, ShareOrigin origin) async {
    // From bytes, share_plus would leave a copy in the cache each time. The
    // next launch removes a draft. Until then the receiver can still read it.
    final draft = await _files.createDraft();
    final file = File(p.join(draft.path, 'toolix-workflow.json'));
    await file.writeAsString(encodeWorkflow(workflow), flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        sharePositionOrigin: Rect.fromLTWH(
          origin.x,
          origin.y,
          origin.width,
          origin.height,
        ),
      ),
    );
  }
}
