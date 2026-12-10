import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Shared setup for the Hk widget tests.
void hkSetUp() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
}

/// Pumps [child] in a 400-wide screen inside a Scaffold body.
Future<void> pumpHk(WidgetTester tester, Widget child,
    {PreferredSizeWidget? appBar, Widget? bottom}) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(appBar: appBar, body: child, bottomNavigationBar: bottom),
  ));
  await tester.pump();
}
