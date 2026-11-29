import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'brand.dart';

// ───────────────────────── Skeleton loading ─────────────────────────

/// Sweeps one soft highlight across every [Bone] below it, so a whole
/// skeleton screen shimmers in sync instead of each block pulsing alone.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});
  final Widget child;
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerScope extends InheritedNotifier<AnimationController> {
  const _ShimmerScope({required AnimationController controller, required super.child}) : super(notifier: controller);
  static AnimationController? of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<_ShimmerScope>()?.notifier;
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ShimmerScope(controller: _c, child: widget.child);
}

/// A grey placeholder block. Size and radius mirror the real element.
/// Inside a [Shimmer] it carries the moving highlight.
class Bone extends StatelessWidget {
  const Bone({super.key, this.w, this.h = 14, this.r = 8, this.circle = false, this.dark = false});
  final bool dark;
  final double? w;
  final double h;
  final double r;
  final bool circle;


  @override
  Widget build(BuildContext context) {
    final base = dark ? const Color(0x29FFFFFF) : const Color(0xFFEDE8F7);
    final glow = dark ? const Color(0x4DFFFFFF) : const Color(0xFFF9F7FE);
    final c = _ShimmerScope.of(context);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    Widget box(Gradient? g) => Container(
          width: circle ? h : w,
          height: h,
          decoration: BoxDecoration(color: g == null ? base : null, gradient: g, borderRadius: circle ? null : BorderRadius.circular(r), shape: circle ? BoxShape.circle : BoxShape.rectangle),
        );
    if (c == null || reduce) return box(null);
    return AnimatedBuilder(
      animation: c,
      builder: (_, _) => box(LinearGradient(begin: Alignment(-2.2 + c.value * 4.4, 0), end: Alignment(-1.2 + c.value * 4.4, 0), colors: [base, glow, base])),
    );
  }
}

/// White card shell used by list skeletons, same border as [AppCard].
class BoneCard extends StatelessWidget {
  const BoneCard({super.key, required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(color: C.surface, borderRadius: R.cardR, border: Border.all(color: C.border)),
        child: child,
      );
}

/// Row skeleton shaped like a transaction / bill row: avatar, two lines, amount.
class BoneRow extends StatelessWidget {
  const BoneRow({super.key, this.avatar = 44, this.trailing = true});
  final double avatar;
  final bool trailing;
  @override
  Widget build(BuildContext context) => Row(children: [
        Bone(h: avatar, circle: true),
        const SizedBox(width: 12),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bone(w: 130, h: 13), SizedBox(height: 8), Bone(w: 80, h: 10)])),
        if (trailing) const Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Bone(w: 64, h: 13), SizedBox(height: 8), Bone(w: 44, h: 10)]),
      ]);
}

/// A list of [BoneRow]s inside white cards, for any "rows of things" screen.
class RowsSkeleton extends StatelessWidget {
  const RowsSkeleton({super.key, this.count = 6, this.padding = const EdgeInsets.fromLTRB(Sp.page, 8, Sp.page, 24), this.card = true});
  final int count;
  final EdgeInsetsGeometry padding;
  final bool card;
  @override
  Widget build(BuildContext context) => Shimmer(
        child: ListView.separated(
          padding: padding,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: count,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, _) => card ? const BoneCard(child: BoneRow()) : const BoneRow(),
        ),
      );
}

// ───────────────────────── Entrance motion ─────────────────────────

/// Fades and lifts its child into place once, staggered by [index].
/// Used for list rows and cards so a screen settles instead of snapping in.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.index = 0, this.dy = 14});
  final Widget child;
  final int index;
  final double dy;
  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  bool _started = false;
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: math.min(widget.index, 8) * 45), () {
      if (mounted) {
        _started = true;
        _c.forward();
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return widget.child;
    final a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return AnimatedBuilder(
      animation: a,
      child: widget.child,
      builder: (_, child) => Opacity(
        opacity: _started ? a.value : 0,
        child: Transform.translate(offset: Offset(0, (1 - a.value) * widget.dy), child: child),
      ),
    );
  }
}

/// Fades/slides a widget based on how far the enclosing scroll view has moved.
/// [offset] is the scroll pixels; the child fades out over [range].
class ScrollFade extends StatelessWidget {
  const ScrollFade({super.key, required this.offset, required this.child, this.range = 120});
  final double offset;
  final double range;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final t = (offset / range).clamp(0.0, 1.0);
    return Opacity(opacity: 1 - t, child: Transform.translate(offset: Offset(0, -offset * .25), child: child));
  }
}

// ───────────────────────── Brand loader ─────────────────────────

/// Crystal Pay's own loading mark: the logo sitting inside a slow orbiting arc.
class BrandLoader extends StatefulWidget {
  const BrandLoader({super.key, this.size = 56});
  final double size;
  @override
  State<BrandLoader> createState() => _BrandLoaderState();
}

class _BrandLoaderState extends State<BrandLoader> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s,
      height: s,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final pulse = 1 + math.sin(_c.value * 2 * math.pi) * .04;
          return Stack(alignment: Alignment.center, children: [
            Transform.rotate(angle: _c.value * 2 * math.pi, child: CustomPaint(size: Size(s, s), painter: _ArcPainter())),
            Transform.scale(scale: pulse, child: BrandMark(height: s * .5)),
          ]);
        },
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(2, 2, size.width - 4, size.height - 4);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = C.primary.withValues(alpha: .12);
    canvas.drawArc(r, 0, math.pi * 2, false, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(colors: [Color(0x005B14DD), C.primary, C.magenta]).createShader(r);
    canvas.drawArc(r, 0, math.pi * 1.35, false, arc);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

extension RowsSkeletonX on RowsSkeleton {
  /// Embeds the skeleton in a column or sliver-less list: fixed height, no scroll.
  Widget sized() => SizedBox(height: count * 86.0, child: this);
}
