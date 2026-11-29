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

class HotelResultsScreen extends ConsumerStatefulWidget {
  const HotelResultsScreen({super.key, required this.query, required this.cityName});
  final HotelQuery query;
  final String cityName;
  @override
  ConsumerState<HotelResultsScreen> createState() => _HotelResultsState();
}

class _HotelResultsState extends ConsumerState<HotelResultsScreen> {
  int _sort = 0;
  @override
  Widget build(BuildContext context) {
    final q = widget.query;
    final res = ref.watch(hotelSearchProvider(q));
    final a = DateTime.parse(q.$2), b = DateTime.parse(q.$3);
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppTopBar(title: 'Stays in ${widget.cityName}'),
      body: Column(children: [
        Container(
          color: C.surface,
          padding: const EdgeInsets.fromLTRB(Sp.page, 0, Sp.page, 12),
          child: Row(children: [
            const Icon(Icons.calendar_today_rounded, size: 14, color: C.muted),
            const HGap(6),
            Expanded(child: Text('${shortDay.format(a)} – ${shortDay.format(b)}  ·  ${b.difference(a).inDays} ${b.difference(a).inDays == 1 ? 'night' : 'nights'}  ·  ${q.$4} ${q.$4 == 1 ? 'guest' : 'guests'}', style: T.small)),
          ]),
        ),
        const HairDivider(),
        const Gap(12),
        ChipRow(items: const ['Recommended', 'Lowest price', 'Top rated', '5 star'], index: _sort, onChanged: (i) => setState(() => _sort = i)),
        const Gap(8),
        Expanded(
          child: res.when(
            loading: () => const _HotelSkeleton(),
            error: (e, _) => TravelError(e, onRetry: () => ref.invalidate(hotelSearchProvider(q))),
            data: (list) {
              var l = [...list];
              switch (_sort) {
                case 1:
                  l.sort((x, y) => x.fromPrice.compareTo(y.fromPrice));
                case 2:
                  l.sort((x, y) => y.rating.compareTo(x.rating));
                case 3:
                  l = l.where((h) => h.stars == 5).toList();
              }
              if (l.isEmpty) return const EmptyState(icon: PhosphorIconsDuotone.magnifyingGlass, title: 'No stays match', message: 'Try a different filter or other dates.');
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(Sp.page, 6, Sp.page, 28),
                itemCount: l.length,
                separatorBuilder: (_, _) => const Gap(14),
                itemBuilder: (_, i) => Reveal(index: i, child: HotelCard(l[i], onTap: () => context.push('/travel/hotels/detail', extra: (l[i], q)))),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _HotelSkeleton extends StatelessWidget {
  const _HotelSkeleton();
  @override
  Widget build(BuildContext context) => Shimmer(
        child: ListView.separated(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(Sp.page, 6, Sp.page, 28),
          itemCount: 4,
          separatorBuilder: (_, _) => const Gap(14),
          itemBuilder: (_, _) => Container(
            decoration: BoxDecoration(color: C.surface, borderRadius: R.cardR, border: Border.all(color: C.border)),
            clipBehavior: Clip.antiAlias,
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Bone(h: 150, r: 0),
              Padding(
                padding: EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bone(w: 170, h: 16), SizedBox(height: 8), Bone(w: 110, h: 11), SizedBox(height: 14), Row(children: [Bone(w: 70, h: 22, r: 11), SizedBox(width: 6), Bone(w: 70, h: 22, r: 11), Spacer(), Bone(w: 80, h: 20)])]),
              ),
            ]),
          ),
        ),
      );
}

class HotelCard extends StatelessWidget {
  const HotelCard(this.h, {super.key, this.onTap});
  final Hotel h;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final seed = h.id.hashCode & 0xffff;
    return Pressable(
      onTap: onTap,
      scale: .985,
      child: Container(
        decoration: BoxDecoration(color: C.surface, borderRadius: R.cardR, border: Border.all(color: C.border), boxShadow: softShadow(.05)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            HotelArt(tone: h.tone, seed: seed),
            Positioned(left: 12, top: 12, child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: Colors.black.withValues(alpha: .35), borderRadius: BorderRadius.circular(20)), child: StarRow(h.stars, size: 12))),
            Positioned(right: 12, top: 12, child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)), child: Text(h.rating.toStringAsFixed(1), style: T.label.copyWith(color: C.primary, fontSize: 12.5)))),
          ]),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(h.name, style: T.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
              const Gap(3),
              Row(children: [const Icon(Icons.location_on_outlined, size: 14, color: C.muted), const HGap(3), Expanded(child: Text('${h.area} · ${h.distanceKm.toStringAsFixed(1)} km from centre', style: T.small, maxLines: 1, overflow: TextOverflow.ellipsis))]),
              const Gap(12),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(child: Wrap(spacing: 6, runSpacing: 6, children: [for (final a in h.amenities.take(3)) Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(20)), child: Text(a, style: T.caption.copyWith(color: C.muted)))])),
                const HGap(10),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(naira0(h.fromPrice), style: T.moneyOf(18, color: C.primary)), Text('per night', style: T.caption)]),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ───────────────────────── Detail ─────────────────────────

