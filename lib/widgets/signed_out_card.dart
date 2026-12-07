import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'auth_widgets.dart';
import 'hifdth_card.dart';
import 'hifdth_mood.dart';
import 'speech_bubble.dart';
import '../l10n/l10n.dart';
import 'press_scale.dart';

/// Home's Quran progress card for someone who isn't signed in: a faded,
/// locked grid, the guide asking them to sign in, and the two buttons.
/// Progress belongs to an account, so nothing here can be changed.
class SignedOutCard extends StatelessWidget {
  const SignedOutCard({
    super.key,
    required this.onSignIn,
    required this.onRegister,
    this.hintKey,
    this.speaking = false,
  });

  final VoidCallback onSignIn;
  final VoidCallback onRegister;

  /// Key for the hint line at the bottom, so Home can line Hifdth up with it.
  final Key? hintKey;

  /// Whether the guide's prompt shows: Home turns it on when the card scrolls
  /// into view, and it types itself in like Hifdth's question.
  final bool speaking;

  /// The guide: a man holding the Quran, cut out of its background.
  static const guideAsset = 'assets/images/hifz_guide.png';

  @override
  Widget build(BuildContext context) {
    final bubbleText = context.l10n.signInBubble;
    return Container(
      decoration: BoxDecoration(color: HColors.surface, borderRadius: BorderRadius.circular(HRadii.list)),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text(context.l10n.quranProgressCaps,
              style: HText.inter(size: 12, weight: FontWeight.w600, color: HColors.ink2, letterSpacing: 0.8)),
          const Spacer(),
          Text.rich(TextSpan(children: [
            TextSpan(text: '0', style: HText.inter(size: 16, weight: FontWeight.w700, tabular: true)),
            TextSpan(text: '/114', style: HText.inter(size: 16, color: HColors.inkMuted)),
          ])),
        ]),
        const SizedBox(height: 14),
        // Tapping anywhere in the art asks to sign in, like the buttons.
        Semantics(
          button: true,
          label: bubbleText,
          excludeSemantics: true,
          child: PressScale(
            scale: 0.98,
            behavior: HitTestBehavior.opaque,
            onTap: onSignIn,
            child: SizedBox(
              height: 300,
              child: LayoutBuilder(
                builder: (context, box) => Stack(clipBehavior: Clip.none, children: [
                  const Positioned.fill(child: _FadedGrid()),
                  // Bigger, standing right on the Register button, a little left of its centre.
                  Positioned(
                    right: box.maxWidth * -0.03,
                    bottom: -14, // the gap down to the buttons
                    width: box.maxWidth * 0.66,
                    height: 330,
                    child: const _Guide(),
                  ),
                  Positioned(
                    left: 0,
                    top: 70,
                    child: SpeechBubbleSlot(
                      title: bubbleText,
                      visible: speaking,
                      onTap: onSignIn,
                      hint: context.l10n.opensSignIn,
                      maxWidth: 180,
                      tailGap: 0,
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: PrimaryButton(label: context.l10n.signIn, onPressed: onSignIn, compact: true)),
          const SizedBox(width: 12),
          Expanded(
            child: PressableButton(
              onPressed: onRegister,
              height: PressableButton.compactHeight,
              background: Colors.white,
              border: const Color(0xFFDCE2E8),
              child: Text(context.l10n.register, style: HText.button(compact: true)),
            ),
          ),
        ]),
        const SizedBox(height: 18),
        Text(context.l10n.signedOutHint,
            key: hintKey, style: HText.inter(size: 13, color: HColors.ink2)),
      ]),
    );
  }
}

/// The first rows of the surah grid, fading away toward the bottom right.
class _FadedGrid extends StatelessWidget {
  const _FadedGrid();

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          // Faint from the start and gone well before the guide, so the numbers don't compete with it.
          colors: [Color(0x8CFFFFFF), Color(0x33FFFFFF), Color(0x00FFFFFF)],
          stops: [0, .4, .7],
        ).createShader(rect),
        child: GridView.count(
          crossAxisCount: 10,
          mainAxisSpacing: 7,
          crossAxisSpacing: 7,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            for (var n = 1; n <= 70; n++)
              DecoratedBox(
                decoration: BoxDecoration(color: const Color(0xFFEFF2F6), borderRadius: BorderRadius.circular(8)),
                child: Center(
                  child: Text('$n', style: HText.inter(size: 12, weight: FontWeight.w500, color: HColors.inkMuted)),
                ),
              ),
          ],
        ),
      );
}

/// The guide's picture (Hifdth stands in if it ever fails to load).
class _Guide extends StatelessWidget {
  const _Guide();

  @override
  Widget build(BuildContext context) => Image.asset(
        SignedOutCard.guideAsset,
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        errorBuilder: (context, error, stack) =>
            const Align(alignment: Alignment(0.2, 0.1), child: HifdthAvatar(mood: HifdthMood.happy, size: 130)),
      );
}
