import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toolix/features/utilities/data/device_values.dart';
import 'package:toolix/features/utilities/data/secret_clipboard.dart';
import 'package:toolix/features/utilities/domain/calendar_date.dart';
import 'package:toolix/features/utilities/domain/color_codes.dart';
import 'package:toolix/features/utilities/domain/date_input.dart';
import 'package:toolix/features/utilities/domain/password.dart';
import 'package:toolix/features/utilities/domain/uuid.dart';
import 'package:toolix/features/utilities/presentation/age_cubit.dart';
import 'package:toolix/features/utilities/presentation/color_cubit.dart';
import 'package:toolix/features/utilities/presentation/dates_cubit.dart';
import 'package:toolix/features/utilities/presentation/password_cubit.dart';
import 'package:toolix/features/utilities/presentation/uuid_cubit.dart';

import 'fakes.dart';

CalendarDate g(int year, int month, int day) =>
    CalendarDate.gregorian(year, month, day);
CalendarDate h(int year, int month, int day) =>
    CalendarDate(CalendarKind.hijri, year, month, day);

void main() {
  group('passwords', () {
    test('have the length, every chosen set and nothing else', () {
      final random = Random(1);
      for (final sets in [
        {...CharacterSet.values},
        {CharacterSet.digits},
        {CharacterSet.lower, CharacterSet.symbols},
      ]) {
        for (final length in [
          PasswordOptions.minLength,
          20,
          PasswordOptions.maxLength,
        ]) {
          final options = PasswordOptions(length: length, sets: sets);
          for (var i = 0; i < 200; i++) {
            final password = options.generate(random);
            expect(password.length, length);
            for (final set in CharacterSet.values) {
              expect(
                password.split('').any(set.characters.contains),
                sets.contains(set),
              );
            }
          }
        }
      }
    });

    test('can leave out look-alikes', () {
      const options = PasswordOptions(length: 64, avoidLookalikes: true);
      final random = Random(2);
      for (var i = 0; i < 100; i++) {
        final characters = options.generate(random).split('');
        expect(characters.any(lookalikes.contains), isFalse);
      }
    });

    test('use every character about equally often', () {
      const options = PasswordOptions(length: 64);
      final random = Random(3), counts = <int, int>{};
      for (var i = 0; i < 3000; i++) {
        for (final code in options.generate(random).codeUnits) {
          counts[code] = (counts[code] ?? 0) + 1;
        }
      }
      final all = CharacterSet.values.map((set) => set.characters).join();
      expect(counts.keys.toSet(), all.codeUnits.toSet());
      final expected = 3000 * 64 / all.length;
      for (final count in counts.values) {
        expect(count, closeTo(expected, expected * .12));
      }
    });

    test('bits count only passwords that can come out', () {
      // 10^8 number codes.
      expect(
        const PasswordOptions(length: 8, sets: {CharacterSet.digits}).bits,
        closeTo(8 * log(10) / ln2, 1e-9),
      );
      // 36^8 minus the ones with only letters or only numbers.
      expect(
        const PasswordOptions(
          length: 8,
          sets: {CharacterSet.digits, CharacterSet.lower},
        ).bits,
        closeTo(log(pow(36, 8) - pow(26, 8) - pow(10, 8)) / ln2, 1e-9),
      );
      expect(
        const PasswordOptions(length: 8, sets: {CharacterSet.digits}).strength,
        PasswordStrength.weak,
      );
      expect(const PasswordOptions().strength, PasswordStrength.excellent);
      expect(const PasswordOptions(length: 64).bits.isFinite, isTrue);
    });

    test('the Cubit renews on each change and keeps one set', () async {
      final clipboard = TestClipboard();
      final cubit = PasswordCubit(TestDevice(), clipboard);
      final first = cubit.state.password;
      expect(first.length, 20);
      cubit.renew();
      expect(cubit.state.password, isNot(first));
      cubit.setLength(12);
      expect(cubit.state.password.length, 12);
      for (final set in CharacterSet.values) {
        cubit.setSet(set, false);
      }
      expect(cubit.state.options.sets, {CharacterSet.symbols});
      expect(await cubit.copy(), isTrue);
      expect(clipboard.copied, [cubit.state.password]);
      clipboard.fails = true;
      expect(await cubit.copy(), isFalse);
      // Never in a log.
      expect('${cubit.state}', isNot(contains(cubit.state.password)));
      await cubit.close();
    });

    test('are copied as a secret and come from the secure generator', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('com.ma.toolix/clipboard');
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await SecretClipboard().copy('s3cret');
      expect(calls.single.method, 'copySecret');
      expect(calls.single.arguments, 's3cret');
      expect(DeviceValues().random.runtimeType, Random.secure().runtimeType);
    });
  });

  group('UUIDs', () {
    final format = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-([47])[0-9a-f]{3}-[89ab][0-9a-f]{3}-'
      r'[0-9a-f]{12}$',
    );
    final now = DateTime.utc(2022, 2, 22, 19, 22, 22);

    test('have the version and variant of RFC 9562', () {
      for (final version in UuidVersion.values) {
        final ids = createUuids(version, 500, random: Random(1), now: now);
        expect(ids.toSet().length, 500);
        for (final id in ids) {
          expect(
            format.firstMatch(id)?[1],
            version == UuidVersion.v4 ? '4' : '7',
          );
        }
      }
    });

    test('version 7 starts with the time and sorts', () {
      // The time in the RFC's own example, 0x017F22E279B0.
      final ids = createUuids(UuidVersion.v7, 25, random: Random(5), now: now);
      for (final id in ids) {
        expect(id, startsWith('017f22e2-79b0-7'));
      }
      expect([...ids]..sort(), ids);
    });

    test('the Cubit keeps IDs when only the letters change', () async {
      final cubit = UuidCubit(TestDevice());
      expect(cubit.state.ids, hasLength(1));
      cubit.setCount(10);
      final ids = cubit.state.ids;
      cubit.setUpper(true);
      expect(cubit.state.ids, [for (final id in ids) id.toUpperCase()]);
      cubit.setVersion(UuidVersion.v7);
      expect(cubit.state.ids, hasLength(10));
      expect(cubit.state.ids.first[14], '7');
      await cubit.close();
    });
  });

  group('colors', () {
    test('are written as HEX, RGB and HSL', () {
      for (final (color, hex, rgb, hsl) in const [
        (Color(0xffff0000), '#FF0000', 'rgb(255, 0, 0)', 'hsl(0, 100%, 50%)'),
        (
          Color(0xff008080),
          '#008080',
          'rgb(0, 128, 128)',
          'hsl(180, 100%, 25%)',
        ),
        (
          Color(0xff663399),
          '#663399',
          'rgb(102, 51, 153)',
          'hsl(270, 50%, 40%)',
        ),
        (
          Color(0xffffffff),
          '#FFFFFF',
          'rgb(255, 255, 255)',
          'hsl(0, 0%, 100%)',
        ),
        (Color(0xff000000), '#000000', 'rgb(0, 0, 0)', 'hsl(0, 0%, 0%)'),
        // A hue of 359.8 rounds to 0, not to 360.
        (Color(0xffff0001), '#FF0001', 'rgb(255, 0, 1)', 'hsl(0, 100%, 50%)'),
      ]) {
        expect((color.hex, color.rgb, color.hsl), (hex, rgb, hsl));
      }
    });

    test('are read in every form', () {
      const purple = Color(0xff663399);
      for (final text in [
        '#663399',
        '663399',
        ' #639 ',
        'RGB(102,51,153)',
        'rgb(102 51 153)',
        'rgb(١٠٢، ٥١، ١٥٣)',
        'hsl(270, 50%, 40%)',
        'hsl(270deg 50% 40%)',
      ]) {
        expect(parseColor(text), purple, reason: text);
      }
      for (final text in [
        '',
        '#66339',
        '#66339900',
        '#gggggg',
        'rgb(256, 0, 0)',
        'rgb(10%, 0%, 0%)',
        'hsl(361, 0%, 0%)',
        'hsl(1, 101%, 0%)',
        'hsl(1, 50, 50)',
        'purple',
      ]) {
        expect(parseColor(text), isNull, reason: text);
      }
    });

    test('every HEX and RGB code reads back as the same color', () {
      final random = Random(1);
      for (var i = 0; i < 2000; i++) {
        final color = Color(0xff000000 | random.nextInt(1 << 24));
        expect(parseColor(color.hex), color);
        expect(parseColor(color.rgb), color);
        // The sliders keep it too.
        expect(ColorState(HSVColor.fromColor(color)).color, color);
      }
    });

    test('contrast follows WCAG', () {
      const white = Color(0xffffffff), black = Color(0xff000000);
      expect(white.contrast(black), closeTo(21, 1e-9));
      expect(const Color(0xff767676).contrast(white), closeTo(4.54, .01));
    });

    test(
      'the Cubit follows typing, keeps the hue and flags mistakes',
      () async {
        final cubit = ColorCubit()..typed('#00ff00');
        expect(cubit.state.color.hex, '#00FF00');
        cubit.typed('#00ff0');
        expect(cubit.state.color.hex, '#00FF00');
        expect(cubit.state.invalid, isFalse);
        cubit.submitted('#00ff0');
        expect(cubit.state.invalid, isTrue);
        cubit.typed('#808080');
        expect(cubit.state.invalid, isFalse);
        expect(cubit.state.hsv.hue, 120);
        cubit.adjust(saturation: 2, brightness: 1);
        expect(cubit.state.color.hex, '#00FF00');
        cubit.adjust(hue: 360);
        expect(cubit.state.color.hex, '#FF0000');
        await cubit.close();
      },
    );
  });

  group('calendars', () {
    test('Hijri dates match Umm al-Qura', () {
      for (final (hijri, gregorian) in [
        (h(1300, 1, 1), g(1882, 11, 12)),
        // The published table. The month was announced a day earlier, which is
        // the difference the screens warn about.
        (h(1400, 1, 1), g(1979, 11, 21)),
        (h(1444, 10, 1), g(2023, 4, 21)),
        (h(1445, 9, 1), g(2024, 3, 11)),
        (h(1446, 1, 1), g(2024, 7, 7)),
        (h(1447, 9, 1), g(2026, 2, 18)),
        (h(1600, 1, 1), g(2173, 12, 7)),
      ]) {
        expect(hijri.to(CalendarKind.gregorian), gregorian);
        expect(gregorian.to(CalendarKind.hijri), hijri);
      }
    });

    test('every Hijri day follows the last and converts back', () {
      const kind = CalendarKind.hijri;
      var day = h(1300, 1, 1).dayNumber;
      expect(CalendarDate.fromDay(kind, day - 1), isNull);
      for (var year = kind.firstYear; year <= kind.lastYear; year++) {
        for (var month = 1; month <= 12; month++) {
          final length = kind.monthLength(year, month);
          for (var i = 1; i <= length; i++, day++) {
            final date = CalendarDate(kind, year, month, i);
            if (date.dayNumber != day ||
                CalendarDate.fromDay(kind, day) != date) {
              fail('$date is not day $day');
            }
          }
        }
      }
      expect(CalendarDate.fromDay(kind, day), isNull);
    });

    test('weekdays and limits', () {
      expect(g(1970, 1, 1).weekday, DateTime.thursday);
      expect(g(2026, 12, 22).weekday, DateTime.tuesday);
      expect(g(1900, 1, 1).weekday, DateTime.monday);
      expect(g(1, 1, 1).weekday, DateTime.monday);
      expect(g(1, 1, 1).to(CalendarKind.hijri), isNull);
      expect(
        CalendarDate.fromDay(
          CalendarKind.gregorian,
          g(9999, 12, 31).dayNumber + 1,
        ),
        isNull,
      );
    });

    test('spans count full years and months', () {
      for (final (from, to, span) in [
        (g(2000, 1, 1), g(2000, 1, 1), (years: 0, months: 0, days: 0)),
        (g(1990, 5, 17), g(2026, 12, 22), (years: 36, months: 7, days: 5)),
        (g(2024, 1, 31), g(2024, 2, 29), (years: 0, months: 0, days: 29)),
        (g(2024, 1, 31), g(2024, 3, 1), (years: 0, months: 1, days: 0)),
        (g(2023, 12, 31), g(2024, 1, 1), (years: 0, months: 0, days: 1)),
        (g(2004, 2, 29), g(2005, 2, 28), (years: 0, months: 11, days: 30)),
        (g(2004, 2, 29), g(2005, 3, 1), (years: 1, months: 0, days: 0)),
        (g(2004, 2, 29), g(2008, 2, 29), (years: 4, months: 0, days: 0)),
        (h(1445, 9, 1), h(1447, 10, 3), (years: 2, months: 1, days: 2)),
      ]) {
        expect(spanBetween(from, to), span, reason: '$from $to');
      }
    });

    test('a year is always full on the anniversary, and not before', () {
      final random = Random(4);
      for (var i = 0; i < 3000; i++) {
        final kind = CalendarKind.values[i % 2];
        final year = 1300 + random.nextInt(250);
        final month = 1 + random.nextInt(12);
        // The last days of the month, where lengths differ.
        final length = kind.monthLength(year, month);
        final date = CalendarDate(kind, year, month, length - i % 3);
        final years = 1 + random.nextInt(40);
        final next = date.anniversary(year + years);
        expect(spanBetween(date, next), (years: years, months: 0, days: 0));
        final eve = CalendarDate.fromDay(kind, next.dayNumber - 1)!;
        expect(spanBetween(date, eve).years, years - 1);
        expect(spanBetween(date, eve).days, isNonNegative);
      }
    });
  });

  group('date entry', () {
    test('a year being typed is not a date', () {
      const input = DateInput(month: 2, day: 29);
      expect(input.date, isNull);
      expect(input.outOfRange, isFalse);
      expect(input.copyWith(year: '0').outOfRange, isTrue);
      final leap = input.copyWith(year: '2024');
      expect(leap.date, g(2024, 2, 29));
      // The chosen day comes back when the month allows it again.
      final shorter = leap.copyWith(year: '2023');
      expect(shorter.date, g(2023, 2, 28));
      expect(shorter.copyWith(year: '2028').date, g(2028, 2, 29));
    });

    test('another calendar keeps the day', () {
      final input = DateInput.of(g(2024, 3, 11)).to(CalendarKind.hijri);
      expect(input.date, h(1445, 9, 1));
      expect(input.to(CalendarKind.gregorian).date, g(2024, 3, 11));
      final old = DateInput.of(g(1453, 5, 29)).to(CalendarKind.hijri);
      expect(old.year, isEmpty);
      expect(old.date, isNull);
    });
  });

  test('the difference works both ways and in both calendars', () async {
    final cubit = DatesCubit(TestDevice());
    expect(cubit.state.difference!.days, 0);
    cubit.setFirst(DateInput.of(g(2027, 1, 1)));
    var difference = cubit.state.difference!;
    expect((difference.days, difference.swapped), (10, true));
    cubit.setIncludeLast(true);
    expect(cubit.state.difference!.days, 11);
    cubit
      ..setIncludeLast(false)
      ..setFirst(DateInput.of(h(1447, 9, 1)))
      ..setSecond(DateInput.of(g(2026, 3, 20)));
    difference = cubit.state.difference!;
    expect((difference.days, difference.swapped), (30, false));
    expect(difference.spans[CalendarKind.gregorian], (
      years: 0,
      months: 1,
      days: 2,
    ));
    expect(difference.spans[CalendarKind.hijri], (
      years: 0,
      months: 1,
      days: 0,
    ));
    cubit.setFirst(DateInput.of(g(1453, 5, 29)));
    expect(cubit.state.difference!.spans.keys, [CalendarKind.gregorian]);
    cubit.setFirst(cubit.state.first.copyWith(year: ''));
    expect(cubit.state.difference, isNull);
    final today = cubit.today(const DateInput(kind: CalendarKind.hijri));
    expect(today.date!.to(CalendarKind.gregorian), g(2026, 12, 22));
    await cubit.close();
  });

  test('the age in both calendars, birthdays and a new day', () async {
    final device = TestDevice();
    final cubit = AgeCubit(device);
    expect(cubit.state.days, isNull);
    cubit.setBirth(DateInput.of(g(2026, 12, 23)));
    expect((cubit.state.days, cubit.state.future), (null, true));

    cubit.setBirth(DateInput.of(g(1990, 5, 17)));
    var age = cubit.state.inCalendar(CalendarKind.gregorian)!;
    expect(age.age, (years: 36, months: 7, days: 5));
    expect((age.next, age.untilNext), (g(2027, 5, 17), 146));
    final hijri = cubit.state.inCalendar(CalendarKind.hijri)!;
    expect(hijri.birth.to(CalendarKind.gregorian), g(1990, 5, 17));
    expect(hijri.age.years, 37);

    cubit.setBirth(DateInput.of(g(2000, 12, 22)));
    age = cubit.state.inCalendar(CalendarKind.gregorian)!;
    expect((age.age.years, age.untilNext), (26, 0));
    device.time = DateTime(2026, 12, 23);
    cubit.refresh();
    age = cubit.state.inCalendar(CalendarKind.gregorian)!;
    expect((age.age.days, age.untilNext), (1, 364));

    // Born today: the first birthday is next year.
    cubit.setBirth(DateInput.of(g(2026, 12, 23)));
    age = cubit.state.inCalendar(CalendarKind.gregorian)!;
    expect((cubit.state.days, age.next), (0, g(2027, 12, 23)));
    // Before the Hijri table starts.
    cubit.setBirth(DateInput.of(g(1880, 1, 1)));
    expect(cubit.state.inCalendar(CalendarKind.hijri), isNull);
    await cubit.close();
  });
}
