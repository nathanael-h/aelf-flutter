import 'package:aelf_flutter/widgets/offline_liturgy_common_widgets/office_common_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_liturgy/offline_liturgy.dart';

/// `officeAdditionalInfo` builds the "Année … - Semaine …" line shown below
/// an office's own title, straight from a `Calendar`/`DateTime` pair — the
/// caller must pass the celebration's own date, not necessarily "today"
/// (First Vespers and an eve Compline already point to tomorrow).
void main() {
  Calendar calendarWith(DateTime date,
      {required int liturgicalYear, int? breviaryWeek}) {
    final calendar = Calendar();
    calendar.addDayContent(
      date,
      DayContent(
        liturgicalYear: liturgicalYear,
        liturgicalTime: 'ot',
        defaultCelebrationTitle: '',
        precedence: 13,
        liturgicalColor: 'green',
        breviaryWeek: breviaryWeek,
      ),
    );
    return calendar;
  }

  test('a Sunday shows the lectionary letter (sundayCycle), not paire/impaire',
      () {
    final sunday = DateTime(2026, 11, 29); // 1st Sunday of Advent
    final calendar =
        calendarWith(sunday, liturgicalYear: 2027, breviaryWeek: 1);

    expect(officeAdditionalInfo('advent', calendar, sunday),
        'Année ${sundayCycle(2027)} - Semaine I');
  });

  test('a plain weekday shows paire/impaire, not a lectionary letter', () {
    final tuesday = DateTime(2026, 11, 24); // a plain Ordinary Time Tuesday
    final calendar =
        calendarWith(tuesday, liturgicalYear: 2026, breviaryWeek: 4);

    expect(officeAdditionalInfo('ot', calendar, tuesday),
        'Année paire - Semaine IV');
  });

  test('an odd liturgicalYear weekday shows impaire', () {
    final tuesday = DateTime(2025, 11, 24);
    final calendar =
        calendarWith(tuesday, liturgicalYear: 2025, breviaryWeek: 2);

    expect(officeAdditionalInfo('ot', calendar, tuesday),
        'Année impaire - Semaine II');
  });

  test('no breviary week: the year line stands alone', () {
    final sunday = DateTime(2026, 11, 29);
    final calendar =
        calendarWith(sunday, liturgicalYear: 2027, breviaryWeek: null);

    expect(officeAdditionalInfo('advent', calendar, sunday),
        'Année ${sundayCycle(2027)}');
  });

  test('no day content at all: null', () {
    final calendar = Calendar();
    expect(
        officeAdditionalInfo('ot', calendar, DateTime(2026, 11, 24)), isNull);
  });

  test('paschaloctave: always null', () {
    final date = DateTime(2026, 4, 10);
    final calendar = calendarWith(date, liturgicalYear: 2026, breviaryWeek: 1);
    expect(officeAdditionalInfo('paschaloctave', calendar, date), isNull);
  });
}
