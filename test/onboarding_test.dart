import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qori_app/data/learned_store.dart';
import 'package:qori_app/data/plan_store.dart';
import 'package:qori_app/screens/onboarding_screen.dart';
import 'package:qori_app/theme/tokens.dart';
import 'package:qori_app/widgets/splash.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => HText.useGoogleFonts = false);

  test('onboarding is for new installs only', () async {
    SharedPreferences.setMockInitialValues({});
    var prefs = await SharedPreferences.getInstance();
    expect(Onboarding.needed(prefs, learned: LearnedStore.load(prefs), plans: PlanStore.load(prefs)), isTrue);

    await Onboarding.done(prefs);
    expect(Onboarding.needed(prefs, learned: LearnedStore.load(prefs), plans: PlanStore.load(prefs)), isFalse);

    // Someone updating the app with progress already saved never sees it.
    SharedPreferences.setMockInitialValues({
      'hifdth.learned.v1': '{"68":[1,2]}',
    });
    prefs = await SharedPreferences.getInstance();
    expect(Onboarding.needed(prefs, learned: LearnedStore.load(prefs), plans: PlanStore.load(prefs)), isFalse);
  });

  testWidgets('three pages, then Set up my plan or Sign in', (tester) async {
    final exits = <OnboardingExit>[];
    await tester.pumpWidget(MaterialApp(home: OnboardingScreen(onExit: exits.add)));
    await tester.pump();

    expect(find.text('Meet Hifdth'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('33 repetitions'), findsOneWidget);
    expect(find.text('Morning 3'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Listen and repeat'), findsOneWidget);

    await tester.tap(find.text('Set up my plan'));
    await tester.tap(find.textContaining('Sign in', findRichText: true));
    expect(exits, [OnboardingExit.plan, OnboardingExit.signIn]);
  });

  testWidgets('Skip leaves from the first page', (tester) async {
    final exits = <OnboardingExit>[];
    await tester.pumpWidget(MaterialApp(home: OnboardingScreen(onExit: exits.add)));
    await tester.pump();
    await tester.tap(find.text('Skip'));
    expect(exits, [OnboardingExit.skip]);
  });

  testWidgets('the splash shows the logo, blinks, then gets out of the way', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Splash(child: Text('app'))));
    expect(find.byType(SplashLogo), findsOneWidget);
    expect(find.text('app'), findsOneWidget); // built underneath all along

    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.byType(SplashLogo), findsNothing);
  });

  testWidgets('with Reduce Motion the splash just holds, then is gone', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: MediaQuery(data: MediaQueryData(disableAnimations: true), child: Splash(child: Text('app'))),
    ));
    expect(find.byType(SplashLogo), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(SplashLogo), findsNothing);
  });
}
