import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:crystal_pay/core/icons/phosphor.dart';

import '../../api/api_client.dart';
import '../../api/sync.dart';
import '../../app/theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/motion.dart';
import 'travel_models.dart';

final dayFmt = DateFormat('EEE, d MMM');
final shortDay = DateFormat('d MMM');
final hm = DateFormat('HH:mm');
String iso(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

Future<DateTime?> pickDay(BuildContext context, {required DateTime initial, DateTime? first, String help = 'Select date'}) {
  final f = first ?? DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial.isBefore(f) ? f : initial,
    firstDate: DateTime(f.year, f.month, f.day),
    lastDate: DateTime.now().add(const Duration(days: 330)),
    helpText: help,
    builder: (c, child) => Theme(
      data: Theme.of(c).copyWith(colorScheme: Theme.of(c).colorScheme.copyWith(primary: C.primary, onSurface: C.ink), dialogTheme: DialogThemeData(backgroundColor: C.surface, surfaceTintColor: Colors.transparent)),
      child: child!,
    ),
  );
}

// ───────────────────────── Airline mark ─────────────────────────

const _airlineColors = <String, Color>{
  'P4': Color(0xFFE11D48), 'QI': Color(0xFF0E7490), 'UN': Color(0xFF1D4ED8), 'OJ': Color(0xFFEA580C),
  'ET': Color(0xFF15803D), 'TK': Color(0xFFDC2626), 'QR': Color(0xFF7A1F4B), 'EK': Color(0xFFB91C1C),
  'BA': Color(0xFF1E3A8A), 'KL': Color(0xFF0284C7), 'LH': Color(0xFF1E40AF), 'KQ': Color(0xFFBE123C), 'AT': Color(0xFF9A3412),
};

class AirlineMark extends StatelessWidget {
  const AirlineMark(this.code, {super.key, this.size = 40, this.onDark = false});
  final String code;
  final bool onDark;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = onDark ? Colors.white : (_airlineColors[code] ?? C.primary);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.withValues(alpha: onDark ? .18 : .1), borderRadius: BorderRadius.circular(size * .32)),
      child: Text(code, style: T.label.copyWith(color: c, fontSize: size * .34, fontWeight: FontWeight.w800, letterSpacing: .2)),
    );
  }
}

// ───────────────────────── Flight timeline ─────────────────────────

/// Departure — duration/stops — arrival, used on result cards and tickets.
class LegLine extends StatelessWidget {
  const LegLine(this.leg, {super.key, this.light = false});
  final Leg leg;
  final bool light;
  @override
  Widget build(BuildContext context) {
    final fg = light ? Colors.white : C.ink;
    final sub = light ? Colors.white70 : C.muted;
    final stops = leg.stops.isEmpty ? 'Non-stop' : '${leg.stops.length} stop · ${leg.stops.first}';
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _End(hm.format(leg.from.time), leg.from.code, CrossAxisAlignment.start, fg, sub),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(top: 3, left: 8, right: 8),
          child: Column(children: [
            Text(leg.duration, style: T.caption.copyWith(color: sub)),
            const Gap(5),
            Row(children: [
              _dot(sub),
              Expanded(child: Container(height: 1.4, color: sub.withValues(alpha: .45))),
              Transform.rotate(angle: math.pi / 2, child: Icon(Icons.flight_rounded, size: 17, color: light ? Colors.white : C.primary)),
              Expanded(child: Container(height: 1.4, color: sub.withValues(alpha: .45))),
              _dot(sub),
            ]),
            const Gap(5),
            Text(stops, style: T.caption.copyWith(color: leg.stops.isEmpty ? (light ? const Color(0xFFB9F5CF) : C.success) : (light ? Colors.white70 : C.pending), fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
      _End(hm.format(leg.to.time), leg.to.code, CrossAxisAlignment.end, fg, sub),
    ]);
  }

  Widget _dot(Color c) => Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c, width: 1.4)));
}

class _End extends StatelessWidget {
  const _End(this.time, this.code, this.align, this.fg, this.sub);
  final String time, code;
  final CrossAxisAlignment align;
  final Color fg, sub;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: align, children: [
        Text(time, style: T.moneyOf(20, color: fg)),
        const Gap(2),
        Text(code, style: T.smallM.copyWith(color: sub, letterSpacing: .6)),
      ]);
}

// ───────────────────────── Hotel art ─────────────────────────

