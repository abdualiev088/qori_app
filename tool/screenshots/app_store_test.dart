// App Store screenshots, drawn by the app itself at 1206×2622
// (iPhone with Dynamic Island, medium display: the size App Store Connect requires).
//
// Run (fonts and steps: tool/screenshots/README.md):
//   flutter test tool/screenshots/app_store_test.dart --dart-define=SHOT_FONTS=<folder> --dart-define=SHOT_OUT=<folder>
//
// Kept out of test/ so the normal `flutter test` doesn't redraw them.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qori_app/data/auth_api.dart';
import 'package:qori_app/data/learned_store.dart';
import 'package:qori_app/data/locale_store.dart';
import 'package:qori_app/data/plan.dart';
import 'package:qori_app/data/plan_store.dart';
import 'package:qori_app/data/surahs.dart';
import 'package:qori_app/l10n/l10n.dart';
import 'package:qori_app/main.dart';
import 'package:qori_app/player/player_controller.dart';
import 'package:qori_app/theme/tokens.dart';
import 'package:qori_app/widgets/quran_progress_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/fake_audio_engine.dart';
import '../../test/fake_auth_api.dart';

const _fonts = String.fromEnvironment('SHOT_FONTS');
const _out = String.fromEnvironment('SHOT_OUT', defaultValue: 'build/screenshots');

/// 402×874 pt at 3×; status bar 62 pt, home indicator 34 pt.
const _size = Size(1206, 2622);
const _ratio = 3.0;

final _shot = GlobalKey();

/// Fonts the way the app gets them: google_fonts looks in its folder on the
/// device first, and here that folder holds the files it would have downloaded.
Future<void> _loadFonts() async {
  GoogleFonts.config.allowRuntimeFetching = false;
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (call) async => _fonts,
  );
  final sdk = Platform.environment['FLUTTER_ROOT']!;
  final icons = FontLoader('MaterialIcons')
    ..addFont(File('$sdk/bin/cache/artifacts/material_fonts/materialicons-regular.otf')
        .readAsBytes()
        .then((b) => ByteData.view(b.buffer)));
  await icons.load();
}

/// Ten days into the plan, every past day done, this morning recited.
Future<({SharedPreferences prefs, PlanStore plans, LearnedStore learned})> _seed(String lang) async {
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({
    'hifdth.onboarded.v1': true,
    LocaleStore.key: lang,
  });
  final prefs = await SharedPreferences.getInstance();
  final today = dateOnly(DateTime.now());
  final start = today.subtract(const Duration(days: 12));
  final plans = PlanStore.load(prefs);
  await plans.save(
    Plan(
      order: ReadingOrder.fromEnd,
      start: const Pos(114, 1),
      end: const Pos(78, 40),
      linesPerDay: 5,
      restWeekday: DateTime.friday,
      startDate: start,
    ),
    today: start,
  );
  await plans.markHowSeen();
  for (var d = start; d.isBefore(today); d = d.add(const Duration(days: 1))) {
    for (final t in plans.tasksOn(d, today)) {
      if (!plans.isDone(d, t.id)) await plans.toggle(d, t.id);
    }
  }
  for (final t in plans.tasksOn(today, today)) {
    if (t.id != 'new' && !plans.isDone(today, t.id)) await plans.toggle(today, t.id);
  }

  final learned = LearnedStore.load(prefs);
  Future<void> all(int s) => learned.commit(s, {for (var a = 1; a <= surahAyahCounts[s - 1]; a++) a});
  await all(1);
  for (var s = 100; s <= 114; s++) {
    await all(s);
  }
  await all(67);
  await all(36);
  await learned.commit(99, {1, 2, 3, 4, 5});
  await learned.commit(18, {for (var a = 1; a <= 10; a++) a});
  return (prefs: prefs, plans: plans, learned: learned);
}

Future<void> _settle(WidgetTester tester, [int frames = 8]) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _save(WidgetTester tester, String name) async {
  await _settle(tester);
  await tester.runAsync(() async {
    final boundary = _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: _ratio);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_out/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(png!.buffer.asUint8List());
  });
}

/// The iPhone status bar: 9:41, signal, Wi-Fi, a full battery.
class _StatusBar extends StatelessWidget {
  const _StatusBar();

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 54,
        child: Padding(
          padding: const EdgeInsets.only(left: 52, right: 34, top: 21),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('9:41',
                  style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.black, height: 1.3)),
              const Spacer(),
              const Padding(
                padding: EdgeInsets.only(top: 5),
                child: CustomPaint(size: Size(78, 13), painter: _StatusIcons()),
              ),
            ],
          ),
        ),
      );
}

