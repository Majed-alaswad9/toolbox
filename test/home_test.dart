import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/features/home/domain/catalog.dart';
import 'package:toolix/features/home/presentation/home_screen.dart';
import 'package:toolix/features/home/presentation/tool_views.dart';
import 'package:toolix/features/home/presentation/tools_screen.dart';
import 'package:toolix/features/image_crop/presentation/crop_screen.dart';
import 'package:toolix/features/settings/domain/preferences.dart';
import 'package:toolix/l10n/generated/app_localizations.dart';

import 'widget_test.dart' show launch, tapVisible;

void main() {
  test('search matches every word of the localized names', () {
    final english = lookupAppLocalizations(const Locale('en'));
    final arabic = lookupAppLocalizations(const Locale('ar'));
    expect(findTools('  ', english.toolWords), isEmpty);
    expect(findTools('RESIZ', english.toolWords), [
      Tool.resize,
      Tool.videoResize,
    ]);
    expect(findTools('image  format', english.toolWords), [Tool.convert]);
    expect(findTools('images', english.toolWords), [
      ...ToolCategory.images.tools,
      Tool.imagesToPdf,
      Tool.pdfToImages,
    ]);
    // Word order is not compared, so both directions match.
    expect(findTools('pdf to png', english.toolWords), [
      Tool.imagesToPdf,
      Tool.pdfToImages,
    ]);
    expect(
      findTools('combine pdf', english.toolWords),
      contains(Tool.mergePdf),
    );
    expect(findTools('دمج pdf', arabic.toolWords), [Tool.mergePdf]);
    expect(findTools('extract page', english.toolWords), [
      Tool.pdfToImages,
      Tool.extractPdf,
    ]);
    expect(findTools('استخراج صفحات', arabic.toolWords), [
      Tool.pdfToImages,
      Tool.extractPdf,
    ]);
    expect(findTools('split pdf', english.toolWords), [Tool.extractPdf]);
    expect(findTools('extract pages pdf', english.toolWords), [
      Tool.pdfToImages,
      Tool.extractPdf,
    ]);
    expect(findTools('صفحات محددة', arabic.toolWords), [Tool.extractPdf]);
    expect(findTools('password pdf', english.toolWords), [
      Tool.protectPdf,
      Tool.unlockPdf,
    ]);
    expect(findTools('encrypt', english.toolWords), [Tool.protectPdf]);
    expect(findTools('كلمة مرور', arabic.toolWords), [
      Tool.protectPdf,
      Tool.unlockPdf,
      Tool.password,
    ]);
    expect(findTools('remove password', english.toolWords), [Tool.unlockPdf]);
    expect(findTools('decrypt pdf', english.toolWords), [Tool.unlockPdf]);
    expect(findTools('unlock', english.toolWords), [Tool.unlockPdf]);
    expect(findTools('إزالة كلمة المرور', arabic.toolWords), [Tool.unlockPdf]);
    expect(findTools('فك التشفير', arabic.toolWords), [Tool.unlockPdf]);
    // "Decrypt" is written "undo encryption" in Arabic.
    expect(findTools('تشفير pdf', arabic.toolWords), [
      Tool.protectPdf,
      Tool.unlockPdf,
    ]);
    expect(findTools('pdf', english.toolWords), ToolCategory.pdf.tools);
    expect(findTools('compress pdf', english.toolWords), [Tool.compressPdf]);
    expect(findTools('reduce pdf size', english.toolWords), [Tool.compressPdf]);
    expect(findTools('تصغير pdf', arabic.toolWords), [Tool.compressPdf]);
    expect(findTools('reorder pdf', english.toolWords), [Tool.reorderPdf]);
    expect(findTools('rearrange pages', english.toolWords), [Tool.reorderPdf]);
    expect(findTools('ترتيب صفحات', arabic.toolWords), [Tool.reorderPdf]);
    expect(findTools('قص', arabic.toolWords), [Tool.crop, Tool.audioTrim]);
    expect(findTools('قص الصوت', arabic.toolWords), [Tool.audioTrim]);
    expect(findTools('نغمة', arabic.toolWords), [Tool.audioTrim]);
    expect(findTools('trim', english.toolWords), [Tool.audioTrim]);
    expect(findTools('ringtone', english.toolWords), [Tool.audioTrim]);
    expect(findTools('cut mp3', english.toolWords), [Tool.audioTrim]);
    expect(findTools('قلب', arabic.toolWords), [Tool.rotate]);
    expect(findTools('flip', english.toolWords), [Tool.rotate]);
    expect(findTools('video', english.toolWords), [
      ...ToolCategory.video.tools,
      Tool.videoDownload,
    ]);
    expect(findTools('file downloader', english.toolWords), [
      Tool.fileDownload,
    ]);
    expect(findTools('video downloader', english.toolWords), [
      Tool.videoDownload,
    ]);
    expect(findTools('download link', english.toolWords), [
      Tool.fileDownload,
      Tool.videoDownload,
    ]);
    expect(
      findTools('تنزيل', arabic.toolWords),
      containsAll([Tool.fileDownload, Tool.videoDownload]),
    );
    expect(findTools('تحميل فيديو', arabic.toolWords), [Tool.videoDownload]);
    expect(findTools('gif', english.toolWords), contains(Tool.videoGif));
    expect(findTools('animated gif', english.toolWords), [Tool.videoGif]);
    expect(findTools('متحركة', arabic.toolWords), [Tool.videoGif]);
    expect(findTools('wav', english.toolWords), [
      Tool.videoAudio,
      Tool.audioTrim,
      Tool.audioConvert,
      Tool.audioMerge,
    ]);
    expect(findTools('join songs', english.toolWords), [Tool.audioMerge]);
    expect(findTools('دمج الصوت', arabic.toolWords), [Tool.audioMerge]);
    expect(findTools('convert mp3', english.toolWords), [Tool.audioConvert]);
    expect(findTools('flac', english.toolWords), [Tool.audioConvert]);
    expect(findTools('تحويل الصوت', arabic.toolWords), [
      Tool.audioConvert,
      Tool.transcript,
    ]);
    expect(findTools('join clips', english.toolWords), [Tool.videoMerge]);
    expect(findTools('دمج', arabic.toolWords), [
      Tool.videoMerge,
      Tool.audioMerge,
      Tool.mergePdf,
    ]);
    expect(findTools('fps', english.toolWords), [Tool.videoDetails]);
    expect(findTools('معدل الإطارات', arabic.toolWords), [Tool.videoDetails]);
    expect(findTools('استخراج الصوت', arabic.toolWords), [Tool.videoAudio]);
    expect(findTools('ping', english.toolWords), [Tool.speedTest]);
    expect(findTools('internet speed', english.toolWords), [Tool.speedTest]);
    expect(findTools('سرعة الإنترنت', arabic.toolWords), [Tool.speedTest]);
    expect(findTools('network', english.toolWords), [
      Tool.speedTest,
      Tool.networkInfo,
      Tool.dnsLookup,
      Tool.connectionMonitor,
    ]);
    expect(findTools('uptime', english.toolWords), [Tool.connectionMonitor]);
    expect(findTools('انقطاع', arabic.toolWords), [Tool.connectionMonitor]);
    expect(findTools('nslookup', english.toolWords), [Tool.dnsLookup]);
    expect(findTools('mx record', english.toolWords), [Tool.dnsLookup]);
    expect(findTools('استعلام dns', arabic.toolWords), [Tool.dnsLookup]);
    expect(findTools('public ip', english.toolWords), [Tool.networkInfo]);
    expect(findTools('5g', english.toolWords), [Tool.networkInfo]);
    expect(findTools('عنوان ip', arabic.toolWords), [Tool.networkInfo]);
    expect(findTools('password generator', english.toolWords), [Tool.password]);
    expect(findTools('كلمة سر', arabic.toolWords), contains(Tool.password));
    expect(findTools('hex', english.toolWords), [Tool.color]);
    expect(findTools('ألوان', arabic.toolWords), contains(Tool.color));
    expect(findTools('calculator', english.toolWords), [Tool.dates, Tool.age]);
    expect(findTools('هجري', arabic.toolWords), [Tool.dates, Tool.age]);
    expect(findTools('عمري', arabic.toolWords), [Tool.age]);
    expect(findTools('guid', english.toolWords), [Tool.uuid]);
    expect(findTools('ocr', english.toolWords), [Tool.imageText]);
    expect(findTools('scan text', english.toolWords), [Tool.imageText]);
    expect(findTools('ocr', arabic.toolWords), [Tool.imageText]);
    expect(findTools('استخراج النص', arabic.toolWords), [Tool.imageText]);
    expect(findTools('tts', english.toolWords), [Tool.speech]);
    expect(findTools('read aloud', english.toolWords), [Tool.speech]);
    expect(findTools('نطق', arabic.toolWords), [Tool.speech]);
    expect(findTools('stt', english.toolWords), [Tool.transcript]);
    expect(findTools('transcribe', english.toolWords), [Tool.transcript]);
    expect(findTools('voice note', english.toolWords), [Tool.transcript]);
    expect(findTools('تفريغ', arabic.toolWords), [Tool.transcript]);
    expect(findTools('كلام إلى نص', arabic.toolWords), [Tool.transcript]);
    expect(findTools('base64', english.toolWords), [Tool.base64]);
    expect(findTools('decode', english.toolWords), [Tool.base64, Tool.url]);
    expect(findTools('فك الترميز', arabic.toolWords), [Tool.base64, Tool.url]);
    expect(findTools('url encode', english.toolWords), contains(Tool.url));
    expect(findTools('ترميز رابط', arabic.toolWords), [Tool.url]);
    expect(findTools('json', english.toolWords), [Tool.json]);
    expect(findTools('minify', english.toolWords), [Tool.json]);
    expect(findTools('تنسيق json', arabic.toolWords), [Tool.json]);
    expect(findTools('word count', english.toolWords), [Tool.wordCounter]);
    expect(findTools('characters', english.toolWords), [Tool.wordCounter]);
    expect(findTools('عدد الكلمات', arabic.toolWords), [Tool.wordCounter]);
    expect(findTools('أسطر', arabic.toolWords), [
      Tool.wordCounter,
      Tool.uniqueLines,
      Tool.sortLines,
    ]);
    expect(findTools('alphabetical', english.toolWords), [Tool.sortLines]);
    expect(findTools('ترتيب أبجدي', arabic.toolWords), [Tool.sortLines]);
    expect(findTools('duplicate', english.toolWords), [Tool.uniqueLines]);
    expect(findTools('manufacturer', english.toolWords), [Tool.deviceInfo]);
    expect(findTools('بطارية', arabic.toolWords), [Tool.battery]);
    expect(findTools('storage', english.toolWords), [Tool.storage]);
    expect(findTools('دقة الشاشة', arabic.toolWords), [Tool.screen]);
    expect(findTools('gyroscope', english.toolWords), [Tool.sensors]);
    expect(findTools('حساسات', arabic.toolWords), [Tool.sensors]);
    expect(findTools('بوصلة', arabic.toolWords), [Tool.compass]);
    expect(findTools('سطر مكرر', arabic.toolWords), [Tool.uniqueLines]);
    for (final category in ToolCategory.values) {
      expect(category.tools, isNotEmpty);
    }
    expect(quickTools.toSet().length, quickTools.length);
  });

  testWidgets('screen readers get tools as buttons and sections as headings', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await launch(tester);
    final s = lookupAppLocalizations(const Locale('en'));
    void isButton(Finder target) => expect(
      tester.getSemantics(target),
      isSemantics(isButton: true, hasTapAction: true),
    );
    void isHeading(String text) => expect(
      tester.getSemantics(find.text(text)),
      isSemantics(label: text, isHeader: true),
    );

    isButton(find.text(s.categoryImages));
    isHeading(s.categories);
    await tester.scrollUntilVisible(
      find.text(s.quickTools),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    isHeading(s.quickTools);
    await tester.scrollUntilVisible(
      find.text(s.imageCompression),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    isButton(find.text(s.imageCompression));

    await tapVisible(tester, find.text(s.navTools));
    isHeading(s.categoryImages);
    isButton(find.text(s.toolCrop));
    semantics.dispose();
  });

  testWidgets('a line drawn over the bar separates the tabs', (tester) async {
    await launch(tester);
    final line = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: find.byType(NavigationBar),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    // Behind the opaque bar it would not show.
    expect(line.position, DecorationPosition.foreground);
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final appearance in [Appearance.light, Appearance.dark]) {
      testWidgets(
        'home, tools and categories in ${language.name} / ${appearance.name}',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 780));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final settings = await launch(
            tester,
            initial: Preferences(language: language, appearance: appearance),
          );
          final strings = lookupAppLocalizations(Locale(language.name));
          expect(find.text(strings.categoryImages), findsOneWidget);
          for (final tool in quickTools) {
            expect(find.text(strings.toolTitle(tool)), findsOneWidget);
          }
          // Only built tools are offered.
          expect(find.byType(CategoryTile), findsNWidgets(9));

          await tapVisible(tester, find.text(strings.viewAll));
          expect(find.byType(ToolsScreen), findsOneWidget);
          for (final tool in Tool.values) {
            // Lazy lists do not build rows beyond their cache extent.
            await tester.scrollUntilVisible(
              find.text(strings.toolName(tool)),
              200,
              scrollable: find.byType(Scrollable).first,
            );
            expect(find.text(strings.toolName(tool)), findsOneWidget);
          }
          await tapVisible(tester, find.text(strings.navHome));

          await tapVisible(tester, find.text(strings.categoryImages));
          expect(find.byType(CategoryScreen), findsOneWidget);
          await tapVisible(tester, find.text(strings.toolCrop));
          expect(find.byType(CropScreen), findsOneWidget);
          // System back, because the back tooltip is translated.
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(HomeScreen), findsOneWidget);

          final dark = appearance == Appearance.dark;
          final toggle = find.byTooltip(
            dark ? strings.switchToLight : strings.switchToDark,
          );
          // The header is above the categories.
          await tester.scrollUntilVisible(
            toggle,
            -200,
            scrollable: find.byType(Scrollable).first,
          );
          await tapVisible(tester, toggle);
          expect(
            settings.state.preferences.appearance,
            dark ? Appearance.light : Appearance.dark,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('search lists matching tools or says there are none', (
    tester,
  ) async {
    await launch(tester);
    final field = find.descendant(
      of: find.byType(HomeScreen),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'resize');
    await tester.pumpAndSettle();
    expect(find.text('Resize image'), findsOneWidget);
    expect(find.text('Categories'), findsNothing);
    await tapVisible(tester, find.text('Resize image'));
    expect(find.text('Resize and save'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.enterText(field, 'zebra');
    await tester.pumpAndSettle();
    expect(find.text('No tools match “zebra”.'), findsOneWidget);
    await tapVisible(tester, find.byTooltip('Clear'));
    expect(find.text('Categories'), findsOneWidget);
  });
}
