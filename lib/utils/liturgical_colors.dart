import 'package:flutter/material.dart';

/// French name of a liturgical colour, for screen readers: [colorName] may be
/// French (online API) or English (offline_liturgy). Empty when unknown.
String liturgicalColorLabel(String? colorName) =>
    switch (colorName?.toLowerCase()) {
      'white' || 'blanc' => 'blanc',
      'red' || 'rouge' => 'rouge',
      'green' || 'vert' => 'vert',
      'violet' || 'purple' => 'violet',
      'rose' || 'pink' => 'rose',
      'gold' || 'yellow' || 'or' => 'or',
      'black' || 'noir' => 'noir',
      _ => '',
    };

Color getLiturgicalColor(String? colorName) {
  if (colorName == null) return Colors.grey;
  switch (colorName.toLowerCase()) {
    case 'white':
      return Colors.white;
    case 'red':
      return Colors.red.shade700;
    case 'green':
      return Colors.green.shade700;
    case 'violet':
      return Colors.purple.shade700;
    case 'rose':
    case 'pink':
      return Colors.pink.shade300;
    case 'gold':
    case 'yellow':
      return Colors.amber.shade700;
    case 'black':
      return Colors.black;
    default:
      return Colors.grey;
  }
}
