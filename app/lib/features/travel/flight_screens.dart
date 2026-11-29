import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:crystal_pay/core/icons/phosphor.dart';

import '../../app/theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/motion.dart';
import '../../data/account.dart';
import '../../data/state.dart';
import 'travel_models.dart';
import 'travel_pay.dart';
import 'travel_widgets.dart';

// ───────────────────────── Results ─────────────────────────

class FlightResultsScreen extends ConsumerStatefulWidget {
  const FlightResultsScreen({super.key, required this.query});
  final FlightQuery query;
  @override
  ConsumerState<FlightResultsScreen> createState() => _FlightResultsState();
}

class _FlightResultsState extends ConsumerState<FlightResultsScreen> {
  int _sort = 0;

  @override
  Widget build(BuildContext context) {
    final q = widget.query;
    final res = ref.watch(flightSearchProvider(q));
    final d = DateTime.parse(q.$3);
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppTopBar(title: '${q.$1}  →  ${q.$2}', divider: false),
      body: Column(children: [
        Container(
          color: C.surface,
          padding: const EdgeInsets.fromLTRB(Sp.page, 0, Sp.page, 12),
          child: Row(children: [
            const Icon(Icons.calendar_today_rounded, size: 14, color: C.muted),
            const HGap(6),
            Expanded(child: Text('${dayFmt.format(d)}${q.$4 != null ? '  –  ${dayFmt.format(DateTime.parse(q.$4!))}' : ''}  ·  ${q.$5} ${q.$5 == 1 ? 'adult' : 'adults'}  ·  ${q.$6[0].toUpperCase()}${q.$6.substring(1)}', style: T.small, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
        ),
        const HairDivider(),
        const Gap(12),
        ChipRow(items: const ['Cheapest', 'Fastest', 'Earliest'], index: _sort, onChanged: (i) => setState(() => _sort = i)),
        const Gap(8),
        Expanded(
          child: res.when(
            loading: () => const _FlightSkeleton(),
            error: (e, _) => TravelError(e, onRetry: () => ref.invalidate(flightSearchProvider(q))),
            data: (list) {
              if (list.isEmpty) return const EmptyState(icon: PhosphorIconsDuotone.magnifyingGlass, title: 'No flights found', message: 'Try different dates or a nearby airport.');
              final l = [...list];
              switch (_sort) {
                case 0:
                  l.sort((a, b) => a.total.compareTo(b.total));
                case 1:
                  l.sort((a, b) => a.legs.first.minutes.compareTo(b.legs.first.minutes));
                default:
                  l.sort((a, b) => a.legs.first.from.time.compareTo(b.legs.first.from.time));
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(Sp.page, 6, Sp.page, 28),
                itemCount: l.length,
                separatorBuilder: (_, _) => const Gap(12),
                itemBuilder: (_, i) => Reveal(index: i, child: FlightCard(l[i], best: i == 0 && _sort == 0, onTap: () => context.push('/travel/flights/book', extra: l[i]))),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _FlightSkeleton extends StatelessWidget {
  const _FlightSkeleton();
  @override
  Widget build(BuildContext context) => Shimmer(
        child: ListView.separated(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(Sp.page, 6, Sp.page, 28),
          itemCount: 5,
          separatorBuilder: (_, _) => const Gap(12),
          itemBuilder: (_, _) => const BoneCard(
            padding: EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Bone(h: 40, r: 13, w: 40), SizedBox(width: 10), Bone(w: 110, h: 13), Spacer(), Bone(w: 60, h: 20, r: 20)]),
              SizedBox(height: 18),
              Row(children: [Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bone(w: 54, h: 20), SizedBox(height: 6), Bone(w: 34, h: 11)]), SizedBox(width: 18), Expanded(child: Bone(h: 6, r: 3)), SizedBox(width: 18), Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Bone(w: 54, h: 20), SizedBox(height: 6), Bone(w: 34, h: 11)])]),
              SizedBox(height: 16),
              Row(children: [Bone(w: 90, h: 12), Spacer(), Bone(w: 86, h: 22)]),
            ]),
          ),
        ),
      );
}

class FlightCard extends StatelessWidget {
  const FlightCard(this.o, {super.key, this.onTap, this.best = false});
  final FlightOffer o;
  final VoidCallback? onTap;
  final bool best;
  @override
  Widget build(BuildContext context) {
    final first = o.legs.first;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          AirlineMark(first.airlineCode, size: 38),
          const HGap(10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(first.airline, style: T.title.copyWith(fontSize: 14.5), maxLines: 1, overflow: TextOverflow.ellipsis), Text(first.flightNo, style: T.caption)])),
          if (best) const Tag('Best price', bg: C.successTint, fg: C.success) else if (o.refundable) const Tag('Refundable', bg: C.tint, fg: C.primary),
        ]),
        const Gap(16),
        for (var i = 0; i < o.legs.length; i++) ...[if (i > 0) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: HairDivider()), LegLine(o.legs[i])],
        const Gap(14),
        Container(height: 1, color: C.border),
        const Gap(12),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(o.baggage, style: T.small),
            if (o.seatsLeft <= 4) Text('${o.seatsLeft} seats left', style: T.caption.copyWith(color: C.pending, fontWeight: FontWeight.w800)),
          ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(naira0(o.total), style: T.moneyOf(20, color: C.primary)),
            Text(o.adults > 1 ? '${naira0(o.perAdult)} each' : 'per person', style: T.caption),
          ]),
        ]),
      ]),
    );
  }
}

