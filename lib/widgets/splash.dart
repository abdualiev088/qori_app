import 'dart:math' as math;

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
/// Behind the logo an emerald aurora blooms up from the bottom: soft mint,
/// emerald and teal glows with a pale gold glint, and a mint halo right behind
/// the logo, rising 25% of the screen into place while they fade in (0–660 ms)
/// and drifting slowly until the layer leaves.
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
  late final _bloom = CurvedAnimation(parent: _c, curve: const Interval(0, 0.6, curve: Cubic(0.32, 0.72, 0, 1)));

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
              child: CustomPaint(
                painter: _Aurora(
                  bloom: MediaQuery.disableAnimationsOf(context) ? 1 : _bloom.value,
                  drift: MediaQuery.disableAnimationsOf(context) ? 0 : _c.value,
                ),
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

/// The splash's background: the app's pale background with soft radial glows
/// in the brand greens, gathered at the bottom like light coming up from below.
/// [bloom] 0 → 1 lifts them into place and fades them in; [drift] 0 → 1 moves
/// each one a few pixels on its own path so the light never looks pasted on.
class _Aurora extends CustomPainter {
  const _Aurora({required this.bloom, required this.drift});

  final double bloom;
  final double drift;

  // x, y and radius are fractions of the screen width (y of the height);
  // dx/dy is the drift path in px.
  static const _glows = [
    (x: 0.18, y: 0.95, r: 0.80, color: Color(0xFF53F5AB), a: 0.62, dx: 14.0, dy: -10.0), // mint
    (x: 0.85, y: 1.00, r: 0.75, color: HColors.accent, a: 0.42, dx: -16.0, dy: -6.0), // emerald
    (x: 0.55, y: 0.82, r: 0.60, color: Color(0xFF2DD4BF), a: 0.40, dx: 10.0, dy: -14.0), // teal
    (x: 0.88, y: 0.74, r: 0.40, color: Color(0xFFFDE68A), a: 0.38, dx: -8.0, dy: -8.0), // gold glint
    (x: 0.92, y: 0.04, r: 0.55, color: Color(0xFF7FE3C4), a: 0.18, dx: -6.0, dy: 8.0), // top light
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = HColors.bgTop);
    final w = size.width, h = size.height;
    final wave = math.sin(drift * math.pi);
    for (final g in _glows) {
      final center = Offset(
        g.x * w + g.dx * wave,
        g.y * h + (1 - bloom) * h * 0.25 + g.dy * wave,
      );
      _glow(canvas, center, g.r * w * (0.7 + 0.3 * bloom), g.color, g.a * bloom);
    }
    // The halo right behind the logo grows with it.
    _glow(canvas, Offset(w / 2, h / 2), w * (0.30 + 0.15 * bloom), const Color(0xFF53F5AB), 0.32 * bloom);
  }

  static void _glow(Canvas canvas, Offset center, double radius, Color color, double alpha) {
    if (alpha <= 0 || radius <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: alpha), color.withValues(alpha: alpha * 0.45), color.withValues(alpha: 0)],
          stops: const [0, 0.5, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_Aurora old) => old.bloom != bloom || old.drift != drift;
}
