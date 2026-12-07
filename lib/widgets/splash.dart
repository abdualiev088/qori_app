import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// The launch splash, laid over the app for its first second. The native launch
/// screen is the plain app background ([HColors.bgTop]); on that same color the
/// HIFZ logo (132 px, 30 px corners from the artwork) settles in, Hifdth blinks
/// once, and the whole layer fades away to show the app that has been building
/// underneath all along. About 1.1 s:
///
/// - 0–350 ms: scale 0.94 → 1 with a strong ease-out, fading in over 280 ms;
/// - 500–620 ms: the eyes close to a sliver and open again;
/// - 850–1100 ms: the layer fades out, ease-in (an exit is quicker and quieter).
///
/// Taps go straight through to the app once the fade starts. With Reduce Motion
/// the logo stands still for 500 ms and then the layer is simply gone.
class Splash extends StatefulWidget {
  const Splash({super.key, required this.child, this.enabled = true});

  final Widget child;

  /// Off in tests, so screens are tested without the overlay.
  final bool enabled;

  static const size = 132.0;

  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  static const _total = Duration(milliseconds: 1100);

  late final _c = AnimationController(vsync: this, duration: _total);
  late bool _showing = widget.enabled;
  bool _started = false;

  // The intervals below are fractions of the 1100 ms run.
  late final _scale = Tween(begin: 0.94, end: 1.0)
      .animate(CurvedAnimation(parent: _c, curve: const Interval(0, 0.32, curve: Cubic(0.32, 0.72, 0, 1))));
  late final _fadeIn = CurvedAnimation(parent: _c, curve: const Interval(0, 0.25, curve: Curves.easeOut));
  late final _blink = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.12).chain(CurveTween(curve: Curves.easeIn)), weight: 1),
    TweenSequenceItem(tween: Tween(begin: 0.12, end: 1.0).chain(CurveTween(curve: Curves.easeOut)), weight: 1),
  ]).animate(CurvedAnimation(parent: _c, curve: const Interval(0.45, 0.56)));
  late final _fadeOut = CurvedAnimation(parent: _c, curve: const Interval(0.77, 1, curve: Curves.easeIn));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_showing || _started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      Future.delayed(const Duration(milliseconds: 500), _done);
    } else {
      _c.forward().whenComplete(_done);
    }
  }

  void _done() {
    if (mounted) setState(() => _showing = false);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_showing) return widget.child;
    return Stack(children: [
      widget.child,
      Positioned.fill(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, logo) => IgnorePointer(
            ignoring: _c.value > 0.77,
            child: Opacity(
              opacity: 1 - _fadeOut.value,
              child: ColoredBox(
                color: HColors.bgTop,
                child: Center(
                  child: Opacity(
                    opacity: MediaQuery.disableAnimationsOf(context) ? 1 : _fadeIn.value,
                    child: Transform.scale(
                      scale: MediaQuery.disableAnimationsOf(context) ? 1 : _scale.value,
                      child: logo,
                    ),
                  ),
                ),
              ),
            ),
          ),
          child: Semantics(
            label: 'HIFZ',
            image: true,
            child: SplashLogo(size: Splash.size, blink: _blink),
          ),
        ),
      ),
    ]);
  }
}

/// The HIFZ logo with Hifdth's eyes drawn live, so they can blink. The artwork
/// (`assets/brand/splash_mark.png`) is the app logo without its eyes; the eyes
/// sit where the SVG puts them (55 × 103 on a 1024 canvas, at x 402 and 567,
/// y 326), as white rounded bars. [blink] scales them vertically: 1 open, 0.12 shut.
class SplashLogo extends StatelessWidget {
  const SplashLogo({super.key, required this.size, this.blink});

  final double size;
  final Animation<double>? blink;

  @override
  Widget build(BuildContext context) {
    final k = size / 1024;
    Widget eye(double x) => Positioned(
          left: x * k,
          top: 326 * k,
          width: 55 * k,
          height: 103 * k,
          child: blink == null
              ? const _Eye()
              : AnimatedBuilder(
                  animation: blink!,
                  builder: (context, eye) => Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.diagonal3Values(1, blink!.value, 1),
                    child: eye,
                  ),
                  child: const _Eye(),
                ),
        );
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        // A soft emerald shadow so the logo lifts off the pale background.
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(242 * k),
          boxShadow: const [
            BoxShadow(color: Color(0x1A005B3E), offset: Offset(0, 2), blurRadius: 4),
            BoxShadow(color: Color(0x29005B3E), offset: Offset(0, 16), blurRadius: 36),
          ],
        ),
        child: Stack(children: [
          // Clipped to the artwork's own corners so no square edge ever shows.
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(242 * k),
              child: Image.asset('assets/brand/splash_mark.png', filterQuality: FilterQuality.medium),
            ),
          ),
          eye(402),
          eye(567),
        ]),
      ),
    );
  }
}

class _Eye extends StatelessWidget {
  const _Eye();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.all(Radius.circular(999))),
      );
}
