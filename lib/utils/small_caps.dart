import 'package:flutter/material.dart';

/// Ratio of a synthesized small capital's size to a full capital's, measured
/// on the native app at a 34dp font size (24.3dp capitals / 19.3dp small
/// capitals). Requested through a font's `smcp` feature there, but only
/// Android's system font ships an `smcp` table — everywhere else (Linux,
/// iOS, web) the text would silently fall back to plain lower case, so this
/// synthesizes the effect instead: uppercase, at a smaller size.
const double smallCapsRatio = 19.3 / 24.3;

/// [text] cut into runs for synthesized small capitals: a [small] run holds
/// lower-case letters, already turned into capitals; the others are as-is.
List<({String text, bool small})> smallCapsRuns(String text) {
  final runs = <({String text, bool small})>[];
  final StringBuffer run = StringBuffer();
  bool? runIsLowerCase;

  void flushRun() {
    if (run.isEmpty) return;
    final bool small = runIsLowerCase!;
    runs.add((
      text: small ? run.toString().toUpperCase() : run.toString(),
      small: small,
    ));
    run.clear();
  }

  for (final String char in text.split('')) {
    final bool isLowerCase =
        char != char.toUpperCase() && char == char.toLowerCase();
    if (runIsLowerCase != null && isLowerCase != runIsLowerCase) flushRun();
    runIsLowerCase = isLowerCase;
    run.write(char);
  }
  flushRun();
  return runs;
}

/// Rebuilds [text] as small capitals: lower-case letters become capitals at
/// [ratio] of [style]'s font size, everything else is left as-is.
TextSpan smallCapsSpan(String text, TextStyle style,
    {double ratio = smallCapsRatio}) {
  final TextStyle smallStyle = style.copyWith(
    fontSize: (style.fontSize ?? 14) * ratio,
  );
  return TextSpan(style: style, children: [
    for (final run in smallCapsRuns(text))
      TextSpan(text: run.text, style: run.small ? smallStyle : null),
  ]);
}
