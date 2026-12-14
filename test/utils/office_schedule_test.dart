import 'package:aelf_flutter/utils/office_schedule.dart';
import 'package:aelf_flutter/utils/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  const standard = OfficeSchedule.standard;

  group('the order of the day', () {
    test('refuses an office moved onto or past a neighbour', () {
      expect(standard.withStart(OfficeSlot.morning, 9 * 60), isNull);
      expect(standard.withStart(OfficeSlot.morning, 3 * 60), isNull);
      expect(standard.withStart(OfficeSlot.compline, 24 * 60), isNull);
      expect(standard.withStart(OfficeSlot.readings, -1), isNull);
    });

    test('keeps Sunday Mass between the Readings and Sext', () {
      expect(standard.withStart(OfficeSlot.sundayMass, 3 * 60), isNull);
      expect(standard.withStart(OfficeSlot.sundayMass, 12 * 60), isNull);
      expect(standard.withStart(OfficeSlot.sundayMass, 11 * 60), isNotNull);
    });

    test('does not let another office cross Sunday Mass', () {
      final lateMass = standard.withStart(OfficeSlot.sundayMass, 11 * 60 + 30)!;
      expect(lateMass.withStart(OfficeSlot.sexte, 11 * 60), isNull);
      expect(lateMass.boundsOf(OfficeSlot.sexte).after, OfficeSlot.sundayMass);

      final earlyMass = standard.withStart(OfficeSlot.sundayMass, 4 * 60)!;
      expect(earlyMass.withStart(OfficeSlot.readings, 5 * 60), isNull);
    });

    test('is standard again once a time is put back', () {
      final moved = standard.withStart(OfficeSlot.vespers, 19 * 60)!;
      expect(moved.isStandard, isFalse);
      expect(moved.withStart(OfficeSlot.vespers, 18 * 60)!.isStandard, isTrue);
    });
  });

  group('storage', () {
    test('a fresh install has the default times', () async {
      expect((await getOfficeSchedule()).isStandard, isTrue);
    });

    test('round-trips the times set', () async {
      await setOfficeSchedule(
          standard.withStart(OfficeSlot.morning, 6 * 60 + 45)!);
      final read = await getOfficeSchedule();
      expect(read.startOf(OfficeSlot.morning), 6 * 60 + 45);
      expect(read.startOf(OfficeSlot.vespers), 18 * 60);
    });

    test('reads times that could only be moved together', () {
      final read =
          OfficeSchedule.fromJson({'vespers': 22 * 60, 'compline': 23 * 60});
      expect(read.startOf(OfficeSlot.vespers), 22 * 60);
    });

    test('inconsistent or unreadable values give the default times', () async {
      for (final stored in ['{"morning": 1200}', 'not json', '[1, 2]']) {
        SharedPreferences.setMockInitialValues({keyOfficeSchedule: stored});
        expect((await getOfficeSchedule()).isStandard, isTrue, reason: stored);
      }
    });
  });

  test('times are written the French way', () {
    expect(formatOfficeTime(7 * 60 + 5), '7 h 05');
  });
}
