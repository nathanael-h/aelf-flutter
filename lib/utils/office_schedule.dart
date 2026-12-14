/// The times at which the app moves from one office to the next, as the reader
/// can set them for the offline offices.
///
/// Times are minutes since midnight.
library;

/// The office start times that can be set, in the order of the day.
enum OfficeSlot {
  readings('Lectures', 3 * 60),
  morning('Laudes', 7 * 60),
  sundayMass('Messe du dimanche', 8 * 60),
  tierce('Tierce', 9 * 60),
  sexte('Sexte', 12 * 60),
  none('None', 15 * 60),
  vespers('Vêpres', 18 * 60),
  compline('Complies', 21 * 60);

  const OfficeSlot(this.label, this.defaultStart);

  final String label;
  final int defaultStart;
}

/// A consistent set of start times: the offices follow each other in the order
/// of the day, and Sunday Mass starts between the Readings and Sext. Mass has no
/// end time of its own, it lasts until Sext.
class OfficeSchedule {
  const OfficeSchedule._(this._starts);

  /// The default times.
  static const OfficeSchedule standard = OfficeSchedule._({});

  /// Only the times differing from [OfficeSlot.defaultStart].
  final Map<OfficeSlot, int> _starts;

  int startOf(OfficeSlot slot) => _starts[slot] ?? slot.defaultStart;

  bool get isStandard => _starts.isEmpty;

  /// The offices whose times [slot] must stay strictly between.
  ({OfficeSlot? after, OfficeSlot? before}) boundsOf(OfficeSlot slot) {
    switch (slot) {
      case OfficeSlot.readings:
        return (after: null, before: _earlier(OfficeSlot.morning));
      case OfficeSlot.morning:
        return (after: OfficeSlot.readings, before: OfficeSlot.tierce);
      case OfficeSlot.sundayMass:
        return (after: OfficeSlot.readings, before: OfficeSlot.sexte);
      case OfficeSlot.tierce:
        return (after: OfficeSlot.morning, before: OfficeSlot.sexte);
      case OfficeSlot.sexte:
        final massIsLater =
            startOf(OfficeSlot.sundayMass) > startOf(OfficeSlot.tierce);
        return (
          after: massIsLater ? OfficeSlot.sundayMass : OfficeSlot.tierce,
          before: OfficeSlot.none
        );
      case OfficeSlot.none:
        return (after: OfficeSlot.sexte, before: OfficeSlot.vespers);
      case OfficeSlot.vespers:
        return (after: OfficeSlot.none, before: OfficeSlot.compline);
      case OfficeSlot.compline:
        return (after: OfficeSlot.vespers, before: null);
    }
  }

  /// [other] or Sunday Mass, whichever starts first.
  OfficeSlot _earlier(OfficeSlot other) =>
      startOf(OfficeSlot.sundayMass) < startOf(other)
          ? OfficeSlot.sundayMass
          : other;

  /// This schedule with [slot] starting at [minutes], or null if that would
  /// break the order of the day.
  OfficeSchedule? withStart(OfficeSlot slot, int minutes) {
    final (:after, :before) = boundsOf(slot);
    if (minutes < 0 || minutes >= 24 * 60) return null;
    if (after != null && minutes <= startOf(after)) return null;
    if (before != null && minutes >= startOf(before)) return null;
    return OfficeSchedule._({
      for (final other in OfficeSlot.values)
        if ((other == slot ? minutes : startOf(other)) != other.defaultStart)
          other: other == slot ? minutes : startOf(other),
    });
  }

  /// Start times keyed by slot name, to be stored.
  Map<String, int> toJson() =>
      {for (final entry in _starts.entries) entry.key.name: entry.value};

  /// The schedule stored as [json]: absent times take their default, and
  /// anything inconsistent gives [standard].
  static OfficeSchedule fromJson(Object? json) {
    if (json is! Map) return standard;
    final starts = <OfficeSlot, int>{};
    for (final slot in OfficeSlot.values) {
      final value = json[slot.name];
      if (value is int && value != slot.defaultStart) starts[slot] = value;
    }
    final schedule = OfficeSchedule._(starts);
    // Checked as a whole: times moved together may not be reachable one by one.
    return schedule._isConsistent ? schedule : standard;
  }

  bool get _isConsistent => OfficeSlot.values.every((slot) {
        final (:after, :before) = boundsOf(slot);
        final start = startOf(slot);
        return start >= 0 &&
            start < 24 * 60 &&
            (after == null || start > startOf(after)) &&
            (before == null || start < startOf(before));
      });
}

/// [minutes] since midnight as "7 h 05".
String formatOfficeTime(int minutes) =>
    '${minutes ~/ 60} h ${(minutes % 60).toString().padLeft(2, '0')}';
