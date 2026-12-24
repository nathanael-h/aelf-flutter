String capitalizeFirstLowerElse(String? s) {
  if (s == null) {
    return "";
  } else if (s.isEmpty) {
    return "";
  } else {
    return s[0].toUpperCase() + s.substring(1).toLowerCase();
  }
}

String capitalizeFirst(String? s) {
  if (s == null) {
    return "";
  } else if (s.isEmpty) {
    return "";
  } else {
    return s[0].toUpperCase() + s.substring(1);
  }
}

/// Labels for the two year cycles: weekday adjectives are lower-case, while
/// Sunday cycle letters remain capitals. Leave unrecognised values untouched.
String liturgicalYearLabel(String year) {
  switch (year.toLowerCase()) {
    case 'paire':
    case 'impaire':
      return year.toLowerCase();
    case 'a':
    case 'b':
    case 'c':
      return year.toUpperCase();
    default:
      return year;
  }
}

/// The historical API supplies some calendar headings in title case.
/// Normalize only known generic liturgical phrases; keep proper names,
/// feast names, numerals and source text intact.
String liturgicalHeadingLabel(String? title) {
  var label = capitalizeFirst(title);
  label = label.replaceFirstMapped(
    RegExp(
        r'^([0-9]+(?:er|re|e|ème|eme)|(?:Premier|Première|Deuxième|Troisième|Quatrième|Cinquième|Sixième)) (Dimanche|Semaine)\b'),
    (match) => '${match.group(1)} ${match.group(2)!.toLowerCase()}',
  );
  for (final (source, target) in const [
    ('du Temps Ordinaire', 'du temps ordinaire'),
    ('du Temps ordinaire', 'du temps ordinaire'),
    ('du Temps Pascal', 'du temps pascal'),
    ('du Temps pascal', 'du temps pascal'),
    ('du Temps de Noël', 'du temps de Noël'),
    ('du Temps de l’Avent', 'du temps de l’Avent'),
    ('Temps Ordinaire', 'Temps ordinaire'),
    ('Temps Pascal', 'Temps pascal'),
    ('Semaine Sainte', 'Semaine sainte'),
  ]) {
    label = label.replaceAll(source, target);
  }
  return label.replaceFirstMapped(
      RegExp(r'^(Lundi|Mardi|Mercredi|Jeudi|Vendredi|Samedi) Saint$'),
      (match) => '${match.group(1)} saint');
}

/// Presentation-only capitalization of Bible catalogue titles. The stored
/// titles, book identifiers, verse texts and database search index aren't edited.
String bibleBookTitleLabel(String title) => title
    .replaceFirstMapped(
      RegExp(r'^(Premier|Deuxième) Livre '),
      (match) => '${match.group(1)} livre ',
    )
    .replaceAll(' selon Saint ', ' selon saint ')
    .replaceAll(' de Saint ', ' de saint ')
    .replaceAll('Cantique des Cantiques', 'Cantique des cantiques')
    .replaceAllMapped(
      RegExp(r'(saint (?:Paul|Jacques|Pierre)) Apôtre\b'),
      (match) => '${match.group(1)} apôtre',
    );

String correctAelfHTML(String content) {
  // transform text elements for better displaying and change their color
  return content
      // Move verse and repons characters in the paragraph
      .replaceAll('V/ <p>', '<p>V/ ')
      .replaceAll('R/ <p>', '<p>R/ ')
      // Verse in red, and special character
      .replaceAll('V/', '<span class="red-text">℣</span>')
      // Remove bold for R/
      .replaceAll(
          RegExp(
              r'<strong><span class="verse_number">\W?R/</span>\W?</strong>|<span class="verse_number">R/</span>'),
          '<span class="red-text"> ℟</span>')

      // For repons, replace the class verse_number  OR 'R/' by red-text
      // and use the special character
      .replaceAll(RegExp('<span class="verse_number">R/</span>|R/'),
          '<span class="red-text">℟</span>')
      // Sometimes, the API misses the first <p>
      .replaceFirst(RegExp('^`?<span|^"?<span'), '<p><span')
      // * and + in red
      .replaceAll('*', '<span class="red-text">*</span>')
      .replaceAll('+', '<span class="red-text">+</span>')
      // Replace verse number in the form 'chapter_number.verse_number' by
      // 'chapter_number, <new line> verse_number'
      .replaceAllMapped(RegExp(r'(\d{1,3})(\.)(\d{1,3})'), (Match m) {
    return "${m[1]},<br> ${m[3]}";
  });
}

String removeAllHtmlTags(String htmlText) {
  RegExp exp = RegExp(r"<[^>]*>", multiLine: true, caseSensitive: true);
  return htmlText.replaceAll(exp, '');
}

String addAntienneBefore(String? content) {
  if (content != "" && content != null) {
    return '<span class="red-text">Antienne : </span>${removeAllHtmlTags(content)}';
  }
  return "";
}