class HotelDetailScreen extends ConsumerWidget {
  const HotelDetailScreen({super.key, required this.hotel, required this.query});
  final Hotel hotel;
  final HotelQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final det = ref.watch(hotelDetailProvider((hotel.id, query.$2, query.$3, query.$4)));
    final seed = hotel.id.hashCode & 0xffff;
    return Scaffold(
      backgroundColor: C.bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 270,
            backgroundColor: C.primaryDark,
            surfaceTintColor: Colors.transparent,
            leading: Padding(padding: const EdgeInsets.all(8), child: Pressable(onTap: () => context.pop(), child: Container(decoration: BoxDecoration(color: Colors.white.withValues(alpha: .9), shape: BoxShape.circle), child: const Icon(Icons.arrow_back_rounded, color: C.ink, size: 21)))),
            flexibleSpace: LayoutBuilder(builder: (context, c) {
              final top = MediaQuery.paddingOf(context).top + kToolbarHeight;
              final t = ((c.maxHeight - top) / (270 - top)).clamp(0.0, 1.0);
              return FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                titlePadding: const EdgeInsetsDirectional.only(start: 56, bottom: 14, end: 16),
                title: Opacity(opacity: 1 - t, child: Text(hotel.name, style: T.h3.copyWith(color: Colors.white, fontSize: 16))),
                background: Stack(fit: StackFit.expand, children: [
                  HotelArt(tone: hotel.tone, seed: seed, height: 400),
                  const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x66000000), Color(0x00000000), Color(0x55000000)]))),
                ]),
              );
            }),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Sp.page, 18, Sp.page, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Reveal(child: Row(children: [StarRow(hotel.stars, size: 16), const Spacer(), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: C.primary, borderRadius: BorderRadius.circular(10)), child: Text(hotel.rating.toStringAsFixed(1), style: T.label.copyWith(color: Colors.white))), const HGap(8), Text('${hotel.reviews} reviews', style: T.small)])),
                const Gap(8),
                Reveal(index: 1, child: Text(hotel.name, style: T.h1)),
                const Gap(4),
                Reveal(index: 1, child: Row(children: [const Icon(Icons.location_on_outlined, size: 16, color: C.muted), const HGap(4), Text('${hotel.area}, ${hotel.city}', style: T.small)])),
                const Gap(16),
                Reveal(index: 2, child: Text(hotel.description, style: T.body.copyWith(color: C.muted, height: 1.55))),
                const Gap(22),
                const Text('What this place offers', style: T.h3),
                const Gap(12),
                Wrap(spacing: 8, runSpacing: 8, children: [for (final a in hotel.amenities) Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.border)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(_amenityIcon(a), size: 16, color: C.primary), const HGap(6), Text(a, style: T.smallM.copyWith(color: C.ink))]))]),
                const Gap(26),
                Row(children: [const Text('Choose a room', style: T.h3), const Spacer(), Text('${hotel.nights} ${hotel.nights == 1 ? 'night' : 'nights'}', style: T.small)]),
                const Gap(12),
              ]),
            ),
          ),
          det.when(
            loading: () => const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(Sp.page, 0, Sp.page, 40), child: Shimmer(child: Column(children: [BoneCard(padding: EdgeInsets.all(16), child: _RoomBone()), SizedBox(height: 12), BoneCard(padding: EdgeInsets.all(16), child: _RoomBone())])))),
            error: (e, _) => SliverToBoxAdapter(child: TravelError(e, onRetry: () => ref.invalidate(hotelDetailProvider((hotel.id, query.$2, query.$3, query.$4))))),
            data: (d) => SliverPadding(
              padding: const EdgeInsets.fromLTRB(Sp.page, 0, Sp.page, 36),
              sliver: SliverList.separated(
                itemCount: d.rooms.length,
                separatorBuilder: (_, _) => const Gap(12),
                itemBuilder: (_, i) => Reveal(index: i, child: _RoomCard(d.rooms[i], hotel.nights, onSelect: () => context.push('/travel/hotels/book', extra: (d, d.rooms[i])))),
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _amenityIcon(String a) {
    final s = a.toLowerCase();
    if (s.contains('wi-fi')) return Icons.wifi_rounded;
    if (s.contains('pool')) return Icons.pool_rounded;
    if (s.contains('gym')) return Icons.fitness_center_rounded;
    if (s.contains('spa')) return Icons.spa_outlined;
    if (s.contains('restaurant') || s.contains('breakfast')) return Icons.restaurant_rounded;
    if (s.contains('bar')) return Icons.local_bar_outlined;
    if (s.contains('shuttle')) return Icons.airport_shuttle_outlined;
    if (s.contains('air')) return Icons.ac_unit_rounded;
    if (s.contains('generator') || s.contains('power')) return Icons.bolt_rounded;
    if (s.contains('desk')) return Icons.support_agent_rounded;
    if (s.contains('conference')) return Icons.groups_outlined;
    return Icons.check_circle_outline_rounded;
  }
}

class _RoomBone extends StatelessWidget {
  const _RoomBone();
  @override
  Widget build(BuildContext context) => const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Bone(w: 140, h: 15), SizedBox(height: 8), Bone(w: 190, h: 11), SizedBox(height: 16), Row(children: [Bone(w: 90, h: 20), Spacer(), Bone(w: 90, h: 38, r: 19)])]);
}

