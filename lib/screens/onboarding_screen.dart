import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/al_qalam.dart' show basmala;
import '../data/learned_store.dart';
import '../data/plan_store.dart';
import '../l10n/l10n.dart';
import '../theme/tokens.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/hifdth_card.dart';
import '../widgets/hifdth_mood.dart';
import '../widgets/press_scale.dart';

/// Whether this install has been through onboarding, kept in prefs as
/// `hifdth.onboarded.v1`. Someone who already has a plan or learned ayahs
/// counts as onboarded, so updating the app never shows it to them.
class Onboarding {
  static const key = 'hifdth.onboarded.v1';

  static bool needed(SharedPreferences prefs, {required LearnedStore learned, required PlanStore plans}) =>
      !(prefs.getBool(key) ?? false) && plans.plan == null && learned.ayahsLearned == 0;

  static Future<void> done(SharedPreferences prefs) => prefs.setBool(key, true);
}

/// How onboarding ended: straight to Home, to My Method to set up a plan, or to sign in.
enum OnboardingExit { skip, plan, signIn }

/// First-launch onboarding: three swipeable pages (meet Hifdth, the
/// 33-repetition method, listen and repeat), page dots, and one green button.
/// The last page's button is "Set up my plan", with a quiet "Sign in" link
/// under it; "Skip" sits top-right until then.
///
/// Layout: 24 px side margins, a 300 px illustration area, a 28 px title and
/// 16 px body (at most 340 px wide), dots, then the 52 px button. Each page's
/// illustration drifts 40 px and fades with the swipe, following the finger;
/// with Reduce Motion it stays put.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onExit});

  final void Function(OnboardingExit exit) onExit;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _count = 3;
  final _pages = PageController();
  int _page = 0;

  bool get _last => _page == _count - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_last) return widget.onExit(OnboardingExit.plan);
    HapticFeedback.selectionClick();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(_page + 1);
    } else {
      _pages.nextPage(duration: const Duration(milliseconds: 320), curve: const Cubic(0.32, 0.72, 0, 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final pages = [
      (title: l.onbMeetTitle, body: l.onbMeetBody, art: const _MeetArt()),
      (title: l.onbMethodTitle, body: l.onbMethodBody, art: const _MethodArt()),
      (title: l.onbListenTitle, body: l.onbListenBody, art: const _ListenArt()),
    ];
    final fast = reduce ? Duration.zero : const Duration(milliseconds: 200);

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE6F6ED), HColors.bgTop, HColors.bgBottom],
            stops: [0, 0.45, 1],
          ),
        ),
        child: SafeArea(
          child: Column(children: [
            // Skip, top-right; it fades out on the last page, where the button says what's next.
            SizedBox(
              height: 52,
              child: Align(
                alignment: Alignment.centerRight,
                child: AnimatedOpacity(
                  opacity: _last ? 0 : 1,
                  duration: fast,
                  child: IgnorePointer(
                    ignoring: _last,
                    child: PressScale(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => widget.onExit(OnboardingExit.skip),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                        child: Text(l.onbSkip,
                            style: HText.inter(size: 15, weight: FontWeight.w600, color: HColors.inkMuted)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: _count,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) => AnimatedBuilder(
                  animation: _pages,
                  builder: (context, _) {
                    // How far this page is from the centre: 0 in view, ±1 a page away.
                    final pos = _pages.hasClients && _pages.position.haveDimensions ? _pages.page ?? 0.0 : 0.0;
                    final d = reduce ? 0.0 : (i - pos).clamp(-1.0, 1.0);
                    return _Page(
                      title: pages[i].title,
                      body: pages[i].body,
                      art: Opacity(
                        opacity: 1 - d.abs() * 0.7,
                        child: Transform.translate(offset: Offset(d * 40, 0), child: pages[i].art),
                      ),
                    );
                  },
                ),
              ),
            ),
            Semantics(
              label: l.onbPageOf(_page + 1, _count),
              child: _Dots(count: _count, current: _page),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: PrimaryButton(label: _last ? l.setUpMyPlan : l.onbNext, onPressed: _next),
            ),
            // The sign-in link takes its room on every page, so the button never shifts.
            SizedBox(
              height: 52,
              child: AnimatedOpacity(
                opacity: _last ? 1 : 0,
                duration: fast,
                child: IgnorePointer(
                  ignoring: !_last,
                  child: Center(
                    child: PressScale(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => widget.onExit(OnboardingExit.signIn),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '${l.onbHaveAccount} '),
                            TextSpan(
                              text: l.signIn,
                              style: HText.inter(size: 15, weight: FontWeight.w600, color: HColors.accentDeep),
                            ),
                          ]),
                          style: HText.inter(size: 15, color: HColors.ink2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }
}

/// One page: the illustration in the space left over (scaled down when it
/// doesn't fit), then the title and body, centred.
class _Page extends StatelessWidget {
  const _Page({required this.title, required this.body, required this.art});
  final String title;
  final String body;
  final Widget art;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(children: [
          // Small screens (iPhone SE) shrink the illustration rather than the text.
          Expanded(
            child: Center(
              child: ExcludeSemantics(child: FittedBox(fit: BoxFit.scaleDown, child: art)),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(children: [
              Text(title,
                  textAlign: TextAlign.center,
                  style: HText.inter(size: 28, weight: FontWeight.w700, letterSpacing: -0.4, height: 1.15)),
              const SizedBox(height: 10),
              Text(body, textAlign: TextAlign.center, style: HText.inter(size: 16, height: 1.45, color: HColors.ink2)),
            ]),
          ),
          const SizedBox(height: 28),
        ]),
      );
}

/// Page dots: the current one stretches into a 20 px green pill, the others are
/// 6 px gray dots; the change slides over 200 ms.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.current});
  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final d = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200);
    return ExcludeSemantics(
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: d,
            curve: Curves.easeOut,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == current ? 20 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == current ? HColors.accent : const Color(0xFFCCD4DC),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ]),
    );
  }
}

/// Page 1: Hifdth, big and idling, on a soft mint halo, with his three moods
/// in small chips underneath (on plan, a little behind, far behind).
class _MeetArt extends StatelessWidget {
  const _MeetArt();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget chip(HifdthMood m, String text) => Container(
          padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
          decoration: BoxDecoration(
            color: HColors.surface,
            borderRadius: BorderRadius.circular(999),
            boxShadow: const [BoxShadow(color: Color(0x0F14281E), offset: Offset(0, 4), blurRadius: 12)],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            HifdthAvatar(mood: m, size: 22),
            const SizedBox(width: 6),
            Text(text, style: HText.inter(size: 12, weight: FontWeight.w600, color: HColors.ink2)),
          ]),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 200,
        height: 200,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [Color(0xFFD3F3E2), Color(0x00D3F3E2)]),
        ),
        alignment: Alignment.center,
        child: const HifdthAvatar(mood: HifdthMood.happy, size: 132),
      ),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
        chip(HifdthMood.happy, l.onbMoodOnPlan),
        chip(HifdthMood.worried, l.onbMoodBehind),
        chip(HifdthMood.sad, l.onbMoodFarBehind),
      ]),
    ]);
  }
}