// ───────────────────────── Booking ─────────────────────────

class _PaxForm {
  final first = TextEditingController();
  final last = TextEditingController();
  int gender = 0; // 0 male, 1 female
  DateTime? dob;
  void dispose() {
    first.dispose();
    last.dispose();
  }
}

class FlightBookScreen extends ConsumerStatefulWidget {
  const FlightBookScreen({super.key, required this.offer});
  final FlightOffer offer;
  @override
  ConsumerState<FlightBookScreen> createState() => _FlightBookState();
}

class _FlightBookState extends ConsumerState<FlightBookScreen> {
  late final List<_PaxForm> _pax = List.generate(widget.offer.adults, (_) => _PaxForm());
  late final TextEditingController _phone = TextEditingController(text: ref.read(accountProvider).phone);
  List<String> _seats = [];
  bool _busy = false;

  @override
  void dispose() {
    for (final p in _pax) {
      p.dispose();
    }
    _phone.dispose();
    super.dispose();
  }

  Future<void> _seatMap() async {
    final r = await showAppSheet<List<String>>(context, builder: (_) => SeatMapSheet(offer: widget.offer, selected: _seats));
    if (r != null) setState(() => _seats = r);
  }

  Future<void> _pay() async {
    FocusScope.of(context).unfocus();
    for (var i = 0; i < _pax.length; i++) {
      final p = _pax[i];
      if (p.first.text.trim().length < 2 || p.last.text.trim().length < 2 || p.dob == null) {
        showToast(context, 'Fill in passenger ${i + 1}: first name, last name and date of birth.', error: true);
        return;
      }
    }
    if (_phone.text.replaceAll(RegExp(r'\D'), '').length < 10) {
      showToast(context, 'Enter a phone number the airline can reach.', error: true);
      return;
    }
    setState(() => _busy = true);
    final t = await payForTravel(context, ref, path: '/travel/flights/book', amount: widget.offer.total, body: {
      'token': widget.offer.token,
      'phone': _phone.text.trim(),
      'seats': _seats,
      'passengers': [for (final p in _pax) {'title': p.gender == 0 ? 'Mr' : 'Ms', 'gender': p.gender == 0 ? 'm' : 'f', 'dob': iso(p.dob!), 'firstName': p.first.text.trim(), 'lastName': p.last.text.trim()}],
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (t != null) openTrip(context, t);
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.offer;
    final bal = ref.watch(walletProvider).balance;
    return Scaffold(
      backgroundColor: C.bg,
      appBar: const AppTopBar(title: 'Review and book'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Sp.page, 8, Sp.page, 32),
        children: [
          Reveal(
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(gradient: C.deepGradient, borderRadius: BorderRadius.circular(22)),
              child: Column(children: [
                Row(children: [AirlineMark(o.legs.first.airlineCode, size: 34, onDark: true), const HGap(10), Expanded(child: Text('${o.legs.first.airline} · ${o.legs.first.flightNo}', style: T.title.copyWith(color: Colors.white))), Text(dayFmt.format(o.legs.first.from.time), style: T.small.copyWith(color: Colors.white70))]),
                const Gap(18),
                for (var i = 0; i < o.legs.length; i++) ...[if (i > 0) const Gap(16), LegLine(o.legs[i], light: true)],
              ]),
            ),
          ),
          const Gap(12),
          Reveal(index: 1, child: AppCard(child: Column(children: [_info(Icons.luggage_outlined, 'Baggage', o.baggage), const Gap(10), _info(Icons.event_available_outlined, 'Cancellation', o.refundable ? 'Free until 24 hours before departure' : 'Non-refundable'), const Gap(10), _info(Icons.airline_seat_recline_normal_outlined, 'Cabin', '${o.cabin[0].toUpperCase()}${o.cabin.substring(1)}')]))),
          const Gap(22),
          const Text('Passengers', style: T.h3),
          const Gap(4),
          Text('Enter names exactly as they appear on the ID or passport.', style: T.small),
          const Gap(12),
          for (var i = 0; i < _pax.length; i++) Padding(padding: const EdgeInsets.only(bottom: 12), child: Reveal(index: i + 2, child: _paxCard(i))),
          const Gap(10),
          AppTextField(controller: _phone, label: 'Contact phone', keyboard: TextInputType.phone, formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))], maxLength: 16),
          const Gap(18),
          PickField(label: 'Seats', value: _seats.isEmpty ? null : _seats.join(', '), hint: 'Choose seats (optional)', icon: Icons.event_seat_outlined, onTap: _seatMap),
          const Gap(22),
          AppCard(
            color: C.surface,
            child: Column(children: [
              KvRow('Fare × ${o.adults}', naira0(o.total)),
              const KvRow('Taxes and airport charges', 'Included'),
              const HairDivider(),
              KvRow('Total', naira0(o.total), bold: true),
              KvRow('Wallet balance', naira0(bal), valueColor: bal >= o.total ? C.muted : C.error),
            ]),
          ),
          const Gap(18),
          AppButton(label: 'Pay ${naira0(o.total)}', loading: _busy, onPressed: _pay),
          if (bal < o.total) ...[
            const Gap(10),
            AppButton(label: 'Add money', kind: BtnKind.soft, onPressed: () => context.push('/wallet/add')),
          ],
        ],
      ),
    );
  }

  Widget _info(IconData i, String k, String v) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(i, size: 18, color: C.primary), const HGap(10), SizedBox(width: 92, child: Text(k, style: T.small)), Expanded(child: Text(v, style: T.bodyM, textAlign: TextAlign.right))]);

  Widget _paxCard(int i) {
    final p = _pax[i];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Passenger ${i + 1}', style: T.label.copyWith(color: C.primary)),
        const Gap(12),
        SegmentedToggle(options: const ['Male', 'Female'], index: p.gender, onChanged: (v) => setState(() => p.gender = v)),
        const Gap(12),
        AppTextField(controller: p.first, label: 'First name', maxLength: 40, formatters: [FilteringTextInputFormatter.allow(RegExp(r"[A-Za-z' -]"))]),
        const Gap(10),
        AppTextField(controller: p.last, label: 'Last name', maxLength: 40, formatters: [FilteringTextInputFormatter.allow(RegExp(r"[A-Za-z' -]"))]),
        const Gap(10),
        PickField(label: 'Date of birth', value: p.dob == null ? null : DateFormatX.long(p.dob!), hint: 'Select date', icon: Icons.cake_outlined, onTap: () async {
          final d = await showDatePicker(context: context, initialDate: p.dob ?? DateTime(1995, 1, 1), firstDate: DateTime(1920), lastDate: DateTime.now(), helpText: 'Date of birth');
          if (d != null) setState(() => p.dob = d);
        }),
      ]),
    );
  }
}

