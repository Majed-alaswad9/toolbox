import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/features/utilities/data/json_files.dart';
import 'package:toolix/features/utilities/domain/json_text.dart';
import 'package:toolix/features/utilities/presentation/json_cubit.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'widget_test.dart' show launch, tapVisible;

SharedJson file(String text, {String name = 'example.json'}) =>
    SharedJson(name: name, bytes: Uint8List.fromList(utf8.encode(text)));

void main() {
  test('file data preserves numbers, names and Arabic text', () {
    final cubit = JsonCubit.withoutPicker();
    addTearDown(cubit.close);
    const input = '{"n":12345678901234567890,"a":"مرحبا","a":null}';
    cubit.openShared(file(input));
    expect(cubit.state.fileName, 'example.json');
    expect(cubit.state.input, input);
    expect(cubit.state.problem, isNull);
    cubit.setStyle(JsonStyle.minified);
    expect(cubit.state.output, input);
  });

  test('invalid JSON can still be viewed; encoding and size fail safely', () {
    final cubit = JsonCubit.withoutPicker();
    addTearDown(cubit.close);
    cubit.openShared(file('{"a":1,}'));
    expect(cubit.state.input, '{"a":1,}');
    expect(cubit.state.problem?.fault, JsonFault.trailingComma);
    cubit.openShared(SharedJson(bytes: Uint8List.fromList([0xff])));
    expect(cubit.state.fileFailure, JsonFileFailure.unreadable);
    cubit.openShared(SharedJson(bytes: Uint8List(jsonFileLimit + 1)));
    expect(cubit.state.fileFailure, JsonFileFailure.tooLarge);
    cubit.openShared(file('  '));
    expect(cubit.state.fileFailure, JsonFileFailure.empty);
  });

  test('formatting expansion is bounded', () {
    expect(
      () => formatJson('[1,2,3]', indent: '  ', maxOutput: 4),
      throwsA(isA<JsonOutputLimit>()),
    );
  });

  test(
    'cancel preserves input; a late picker result cannot overwrite a share',
    () async {
      final cubit = JsonCubit.withoutPicker();
      addTearDown(cubit.close);
      cubit.edit('123');
      await cubit.pick(() async => null);
      expect(cubit.state.input, '123');
      final selection = Completer<SharedJson?>();
      final picking = cubit.pick(() => selection.future);
      expect(cubit.state.picking, isTrue);
      cubit.openShared(file('{"new":true}'));
      selection.complete(file('{"old":true}'));
      await picking;
      expect(cubit.state.input, '{"new":true}');
      expect(cubit.state.picking, isFalse);
    },
  );

  testWidgets('a launch share opens JSON and the full read-only document', (
    tester,
  ) async {
    final s = lookupAppLocalizations(const Locale('en'));
    const channel = MethodChannel('com.ma.toolix/json_inbox');
    var pending = true;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async {
      if (!pending) return null;
      pending = false;
      return {
        'name': 'launch.json',
        'bytes': Uint8List.fromList(utf8.encode('{"hello": "world"}')),
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await launch(tester, receiveJson: true);
    await tester.pumpAndSettle();
    expect(find.text('launch.json'), findsOneWidget);
    expect(find.text(s.jsonTool), findsOneWidget);
    await tapVisible(tester, find.text(s.jsonViewOriginal));
    await tester.pumpAndSettle();
    expect(find.text('{"hello": "world"}'), findsOneWidget);
  });

  testWidgets('a second shared file replaces the current document', (
    tester,
  ) async {
    const channel = MethodChannel('com.ma.toolix/json_inbox');
    final messenger = tester.binding.defaultBinaryMessenger;
    Map<String, Object?>? pending;
    messenger.setMockMethodCallHandler(channel, (_) async {
      final result = pending;
      pending = null;
      return result;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await launch(tester, receiveJson: true);
    Future<void> share(String name, String content) async {
      pending = {
        'name': name,
        'bytes': Uint8List.fromList(utf8.encode(content)),
      };
      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('available'),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    await share('first.json', '{"value":1}');
    expect(find.text('first.json'), findsOneWidget);
    await share('second.json', '{"value":2}');
    expect(find.text('first.json'), findsNothing);
    expect(find.text('second.json'), findsOneWidget);
  });
}
