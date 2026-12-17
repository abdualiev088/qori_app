import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../data/surah_meta.dart';
import '../data/surah_source.dart';
import '../data/surahs.dart';
import '../player/player_controller.dart';
import '../theme/tokens.dart';
import '../widgets/auth_widgets.dart' show GlassBackButton;
import '../widgets/glass.dart';
import '../widgets/icons.dart';
import '../widgets/mini_player.dart';
import '../widgets/progress_indicators.dart';
import '../widgets/ribbed_glass.dart';
import '../widgets/star.dart';
import '../l10n/l10n.dart';
import '../widgets/press_scale.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.controller, required this.bottomInset, this.viewing, this.onBack});

  final PlayerController controller;

  /// The surah to show and the ayah to start at, when it isn't simply the
  /// active surah. A different surah from the active one opens to read only.
  final ValueListenable<(int, int?)?>? viewing;

  /// Space the nav takes at the bottom; the panel floats [_gap] above it.
  final double bottomInset;

  /// Shows the back button left of the title.
  final VoidCallback? onBack;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  final _rowKeys = <int, GlobalKey>{};
  final _panelKey = GlobalKey();

  /// Measured after layout; a close guess until then.
  double _panelHeight = 236;

  static const _gap = 12.0;

  /// Grows the panel out of the mini-player when a read-only surah becomes active.
  late final _reveal = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: 1);

  /// How much of the list's bottom the panel and nav cover.
  double get _covered => widget.bottomInset + _gap + _panelHeight + 8;

  /// While browsing, only the nav and (with a surah active) the mini-player cover it.
  double get _bottomCover => !_browsing
      ? _covered
      : widget.bottomInset + 8 + (c.surah == null ? 0 : MiniPlayer.height + 8);

  PlayerController get c => widget.controller;

  /// The surah on screen.
  int get _viewed => widget.viewing?.value?.$1 ?? c.surah ?? 1;

  /// Reading a surah that isn't active (another one is, or none is): no
  /// current ayah, no panel; a mini-player keeps any active one going.
  bool get _browsing => c.surah != _viewed;

  /// The browsed surah's text, loaded here so the active surah isn't touched.
  List<Ayah> _browseAyat = const [];
  int? _browseFor;
  Object? _browseError;

  @override
  void initState() {
    super.initState();
    c.onScrollRequest = _scrollTo;
    widget.viewing?.addListener(_viewChanged);
    _viewChanged();
  }

  @override
  void dispose() {
    widget.viewing?.removeListener(_viewChanged);
    _reveal.dispose();
    if (c.onScrollRequest == _scrollTo) c.onScrollRequest = null;
    _scroll.dispose();
    super.dispose();
  }

  /// Another surah was opened (from the list or the mini-player).
  void _viewChanged() {
    if (!mounted) return;
    _rowKeys.clear();
    final start = widget.viewing?.value?.$2;
    if (_browsing) {
      _loadBrowse();
    } else {
      setState(() {});
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _scrollTo(_browsing ? (start ?? 1) : c.current, center: true, any: true);
    });
  }

  Future<void> _loadBrowse() async {
    final s = _viewed;
    setState(() {
      _browseFor = s;
      _browseAyat = const [];
      _browseError = null;
    });
    try {
      final ayat = await c.source.ayat(s);
      if (!mounted || _browseFor != s) return;
      setState(() => _browseAyat = ayat);
      final start = widget.viewing?.value?.$2;
      _scrollTo(start ?? 1, center: true, any: true);
    } catch (e) {
      if (!mounted || _browseFor != s) return;
      setState(() => _browseError = e);
    }
  }

  /// Tapping an ayah of a browsed surah makes it the active one: the old one
  /// stops, this one plays from that ayah, and the full player appears.
  Future<void> _activate(int n) async {
    // Set before openSurah so the panel's first frame is the collapsed one.
    if (!MediaQuery.disableAnimationsOf(context)) _reveal.value = 0;
    final opening = c.openSurah(_viewed, ayah: n);
    _reveal.forward();
    await opening;
    if (!mounted || c.surah != _viewed) return;
    setState(() {});
    if (c.hasAudio) await c.load(n);
  }

  /// Centers the row, or nudges the list just enough to show it (6 px margin).
  void _scrollTo(int n, {bool center = false, bool any = false}) {
    // The controller's requests are about the active surah; while browsing another, ignore them.
    if (_browsing && !any) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _rowKeys[n]?.currentContext;
      if (ctx == null || !_scroll.hasClients) return;
      final box = ctx.findRenderObject()!;
      final viewport = RenderAbstractViewport.of(box);
      final pos = _scroll.position;
      // The panel covers the bottom of the list, so "visible" ends above it.
      final covered = _bottomCover;
      final top = viewport.getOffsetToReveal(box, 0).offset;
      final bottom = viewport.getOffsetToReveal(box, 1).offset + covered;
      double? target;
      if (center) {
        target = viewport.getOffsetToReveal(box, 0.5).offset + covered / 2;
      } else if (pos.pixels > top - 6) {
        target = top - 6;
      } else if (pos.pixels < bottom + 6) {
        target = bottom + 6;
      }
      if (target == null) return;
      target = target.clamp(pos.minScrollExtent, pos.maxScrollExtent);
      if (center || MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(target);
      } else {
        _scroll.animateTo(target, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
      }
    });
  }

  void _measurePanel() {
    final h = _panelKey.currentContext?.size?.height;
    if (h != null && (h - _panelHeight).abs() > 0.5 && mounted) setState(() => _panelHeight = h);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top + 9;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measurePanel());
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final browsing = _browsing;
        return Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.only(top: top < 56 ? 56 : top),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _Header(c: c, surah: _viewed, browsing: browsing, onBack: widget.onBack),
                    ),
                    if (c.selecting && !browsing) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: HColors.mintWash,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: HColors.mintHintRing),
                          ),
                          child: Text(c.selectionHint,
                              textAlign: TextAlign.center, style: HText.inter(size: 14, height: 1.4)),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    // Edge to edge and down to the bottom; the panel and nav float over it.
                    Expanded(
                      child: _AyahList(
                        c: c,
                        scroll: _scroll,
                        rowKey: (n) => _rowKeys.putIfAbsent(n, GlobalKey.new),
                        bottomPadding: _bottomCover,
                        browse: browsing
                            ? _Browse(
                                surah: _viewed,
                                ayat: _browseAyat,
                                error: _browseError,
                                onRetry: _loadBrowse,
                                onTap: _activate,
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!browsing)
              Positioned(
                left: 16,
                right: 16,
                bottom: widget.bottomInset + _gap,
                child: KeyedSubtree(
                  key: _panelKey,
                  child: _PanelReveal(animation: _reveal, child: _PlayerPanel(c: c)),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The panel growing up out of the mini-player's spot: its top edge rises
/// from the bar's height to full, the corners ease from the bar's 20 to the
/// panel's 26, and the glass fades in under the bar as the bar fades out.
/// At rest (value 1) it's the panel, untouched.
class _PanelReveal extends StatelessWidget {
  const _PanelReveal({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  /// The bar's height where the panel starts (the panel sits 4 px higher than the bar).
  static const _start = MiniPlayer.height - 4;
  static const _curve = Cubic(0.32, 0.72, 0, 1);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final v = animation.value;
        if (v >= 1) return child!;
        final t = _curve.transform(v);
        return Opacity(
          opacity: const Interval(0, 0.45, curve: Curves.easeOut).transform(v),
          child: ClipRRect(clipper: _RevealClipper(t, _start), child: child),
        );
      },
    );
  }
}

class _RevealClipper extends CustomClipper<RRect> {
  const _RevealClipper(this.t, this.start);

  final double t;
  final double start;

  @override
  RRect getClip(Size size) {
    final visible = start + (size.height - start) * t;
    final r = Radius.circular(20 + (HRadii.panel - 20) * t);
    return RRect.fromLTRBR(0, size.height - visible, size.width, size.height, r);
  }

  @override
  bool shouldReclip(_RevealClipper old) => old.t != t || old.start != start;
}

/// A surah opened to read while another is active.
class _Browse {
  const _Browse(
      {required this.surah, required this.ayat, required this.error, required this.onRetry, required this.onTap});

  final int surah;
  final List<Ayah> ayat;
  final Object? error;
  final VoidCallback onRetry;
  final void Function(int ayah) onTap;

  bool get hasBasmala => surah != 1 && surah != 9;
}

// ---------------------------------------------------------------- header

class _Header extends StatelessWidget {
  const _Header({required this.c, required this.surah, required this.browsing, this.onBack});

  final PlayerController c;

  /// The surah on screen; with [browsing] it isn't the active one, so the selection controls hide.
  final int surah;
  final bool browsing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final count = c.selected.length;
    Widget textButton(String label, VoidCallback onTap) => PressScale.passive(child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            foregroundColor: HColors.accentDeep,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: HText.inter(size: 14, weight: FontWeight.w600),
          ),
          child: Text(label),
        ));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          if (onBack != null) ...[
            GlassBackButton(onTap: onBack!),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  // One line: the transliteration first, then the Arabic name.
                  // When space runs out the Arabic end is cut, never the name.
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: surahNames[surah - 1],
                          style: HText.inter(size: 24, weight: FontWeight.w700, letterSpacing: -0.4, height: 1.2)),
                      const TextSpan(text: '  '),
                      TextSpan(
                          text: surahArabicNames[surah - 1],
                          style: HText.arabic(size: 22, color: HColors.accentDeep)),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 2),
                // Wraps only between its parts (reciter · surah · ayahs), so on
                // a narrow phone the count moves down whole instead of "52 ay…".
                Text(
                    context.l10n
                        .reciterLine(reciterName, surah, surahAyahCounts[surah - 1])
                        .split(' · ')
                        .map((part) => part.replaceAll(' ', '\u00A0'))
                        .join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: HText.inter(size: 13, weight: FontWeight.w500, color: HColors.ink2)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (!browsing) ...[
            if (c.selecting && count == 0) textButton(context.l10n.all, c.selectAll),
            if (c.selecting && count > 0) textButton(context.l10n.clear, c.clearSelection),
            if (!c.selecting && count > 0) textButton(context.l10n.cancel, c.cancelSelection),
            const SizedBox(width: 2),
            _SelectPill(c: c),
          ],
        ],
      ),
    );
  }
}