const _artPalettes = <List<Color>>[
  [Color(0xFF2B0A85), Color(0xFF6D3BEA), Color(0xFFC9B3FF)],
  [Color(0xFF14233F), Color(0xFF2F5C9E), Color(0xFFA9C8F0)],
  [Color(0xFF3B0F52), Color(0xFFA43DB8), Color(0xFFF1B7E8)],
  [Color(0xFF0F3B3A), Color(0xFF1F8F7F), Color(0xFFA6E6D6)],
  [Color(0xFF4A1230), Color(0xFFC2415D), Color(0xFFFFC2B0)],
  [Color(0xFF1B1A55), Color(0xFF5B14DD), Color(0xFFFFD39A)],
];

/// Generated hotel picture: a dusk sky and a skyline whose windows glow.
/// Each hotel gets its own palette and skyline, so cards don't look cloned.
class HotelArt extends StatelessWidget {
  const HotelArt({super.key, required this.tone, required this.seed, this.height = 150, this.radius = 0});
  final int tone, seed;
  final double height, radius;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(height: height, width: double.infinity, child: CustomPaint(painter: _ArtPainter(_artPalettes[tone % _artPalettes.length], seed))),
      );
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.p, this.seed);
  final List<Color> p;
  final int seed;
  @override
  void paint(Canvas canvas, Size s) {
    final rect = Offset.zero & s;
    canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p[0], p[1], p[2]], stops: const [0, .62, 1]).createShader(rect));
    final rnd = math.Random(seed * 97 + 13);
    for (var i = 0; i < 26; i++) {
      canvas.drawCircle(Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height * .5), rnd.nextDouble() * 1.1 + .3, Paint()..color = Colors.white.withValues(alpha: .25 + rnd.nextDouble() * .4));
    }
    canvas.drawCircle(Offset(s.width * (.15 + rnd.nextDouble() * .25), s.height * .3), s.height * .09, Paint()..color = Colors.white.withValues(alpha: .85));
    double x = -8;
    final layers = [(0.0, .12), (1.0, .2)];
    for (final (layer, shade) in layers) {
      x = -10 - rnd.nextDouble() * 20;
      while (x < s.width) {
        final w = 26 + rnd.nextDouble() * 34;
        final h = s.height * (.28 + rnd.nextDouble() * (layer == 0 ? .38 : .26));
        final body = Paint()..color = Color.lerp(p[0], Colors.black, layer == 0 ? .35 : .6)!.withValues(alpha: layer == 0 ? .75 : 1);
        final r = Rect.fromLTWH(x, s.height - h, w, h);
        canvas.drawRect(r, body);
        if (layer == 1) {
          for (var wy = r.top + 8; wy < s.height - 8; wy += 11) {
            for (var wx = r.left + 6; wx < r.right - 6; wx += 9) {
              if (rnd.nextDouble() < .42) canvas.drawRect(Rect.fromLTWH(wx, wy, 4, 5), Paint()..color = const Color(0xFFFFE3A3).withValues(alpha: .55 + rnd.nextDouble() * .4));
            }
          }
        }
        x += w + rnd.nextDouble() * 6 + shade * 4;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ArtPainter o) => o.seed != seed || o.p != p;
}

class StarRow extends StatelessWidget {
  const StarRow(this.n, {super.key, this.size = 13, this.color = C.gold});
  final int n;
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < n; i++) Icon(Icons.star_rounded, size: size, color: color)]);
}

// ───────────────────────── Fields ─────────────────────────

/// A tappable form row: small label above, value below, optional icon.
class PickField extends StatelessWidget {
  const PickField({super.key, required this.label, required this.value, this.hint = 'Select', required this.onTap, this.icon, this.sub});
  final String label;
  final String? value, sub;
  final String hint;
  final VoidCallback onTap;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: .985,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            if (icon != null) ...[Icon(icon, size: 19, color: C.primary), const HGap(10)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: T.caption),
                const Gap(3),
                Text(value ?? hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title.copyWith(color: value == null ? C.faint : C.ink, fontWeight: FontWeight.w700)),
                if (sub != null) Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.caption),
              ]),
            ),
          ]),
        ),
      );
}

class Stepper2 extends StatelessWidget {
  const Stepper2({super.key, required this.value, required this.min, required this.max, required this.onChanged});
  final int value, min, max;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) {
    Widget b(IconData i, bool on, VoidCallback f) => Pressable(
          onTap: on ? f : null,
          haptic: true,
          child: Container(width: 36, height: 36, decoration: BoxDecoration(color: on ? C.tint : C.bg, shape: BoxShape.circle), child: Icon(i, size: 18, color: on ? C.primary : C.faint)),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      b(Icons.remove_rounded, value > min, () => onChanged(value - 1)),
      SizedBox(width: 38, child: Center(child: Text('$value', style: T.moneyOf(17)))),
      b(Icons.add_rounded, value < max, () => onChanged(value + 1)),
    ]);
  }
}