class _RoomCard extends StatelessWidget {
  const _RoomCard(this.r, this.nights, {required this.onSelect});
  final Room r;
  final int nights;
  final VoidCallback onSelect;
  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text(r.name, style: T.h3)), Text('Sleeps ${r.sleeps}', style: T.small)]),
          const Gap(8),
          Wrap(spacing: 14, runSpacing: 4, children: [
            _line(Icons.free_breakfast_outlined, r.board, C.muted),
            _line(r.refundable ? Icons.event_available_outlined : Icons.block_rounded, r.refundable ? 'Free cancellation' : 'Non-refundable', r.refundable ? C.success : C.pending),
          ]),
          const Gap(16),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(naira0(r.total), style: T.moneyOf(20, color: C.primary)), Text('${naira0(r.perNight)} × $nights ${nights == 1 ? 'night' : 'nights'}', style: T.caption)])),
            AppButton(label: 'Select', expand: false, small: true, onPressed: onSelect),
          ]),
        ]),
      );

  Widget _line(IconData i, String t, Color c) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 15, color: c), const HGap(5), Text(t, style: T.smallM.copyWith(color: c))]);
}

// ───────────────────────── Booking ─────────────────────────

class HotelBookScreen extends ConsumerStatefulWidget {
  const HotelBookScreen({super.key, required this.detail, required this.room});
  final HotelDetail detail;
  final Room room;
  @override
  ConsumerState<HotelBookScreen> createState() => _HotelBookState();
}