class _SelectPill extends StatelessWidget {
  const _SelectPill({required this.c});

  final PlayerController c;

  @override
  Widget build(BuildContext context) {
    final count = c.selected.length;
    final on = c.selecting;
    final color = on ? Colors.white : HColors.ink;
    final label = on ? context.l10n.done : (count > 0 ? context.l10n.selected : context.l10n.select);
    return Semantics(
      button: true,
      label: on
          ? context.l10n.doneSelecting
          : (count > 0 ? context.l10n.selectedAyatChange(count) : context.l10n.selectAyat),
      excludeSemantics: true,
      child: PressScale(
        onTap: () => c.setSelecting(!on),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2), // 40 px pill, 44 px target
          child: SizedBox(
            height: 40,
            child: LiquidGlass(
              radius: 20,
              blur: 20,
              borderColor: const Color(0xD9FFFFFF),
              highlight: 0.9,
              shadows: const [BoxShadow(color: Color(0x1F14462D), offset: Offset(0, 6), blurRadius: 16)],
              fill: on
                  ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF149A5A), HColors.accentDeep],
                    )
                  : const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xD9FFFFFF), Color(0x73FFFFFF)],
                    ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    HIcon.check(color, width: 2.2),
                    const SizedBox(width: 6),
                    Text(label, style: HText.inter(size: 14, weight: FontWeight.w600, color: color)),
                    if (!on && count > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        constraints: const BoxConstraints(minWidth: 20),
                        height: 20,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: HColors.accentDeep,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child:
                            Text('$count', style: HText.inter(size: 12, weight: FontWeight.w600, color: Colors.white)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- list

class _AyahList extends StatelessWidget {
  const _AyahList({
    required this.c,
    required this.scroll,
    required this.rowKey,
    required this.bottomPadding,
    this.browse,
  });

  final PlayerController c;

  /// Set while reading a surah that isn't the active one.
  final _Browse? browse;
  final ScrollController scroll;
  final GlobalKey Function(int n) rowKey;

  /// Lets the last ayah scroll clear of the floating panel.
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final b = browse;
    final basmalaCurrent = b == null && c.current == 0;
    final ayat = b?.ayat ?? c.ayat;
    final loading = b == null ? c.textLoading : (b.error == null && b.ayat.isEmpty);
    final error = b == null ? c.textError : b.error;
    final hasBasmala = b?.hasBasmala ?? c.hasBasmala;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(HRadii.list)),
      child: ColoredBox(
        color: HColors.surface,
        child: loading || error != null || ayat.isEmpty
            ? Padding(
                padding: EdgeInsets.only(bottom: bottomPadding),
                child: _ListState(
                  name: surahNames[(b?.surah ?? c.surah ?? 1) - 1],
                  failed: error != null,
                  onRetry: b?.onRetry ?? c.retryText,
                ),
              )
            : SingleChildScrollView(
                controller: scroll,
                padding: EdgeInsets.fromLTRB(10, 8, 10, bottomPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hasBasmala)
                      _RowSurface(
                        key: rowKey(0),
                        current: basmalaCurrent,
                        semanticLabel: context.l10n.basmalaTapToListen,
                        onTap: b == null ? () => c.tapAyah(0) : () => b.onTap(0),
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                        child: Column(
                          children: [
                            Text(basmala,
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.rtl,
                                style: HText.arabic(size: 22, height: 1.9)),
                            const SizedBox(height: 2),
                            Text(context.l10n.tapToListenBasmala,
                                style: HText.inter(size: 13, height: 1.4, color: HColors.ink2)),
                          ],
                        ),
                      ),
                    for (final (i, a) in ayat.indexed)
                      _AyahRow(
                        key: rowKey(a.n),
                        ayah: a,
                        c: c,
                        onTap: b?.onTap,
                        showDivider: b != null || (i > 0 && c.current != a.n && c.current != ayat[i - 1].n),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Loading the surah's text, or a message and Retry when it failed.
class _ListState extends StatelessWidget {
  const _ListState({required this.name, required this.failed, required this.onRetry});

  final String name;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (!failed) {
      return Center(
        child: Semantics(
          label: context.l10n.loadingName(name),
          child: const LineSpinner(size: 28, color: HColors.ink2),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(context.l10n.couldntLoadName(name), style: HText.inter(size: 16, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(context.l10n.checkUpToDate,
              textAlign: TextAlign.center, style: HText.inter(size: 14, color: HColors.ink2)),
          const SizedBox(height: 12),
          PressScale.passive(child: TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              minimumSize: const Size(88, 44),
              foregroundColor: HColors.accentDeep,
              textStyle: HText.button(),
            ),
            child: Text(context.l10n.tryAgain),
          )),
        ]),
      ),
    );
  }
}

/// Tappable rounded row; mint wash + ring when it's the current ayah.
class _RowSurface extends StatelessWidget {
  const _RowSurface({
    super.key,
    required this.current,
    required this.onTap,
    required this.child,
    required this.padding,
    required this.semanticLabel,
    this.checked,
    this.tint,
  });

  final bool current;
  final VoidCallback onTap;
  final Widget child;
  final EdgeInsets padding;
  final String semanticLabel;
  final bool? checked;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      checked: checked,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: current ? HColors.mintWash : (tint ?? Colors.transparent),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HRadii.row),
          side: current ? const BorderSide(color: HColors.mintRing) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: PressScale(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          scale: 0.98,
          pressedColor: HColors.mintWash.withValues(alpha: 0.6),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class _AyahRow extends StatelessWidget {
  const _AyahRow({super.key, required this.ayah, required this.c, required this.showDivider, this.onTap});

  final Ayah ayah;
  final PlayerController c;
  final bool showDivider;

  /// Set while browsing another surah: no current ayah or selection, tapping activates it.
  final void Function(int ayah)? onTap;

  @override
  Widget build(BuildContext context) {
    final browsing = onTap != null;
    final cur = !browsing && ayah.n == c.current;
    final checked = !browsing && c.selected.contains(ayah.n);
    final dim = !browsing && c.hasQueue && !c.selecting && !checked && !cur;
    final selecting = !browsing && c.selecting;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: showDivider ? HColors.divider : Colors.transparent)),
      ),
      child: Opacity(
        opacity: dim ? 0.42 : 1,
        child: _RowSurface(
          current: cur,
          tint: selecting && checked ? HColors.mintSelected : null,
          semanticLabel: context.l10n.ayahWithText(ayah.n, ayah.en),
          checked: selecting ? checked : null,
          onTap: browsing ? () => onTap!(ayah.n) : () => c.tapAyah(ayah.n),
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
          child: ExcludeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (selecting) ...[
                  SizedBox(
                    width: 24,
                    height: 34,
                    child: Center(
                      child: Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: checked ? HColors.accentDeep : null,
                          border: checked ? null : Border.all(color: HColors.inkMuted, width: 1.5),
                        ),
                        child: checked ? HIcon.check(Colors.white, size: 13, width: 3.2) : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                SizedBox.square(
                  dimension: 34,
                  child: Center(
                    child: StarBadge(
                      size: 32,
                      fill: cur ? HColors.starFill : null,
                      stroke: cur ? HColors.accent : HColors.accentDeep,
                      label: Text('${ayah.n}',
                          style: HText.inter(
                              size: ayah.n > 99 ? 9.5 : 11,
                              weight: FontWeight.w700,
                              color: cur ? HColors.numOnMint : HColors.accentDeep)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: Text.rich(
                          TextSpan(
                            style: HText.arabic(size: 22, height: 1.95),
                            children: [
                              TextSpan(text: '${ayah.ar} '),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: StarBadge(
                                  size: 26,
                                  stroke: HColors.accentDeep,
                                  strokeWidth: 1.6,
                                  label: Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(arabicDigits(ayah.n),
                                        style: HText.arabic(size: 14, height: 1, color: HColors.accentDeep)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.right,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(ayah.en, style: HText.inter(size: 14, height: 1.5, color: HColors.ink3)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- player panel

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel({required this.c});

  final PlayerController c;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(HRadii.panel));
    final (pre, strong, post) = c.counter;
    final white72 = Colors.white.withValues(alpha: 0.72);

    return Semantics(
      container: true,
      label: context.l10n.tabPlayer,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          borderRadius: radius,
          boxShadow: [BoxShadow(color: Color(0x4D08241A), offset: Offset(0, 10), blurRadius: 26)],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: CustomPaint(
            painter: RibbedGlassPainter.player,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: HColors.playerMint.withValues(alpha: 0.22)),
              ),
              padding: const EdgeInsets.fromLTRB(13, 9, 13, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(c.current == 0 ? context.l10n.basmala : context.l10n.ayahN(c.current),
                          style:
                              HText.inter(size: 15, weight: FontWeight.w600, letterSpacing: -0.2, color: Colors.white)),
                      if (c.current != 0) ...[
                        const SizedBox(width: 7),
                        Text(arabicDigits(c.current), style: HText.arabic(size: 17, color: HColors.playerMint2)),
                      ],
                      if (c.queuePosition.isNotEmpty) ...[
                        const SizedBox(width: 7),
                        Text(c.queuePosition,
                            style: HText.inter(size: 13, weight: FontWeight.w500, color: white72, tabular: true)),
                      ],
                      const Spacer(),
                      Semantics(
                        liveRegion: true,
                        child: Text.rich(
                          TextSpan(
                            style: HText.inter(size: 13, color: white72, tabular: true),
                            children: [
                              TextSpan(text: pre),
                              TextSpan(
                                  text: strong,
                                  style: HText.inter(
                                      size: 13, weight: FontWeight.w700, color: Colors.white, tabular: true)),
                              TextSpan(text: post),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (c.hasAudio) _SeekBar(c: c) else _NoAudio(name: c.name),
                  const SizedBox(height: 6),
                  _Transport(c: c),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                          child: Text(context.l10n.repeatEachAyahCaps,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  HText.inter(size: 11, weight: FontWeight.w600, letterSpacing: 0.6, color: white72))),
                      const SizedBox(width: 12),
                      _AutoSwitch(c: c),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      for (final (i, r) in repeatOptions.indexed) ...[
                        if (i > 0) const SizedBox(width: 5),
                        Expanded(child: _RepeatChip(value: r, on: r == c.repeat, onTap: () => c.setRepeat(r))),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where the seek bar goes while a surah has no audio yet.
class _NoAudio extends StatelessWidget {
  const _NoAudio({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 16,
        child: Center(
          child: Text(context.l10n.audioComingSoon(name),
              style: HText.inter(size: 13, color: Colors.white.withValues(alpha: 0.72))),
        ),
      );
}

/// One segment per repetition; tap or drag seeks inside the current one.
class _SeekBar extends StatelessWidget {
  const _SeekBar({required this.c});

  final PlayerController c;

  void _seek(Offset local, double width) {
    final n = c.repeat == 0 ? 1 : c.repeat;
    final cur = c.repeat == 0 ? 0 : (c.plays < n - 1 ? c.plays : n - 1);
    const gap = 3.0;
    final segW = (width - gap * (n - 1)) / n;
    c.seekTo((local.dx - cur * (segW + gap)) / segW);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: c.progress,
      builder: (context, p, _) => Semantics(
        slider: true,
        label: context.l10n.position,
        value: '${(p * 100).round()}%',
        increasedValue: '${(p * 100).round() + 5 > 100 ? 100 : (p * 100).round() + 5}%',
        decreasedValue: '${(p * 100).round() - 5 < 0 ? 0 : (p * 100).round() - 5}%',
        onIncrease: () => c.seekBy(const Duration(seconds: 2)),
        onDecrease: () => c.seekBy(const Duration(seconds: -2)),
        child: LayoutBuilder(
          builder: (context, box) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _seek(d.localPosition, box.maxWidth),
            onHorizontalDragUpdate: (d) => _seek(d.localPosition, box.maxWidth),
            child: SizedBox(
              height: 16,
              child: Center(
                child: SegmentedProgressBar(
                  fills: c.segmentFills(p),
                  height: 4,
                  gap: 3,
                  color: HColors.playerMint,
                  trackColor: Colors.white.withValues(alpha: 0.18),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Transport extends StatelessWidget {
  const _Transport({required this.c});

  final PlayerController c;

  @override
  Widget build(BuildContext context) {
    Widget skip(String label, bool enabled, VoidCallback onTap, HIcon Function(Color) icon) => Semantics(
          button: true,
          enabled: enabled,
          label: label,
          excludeSemantics: true,
          child: PressScale(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? onTap : null,
            child: SizedBox.square(
              dimension: 44,
              child: Center(child: icon(enabled ? Colors.white : Colors.white.withValues(alpha: 0.3))),
            ),
          ),
        );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        skip(context.l10n.previousAyah, c.canGoPrevious, c.goPrevious, HIcon.previous),
        const SizedBox(width: 26),
        Semantics(
          button: true,
          enabled: c.hasAudio,
          label: c.playing ? context.l10n.pause : context.l10n.play,
          excludeSemantics: true,
          child: PressScale(
            onTap: c.hasAudio ? c.toggle : null,
            child: AnimatedOpacity(
              opacity: c.hasAudio ? 1 : 0.35,
              duration: Duration.zero,
              child: SizedBox.square(
                dimension: 48,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          center: Alignment(-0.3, -0.44),
                          radius: 0.97,
                          colors: [Color(0xFFD4FBE4), HColors.playerMint2, HColors.playerSwitchOn],
                          stops: [0, .5, 1],
                        ),
                        boxShadow: [BoxShadow(color: Color(0x594CC488), offset: Offset(0, 6), blurRadius: 16)],
                      ),
                      child: SizedBox.expand(),
                    ),
                    c.playing
                        ? HIcon.pause(HColors.playerInk)
                        : Padding(
                            padding: const EdgeInsets.only(left: 3),
                            child: HIcon.play(HColors.playerInk),
                          ),
                    if (c.loading) const Positioned(left: -5, top: -5, right: -5, bottom: -5, child: _Spinner()),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 26),
        skip(context.l10n.nextAyah, c.canGoNext, c.goNext, HIcon.next),
      ],
    );
  }
}

/// Buffering ring around the play button; holds still under reduced motion.
class _Spinner extends StatefulWidget {
  const _Spinner();

  @override
  State<_Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<_Spinner> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RotationTransition(
          turns: _ctrl,
          child: const CustomPaint(painter: _ArcPainter()),
        ),
      );
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1);
    canvas.drawArc(
      rect,
      -2.356, // the CSS border-top arc: from 10:30 to 1:30
      1.571,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = HColors.playerMint2,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) => false;
}

class _AutoSwitch extends StatelessWidget {
  const _AutoSwitch({required this.c});

  final PlayerController c;

  @override
  Widget build(BuildContext context) {
    final on = c.autoOn;
    const curve = Cubic(0.32, 0.72, 0, 1);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final dur = reduce ? Duration.zero : const Duration(milliseconds: 200);
    return Semantics(
      toggled: on,
      label: c.autoLabel,
      excludeSemantics: true,
      child: PressScale(
        scale: 0.97,
        behavior: HitTestBehavior.opaque,
        onTap: c.toggleAuto,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(c.autoLabel, style: HText.inter(size: 13, color: Colors.white)),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: dur,
                width: 34,
                height: 20,
                decoration: BoxDecoration(
                  color: on ? HColors.playerSwitchOn : Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: AnimatedAlign(
                  duration: dur,
                  curve: curve,
                  alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    width: 14,
                    height: 14,
                    margin: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Color(0x4D000000), offset: Offset(0, 1), blurRadius: 2)],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RepeatChip extends StatelessWidget {
  const _RepeatChip({required this.value, required this.on, required this.onTap});

  final int value;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      label: value == 0 ? context.l10n.repeatForever : context.l10n.repeatTimes(value),
      excludeSemantics: true,
      child: PressScale(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // The chip looks 30 px tall; the padding makes the target 44 px.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Container(
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: on ? const Color(0xE6BFF5D6) : Colors.white.withValues(alpha: 0.14)),
              gradient: on
                  ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFA6EBC6), HColors.playerMint],
                    )
                  : null,
              color: on ? null : Colors.white.withValues(alpha: 0.08),
              boxShadow: on ? const [BoxShadow(color: Color(0x4D7FE0A8), offset: Offset(0, 3), blurRadius: 8)] : null,
            ),
            child: Text(
              value == 0 ? '∞' : '$value×',
              style: HText.inter(
                  size: 13,
                  weight: FontWeight.w600,
                  color: on ? HColors.playerInk : Colors.white.withValues(alpha: 0.85)),
            ),
          ),
        ),
      ),
    );
  }
}
