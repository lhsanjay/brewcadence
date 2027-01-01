import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:brewcadence/home.dart';
import 'package:brewcadence/selection.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixture.dart';

void main() {
  testWidgets('recipe stars persist, sort first and can be removed', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    Future<void> tap(Finder target) async {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(BrewCadence(catalog, prefs));
    await tap(find.text('Recipe'));
    await tester.enterText(find.byType(TextField), 'Close Bloom');
    await tester.pumpAndSettle();
    await tap(find.text('Close Bloom'));
    await tap(find.byTooltip('Add recipe to favorites'));
    expect(prefs.getStringList('favoriteRecipes'), ['hario-switch-close-bloom']);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(BrewCadence(catalog, prefs));
    await tap(find.text('Recipe'));
    final first = find.byType(ListTile).first;
    expect(find.descendant(of: first, matching: find.text('Close Bloom')), findsOneWidget);
    await tap(find.text('Close Bloom'));
    await tap(find.byTooltip('Remove recipe from favorites'));
    expect(prefs.getStringList('favoriteRecipes'), isEmpty);
  });

  testWidgets('search a 20-brewer list and select the last result', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? picked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SelectionField<String>(
          label: 'Brewer',
          icon: Icons.coffee,
          current: 'Brewer 1',
          options: List.generate(20, (i) => 'Brewer ${i + 1}'),
          title: (name) => name,
          detail: (_) => '3 recipes',
          onChanged: (name) => picked = name,
        ),
      ),
    ));
    await tester.tap(find.text('Brewer'));
    await tester.pumpAndSettle();
    expect(find.text('Search 20 brewers'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'unknown');
    await tester.pumpAndSettle();
    expect(find.textContaining('No matches'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'BREWER 20');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Brewer 20'));
    await tester.pumpAndSettle();
    expect(picked, 'Brewer 20');
  });

  testWidgets('filter Switch recipes by creator and update the dose', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'appearance': 'dark'});
    await tester.pumpWidget(BrewCadence(catalog, await SharedPreferences.getInstance()));
    expect(find.text('Hario Switch'), findsOneWidget);
    await tester.tap(find.text('Recipe'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'sherry');
    await tester.pumpAndSettle();
    expect(find.textContaining('16 g   •   1:15'), findsNWidgets(2));
    expect(find.text('Sherry Hsu · Sherrycipe'), findsOneWidget);
    await tester.tap(find.textContaining('Japanese iced Sherrycipe'));
    await tester.pumpAndSettle();
    expect(find.text('16 g coffee'), findsOneWidget);
    expect(find.text('240 g'), findsOneWidget);
  });
}
