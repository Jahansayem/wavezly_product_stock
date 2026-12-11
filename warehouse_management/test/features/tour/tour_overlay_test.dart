import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wavezly/features/tour/practice_mode.dart';
import 'package:wavezly/features/tour/tour_controller.dart';
import 'package:wavezly/features/tour/tour_layer.dart';
import 'package:wavezly/features/tour/tour_step.dart';
import 'package:wavezly/features/tour/tour_target.dart';
import 'package:wavezly/widgets/hk/hk_icons.dart';

TourDefinition _tour({bool practice = true}) => TourDefinition(
      id: 'test',
      icon: HkIcons.sell,
      title: 't',
      description: 'd',
      startLabel: 's',
      practice: practice,
      steps: const [
        TourStep(targetId: 'first', text: 'step one'),
        TourStep(targetId: 'second', text: 'step two', passThrough: false),
      ],
    );

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late TourController c;
  late int firstTaps, secondTaps, outsideTaps;
  late TextEditingController field;

  setUp(() {
    c = TourController();
    firstTaps = secondTaps = outsideTaps = 0;
    field = TextEditingController();
  });
  tearDown(() {
    c.reset();
    PracticeMode.active = false;
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => TourHost(controller: c, child: child!),
        home: Scaffold(
          body: Column(
            children: [
              TourTarget(
                id: 'first',
                controller: c,
                autoFill: () => field.text = 'চা পাতা',
                child: ElevatedButton(
                  onPressed: () => firstTaps++,
                  child: const Text('first'),
                ),
              ),
              const SizedBox(height: 100),
              TourTarget(
                id: 'second',
                controller: c,
                child: ElevatedButton(
                  onPressed: () => secondTaps++,
                  child: const Text('second'),
                ),
              ),
              const SizedBox(height: 100),
              ElevatedButton(
                onPressed: () => outsideTaps++,
                child: const Text('outside'),
              ),
              TextField(controller: field),
            ],
          ),
        ),
      ),
    );
  }

  testWidgets('taps outside the target are ignored', (tester) async {
    await pump(tester);
    c.start(_tour());
    await tester.pump();
    await tester.pump();
    expect(find.text('step one'), findsOneWidget);

    await tester.tap(find.text('outside'), warnIfMissed: false);
    await tester.pump();
    expect(outsideTaps, 0, reason: 'the dim layer swallows the tap');
    expect(c.stepIndex, 0, reason: 'the tour waits for the target');
  });

  testWidgets('tapping the target presses it, fills it and advances',
      (tester) async {
    await pump(tester);
    c.start(_tour());
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('first'));
    await tester.pump();
    await tester.pump();
    expect(firstTaps, 1, reason: 'the tap reaches the real widget');
    expect(field.text, 'চা পাতা', reason: 'the sample value is filled');
    expect(c.stepIndex, 1);
    expect(find.text('step two'), findsOneWidget);
  });

  testWidgets('a look-only step advances without pressing the widget',
      (tester) async {
    await pump(tester);
    c.start(_tour(practice: false));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('first'));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('second'), warnIfMissed: false);
    await tester.pump();
    expect(secondTaps, 0);
    expect(c.isActive, isFalse, reason: 'a read-only tour ends after its last step');
  });

  testWidgets('practice mode is on only while a practice tour runs',
      (tester) async {
    await pump(tester);
    expect(PracticeMode.isActive, isFalse);
    c.start(_tour());
    expect(PracticeMode.isActive, isTrue);
    await tester.pump();
    expect(find.text('অনুশীলন মোড — কিছু সেভ হবে না'), findsOneWidget);
    c.end();
    await tester.pump();
    expect(PracticeMode.isActive, isFalse);
    expect(find.text('অনুশীলন মোড — কিছু সেভ হবে না'), findsNothing);
  });

  testWidgets('back asks before leaving the tour', (tester) async {
    var asked = 0;
    await pump(tester);
    c
      ..confirmExit = () async {
        asked++;
        return true;
      }
      ..start(_tour());
    await tester.pump();
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(asked, 1);
    expect(c.isActive, isFalse);
  });
}
