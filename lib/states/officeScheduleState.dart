import 'package:aelf_flutter/utils/office_schedule.dart';
import 'package:aelf_flutter/utils/settings.dart';
import 'package:flutter/foundation.dart';

class OfficeScheduleState extends ChangeNotifier {
  // Preloaded in main() so the first frame already opens on the right office.
  OfficeScheduleState({OfficeSchedule? initialSchedule})
      : _schedule = initialSchedule ?? OfficeSchedule.standard {
    if (initialSchedule == null) _load();
  }

  OfficeSchedule _schedule;

  OfficeSchedule get schedule => _schedule;

  Future<void> _load() async {
    _schedule = await getOfficeSchedule();
    notifyListeners();
  }

  /// Returns false, changing nothing, if [minutes] breaks the order of the day.
  Future<bool> setStart(OfficeSlot slot, int minutes) async {
    final schedule = _schedule.withStart(slot, minutes);
    if (schedule == null) return false;
    await _update(schedule);
    return true;
  }

  Future<void> reset() => _update(OfficeSchedule.standard);

  Future<void> _update(OfficeSchedule schedule) async {
    _schedule = schedule;
    notifyListeners();
    await setOfficeSchedule(schedule);
  }
}
