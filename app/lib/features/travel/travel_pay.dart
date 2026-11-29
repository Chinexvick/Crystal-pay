import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api/api_client.dart';
import '../../api/sync.dart';
import '../../app/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/state.dart';
import '../bills/bill_common.dart' show PinSheet, ProcessingDialog;
import 'travel_models.dart';

/// PIN → processing → server booking → trip. Returns the booking, or null if
/// the person backed out or the server refused (a toast explains why).
Future<Trip?> payForTravel(BuildContext context, WidgetRef ref, {required String path, required Json body, required double amount}) async {
  final bal = ref.read(walletProvider).balance;
  if (amount > bal) {
    showToast(context, 'Your wallet needs ${_n(amount - bal)} more for this booking.', error: true);
    return null;
  }
  final pin = await showAppSheet<String>(context, builder: (_) => PinSheet(amount: amount));
  if (pin == null || !context.mounted) return null;
  showDialog<void>(context: context, barrierDismissible: false, barrierColor: C.scrim, builder: (_) => const ProcessingDialog());
  final nav = Navigator.of(context, rootNavigator: true);
  try {
    final res = await ref.read(apiProvider).post(path, {...body, 'pin': pin});
    await ref.read(authControllerProvider).refreshAll();
    ref.invalidate(tripsProvider);
    if (nav.mounted) nav.pop();
    return Trip.fromJson(res);
  } on ApiException catch (e) {
    if (nav.mounted) nav.pop();
    ref.read(authControllerProvider).refreshAll();
    if (context.mounted) showToast(context, e.message, error: true);
  } catch (_) {
    if (nav.mounted) nav.pop();
    if (context.mounted) showToast(context, 'The booking could not be completed. Check your wallet before trying again.', error: true);
  }
  return null;
}

String _n(double v) => '₦${v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',')}';

void openTrip(BuildContext context, Trip t) => context.go('/travel/trip/${t.id}');
