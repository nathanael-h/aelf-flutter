import 'package:aelf_flutter/app_screens/about_screen.dart';
import 'package:aelf_flutter/data/changelog_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The about popup's « Nouvelle version » card shows the newest changelog
/// entry; the history lists only the older ones, so it is not shown twice.
void main() {
  testWidgets('latest changelog entry is the "Nouvelle version" card',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showAboutPopup(context, '2.0.0'),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final latest = changelogEntries.first;
    expect(find.text(latest.description), findsOneWidget);

    await tester.ensureVisible(find.text('Historique des changements'));
    await tester.tap(find.text('Historique des changements'));
    await tester.pumpAndSettle();

    String tileTitle(entry) => 'Version ${entry.version} - ${entry.date}';
    expect(find.text(tileTitle(latest)), findsNothing);
    expect(find.text(tileTitle(changelogEntries[1])), findsOneWidget);
  });
}
