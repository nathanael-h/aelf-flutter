import 'package:flutter/painting.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

import 'package:aelf_flutter/utils/small_caps.dart';

// SEIGNEUR is the existing typographical marker in the source, not a new
// translation of every occurrence of Seigneur. Keep the underlying text
// intact (including copy, search and sharing).
final _name = RegExp(
  r'(?<![\p{L}\p{M}\p{N}_])SEIGNEUR(?![\p{L}\p{M}\p{N}_])',
  unicode: true,
);
final _before = RegExp(r'(?:\p{Lu}{2,}[ \u00A0\u202F]+)+$', unicode: true);
final _after = RegExp(
  r'^(?:[ \u00A0\u202F]+\p{Lu}{2,}(?!\p{L}))+',
  unicode: true,
);
const _articles = {'LE', 'DU', 'AU'};

/// Do not mistake an entirely capitalized incipit or heading for a marker of
/// the divine name (e.g. PAROLE DU SEIGNEUR, LE SEIGNEUR APPELA). The
/// separate written form LE SEIGNEUR in Ex 3:15 and 34:6 is retained.
Iterable<Match> divineNameMatches(String text) sync* {
  if (!text.contains('SEIGNEUR')) return;
  for (final match in _name.allMatches(text)) {
    final preceding = _before.firstMatch(text.substring(0, match.start));
    final following = _after.firstMatch(text.substring(match.end));
    if (preceding != null &&
        preceding
            .group(0)!
            .trim()
            .split(RegExp(r'\s+'))
            .any((word) => !_articles.contains(word))) {
      continue;
    }
    if (following != null) continue;
    yield match;
  }
}

/// Full capital S, reduced EIGNEUR. Use the same synthesized small-cap
/// ratio as the app's headers so every bundled/system font works, without
/// introducing Unicode lookalikes or changing the copied text.
TextSpan divineNameSpan(String text, TextStyle style) {
  final matches = divineNameMatches(text).toList();
  if (matches.isEmpty) return TextSpan(text: text, style: style);
  final children = <TextSpan>[];
  var offset = 0;
  for (final match in matches) {
    children.add(TextSpan(text: text.substring(offset, match.start + 1)));
    children.add(
      TextSpan(
        text: text.substring(match.start + 1, match.end),
        style: style.copyWith(
          fontSize: (style.fontSize ?? 16) * smallCapsRatio,
        ),
      ),
    );
    offset = match.end;
  }
  if (offset < text.length) {
    children.add(TextSpan(text: text.substring(offset)));
  }
  return TextSpan(style: style, children: children);
}

/// Format only HTML text nodes, not tag names, attributes or source strings.
/// Build the context across inline tags so search highlights do not turn an
/// all-caps incipit into a false positive.
String divineNameHtml(String source) {
  if (!source.contains('SEIGNEUR')) return source;
  final fragment = html.parseFragment(source);
  final plain = StringBuffer();
  final nodes = <({dom.Text node, int start})>[];
  const blocks = {'p', 'div', 'br', 'li', 'blockquote', 'td', 'h1', 'h2', 'h3'};
  void visit(dom.Node node) {
    if (node is dom.Text) {
      nodes.add((node: node, start: plain.length));
      plain.write(node.data);
      return;
    }
    if (node is dom.Element && {'script', 'style'}.contains(node.localName)) {
      return;
    }
    final block = node is dom.Element && blocks.contains(node.localName);
    if (block) plain.write('\n');
    for (final child in node.nodes) {
      visit(child);
    }
    if (block) plain.write('\n');
  }

  visit(fragment);
  final matches = divineNameMatches(plain.toString()).toList();
  if (matches.isEmpty) return source;
  for (final entry in nodes) {
    final node = entry.node;
    final start = entry.start;
    final end = start + node.data.length;
    final relevant = matches.where((m) => m.start + 1 < end && m.end > start);
    if (relevant.isEmpty) continue;
    var offset = 0;
    for (final match in relevant) {
      final left = (match.start + 1 - start).clamp(0, node.data.length).toInt();
      final right = (match.end - start).clamp(0, node.data.length).toInt();
      if (left > offset) {
        node.parentNode!.insertBefore(
          dom.Text(node.data.substring(offset, left)),
          node,
        );
      }
      final span = dom.Element.tag('span')
        ..attributes['style'] = 'font-size: ${smallCapsRatio}em'
        ..text = node.data.substring(left, right);
      node.parentNode!.insertBefore(span, node);
      offset = right;
    }
    if (offset < node.data.length) {
      node.parentNode!.insertBefore(
        dom.Text(node.data.substring(offset)),
        node,
      );
    }
    node.remove();
  }
  return fragment.outerHtml;
}
