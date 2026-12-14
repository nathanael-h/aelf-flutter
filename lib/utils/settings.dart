import 'dart:convert';
import 'dart:ui' as ui;

import 'package:aelf_flutter/utils/office_schedule.dart';
import 'package:shared_preferences/shared_preferences.dart';

final String keyLastVersionInstalled = 'keyLastVersionInstalled';
final String keyPrefRegion = 'keyPrefRegion';
final String keyOfflineRegion = 'keyOfflineRegion';
final String keyFeatureOfflineLiturgy = 'feature_offline_liturgy';
final String keyImprecatoryVerses = 'use_imprecatory_verses';
final String keyTwoYearReadings = 'use_two_year_readings';
final String keyScrollMode = 'use_scroll_mode';
// Kept under its original name so the choice made when this setting only
// switched the font carries over.
final String keyClassicDisplay = 'use_serif_font';
final String keyLastBibleBook = 'keyLastBibleBook';
final String keyLastBibleChapter = 'keyLastBibleChapter';
final String keyOfflineGeolocation = 'feature_offline_geolocation';
final String keyEpiphanyDateOverride = 'epiphany_date_override';
final String keyAscensionDateOverride = 'ascension_date_override';
final String keyCorpusDominiDateOverride = 'corpus_domini_date_override';
final String keyAdvancedMode = 'advanced_mode_enabled';
final String keyCanticleLanguage = 'canticle_language';
final String keyOriginalPsalmLanguage = 'use_original_psalm_language';
final String keyTeDeumLatin = 'te_deum_latin';
final String keyOfficeSchedule = 'office_start_times';

Future<void> setRegion(String newRegion) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  prefs.setString(keyPrefRegion, newRegion);
}

Future<String> getRegion() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  String? region = prefs.getString(keyPrefRegion);
  if (region != null && region.isNotEmpty) {
    return region;
  }
  final detected = _getDefaultRegionFromLocale();
  await prefs.setString(keyPrefRegion, detected);
  return detected;
}

Future<String> getOfflineRegion() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getString(keyOfflineRegion) ?? 'romain';
}

Future<void> setOfflineRegion(String region) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setString(keyOfflineRegion, region);
}

// Feature flags
Future<bool> getFeatureOfflineLiturgy() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getBool(keyFeatureOfflineLiturgy) ?? true;
}

Future<void> setFeatureOfflineLiturgy(bool enabled) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setBool(keyFeatureOfflineLiturgy, enabled);
}

Future<bool> getImprecatoryVerses() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getBool(keyImprecatoryVerses) ?? false;
}

Future<void> setImprecatoryVerses(bool bool) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setBool(keyImprecatoryVerses, bool);
}

/// Evangelic canticles (Benedictus/Magnificat/Nunc dimittis) shown in
/// French (default), Latin or Greek — stored as a [CanticleLanguage] enum
/// name, kept as a plain string here to avoid a dependency on liturgyState.
Future<String> getCanticleLanguage() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getString(keyCanticleLanguage) ?? 'french';
}

Future<void> setCanticleLanguage(String language) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setString(keyCanticleLanguage, language);
}

/// Psalms and Old/New Testament canticles (not the evangelic ones — see
/// [getCanticleLanguage]) shown in their original language instead of
/// French (off by default): Hebrew for a psalm or proto-canonical OT
/// canticle, Greek for an NT canticle — whichever this specific text has,
/// since a given one never has both. A single shared preference so every
/// psalm/canticle in the office follows suit together, instead of two
/// independent Hebrew/Greek flags that could disagree. Independent of
/// [getCanticleLanguage]: a different screen/text.
Future<bool> getOriginalPsalmLanguage() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getBool(keyOriginalPsalmLanguage) ?? false;
}

Future<void> setOriginalPsalmLanguage(bool enabled) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setBool(keyOriginalPsalmLanguage, enabled);
}

/// The Te Deum shown in Latin instead of French (off by default). The Te
/// Deum has no Greek version, so unlike [getCanticleLanguage] this is a
/// plain two-way toggle with its own preference, independent of the
/// evangelic canticles' rotation and of [getOriginalPsalmLanguage].
Future<bool> getTeDeumLatin() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getBool(keyTeDeumLatin) ?? false;
}

Future<void> setTeDeumLatin(bool enabled) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setBool(keyTeDeumLatin, enabled);
}

/// Office of Readings: two-year cycle of biblical readings (off by default).
Future<bool> getTwoYearReadings() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getBool(keyTwoYearReadings) ?? false;
}

Future<void> setTwoYearReadings(bool enabled) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setBool(keyTwoYearReadings, enabled);
}

Future<bool> getScrollMode() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getBool(keyScrollMode) ?? false;
}

Future<void> setScrollMode(bool enabled) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setBool(keyScrollMode, enabled);
}

