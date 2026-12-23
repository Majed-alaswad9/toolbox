import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/core/design/design.dart';
import 'package:toolix/features/images/domain/photo.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'fakes.dart';
import 'widget_test.dart' show launch, tapVisible;

void main() {
  Widget page({Widget? action}) => MaterialApp(
    theme: AppTheme.light,
    home: AppScaffold(
      title: 'Tool',
      body: AppPinnedAction(
        action: action,
        child: ListView(
          children: [
            for (var i = 0; i < 60; i++)
              SizedBox(height: 40, child: Text('Row $i')),
          ],
        ),
      ),
    ),
  );

  testWidgets('the action stays put and the page ends above it', (
    tester,
  ) async {
    await tester.pumpWidget(page(action: AppButton('Save', onPressed: () {})));
    final button = find.byType(AppButton);
    final place = tester.getRect(button);
    await tester.fling(find.byType(ListView), const Offset(0, -9000), 9000);
    await tester.pumpAndSettle();
    expect(tester.getRect(button), place);
    expect(
      tester.getRect(find.text('Row 59')).bottom,
      lessThanOrEqualTo(place.top),
    );
  });

  testWidgets('the page returns to its top once the action is gone', (
    tester,
  ) async {
    await tester.pumpWidget(page(action: AppButton('Save', onPressed: () {})));
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    // Other changes leave the page where it is.
    await tester.pumpWidget(page(action: const Text('Working')));
    await tester.pumpAndSettle();
    expect(find.text('Row 0').hitTestable(), findsNothing);
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(find.text('Row 0').hitTestable(), findsOneWidget);
  });

  testWidgets('a tall action leaves half of the page and scrolls', (
    tester,
  ) async {
    await tester.pumpWidget(
      page(action: const SizedBox(height: 2000, child: Text('Tall'))),
    );
    expect(tester.takeException(), isNull);
    final body = tester.getSize(find.byType(AppPinnedAction));
    expect(
      tester.getSize(find.byType(ListView)).height,
      moreOrLessEquals(body.height / 2),
    );
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('watermark saves without scrolling on a small phone in '
          '${language.name} at text size $scale', (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final repo = TestPhotos();
        var calls = 0;
        repo.work = (call) async {
          if (++calls == 1) throw PhotoFailure.storageFull;
          return testCopy;
        };
        await launch(
          tester,
          photos: repo,
          initial: Preferences(language: language),
        );
        final s = lookupAppLocalizations(Locale(language.name));
        await tapVisible(tester, find.text(s.categoryImages));
        await tapVisible(tester, find.text(s.toolWatermark));
        await tapVisible(tester, find.text(s.choosePhoto));
        final save = find.byType(AppButton).hitTestable();
        expect(save, findsOneWidget);

        await tester.ensureVisible(find.byType(TextFormField));
        await tester.enterText(find.byType(TextFormField), 'Toolix');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.tap(save);
        await tester.pumpAndSettle();
        // The reason and another try are in sight too.
        expect(find.text(s.storageFull).hitTestable(), findsOneWidget);
        await tapVisible(tester, find.byType(AppButton));
        expect(find.text(s.savedInApp).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