class DateFormatX {
  static String long(DateTime d) => '${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.year}';
}

// ───────────────────────── Seat map ─────────────────────────

class SeatMapSheet extends StatefulWidget {
  const SeatMapSheet({super.key, required this.offer, required this.selected});
  final FlightOffer offer;
  final List<String> selected;
  @override
  State<SeatMapSheet> createState() => _SeatMapState();
}

class _SeatMapState extends State<SeatMapSheet> {
  late final List<String> _sel = [...widget.selected];
  static const _cols = ['A', 'B', 'C', 'D', 'E', 'F'];
  static const _rows = 22;
  late final Set<String> _taken = _buildTaken();

  Set<String> _buildTaken() {
    var h = widget.offer.id.codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0x7fffffff);
    final s = <String>{};
    for (var r = 1; r <= _rows; r++) {
      for (final c in _cols) {
        h = (h * 1103515245 + 12345) & 0x7fffffff;
        if (h % 100 < 38) s.add('$r$c');
      }
    }
    return s;
  }

  void _tap(String id) {
    if (_taken.contains(id)) return;
    setState(() {
      if (_sel.contains(id)) {
        _sel.remove(id);
      } else if (_sel.length < widget.offer.adults) {
        _sel.add(id);
        HapticFeedback.selectionClick();
      } else {
        _sel.removeAt(0);
        _sel.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return SizedBox(
      height: h * .86,
      child: SheetFrame(
        title: 'Choose seats',
        padding: EdgeInsets.zero,
        child: SizedBox(
          height: h * .86 - 90,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Sp.page),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [_key(C.surface, C.border, 'Free'), _key(C.primary, C.primary, 'Yours'), _key(const Color(0xFFE7E3F1), const Color(0xFFE7E3F1), 'Taken')]),
            ),
            const Gap(8),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(Sp.page, 8, Sp.page, 12),
                itemCount: _rows + 1,
                itemBuilder: (_, i) {
                  if (i == 0) return Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [for (var k = 0; k < 7; k++) Expanded(child: Center(child: Text(k == 3 ? '' : _cols[k > 3 ? k - 1 : k], style: T.caption)))]));
                  final r = i;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      for (var k = 0; k < 7; k++)
                        Expanded(
                          child: k == 3
                              ? Center(child: Text('$r', style: T.caption))
                              : Center(child: _seat('$r${_cols[k > 3 ? k - 1 : k]}')),
                        ),
                    ]),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(Sp.page, 12, Sp.page, 14),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.border))),
              child: Row(children: [
                Expanded(child: Text(_sel.isEmpty ? 'Pick ${widget.offer.adults} ${widget.offer.adults == 1 ? 'seat' : 'seats'}' : _sel.join(', '), style: T.title)),
                AppButton(label: 'Confirm', expand: false, small: true, onPressed: () => Navigator.pop(context, _sel)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _key(Color fill, Color line, String t) => Row(children: [Container(width: 18, height: 18, decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(5), border: Border.all(color: line))), const HGap(6), Text(t, style: T.small)]);

  Widget _seat(String id) {
    final taken = _taken.contains(id), on = _sel.contains(id);
    return Pressable(
      onTap: taken ? null : () => _tap(id),
      scale: .9,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: on ? C.primary : (taken ? const Color(0xFFE7E3F1) : C.surface), borderRadius: BorderRadius.circular(10), border: Border.all(color: on ? C.primary : (taken ? const Color(0xFFE7E3F1) : C.border), width: 1.3)),
        child: on ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : (taken ? const Icon(Icons.close_rounded, size: 14, color: Color(0xFFB9B2CF)) : null),
      ),
    );
  }
}
