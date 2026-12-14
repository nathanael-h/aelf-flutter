/// Choosing which office to open the app on.
///
/// The app opens on whichever hour of the Divine Office is closest to now, the
/// way the native app does, so someone opening it at 7am lands on Lauds rather
/// than on whatever they read last.
///
/// Pure, so the whole clock can be walked in a test rather than waiting for the
/// right hour — see `test/utils/current_office_test.dart`.
library;

import 'package:aelf_flutter/utils/office_schedule.dart';

/// App section names for the online offices, in the order of the day.
const Map<String, String> kOnlineToOfflineOffice = {
  'lectures': 'offline_readings',
  'laudes': 'offline_morning',
  'tierce': 'offline_tierce',
  'sexte': 'offline_sexte',
  'none': 'offline_none',
  'vepres': 'offline_vespers',
  'complies': 'offline_complines',
  'messes': 'offline_mass',
};

/// The online app section for the office matching [now], according to
/// [schedule]. Before the Readings, it is the Compline of the previous day (see
/// [officeDateAt]).
///
/// Sunday is special: from the time set for Mass until Sext it opens on Mass
/// instead, since that is what someone is most likely looking for.
String onlineOfficeAt(DateTime now,
    {OfficeSchedule schedule = OfficeSchedule.standard}) {
  final time = now.hour * 60 + now.minute;
  bool before(OfficeSlot slot) => time < schedule.startOf(slot);

  if (before(OfficeSlot.readings)) return 'complies';
  if (now.weekday == DateTime.sunday &&
      !before(OfficeSlot.sundayMass) &&
      before(OfficeSlot.sexte)) {
    return 'messes';
  }
  if (before(OfficeSlot.morning)) return 'lectures';
  if (before(OfficeSlot.tierce)) return 'laudes';
  if (before(OfficeSlot.sexte)) return 'tierce';
  if (before(OfficeSlot.none)) return 'sexte';
  if (before(OfficeSlot.vespers)) return 'none';
  if (before(OfficeSlot.compline)) return 'vepres';
  return 'complies';
}

/// The liturgical date of the office matching [now]: the previous day between
/// midnight and the start of the Readings, when someone opening the app is still
/// ending that day with its Compline; [now]'s own day otherwise. Time of day is
/// dropped.
DateTime officeDateAt(DateTime now,
    {OfficeSchedule schedule = OfficeSchedule.standard}) {
  final beforeReadings =
      now.hour * 60 + now.minute < schedule.startOf(OfficeSlot.readings);
  return DateTime(now.year, now.month, beforeReadings ? now.day - 1 : now.day);
}

/// The dates of the offices at [since] and at [now] when the liturgical day
/// changed between the two, null otherwise.
///
/// Both are read with the same [schedule]: only the time passing makes a new
/// day, not the reader moving the start of the Readings.
({DateTime from, DateTime to})? officeDayChange(DateTime since, DateTime now,
    {OfficeSchedule schedule = OfficeSchedule.standard}) {
  final from = officeDateAt(since, schedule: schedule);
  final to = officeDateAt(now, schedule: schedule);
  return from == to ? null : (from: from, to: to);
}

/// How long the app must have stayed in the background before coming back to
/// it reopens on the office matching the time, instead of where it was left.
const Duration kReopenOnCurrentOfficeAfter = Duration(hours: 1);

/// The same delay for the online liturgy, the previous version of the app.
const Duration kReopenOnCurrentOnlineOfficeAfter = Duration(hours: 2);

/// Sections the reader is left on whatever the time away: the Bible and Mass
/// are read for their own sake, not as the office of the hour.
const Set<String> kSectionsKeptOnReturn = {'bible', 'messes', 'offline_mass'};

/// Whether coming back to the app at [now], after leaving it at [leftAt] on
/// [section], should reopen it on the current office: after
/// [kReopenOnCurrentOfficeAfter] ([kReopenOnCurrentOnlineOfficeAfter] without
/// [offlineEnabled]), unless [section] is one of [kSectionsKeptOnReturn].
bool shouldReopenOnCurrentOffice(DateTime leftAt, DateTime now,
        {required String section, required bool offlineEnabled}) =>
    !kSectionsKeptOnReturn.contains(section) &&
    now.difference(leftAt) >=
        (offlineEnabled
            ? kReopenOnCurrentOfficeAfter
            : kReopenOnCurrentOnlineOfficeAfter);

/// The app section to open at [now], honouring the offline liturgy flag.
///
/// With [offlineEnabled] the online offices are swapped for their `offline_`
/// twins, because `LeftMenu` hides the online ones in that mode — opening on a
/// section absent from the menu would strand the user on a page they cannot
/// navigate back to. [schedule] only applies to them: the online offices keep
/// the default times.
String currentOfficeSection(DateTime now,
    {required bool offlineEnabled,
    OfficeSchedule schedule = OfficeSchedule.standard}) {
  if (!offlineEnabled) return onlineOfficeAt(now);
  final section = onlineOfficeAt(now, schedule: schedule);
  return kOnlineToOfflineOffice[section] ?? section;
}
