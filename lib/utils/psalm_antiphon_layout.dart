import 'package:offline_liturgy/offline_liturgy.dart';

enum PsalmAntiphonLayout {
  both,
  opening,
  closing,
  neither;

  static PsalmAntiphonLayout forEntry(
    int index,
    int count, {
    required bool shared,
  }) {
    if (!shared || count < 2) return both;
    if (index == 0) return opening;
    if (index == count - 1) return closing;
    return neither;
  }

  bool get showsOpening => this == both || this == opening;
  bool get showsClosing => this == both || this == closing;
}

// The Roman office prescribes one antiphon around the whole Easter
// Compline psalmody (Liturgia delle Ore II, p. 487).
bool sharesComplineAntiphon(
  ComplineDefinition definition,
  List<PsalmEntry> psalms,
) =>
    const {
      'paschaloctave',
      'paschaltime',
    }.contains(definition.liturgicalTime) &&
    _hasSingleAntiphon(psalms);

// HourOffice.antiphon is the explicit antiphon for this whole Daytime Hour.
// The engine copies it to individual entries when resolving the office.
bool sharesDaytimeAntiphon(HourOffice? hour, List<PsalmEntry> psalms) =>
    (hour?.antiphon?.trim().isNotEmpty ?? false) && _hasSingleAntiphon(psalms);

// Check the resolved entries agree with the group. Text equality alone
// never establishes a group: the caller must identify the liturgical form.
bool _hasSingleAntiphon(List<PsalmEntry> psalms) {
  if (psalms.length < 2) return false;
  final antiphon = psalms.first.antiphon;
  return antiphon != null &&
      antiphon.length == 1 &&
      antiphon.single.trim().isNotEmpty &&
      psalms.every(
        (psalm) =>
            psalm.psalmData != null &&
            psalm.antiphon?.length == 1 &&
            psalm.antiphon!.single == antiphon.single,
      );
}