/// Page 2: the method as a short route: the evening lesson, then three mornings
/// of 33 recitations each, in the plan's evening and morning colors.
class _MethodArt extends StatelessWidget {
  const _MethodArt();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget row(
            {required List<Color> colors,
            required Color soft,
            required Color ink,
            required IconData icon,
            required String title,
            required String trail}) =>
        Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: HColors.surface,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [BoxShadow(color: Color(0x0F14281E), offset: Offset(0, 6), blurRadius: 18)],
          ),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
              ),
              child: Icon(icon, size: 18, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: HText.inter(size: 15, weight: FontWeight.w600))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(999)),
              child: Text(trail, style: HText.inter(size: 13, weight: FontWeight.w700, color: ink, tabular: true)),
            ),
          ]),
        );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 300),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        row(
          colors: HColors.evening,
          soft: HColors.eveningSoft,
          ink: HColors.eveningInk,
          icon: Icons.nightlight_round,
          title: l.onbEvening,
          trail: l.onbLearn,
        ),
        for (var n = 1; n <= 3; n++) ...[
          const SizedBox(height: 10),
          row(
            colors: HColors.morning,
            soft: HColors.morningSoft,
            ink: HColors.morningInk,
            icon: Icons.wb_sunny_rounded,
            title: l.onbMorningN(n),
            trail: '33×',
          ),
        ],
      ]),
    );
  }
}

/// Page 3: a small player card: the Basmala in Amiri, a progress bar, the
/// repeat counts with 7× chosen, and the play button.
class _ListenArt extends StatelessWidget {
  const _ListenArt();

  @override
  Widget build(BuildContext context) {
    Widget chip(String t, bool on) => Container(
          width: 40,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? HColors.playerMint : Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(t,
              style: HText.inter(
                  size: 13, weight: FontWeight.w700, color: on ? HColors.playerInk : Colors.white, tabular: true)),
        );
    return Container(
      width: 300,
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HRadii.panel),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF14593A), HColors.playerInk],
        ),
        boxShadow: const [BoxShadow(color: Color(0x3314281E), offset: Offset(0, 18), blurRadius: 40)],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(basmala,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: HText.arabic(size: 24, color: Colors.white, height: 1.9)),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: SizedBox(
            height: 4,
            child: Row(children: [
              Expanded(flex: 2, child: ColoredBox(color: HColors.playerMint, child: SizedBox.expand())),
              Expanded(flex: 3, child: ColoredBox(color: Colors.white.withValues(alpha: 0.18), child: const SizedBox.expand())),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Row(children: [
          chip('1', false),
          const SizedBox(width: 6),
          chip('3', false),
          const SizedBox(width: 6),
          chip('7', true),
          const SizedBox(width: 6),
          chip('∞', false),
          const Spacer(),
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(color: HColors.playerMint, shape: BoxShape.circle),
            child: const Icon(Icons.play_arrow_rounded, size: 30, color: HColors.playerInk),
          ),
        ]),
      ]),
    );
  }
}
