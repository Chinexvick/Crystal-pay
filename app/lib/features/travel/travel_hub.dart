import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:crystal_pay/core/icons/phosphor.dart';

import '../../app/theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/inputs.dart';
import '../../core/widgets/motion.dart';
import 'travel_models.dart';
import 'travel_widgets.dart';

const _los = Airport('LOS', 'Lagos', 'Murtala Muhammed International', 'Nigeria');
const _abv = Airport('ABV', 'Abuja', 'Nnamdi Azikiwe International', 'Nigeria');
const _cabins = ['economy', 'premium', 'business'];
const _cabinNames = ['Economy', 'Premium', 'Business'];

/// Entry point for flights and hotels: one search card, two tabs.
class TravelHubScreen extends ConsumerStatefulWidget {
  const TravelHubScreen({super.key, this.tab = 0});
  final int tab;
  @override
  ConsumerState<TravelHubScreen> createState() => _TravelHubState();
}

class _TravelHubState extends ConsumerState<TravelHubScreen> {
  late int _tab = widget.tab;
  final _scroll = ScrollController();
  double _off = 0;

  // flights
  bool _round = false;
  Airport _from = _los, _to = _abv;
  DateTime _depart = DateTime.now().add(const Duration(days: 7));
  DateTime _return = DateTime.now().add(const Duration(days: 11));
  int _adults = 1, _cabin = 0;
  // hotels
  CityPick? _city;
  DateTime _in = DateTime.now().add(const Duration(days: 7));
  DateTime _out = DateTime.now().add(const Duration(days: 10));
  int _guests = 2;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => setState(() => _off = _scroll.offset));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _swap() => setState(() {
        final t = _from;
        _from = _to;
        _to = t;
      });

  Future<void> _date(bool dep) async {
    final d = await pickDay(context, initial: dep ? _depart : _return, first: dep ? DateTime.now() : _depart, help: dep ? 'Departure date' : 'Return date');
    if (d == null) return;
    setState(() {
      if (dep) {
        _depart = d;
        if (_return.isBefore(d)) _return = d.add(const Duration(days: 3));
      } else {
        _return = d;
      }
    });
  }

  Future<void> _stay(bool cin) async {
    final d = await pickDay(context, initial: cin ? _in : _out, first: cin ? DateTime.now() : _in.add(const Duration(days: 1)), help: cin ? 'Check-in' : 'Check-out');
    if (d == null) return;
    setState(() {
      if (cin) {
        _in = d;
        if (!_out.isAfter(d)) _out = d.add(const Duration(days: 2));
      } else {
        _out = d;
      }
    });
  }

  Future<void> _pax() async {
    await showAppSheet<void>(context, builder: (_) => StatefulBuilder(builder: (ctx, set) {
      return SheetFrame(
        title: 'Travellers and cabin',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Adults', style: T.title), Text('12 years and above', style: T.small)])),
            Stepper2(value: _adults, min: 1, max: 6, onChanged: (v) {
              setState(() => _adults = v);
              set(() {});
            }),
          ]),
          const Gap(20),
          Text('Cabin', style: T.label),
          const Gap(10),
          SegmentedToggle(options: _cabinNames, index: _cabin, onChanged: (i) {
            setState(() => _cabin = i);
            set(() {});
          }),
          const Gap(22),
          AppButton(label: 'Done', onPressed: () => Navigator.pop(ctx)),
        ]),
      );
    }));
  }

  Future<void> _guestsSheet() async {
    await showAppSheet<void>(context, builder: (_) => StatefulBuilder(builder: (ctx, set) {
      return SheetFrame(
        title: 'Guests',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Guests', style: T.title), Text('Across all rooms', style: T.small)])),
            Stepper2(value: _guests, min: 1, max: 8, onChanged: (v) {
              setState(() => _guests = v);
              set(() {});
            }),
          ]),
          const Gap(22),
          AppButton(label: 'Done', onPressed: () => Navigator.pop(ctx)),
        ]),
      );
    }));
  }

  void _searchFlights() {
    if (_from.code == _to.code) {
      showToast(context, 'Pick two different airports.', error: true);
      return;
    }
    final FlightQuery q = (_from.code, _to.code, iso(_depart), _round ? iso(_return) : null, _adults, _cabins[_cabin]);
    context.push('/travel/flights', extra: q);
  }

  void _searchHotels() {
    if (_city == null) {
      showToast(context, 'Choose where you are going first.', error: true);
      return;
    }
    final HotelQuery q = (_city!.id, iso(_in), iso(_out), _guests);
    context.push('/travel/hotels', extra: (q, _city!.name));
  }

  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(tripsProvider);
    return Scaffold(
      backgroundColor: C.bg,
      body: ListView(
        controller: _scroll,
        padding: EdgeInsets.zero,
        children: [
          Stack(clipBehavior: Clip.none, children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 232,
              child: DecoratedBox(
              decoration: const BoxDecoration(gradient: C.deepGradient),
              child: Stack(children: [
                Positioned(right: -30, top: 30 - _off * .3, child: Icon(Icons.flight_rounded, size: 190, color: Colors.white.withValues(alpha: .07))),
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 6, Sp.page, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Pressable(onTap: () => context.canPop() ? context.pop() : context.go('/home'), child: const SizedBox(width: 46, height: 46, child: Center(child: PhosphorIcon(PhosphorIconsBold.caretLeft, size: 21, color: Colors.white)))),
                        const Spacer(),
                        Pressable(
                          onTap: () => context.push('/travel/trips'),
                          child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(30)), child: Row(children: [const Icon(Icons.confirmation_number_outlined, size: 16, color: Colors.white), const HGap(6), Text('My trips', style: T.label.copyWith(color: Colors.white, fontSize: 12.5))])),
                        ),
                      ]),
                      const Gap(10),
                      Padding(padding: const EdgeInsets.only(left: 14), child: Text('Where to next?', style: T.display.copyWith(color: Colors.white, fontSize: 28))),
                      const Gap(4),
                      Padding(padding: const EdgeInsets.only(left: 14), child: Text('Book flights and stays from your wallet.', style: T.small.copyWith(color: Colors.white.withValues(alpha: .78)))),
                    ]),
                  ),
                ),
              ]),
            )),
            Padding(
              padding: const EdgeInsets.fromLTRB(Sp.page, 190, Sp.page, 0),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(24), boxShadow: softShadow(.14)),
                child: Column(children: [
                  SegmentedToggle(options: const ['Flights', 'Hotels'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
                  const Gap(14),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: _tab == 0 ? _flightForm() : _hotelForm(), transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c)),
                  ),
                ]),
              ),
            ),
          ]),
          const Gap(22),
          ...[
            const SectionHeader('Popular right now'),
            _popular(),
            const Gap(22),
            SectionHeader('Your trips', action: trips.value?.isNotEmpty == true ? 'See all' : null, onAction: () => context.push('/travel/trips')),
            trips.when(
              loading: () => const Padding(padding: EdgeInsets.symmetric(horizontal: Sp.page), child: Shimmer(child: BoneCard(child: BoneRow()))),
              error: (_, _) => const SizedBox.shrink(),
              data: (l) => l.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Sp.page),
                      child: AppCard(child: Row(children: [const Icon(Icons.luggage_rounded, color: C.faint), const HGap(12), Expanded(child: Text('Your confirmed flights and hotels will show up here.', style: T.small))])),
                    )
                  : Padding(padding: const EdgeInsets.symmetric(horizontal: Sp.page), child: Column(children: [for (final t in l.take(2)) Padding(padding: const EdgeInsets.only(bottom: 10), child: TripRow(t))])),
            ),
            const Gap(32),
          ],
        ],
      ),
    );
  }

  Widget _flightForm() => Column(key: const ValueKey('f'), children: [
        Row(children: [
          Expanded(child: _tripType('One way', !_round, () => setState(() => _round = false))),
          const HGap(8),
          Expanded(child: _tripType('Round trip', _round, () => setState(() => _round = true))),
        ]),
        const Gap(12),
        Stack(alignment: Alignment.centerRight, children: [
          Column(children: [
            PickField(label: 'From', value: '${_from.city} (${_from.code})', sub: _from.name, icon: Icons.flight_takeoff_rounded, onTap: () async {
              final a = await pickAirport(context, title: 'Flying from');
              if (a != null) setState(() => _from = a);
            }),
            const Gap(8),
            PickField(label: 'To', value: '${_to.city} (${_to.code})', sub: _to.name, icon: Icons.flight_land_rounded, onTap: () async {
              final a = await pickAirport(context, title: 'Flying to');
              if (a != null) setState(() => _to = a);
            }),
          ]),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Pressable(onTap: _swap, haptic: true, child: Container(width: 38, height: 38, decoration: BoxDecoration(color: C.surface, shape: BoxShape.circle, border: Border.all(color: C.border), boxShadow: softShadow(.08)), child: const Icon(Icons.swap_vert_rounded, size: 20, color: C.primary))),
          ),
        ]),
        const Gap(8),
        Row(children: [
          Expanded(child: PickField(label: 'Depart', value: dayFmt.format(_depart), onTap: () => _date(true), icon: Icons.calendar_today_rounded)),
          if (_round) ...[const HGap(8), Expanded(child: PickField(label: 'Return', value: dayFmt.format(_return), onTap: () => _date(false), icon: Icons.event_repeat_rounded))],
        ]),
        const Gap(8),
        PickField(label: 'Travellers · Cabin', value: '$_adults ${_adults == 1 ? 'adult' : 'adults'} · ${_cabinNames[_cabin]}', onTap: _pax, icon: Icons.person_outline_rounded),
        const Gap(16),
        AppButton(label: 'Search flights', icon: PhosphorIconsRegular.magnifyingGlass, onPressed: _searchFlights),
      ]);

  Widget _hotelForm() => Column(key: const ValueKey('h'), children: [
        PickField(label: 'Destination', value: _city?.name, hint: 'Where are you going?', sub: _city?.country, icon: Icons.location_on_outlined, onTap: () async {
          final c = await pickCity(context);
          if (c != null) setState(() => _city = c);
        }),
        const Gap(8),
        Row(children: [
          Expanded(child: PickField(label: 'Check-in', value: dayFmt.format(_in), onTap: () => _stay(true), icon: Icons.login_rounded)),
          const HGap(8),
          Expanded(child: PickField(label: 'Check-out', value: dayFmt.format(_out), onTap: () => _stay(false), icon: Icons.logout_rounded)),
        ]),
        const Gap(8),
        PickField(label: 'Guests', value: '$_guests ${_guests == 1 ? 'guest' : 'guests'} · ${_out.difference(_in).inDays} ${_out.difference(_in).inDays == 1 ? 'night' : 'nights'}', onTap: _guestsSheet, icon: Icons.people_outline_rounded),
        const Gap(16),
        AppButton(label: 'Search hotels', icon: PhosphorIconsRegular.magnifyingGlass, onPressed: _searchHotels),
      ]);

  Widget _tripType(String t, bool on, VoidCallback f) => Pressable(
        onTap: f,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? C.tint : Colors.transparent, borderRadius: BorderRadius.circular(30), border: Border.all(color: on ? C.primary.withValues(alpha: .4) : C.border)),
          child: Text(t, style: T.label.copyWith(color: on ? C.primary : C.muted, fontSize: 12.5)),
        ),
      );

  Widget _popular() {
    final routes = <(String, String, String, String)>[('LOS', 'ABV', 'Lagos', 'Abuja'), ('LOS', 'PHC', 'Lagos', 'Port Harcourt'), ('ABV', 'LOS', 'Abuja', 'Lagos'), ('LOS', 'LHR', 'Lagos', 'London'), ('LOS', 'DXB', 'Lagos', 'Dubai')];
    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Sp.page),
        itemCount: routes.length,
        separatorBuilder: (_, _) => const HGap(10),
        itemBuilder: (_, i) {
          final r = routes[i];
          return Pressable(
            onTap: () {
              final FlightQuery q = (r.$1, r.$2, iso(DateTime.now().add(const Duration(days: 7))), null, 1, 'economy');
              context.push('/travel/flights', extra: q);
            },
            child: Container(
              width: 158,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.border)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Row(children: [Text(r.$1, style: T.moneyOf(16)), const HGap(6), const Icon(Icons.arrow_right_alt_rounded, size: 20, color: C.primary), const HGap(6), Text(r.$2, style: T.moneyOf(16))]),
                const Gap(4),
                Text('${r.$3} to ${r.$4}', style: T.small, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// One booking in a list: icon, title, subtitle and status.
class TripRow extends StatelessWidget {
  const TripRow(this.t, {super.key});
  final Trip t;
  @override
  Widget build(BuildContext context) => AppCard(
        onTap: () => context.push('/travel/trip/${t.id}'),
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Container(width: 46, height: 46, decoration: BoxDecoration(color: t.isFlight ? C.tint : C.goldTint, borderRadius: BorderRadius.circular(14)), child: Icon(t.isFlight ? Icons.flight_rounded : Icons.apartment_rounded, color: t.isFlight ? C.primary : C.gold, size: 22)),
          const HGap(12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t.isFlight ? t.subtitle.split(' · ').first : t.title.replaceFirst('Hotel · ', ''), style: T.title, maxLines: 1, overflow: TextOverflow.ellipsis), const Gap(2), Text(t.isFlight ? '${dayFmt.format(t.start)} · ${t.reference}' : t.subtitle, style: T.small, maxLines: 1, overflow: TextOverflow.ellipsis)])),
          const HGap(8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(naira0(t.amount), style: T.money),
            const Gap(4),
            Text(t.confirmed ? 'Confirmed' : 'Cancelled', style: T.caption.copyWith(color: t.confirmed ? C.success : C.error, fontWeight: FontWeight.w800)),
          ]),
        ]),
      );
}
