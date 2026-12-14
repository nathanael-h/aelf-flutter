import 'package:aelf_flutter/states/liturgyState.dart';
import 'package:aelf_flutter/widgets/location_selector_widget.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:aelf_flutter/utils/location_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_liturgy/offline_liturgy.dart';

void main() {
  const tree = [
    LocationNode(
      location: Location(
        id: 'france',
        language: 'french',
        geography: LocationGeography.country,
        frenchName: 'France',
        frenchLocative: 'en France',
        feasts: [],
      ),
      children: [
        LocationNode(
          location: Location(
            id: 'versailles',
            language: 'french',
            geography: LocationGeography.diocese,
            frenchName: 'diocèse de Versailles',
            frenchLocative: 'dans le diocèse de Versailles',
            feasts: [],
          ),
        ),
      ],
    ),
  ];

  test('capitalizes each location label in the breadcrumb', () {
    expect(LocationService.getLocationDisplayName('versailles', tree),
        'France > Diocèse de Versailles');
    expect(LocationService.getLocationDisplayName('france', tree), 'France');
    expect(LocationService.getLocationDisplayName('unknown', tree), isNull);
  });

  testWidgets('capitalizes the diocese in the location menu', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChangeNotifierProvider<LiturgyState>.value(
          value: _LocationState(tree),
          child: LocationSelectorWidget(onLocationSelected: (_) {}),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('France'), findsOneWidget);
    expect(find.text('Diocèse de Versailles'), findsOneWidget);
    expect(find.text('diocèse de Versailles'), findsNothing);
  });
}

class _LocationState extends Fake implements LiturgyState {
  _LocationState(this.tree);
  final List<LocationNode> tree;
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}

  @override
  Future<List<LocationNode>> get locationTree async => tree;
}