class _StatusIcons extends CustomPainter {
  const _StatusIcons();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.black;
    // Signal: four bars.
    for (var i = 0; i < 4; i++) {
      final h = 4.0 + i * 2.6;
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(i * 4.6, 12 - h, 3.2, h), const Radius.circular(1)), p);
    }
    // Wi-Fi: three arcs and a dot.
    final c = const Offset(32, 12.2);
    final arc = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeCap = StrokeCap.round;
    for (final r in [4.4, 7.8]) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), -2.36, 1.57, false, arc);
    }
    canvas.drawArc(Rect.fromCircle(center: c, radius: 11.2), -2.36, 1.57, false, arc);
    canvas.drawCircle(c.translate(0, -1), 1.6, p);
    // Battery.
    const b = Rect.fromLTWH(46, 0.5, 25, 12);
    canvas.drawRRect(
        RRect.fromRectAndRadius(b, const Radius.circular(3.6)),
        Paint()
          ..color = Colors.black38
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    canvas.drawRRect(RRect.fromRectAndRadius(b.deflate(2), const Radius.circular(2)), p);
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(72.2, 4.5, 1.6, 4), const Radius.circular(1)),
        Paint()..color = Colors.black38);
  }

  @override
  bool shouldRepaint(_StatusIcons old) => false;
}

Future<FakeAudioEngine> _pumpApp(WidgetTester tester, String lang, {bool fade = false}) async {
  tester.view
    ..physicalSize = _size
    ..devicePixelRatio = _ratio
    ..padding = const FakeViewPadding(top: 62 * _ratio, bottom: 34 * _ratio)
    ..viewPadding = const FakeViewPadding(top: 62 * _ratio, bottom: 34 * _ratio);
  addTearDown(tester.view.reset);
  final seed = await _seed(lang);
  final engine = FakeAudioEngine();
  final player = PlayerController(engine, seed.prefs);
  // As main() does: the player's status line follows the language.
  player.setStrings(lookupAppLocalizations(Locale(lang)));
  await player.init();
  final auth = FakeAuthApi()
    ..user = const QoriUser(id: '1', email: 'amina@example.com', displayName: 'Amina', hasPassword: true);
  await tester.pumpWidget(RepaintBoundary(
    key: _shot,
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: [
        QoriApp(
          player: player,
          learned: seed.learned,
          auth: auth,
          plans: seed.plans,
          locale: LocaleStore.load(seed.prefs),
          prefs: seed.prefs,
          splash: false,
        ),
        if (fade)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 70,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [HColors.bgTop, HColors.bgTop, HColors.bgTop.withValues(alpha: 0)],
                    stops: const [0, 0.7, 1],
                  ),
                ),
              ),
            ),
          ),
        const Positioned(top: 0, left: 0, right: 0, child: IgnorePointer(child: _StatusBar())),
      ]),
    ),
  ));
  await _settle(tester, 12);
  return engine;
}

/// Waits for real I/O (the bundled Quran text) until [f] shows, up to 5 s.
Future<void> _waitFor(WidgetTester tester, Finder f) async {
  for (var i = 0; i < 50 && f.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
  }
  await _settle(tester);
}

Future<void> _openQalam(WidgetTester tester, AppLocalizations l) async {
  await tester.tap(find.text(l.tabPlayer));
  await _settle(tester);
  await tester.enterText(find.byType(TextField), 'qalam');
  await tester.pump();
  await tester.tap(find.text('Al-Qalam'));
  await _settle(tester);
}

void main() {
  setUpAll(_loadFonts);

  for (final lang in ['en', 'ru']) {
    final l = lookupAppLocalizations(Locale(lang));

    testWidgets('home ($lang)', (tester) async {
      await _pumpApp(tester, lang);
      await _save(tester, '$lang/1_home');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('player ($lang)', (tester) async {
      await _pumpApp(tester, lang);
      await _openQalam(tester, l);
      final row = find.bySemanticsLabel(RegExp('^${RegExp.escape(l.ayahN(2))}\\.'));
      await _waitFor(tester, row);
      await tester.tap(row);
      await _save(tester, '$lang/2_player');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('surahs ($lang)', (tester) async {
      await _pumpApp(tester, lang);
      await tester.tap(find.text(l.tabPlayer));
      await _settle(tester);
      await _save(tester, '$lang/3_surahs');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('progress ($lang)', (tester) async {
      await _pumpApp(tester, lang, fade: true);
      Scrollable.ensureVisible(tester.element(find.byType(QuranProgressCard)), alignment: 0.3);
      // Hifdth's question hides after 8 s.
      await _settle(tester, 70);
      await _save(tester, '$lang/4_progress');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('method ($lang)', (tester) async {
      await _pumpApp(tester, lang);
      await tester.tap(find.text(l.tabMethod));
      await _settle(tester);
      await _save(tester, '$lang/5_method');
      await tester.pumpWidget(const SizedBox());
    });
  }
}
