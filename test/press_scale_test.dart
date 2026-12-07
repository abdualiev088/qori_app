import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qori_app/theme/tokens.dart';
import 'package:qori_app/widgets/auth_widgets.dart';
import 'package:qori_app/widgets/press_scale.dart';

void main() {
  setUp(() => HText.useGoogleFonts = false);

  double scaleOf(WidgetTester tester) =>
      tester.widget<AnimatedScale>(find.descendant(of: find.byType(PressScale), matching: find.byType(AnimatedScale))).scale;

  testWidgets('a quick tap still shows the press, then springs back', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Center(child: PressScale(onTap: () => taps++, child: const ColoredBox(color: Colors.green, child: SizedBox.square(dimension: 60)))),
    ));
    await tester.tap(find.byType(PressScale));
    await tester.pump();
    expect(taps, 1);
    expect(scaleOf(tester), 0.96); // held for the minimum press
    await tester.pump(const Duration(milliseconds: 120));
    expect(scaleOf(tester), 1);
  });

  testWidgets('a loading button keeps its label, shows the line spinner and ignores taps', (tester) async {
    var taps = 0;
    Widget button(bool loading) => MaterialApp(
          home: Center(child: PrimaryButton(label: 'Sign in', loading: loading, onPressed: () => taps++)),
        );
    await tester.pumpWidget(button(false));
    expect(find.byType(CupertinoActivityIndicator), findsNothing);
    await tester.tap(find.text('Sign in'));
    expect(taps, 1);

    await tester.pumpWidget(button(true));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    await tester.tap(find.text('Sign in'));
    expect(taps, 1);
  });

  testWidgets('with Reduce Motion nothing shrinks', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Center(child: PressScale(onTap: () {}, child: const ColoredBox(color: Colors.green, child: SizedBox.square(dimension: 60)))),
      ),
    ));
    final gesture = await tester.startGesture(tester.getCenter(find.byType(PressScale)));
    await tester.pump(const Duration(milliseconds: 150));
    expect(scaleOf(tester), 1);
    await gesture.up();
  });
}