// ───────────────────────── Pickers ─────────────────────────

Future<Airport?> pickAirport(BuildContext context, {String title = 'Choose airport'}) =>
    showAppSheet<Airport>(context, builder: (_) => _LookupSheet<Airport>(title: title, hint: 'City, airport or code', path: '/travel/airports', parse: Airport.fromJson, row: (a) => (a.city, '${a.name} · ${a.code}', a.code)));

class CityPick {
  const CityPick(this.id, this.name, this.country);
  final String id, name, country;
}

Future<CityPick?> pickCity(BuildContext context) => showAppSheet<CityPick>(
    context,
    builder: (_) => _LookupSheet<CityPick>(title: 'Where to?', hint: 'Search a city', path: '/travel/cities', parse: (j) => CityPick('${j['id']}', '${j['name']}', '${j['country']}'), row: (c) => (c.name, c.country, '')));

class _LookupSheet<V> extends ConsumerStatefulWidget {
  const _LookupSheet({required this.title, required this.hint, required this.path, required this.parse, required this.row});
  final String title, hint, path;
  final V Function(Json) parse;
  final (String, String, String) Function(V) row;
  @override
  ConsumerState<_LookupSheet<V>> createState() => _LookupSheetState<V>();
}

class _LookupSheetState<V> extends ConsumerState<_LookupSheet<V>> {
  final _c = TextEditingController();
  Timer? _deb;
  List<V>? _items;
  String? _err;
  int _n = 0;
  @override
  void initState() {
    super.initState();
    _load('');
  }

  @override
  void dispose() {
    _deb?.cancel();
    _c.dispose();
    super.dispose();
  }

  Future<void> _load(String q) async {
    final n = ++_n;
    try {
      final r = await ref.read(apiProvider).get(widget.path, query: {'q': q});
      if (!mounted || n != _n) return;
      setState(() {
        _items = [for (final o in r['items'] as List) widget.parse(Map<String, dynamic>.from(o as Map))];
        _err = null;
      });
    } on ApiException catch (e) {
      if (mounted && n == _n) setState(() => _err = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SheetFrame(
      title: widget.title,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppTextField(controller: _c, hint: widget.hint, prefix: const Padding(padding: EdgeInsets.only(left: 14, right: 6), child: PhosphorIcon(PhosphorIconsRegular.magnifyingGlass, size: 18, color: C.faint)), onChanged: (v) {
          _deb?.cancel();
          _deb = Timer(const Duration(milliseconds: 250), () => _load(v.trim()));
        }),
        const Gap(8),
        if (_err != null)
          Padding(padding: const EdgeInsets.all(20), child: Text(_err!, style: T.small, textAlign: TextAlign.center))
        else if (_items == null)
          const Shimmer(child: Column(children: [Padding(padding: EdgeInsets.symmetric(vertical: 10), child: BoneRow(avatar: 38, trailing: false)), Padding(padding: EdgeInsets.symmetric(vertical: 10), child: BoneRow(avatar: 38, trailing: false)), Padding(padding: EdgeInsets.symmetric(vertical: 10), child: BoneRow(avatar: 38, trailing: false))]))
        else if (_items!.isEmpty)
          const Padding(padding: EdgeInsets.all(24), child: Text('No match. Try another spelling.', style: T.small, textAlign: TextAlign.center))
        else
          for (final it in _items!)
            Builder(builder: (_) {
              final (a, b, code) = widget.row(it);
              return Pressable(
                onTap: () => Navigator.pop(context, it),
                scale: .99,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    Container(width: 42, height: 42, alignment: Alignment.center, decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(12)), child: code.isEmpty ? const Icon(Icons.location_city_rounded, color: C.primary, size: 20) : Text(code, style: T.label.copyWith(color: C.primary, fontSize: 12))),
                    const HGap(12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: T.title), Text(b, style: T.small, maxLines: 1, overflow: TextOverflow.ellipsis)])),
                  ]),
                ),
              );
            }),
      ]),
    );
  }
}

/// Inline error block with retry, for failed searches.
class TravelError extends StatelessWidget {
  const TravelError(this.error, {super.key, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => EmptyState(
        icon: PhosphorIconsDuotone.network,
        title: 'Could not load results',
        message: error is ApiException ? (error as ApiException).message : 'Check your connection and try again.',
        actionLabel: 'Try again',
        onAction: onRetry,
      );
}

String naira0(num v) => '₦${NumberFormat('#,##0').format(v)}';
