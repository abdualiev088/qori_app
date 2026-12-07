import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Press feedback for anything tappable: it shrinks a little while a finger is
/// on it and springs back on release (0.96 for buttons, 0.98 for large areas
/// and rows; 150 ms ease-out both ways, so letting go mid-press reverses smoothly).
///
/// Use it in place of a `GestureDetector` that only has `onTap`. A null [onTap]
/// means disabled: no press, no shrink. [PressScale.passive] wraps a widget that
/// handles its own tap (a Material `TextButton`, `IconButton`) and only adds the shrink.
///
/// Rows pass [color] and [pressedColor]: the background tints edge to edge while
/// only the row's content presses in, so the row never pulls away from its card.
///
/// A quick tap still shows the press for at least 100 ms, otherwise the release
/// lands in the same frame and nothing is seen. With Reduce Motion nothing
/// moves; a row still tints, instantly.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.onTap,
    required this.child,
    this.behavior,
    this.scale = 0.96,
    this.color,
    this.pressedColor,
  }) : passive = false;

  const PressScale.passive({super.key, required this.child, this.scale = 0.96})
      : onTap = null,
        behavior = null,
        color = null,
        pressedColor = null,
        passive = true;

  final VoidCallback? onTap;
  final HitTestBehavior? behavior;
  final double scale;
  final Widget child;
  final bool passive;

  /// A row's resting and pressed backgrounds.
  final Color? color;
  final Color? pressedColor;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  static const _minPress = Duration(milliseconds: 100);

  bool _down = false;
  DateTime _since = DateTime.now();
  Timer? _release;
  Offset? _origin;

  void _press() {
    _release?.cancel();
    _since = DateTime.now();
    if (!_down) setState(() => _down = true);
  }

  void _lift() {
    if (!_down) return;
    final left = _minPress - DateTime.now().difference(_since);
    _release?.cancel();
    if (left <= Duration.zero) {
      setState(() => _down = false);
    } else {
      _release = Timer(left, () {
        if (mounted) setState(() => _down = false);
      });
    }
  }

  @override
  void didUpdateWidget(PressScale old) {
    super.didUpdateWidget(old);
    // Turning disabled mid-press (say, the button starts loading) lets go.
    if (!widget.passive && widget.onTap == null && _down) {
      _release?.cancel();
      _down = false;
    }
  }

  @override
  void dispose() {
    _release?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    Widget body = AnimatedScale(
      scale: _down && !reduce ? widget.scale : 1,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      child: widget.child,
    );
    if (widget.color != null || widget.pressedColor != null) {
      body = AnimatedContainer(
        // Tints at once on press, fades back on release.
        duration: _down || reduce ? Duration.zero : const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        color: _down ? (widget.pressedColor ?? widget.color) : widget.color,
        child: body,
      );
    }

    if (widget.passive) {
      // The wrapped button keeps the tap; this only watches the finger, and lets
      // go once it moves far enough to be a scroll.
      return Listener(
        onPointerDown: (e) {
          _origin = e.position;
          _press();
        },
        onPointerMove: (e) {
          if (_origin != null && (e.position - _origin!).distance > kTouchSlop) _lift();
        },
        onPointerUp: (_) => _lift(),
        onPointerCancel: (_) => _lift(),
        child: body,
      );
    }

    final enabled = widget.onTap != null;
    return GestureDetector(
      behavior: widget.behavior,
      onTapDown: enabled ? (_) => _press() : null,
      onTapUp: enabled ? (_) => _lift() : null,
      onTapCancel: enabled ? _lift : null,
      onTap: widget.onTap,
      child: body,
    );
  }
}

/// The app's loader: iOS-style rotating lines, [size] px across. It stands still
/// with Reduce Motion.
class LineSpinner extends StatelessWidget {
  const LineSpinner({super.key, this.size = 20, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CupertinoActivityIndicator(
          radius: size / 2,
          color: color,
          animating: !MediaQuery.disableAnimationsOf(context),
        ),
      );
}

/// A button's contents: an optional leading icon, then the label. While
/// [loading] a [LineSpinner] takes the icon's place in front of the label (it
/// slides the label over when there's no icon), so the button keeps its words
/// and says it's working. 150 ms fade and scale from 0.8.
class ButtonLabel extends StatelessWidget {
  const ButtonLabel({
    super.key,
    required this.label,
    required this.style,
    this.icon,
    this.loading = false,
    this.spinnerColor,
    this.gap = 10,
  });

  final String label;
  final TextStyle style;
  final Widget? icon;
  final bool loading;
  final Color? spinnerColor;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final duration = reduce ? Duration.zero : const Duration(milliseconds: 150);
    final lead = loading
        ? LineSpinner(
            key: const ValueKey('spin'),
            // About the height of a capital letter plus a little, never over 20 px.
            size: ((style.fontSize ?? 16) + 3).clamp(12, 20).toDouble(),
            color: spinnerColor ?? style.color,
          )
        : icon == null
            ? const SizedBox.shrink(key: ValueKey('none'))
            : KeyedSubtree(key: const ValueKey('icon'), child: icon!);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      AnimatedSize(
        duration: duration,
        curve: Curves.easeOut,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AnimatedSwitcher(
            duration: duration,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(a), child: child),
            ),
            child: lead,
          ),
          if (loading || icon != null) SizedBox(width: gap),
        ]),
      ),
      Flexible(child: Text(label, overflow: TextOverflow.ellipsis, maxLines: 1, style: style)),
    ]);
  }
}
