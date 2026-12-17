// Entry point for interactive exploration with Marionette (see docs/testing.md).
//
//   flutter run -d linux -t tool/main_marionette.dart
//
// Kept out of lib/ so that `marionette_flutter` can stay a dev dependency and
// never reaches a release build; lib/main.dart is the production entry point.
import 'package:aelf_flutter/main.dart';
import 'package:marionette_flutter/marionette_flutter.dart';

void main() {
  MarionetteBinding.ensureInitialized();
  runAelfApp();
}
