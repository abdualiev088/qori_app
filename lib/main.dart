import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_shell.dart';
import 'data/api_client.dart';
import 'data/audio_cache.dart';
import 'data/auth_api.dart';
import 'data/learned_store.dart';
import 'data/locale_store.dart';
import 'data/plan_store.dart';
import 'data/progress_sync.dart';
import 'player/audio_engine.dart';
import 'player/audio_handler.dart';
import 'player/player_controller.dart';
import 'screens/auth_screen.dart';
import 'screens/onboarding_screen.dart';
import 'widgets/glass.dart' show HTab;
import 'widgets/splash.dart';
import 'l10n/l10n.dart';
import 'theme/tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final handler = await AudioService.init(
    builder: HifdthAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.abdualiev088.qori.playback',
      androidNotificationChannelName: 'Hifdth playback',
      androidNotificationOngoing: true,
    ),
  );
  final prefs = await SharedPreferences.getInstance();
  final api = ApiClient(baseUrl: defaultApiUrl(), tokens: SecureTokenStore());
  // The free server sleeps when unused: start waking it before anything needs it.
  unawaited(api.wake());
  // Recitation audio: downloaded from the public bucket on first play, then kept on the device.
  final audio = AudioCache(baseUrl: defaultAudioUrl(), prefs: prefs);
  final player = PlayerController(JustAudioEngine(handler), prefs, source: RemoteSurahSource(audio));
  final learned = LearnedStore.load(prefs);
  final plans = PlanStore.load(prefs);
  final locale = LocaleStore.load(prefs);
  // The player's own texts (status line, lock screen) follow the language too.
  void strings() => player.setStrings(lookupAppLocalizations(locale.locale));
  strings();
  locale.addListener(strings);
  final sync = ProgressSync(client: api, store: learned, prefs: prefs)..attach();
  final auth = AuthApi(api, onSignedIn: sync.accountChanged, onSignedOut: sync.signedOut, prefs: prefs);
  // Draw first; the audio session, the first ayah and the sync start in the background.
  runApp(QoriApp(
      player: player,
      learned: learned,
      auth: auth,
      plans: plans,
      locale: locale,
      prefs: prefs,
      onboarding: Onboarding.needed(prefs, learned: learned, plans: plans)));
  // Who is signed in decides everything else: a session that isn't a real
  // account (a guest from an older version) is dropped, then progress syncs.
  unawaited(auth.loadMe().then((_) => auth.dropUnlessSignedIn()).then((_) => sync.sync()));
  unawaited(audio.refreshCatalog());
  AppLifecycleListener(onResume: () {
    unawaited(api.wake());
    sync.sync();
    audio.refreshCatalog();
  });
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.speech());
  await player.init();
}

class QoriApp extends StatelessWidget {
  const QoriApp({
    super.key,
    required this.player,
    required this.learned,
    required this.auth,
    required this.plans,
    required this.locale,
    this.prefs,
    this.onboarding = false,
    this.splash = true,
  });

  /// Where the onboarding flag is saved once onboarding ends.
  final SharedPreferences? prefs;

  /// Show onboarding first: decided once at launch, so a language change later
  /// never brings it back.
  final bool onboarding;

  /// The logo splash over the first second; off in tests.
  final bool splash;

  final PlayerController player;
  final LearnedStore learned;
  final AuthApi auth;
  final PlanStore plans;
  final LocaleStore locale;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: locale, builder: (context, _) => _app());

  Widget _shell([HTab tab = HTab.home]) =>
      AppShell(player: player, learned: learned, auth: auth, plans: plans, locale: locale, initialTab: tab);

  /// Onboarding's last step: remember it, swap in the app on the chosen tab,
  /// and for "Sign in" open the sign-in screen over Home.
  Widget _onboardingScreen() => Builder(
        builder: (context) => OnboardingScreen(onExit: (exit) {
          if (prefs != null) unawaited(Onboarding.done(prefs!));
          final nav = Navigator.of(context);
          nav.pushReplacement(PageRouteBuilder<void>(
            transitionDuration:
                MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 300),
            pageBuilder: (context, a, b) => _shell(exit == OnboardingExit.plan ? HTab.method : HTab.home),
            transitionsBuilder: (context, a, b, child) =>
                FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child),
          ));
          if (exit == OnboardingExit.signIn) {
            nav.push(MaterialPageRoute<void>(builder: (_) => AuthScreen(api: auth)));
          }
        }),
      );

  Widget _app() {
    return MaterialApp(
      title: 'Qori',
      debugShowCheckedModeBanner: false,
      locale: locale.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: HColors.accent),
        scaffoldBackgroundColor: HColors.bgTop,
        textTheme: ThemeData.light().textTheme.apply(fontFamily: HText.inter().fontFamily),
      ),
      builder: (context, child) => Splash(enabled: splash, child: child!),
      home: onboarding ? _onboardingScreen() : _shell(),
    );
  }
}
