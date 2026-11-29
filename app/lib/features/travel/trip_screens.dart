import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:crystal_pay/core/icons/phosphor.dart';

import '../../api/api_client.dart';
import '../../api/sync.dart';
import '../../app/theme.dart';
import '../../core/widgets/buttons.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/motion.dart';
import 'travel_hub.dart';
import 'travel_models.dart';
import 'travel_widgets.dart';

class TripsScreen extends ConsumerWidget {
  const TripsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(tripsProvider);
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppTopBar(title: 'My trips', onBack: () => context.canPop() ? context.pop() : context.go('/travel')),
      body: RefreshIndicator(
        color: C.primary,
        onRefresh: () async => ref.refresh(tripsProvider.future),
        child: trips.when(
          loading: () => const RowsSkeleton(count: 5),
          error: (e, _) => TravelError(e, onRetry: () => ref.invalidate(tripsProvider)),
          data: (l) {
            if (l.isEmpty) {
              return ListView(children: [
                const Gap(80),
                EmptyState(icon: PhosphorIconsDuotone.ticket, title: 'No trips yet', message: 'Book a flight or a hotel and it will be waiting here.', actionLabel: 'Plan a trip', onAction: () => context.go('/travel')),
              ]);
            }
            final up = l.where((t) => t.confirmed && t.start.isAfter(DateTime.now().subtract(const Duration(days: 1)))).toList();
            final rest = l.where((t) => !up.contains(t)).toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(Sp.page, 12, Sp.page, 32),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (up.isNotEmpty) ...[const Text('Upcoming', style: T.h3), const Gap(10), for (var i = 0; i < up.length; i++) Padding(padding: const EdgeInsets.only(bottom: 10), child: Reveal(index: i, child: TripRow(up[i])))],
                if (rest.isNotEmpty) ...[const Gap(14), const Text('Past and cancelled', style: T.h3), const Gap(10), for (var i = 0; i < rest.length; i++) Padding(padding: const EdgeInsets.only(bottom: 10), child: Reveal(index: i, child: TripRow(rest[i])))],
              ],
            );
          },
        ),
      ),
    );
  }
}

class TripDetailScreen extends ConsumerWidget {
  const TripDetailScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(tripProvider(id));
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppTopBar(title: 'Booking', onBack: () => context.canPop() ? context.pop() : context.go('/travel/trips')),
      body: t.when(
        loading: () => const Shimmer(child: Padding(padding: EdgeInsets.all(Sp.page), child: BoneCard(padding: EdgeInsets.all(20), child: Column(children: [Bone(h: 24, w: 200), SizedBox(height: 24), Bone(h: 60), SizedBox(height: 24), Bone(h: 160, r: 16)])))),
        error: (e, _) => TravelError(e, onRetry: () => ref.invalidate(tripProvider(id))),
        data: (trip) => ListView(
          padding: const EdgeInsets.fromLTRB(Sp.page, 8, Sp.page, 36),
          children: [
            Reveal(child: trip.isFlight ? _FlightPass(trip) : _HotelVoucher(trip)),
            const Gap(16),
            Reveal(
              index: 1,
              child: AppCard(child: Column(children: [
                KvRow('Reference', trip.reference, copyable: true),
                KvRow('Status', trip.confirmed ? 'Confirmed' : 'Cancelled', valueColor: trip.confirmed ? C.success : C.error, bold: true),
                KvRow('Paid', naira0(trip.amount)),
                KvRow('Booked', longDay(trip.createdAt)),
                if (trip.details['test'] == true) const KvRow('Mode', 'Test booking, no real ticket'),
              ])),
            ),
            if (trip.confirmed) ...[
              const Gap(16),
              Reveal(
                index: 2,
                child: AppButton(
                  label: trip.refundable ? 'Cancel booking' : 'Not refundable',
                  kind: BtnKind.danger,
                  onPressed: trip.refundable ? () => _cancel(context, ref, trip) : null,
                ),
              ),
              if (!trip.refundable) Padding(padding: const EdgeInsets.only(top: 10), child: Text('This fare cannot be cancelled once booked.', style: T.small, textAlign: TextAlign.center)),
            ],
            const Gap(10),
            AppButton(label: 'Back to travel', kind: BtnKind.soft, onPressed: () => context.go('/travel')),
          ],
        ),
      ),
    );
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref, Trip t) async {
    final fee = t.isFlight ? t.amount * .1 : 0.0;
    final ok = await showAppSheet<bool>(context, builder: (ctx) => SheetFrame(
      title: 'Cancel this booking?',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t.isFlight ? 'A 10% cancellation fee applies. The rest goes straight back to your wallet.' : 'You will get the full amount back in your wallet.', style: T.body.copyWith(color: C.muted)),
        const Gap(14),
        AppCard(color: C.bg, borderColor: null, child: Column(children: [KvRow('Paid', naira0(t.amount)), if (fee > 0) KvRow('Cancellation fee', '-${naira0(fee)}'), const HairDivider(), KvRow('You get back', naira0(t.amount - fee), bold: true, valueColor: C.success)])),
        const Gap(18),
        AppButton(label: 'Cancel booking', kind: BtnKind.danger, onPressed: () => Navigator.pop(ctx, true)),
        const Gap(8),
        AppButton(label: 'Keep it', kind: BtnKind.soft, onPressed: () => Navigator.pop(ctx, false)),
      ]),
    ));
    if (ok != true || !context.mounted) return;
    try {
      final r = await ref.read(apiProvider).post('/travel/bookings/${t.id}/cancel');
      await ref.read(authControllerProvider).refreshAll();
      ref.invalidate(tripProvider(t.id));
      ref.invalidate(tripsProvider);
      if (context.mounted) showToast(context, '${naira0((r['refunded'] as num?) ?? 0)} is back in your wallet.');
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.message, error: true);
    }
  }
}

