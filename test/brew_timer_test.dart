import 'package:brewcadence/brew.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:brewcadence/brew_timer.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixture.dart';

void main() {
  final sherry = recipes.firstWhere((r) => r.name.startsWith('Sherry'));

  test('steps retain valve position and calculate incremental water', () {
    final pour = BrewFrame(sherry, 16, 60);
    expect(pour.valve, Valve.closed);
    expect(pour.add, 90);
    expect(pour.target, 240);
    expect(pour.remaining, 30);
    final drain = BrewFrame(sherry, 16, 90);
    expect(drain.valve, Valve.open);
    expect(drain.add, 0);
    expect(drain.target, 240);
    expect(BrewFrame(sherry, 16, 300).remaining, 0);
    expect(BrewFrame(sherry, 16, 59).valve, Valve.open);
  });

  test('iced Sherrycipe counts ice once and keeps the valve sequence', () {
    final iced = recipes.singleWhere((r) => r.id == 'switch-iced-sherry');
    expect(BrewFrame(iced, 16, 0).add, 80);
    expect(BrewFrame(iced, 16, 15).add, 35);
    expect(BrewFrame(iced, 16, 45).target, 180);
    expect(BrewFrame(iced, 16, 74).valve, Valve.open);
    expect(BrewFrame(iced, 16, 75).valve, Valve.closed);
    expect(BrewFrame(iced, 16, 75).add, 60);
    expect(BrewFrame(iced, 16, 105).valve, Valve.open);
    expect(BrewFrame(iced, 16, 135).target, 240);
    expect(BrewFrame(iced, 20, 0).add, 100);
    expect(BrewFrame(iced, 20, 75).target, 300);
  });

  test('Full Ice Melt preserves both ice additions and immersion', () {
    final iced = recipes.singleWhere(
      (r) => r.id == 'switch-iced-doc-hazelnut-full-ice-melt',
    );
    expect(BrewFrame(iced, 15, 0).add, 150);
    expect(BrewFrame(iced, 15, 0).valve, Valve.closed);
    expect(BrewFrame(iced, 15, 105).add, 40);
    expect(BrewFrame(iced, 15, 105).target, 190);
    expect(BrewFrame(iced, 15, 135).add, 40);
    expect(BrewFrame(iced, 15, 135).target, 230);
    expect(BrewFrame(iced, 15, 179).valve, Valve.closed);
    expect(BrewFrame(iced, 15, 180).valve, Valve.open);
    expect(BrewFrame(iced, 15, 210).target, 230);
    expect(BrewFrame(iced, 12, 0).add, 120);
    expect(BrewFrame(iced, 12, 105).add, 32);
    expect(BrewFrame(iced, 12, 135).add, 32);
    expect(BrewFrame(iced, 12, 210).target, 184);
  });

  test('Super Aroma scales the two pours and preserves stir and release', () {
    final hot = recipes.singleWhere(
      (r) => r.id == 'hario-switch-doc-hazelnut-super-aroma',
    );
    expect(BrewFrame(hot, 15, 0).add, 180);
    expect(BrewFrame(hot, 15, 0).valve, Valve.closed);
    expect(BrewFrame(hot, 15, 25).add, 0);
    expect(BrewFrame(hot, 15, 50).valve, Valve.closed);
    expect(BrewFrame(hot, 15, 89).valve, Valve.closed);
    expect(BrewFrame(hot, 15, 90).valve, Valve.open);
    expect(BrewFrame(hot, 15, 120).add, 60);
    expect(BrewFrame(hot, 15, 120).target, 240);
    expect(BrewFrame(hot, 15, 120).valve, Valve.open);
    expect(BrewFrame(hot, 12, 0).add, 144);
    expect(BrewFrame(hot, 12, 120).add, 48);
    expect(BrewFrame(hot, 12, 150).target, 192);
  });

  test('every scaled recipe delivers exactly the displayed water total', () {
    for (final r in recipes) {
      for (final dose in [8, 13, r.dose, 20]) {
        var total = 0;
        for (final step in r.steps) {
          final frame = BrewFrame(r, dose, step.$1);
          expect(frame.valve != null, r.brewer == 'Hario Switch');
          expect(frame.add, greaterThanOrEqualTo(0));
          total += frame.add;
        }
        expect(total, r.water(dose));
      }
    }
  });

  testWidgets('advance, pause, mute, finish and restore sleep', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const channel = MethodChannel('brewcadence/timer');
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add('${call.method} ${call.arguments}');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    SharedPreferences.setMockInitialValues({});
    final storage = await SharedPreferences.getInstance();
    await tester.pumpWidget(MaterialApp(
      home: BrewTimer(recipe: sherry, grams: 16, storage: storage),
    ));
    await tester.pump(const Duration(seconds: 35));
    expect(calls, isEmpty);
    expect(find.text('00:00'), findsOneWidget);
    await tester.tap(find.text('Start timer'));
    await tester.pump();
    expect(calls.last, 'awake true');
    expect(find.text('Next at 0:30'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Add 100 g  ·  Target 150 g'), findsOneWidget);
    expect(calls.last, 'cue null');
    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(calls.last, 'awake false');
    await tester.pump(const Duration(seconds: 35));
    expect(find.text('Paused'), findsOneWidget);
    await tester.tap(find.byTooltip('Mute sound'));
    await tester.tap(find.byTooltip('Disable vibration'));
    await tester.tap(find.text('Resume'));
    await tester.pump();
    expect(calls.last, 'awake true');
    expect(storage.getBool('timerSound'), isFalse);
    expect(storage.getBool('timerHaptics'), isFalse);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Switch closed'), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
    expect(find.text('Done'), findsOneWidget);
    expect(calls.where((s) => s == 'cue null'), hasLength(1));
    expect(calls.last, 'awake false');
    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(find.text('Start timer'), findsOneWidget);
    await tester.tap(find.text('Start timer'));
    await tester.pump(const Duration(seconds: 4));
    await tester.tap(find.text('Reset'));
    await tester.pump(const Duration(seconds: 40));
    expect(find.text('00:00'), findsOneWidget);
    expect(find.text('Next at 0:30'), findsOneWidget);
    expect(calls.last, 'awake false');
  });
}