Future<bool> getOfflineGeolocation() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getBool(keyOfflineGeolocation) ?? false;
}

Future<void> setOfflineGeolocation(bool enabled) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setBool(keyOfflineGeolocation, enabled);
}

final String keyGeoLastProposedSignature = 'geo_last_proposed_signature';

/// What [GeolocalisationService.detectAndPropose] last proposed (see
/// [GeolocalisationService.proposalSignature]) — so the same detected
/// answer isn't re-proposed every hour once the user has seen it.
Future<String?> getGeoLastProposedSignature() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getString(keyGeoLastProposedSignature);
}

Future<void> setGeoLastProposedSignature(String signature) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setString(keyGeoLastProposedSignature, signature);
}

Future<String?> getEpiphanyDateOverride() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getString(keyEpiphanyDateOverride);
}

Future<void> setEpiphanyDateOverride(String value) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setString(keyEpiphanyDateOverride, value);
}

Future<String?> getAscensionDateOverride() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getString(keyAscensionDateOverride);
}

Future<void> setAscensionDateOverride(String value) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setString(keyAscensionDateOverride, value);
}

Future<String?> getCorpusDominiDateOverride() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getString(keyCorpusDominiDateOverride);
}

Future<void> setCorpusDominiDateOverride(String value) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setString(keyCorpusDominiDateOverride, value);
}

Future<void> clearEpiphanyDateOverride() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.remove(keyEpiphanyDateOverride);
}

Future<void> clearAscensionDateOverride() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.remove(keyAscensionDateOverride);
}

Future<void> clearCorpusDominiDateOverride() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.remove(keyCorpusDominiDateOverride);
}

Future<bool> getAdvancedMode() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getBool(keyAdvancedMode) ?? false;
}

Future<void> setAdvancedMode(bool enabled) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setBool(keyAdvancedMode, enabled);
}

Future<bool> getClassicDisplay() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getBool(keyClassicDisplay) ?? false;
}

Future<void> setClassicDisplay(bool enabled) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setBool(keyClassicDisplay, enabled);
}

final String keyPsalmSvgEnabled = 'psalm_svg_enabled';

Future<bool> getPsalmSvgEnabled() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getBool(keyPsalmSvgEnabled) ?? false;
}

Future<void> setPsalmSvgEnabled(bool enabled) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setBool(keyPsalmSvgEnabled, enabled);
}

/// Removes the former choice of psalm tone repertoire (Paris or Emmanuel
/// seminary): a single set of tones has replaced them.
Future<void> removeObsoletePsalmSvgSource() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.remove('psalm_svg_source');
}

/// The office start times set by the reader, [OfficeSchedule.standard] if none.
Future<OfficeSchedule> getOfficeSchedule() async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  final stored = prefs.getString(keyOfficeSchedule);
  if (stored == null) return OfficeSchedule.standard;
  try {
    return OfficeSchedule.fromJson(jsonDecode(stored));
  } on FormatException {
    return OfficeSchedule.standard;
  }
}

Future<void> setOfficeSchedule(OfficeSchedule schedule) async {
  SharedPreferences prefs = await SharedPreferences.getInstance();
  if (schedule.isStandard) {
    await prefs.remove(keyOfficeSchedule);
  } else {
    await prefs.setString(keyOfficeSchedule, jsonEncode(schedule.toJson()));
  }
}

String _getDefaultRegionFromLocale() {
  const countryToRegion = {
    'fr': 'france',
    'be': 'belgique',
    'lu': 'luxembourg',
    'ch': 'suisse',
    'ca': 'canada',
  };
  // Matches the Android native app's region list (case-insensitive)
  const africanCountries = {
    'dz',
    'ao',
    'ac',
    'bj',
    'bw',
    'bf',
    'bi',
    'cm',
    'cv',
    'cf',
    'td',
    'km',
    'cg',
    'cd',
    'ci',
    'dg',
    'dj',
    'eg',
    'gq',
    'er',
    'et',
    'fk',
    'ga',
    'gh',
    'gi',
    'gn',
    'gw',
    'ke',
    'ls',
    'lr',
    'ly',
    'mg',
    'mw',
    'ml',
    'mr',
    'mu',
    'yt',
    'ma',
    'mz',
    'na',
    'ne',
    'ng',
    're',
    'rw',
    'sh',
    'st',
    'sn',
    'sc',
    'sl',
    'so',
    'za',
    'sd',
    'sz',
    'tz',
    'gm',
    'tg',
    'ta',
    'tn',
    'ug',
    'eh',
    'zm',
    'zw',
  };
  final countryCode =
      ui.PlatformDispatcher.instance.locale.countryCode?.toLowerCase() ?? '';
  if (countryToRegion.containsKey(countryCode)) {
    return countryToRegion[countryCode]!;
  }
  if (africanCountries.contains(countryCode)) return 'afrique';
  return 'romain';
}