String longDay(DateTime d) => '${dayFmt.format(d)}, ${hm.format(d)}';

/// Ticket-shaped card: route on top, perforation, QR below.
class _FlightPass extends StatelessWidget {
  const _FlightPass(this.t);
  final Trip t;
  @override
  Widget build(BuildContext context) {
    final legs = t.legs;
    final off = !t.confirmed;
    return Opacity(
      opacity: off ? .55 : 1,
      child: ClipPath(
        clipper: _TicketClip(notchY: 0),
        child: Container(
          decoration: const BoxDecoration(gradient: C.deepGradient),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Column(children: [
                Row(children: [AirlineMark(legs.first.airlineCode, size: 34, onDark: true), const HGap(10), Expanded(child: Text('${legs.first.airline} · ${legs.first.flightNo}', style: T.title.copyWith(color: Colors.white))), Text(off ? 'CANCELLED' : 'CONFIRMED', style: T.caption.copyWith(color: off ? const Color(0xFFFFB4BE) : const Color(0xFFB9F5CF), fontWeight: FontWeight.w800, letterSpacing: .8))]),
                const Gap(22),
                for (var i = 0; i < legs.length; i++) ...[
                  if (i > 0) const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(color: Colors.white24, height: 1)),
                  Row(children: [Expanded(child: Text(legs[i].from.city, style: T.small.copyWith(color: Colors.white70))), Text(dayFmt.format(legs[i].from.time), style: T.small.copyWith(color: Colors.white70)), Expanded(child: Text(legs[i].to.city, textAlign: TextAlign.right, style: T.small.copyWith(color: Colors.white70)))]),
                  const Gap(6),
                  LegLine(legs[i], light: true),
                ],
                const Gap(18),
                Row(children: [
                  _cell('Passengers', t.passengers.join(', ')),
                  _cell('Seats', t.seats.isEmpty ? 'At check-in' : t.seats.join(', ')),
                  _cell('Cabin', '${'${t.details['cabin']}'[0].toUpperCase()}${'${t.details['cabin']}'.substring(1)}'),
                ]),
              ]),
            ),
            const _Perforation(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
              child: Row(children: [
                Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)), child: QrImageView(data: 'CRYSTALPAY|FLIGHT|${t.reference}', size: 92, padding: EdgeInsets.zero, eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: C.navy), dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: C.navy))),
                const HGap(18),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Booking reference', style: T.caption.copyWith(color: Colors.white60)),
                  const Gap(4),
                  Pressable(onTap: () {
                    Clipboard.setData(ClipboardData(text: t.reference));
                    showToast(context, 'Reference copied');
                  }, child: Text(t.reference, style: T.moneyOf(28, color: Colors.white).copyWith(letterSpacing: 3))),
                  const Gap(6),
                  Text('Show this at check-in', style: T.small.copyWith(color: Colors.white70)),
                ])),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _cell(String k, String v) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(k, style: T.caption.copyWith(color: Colors.white60)), const Gap(3), Text(v, style: T.smallM.copyWith(color: Colors.white), maxLines: 2, overflow: TextOverflow.ellipsis)]));
}