class _HotelBookState extends ConsumerState<HotelBookScreen> {
  late final _first = TextEditingController(text: ref.read(accountProvider).firstName);
  late final _last = TextEditingController(text: ref.read(accountProvider).lastName);
  late final _phone = TextEditingController(text: ref.read(accountProvider).phone);
  final _req = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _phone.dispose();
    _req.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    FocusScope.of(context).unfocus();
    if (_first.text.trim().length < 2 || _last.text.trim().length < 2) {
      showToast(context, 'Enter the name the room should be booked under.', error: true);
      return;
    }
    if (_phone.text.replaceAll(RegExp(r'\D'), '').length < 10) {
      showToast(context, 'Enter a phone number the hotel can reach.', error: true);
      return;
    }
    setState(() => _busy = true);
    final t = await payForTravel(context, ref, path: '/travel/hotels/book', amount: widget.room.total, body: {
      'token': widget.room.token,
      'guest': {'firstName': _first.text.trim(), 'lastName': _last.text.trim(), 'phone': _phone.text.trim(), 'requests': _req.text.trim()},
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (t != null) openTrip(context, t);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.detail, h = d.hotel, r = widget.room;
    final bal = ref.watch(walletProvider).balance;
    final a = DateTime.parse(d.checkIn), b = DateTime.parse(d.checkOut);
    return Scaffold(
      backgroundColor: C.bg,
      appBar: const AppTopBar(title: 'Confirm your stay'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Sp.page, 8, Sp.page, 32),
        children: [
          Reveal(
            child: Container(
              decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: C.border)),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                HotelArt(tone: h.tone, seed: h.id.hashCode & 0xffff, height: 110),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Expanded(child: Text(h.name, style: T.h3)), StarRow(h.stars, size: 13)]),
                    const Gap(2),
                    Text('${h.area}, ${h.city}', style: T.small),
                    const Gap(14),
                    Row(children: [
                      Expanded(child: _date('Check-in', a)),
                      Container(width: 1, height: 38, color: C.border),
                      Expanded(child: Padding(padding: const EdgeInsets.only(left: 16), child: _date('Check-out', b))),
                    ]),
                    const Gap(14),
                    const HairDivider(),
                    KvRow('Room', r.name),
                    KvRow('Guests', '${d.guests}'),
                    KvRow('Meals', r.board),
                    KvRow('Cancellation', r.refundable ? 'Free until the day before' : 'Non-refundable', valueColor: r.refundable ? C.success : C.pending),
                  ]),
                ),
              ]),
            ),
          ),
          const Gap(22),
          const Text('Who is checking in?', style: T.h3),
          const Gap(12),
          Row(children: [
            Expanded(child: AppTextField(controller: _first, label: 'First name', maxLength: 40, formatters: [FilteringTextInputFormatter.allow(RegExp(r"[A-Za-z' -]"))])),
            const HGap(10),
            Expanded(child: AppTextField(controller: _last, label: 'Last name', maxLength: 40, formatters: [FilteringTextInputFormatter.allow(RegExp(r"[A-Za-z' -]"))])),
          ]),
          const Gap(10),
          AppTextField(controller: _phone, label: 'Phone', keyboard: TextInputType.phone, maxLength: 16, formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))]),
          const Gap(10),
          AppTextField(controller: _req, label: 'Requests (optional)', hint: 'Late arrival, quiet room…', maxLines: 2, maxLength: 300),
          const Gap(22),
          AppCard(child: Column(children: [
            KvRow('${naira0(r.perNight)} × ${hotelNights(a, b)} ${hotelNights(a, b) == 1 ? 'night' : 'nights'}', naira0(r.total)),
            const KvRow('Taxes and service charge', 'Included'),
            const HairDivider(),
            KvRow('Total', naira0(r.total), bold: true),
            KvRow('Wallet balance', naira0(bal), valueColor: bal >= r.total ? C.muted : C.error),
          ])),
          const Gap(18),
          AppButton(label: 'Pay ${naira0(r.total)}', loading: _busy, onPressed: _pay),
          if (bal < r.total) ...[const Gap(10), AppButton(label: 'Add money', kind: BtnKind.soft, onPressed: () => context.push('/wallet/add'))],
        ],
      ),
    );
  }

  int hotelNights(DateTime a, DateTime b) => b.difference(a).inDays;

  Widget _date(String l, DateTime d) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l, style: T.caption), const Gap(3), Text(dayFmt.format(d), style: T.title.copyWith(fontWeight: FontWeight.w700))]);
}