class _Perforation extends StatelessWidget {
  const _Perforation();
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 22,
        child: Stack(alignment: Alignment.center, children: [
          LayoutBuilder(builder: (_, c) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 0; i < (c.maxWidth - 56) / 12; i++) Container(width: 6, height: 1.6, margin: const EdgeInsets.symmetric(horizontal: 3), color: Colors.white30)])),
          Align(alignment: Alignment.centerLeft, child: Container(width: 11, height: 22, decoration: const BoxDecoration(color: C.bg, borderRadius: BorderRadius.horizontal(right: Radius.circular(11))))),
          Align(alignment: Alignment.centerRight, child: Container(width: 11, height: 22, decoration: const BoxDecoration(color: C.bg, borderRadius: BorderRadius.horizontal(left: Radius.circular(11))))),
        ]),
      );
}

class _TicketClip extends CustomClipper<Path> {
  const _TicketClip({required this.notchY});
  final double notchY;
  @override
  Path getClip(Size s) => Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(24)));
  @override
  bool shouldReclip(covariant CustomClipper<Path> o) => false;
}

class _HotelVoucher extends StatelessWidget {
  const _HotelVoucher(this.t);
  final Trip t;
  @override
  Widget build(BuildContext context) {
    final d = t.details;
    final a = DateTime.tryParse('${d['checkIn']}') ?? DateTime.now(), b = DateTime.tryParse('${d['checkOut']}') ?? DateTime.now();
    final guest = d['guest'] is Map ? '${(d['guest'] as Map)['firstName']} ${(d['guest'] as Map)['lastName']}' : '';
    return Opacity(
      opacity: t.confirmed ? 1 : .55,
      child: Container(
        decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: C.border), boxShadow: softShadow(.08)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            HotelArt(tone: (d['stars'] as num?)?.toInt() ?? 3, seed: '${d['hotelId']}'.hashCode & 0xffff, height: 150),
            Positioned(left: 16, bottom: 14, right: 16, child: Text('${d['hotel']}', style: T.h2.copyWith(color: Colors.white))),
          ]),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [const Icon(Icons.location_on_outlined, size: 16, color: C.muted), const HGap(4), Text('${d['area']}, ${d['city']}', style: T.small), const Spacer(), StarRow('${d['stars']}' == 'null' ? 0 : (d['stars'] as num).toInt(), size: 14)]),
              const Gap(16),
              Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Check-in', style: T.caption), const Gap(3), Text(dayFmt.format(a), style: T.title), Text('From 14:00', style: T.caption)])),
                Container(width: 1, height: 42, color: C.border),
                Expanded(child: Padding(padding: const EdgeInsets.only(left: 16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Check-out', style: T.caption), const Gap(3), Text(dayFmt.format(b), style: T.title), Text('Until 12:00', style: T.caption)]))),
              ]),
              const Gap(14),
              const HairDivider(),
              KvRow('Room', '${d['room']}'),
              KvRow('Guest', guest),
              KvRow('Length of stay', '${d['nights']} ${d['nights'] == 1 ? 'night' : 'nights'}'),
              const Gap(8),
              Center(child: Column(children: [
                Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(border: Border.all(color: C.border), borderRadius: BorderRadius.circular(14)), child: QrImageView(data: 'CRYSTALPAY|HOTEL|${t.reference}', size: 100, padding: EdgeInsets.zero, eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: C.navy), dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: C.navy))),
                const Gap(8),
                Text(t.reference, style: T.moneyOf(20).copyWith(letterSpacing: 2)),
                Text('Confirmation number', style: T.caption),
              ])),
            ]),
          ),
        ]),
      ),
    );
  }
}
