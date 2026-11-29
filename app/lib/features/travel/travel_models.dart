import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/api_client.dart';
import '../../api/sync.dart';

DateTime _t(dynamic v) => DateTime.tryParse('$v') ?? DateTime.now();
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

class Airport {
  const Airport(this.code, this.city, this.name, this.country);
  final String code, city, name, country;
  factory Airport.fromJson(Json j) => Airport('${j['code']}', '${j['city']}', '${j['name']}', '${j['country']}');
}

class Stop {
  const Stop(this.code, this.city, this.time);
  final String code, city;
  final DateTime time;
  factory Stop.fromJson(Json j) => Stop('${j['code']}', '${j['city']}', _t(j['time']));
}

class Leg {
  const Leg({required this.from, required this.to, required this.minutes, required this.airlineCode, required this.airline, required this.flightNo, required this.stops});
  final Stop from, to;
  final int minutes;
  final String airlineCode, airline, flightNo;
  final List<String> stops;
  String get duration => '${minutes ~/ 60}h ${(minutes % 60).toString().padLeft(2, '0')}m';
  factory Leg.fromJson(Json j) => Leg(
        from: Stop.fromJson(Map<String, dynamic>.from(j['from'] as Map)),
        to: Stop.fromJson(Map<String, dynamic>.from(j['to'] as Map)),
        minutes: _i(j['durationMin']),
        airlineCode: '${(j['airline'] as Map)['code']}',
        airline: '${(j['airline'] as Map)['name']}',
        flightNo: '${j['flightNo']}',
        stops: [for (final s in (j['stops'] as List? ?? const [])) s is Map ? '${s['city'] ?? s['code']}' : '$s'],
      );
}

class FlightOffer {
  const FlightOffer({required this.id, required this.legs, required this.cabin, required this.adults, required this.perAdult, required this.total, required this.refundable, required this.baggage, required this.seatsLeft, required this.token});
  final String id, cabin, baggage, token;
  final List<Leg> legs;
  final int adults, seatsLeft;
  final double perAdult, total;
  final bool refundable;
  factory FlightOffer.fromJson(Json j) => FlightOffer(
        id: '${j['id']}',
        legs: [for (final s in j['slices'] as List) Leg.fromJson(Map<String, dynamic>.from(s as Map))],
        cabin: '${j['cabin']}',
        adults: _i(j['adults']),
        perAdult: _d(j['pricePerAdult']),
        total: _d(j['total']),
        refundable: j['refundable'] == true,
        baggage: '${j['baggage']}',
        seatsLeft: _i(j['seatsLeft']),
        token: '${j['token']}',
      );
}

class Hotel {
  const Hotel({required this.id, required this.name, required this.city, required this.area, required this.stars, required this.rating, required this.reviews, required this.fromPrice, required this.amenities, required this.tone, required this.description, required this.nights, required this.total, required this.distanceKm});
  final String id, name, city, area, description;
  final int stars, reviews, tone, nights;
  final double rating, fromPrice, total, distanceKm;
  final List<String> amenities;
  factory Hotel.fromJson(Json j) => Hotel(
        id: '${j['id']}',
        name: '${j['name']}',
        city: '${j['city']}',
        area: '${j['area']}',
        stars: _i(j['stars']),
        rating: _d(j['rating']),
        reviews: _i(j['reviews']),
        fromPrice: _d(j['fromPrice']),
        amenities: [for (final a in (j['amenities'] as List? ?? const [])) '$a'],
        tone: _i(j['tone']),
        description: '${j['description'] ?? ''}',
        nights: _i(j['nights']),
        total: _d(j['total']),
        distanceKm: _d(j['distanceKm']),
      );
}

class Room {
  const Room({required this.id, required this.name, required this.board, required this.sleeps, required this.perNight, required this.total, required this.refundable, required this.token});
  final String id, name, board, token;
  final int sleeps;
  final double perNight, total;
  final bool refundable;
  factory Room.fromJson(Json j) => Room(id: '${j['id']}', name: '${j['name']}', board: '${j['board']}', sleeps: _i(j['sleeps']), perNight: _d(j['pricePerNight']), total: _d(j['total']), refundable: j['refundable'] == true, token: '${j['token']}');
}

class HotelDetail {
  const HotelDetail(this.hotel, this.rooms, this.checkIn, this.checkOut, this.guests);
  final Hotel hotel;
  final List<Room> rooms;
  final String checkIn, checkOut;
  final int guests;
}

class Trip {
  const Trip({required this.id, required this.reference, required this.kind, required this.status, required this.title, required this.subtitle, required this.amount, required this.details, required this.createdAt});
  final String id, reference, kind, status, title, subtitle;
  final double amount;
  final Json details;
  final DateTime createdAt;
  bool get isFlight => kind == 'flight';
  bool get confirmed => status == 'confirmed';
  bool get refundable => details['refundable'] == true;
  List<Leg> get legs => [for (final s in (details['slices'] as List? ?? const [])) Leg.fromJson(Map<String, dynamic>.from(s as Map))];
  List<String> get passengers => [for (final p in (details['passengers'] as List? ?? const [])) '${(p as Map)['firstName']} ${p['lastName']}'];
  List<String> get seats => [for (final s in (details['seats'] as List? ?? const [])) '$s'];
  DateTime get start => isFlight ? legs.first.from.time : (DateTime.tryParse('${details['checkIn']}') ?? createdAt);
  factory Trip.fromJson(Json j) => Trip(
        id: '${j['id']}',
        reference: '${j['reference']}',
        kind: '${j['kind']}',
        status: '${j['status']}',
        title: '${j['title']}',
        subtitle: '${j['subtitle']}',
        amount: _d(j['amount']),
        details: j['details'] is Map ? Map<String, dynamic>.from(j['details'] as Map) : {},
        createdAt: _t(j['createdAt']),
      );
}

// ───────────────────────── Providers ─────────────────────────

typedef FlightQuery = (String from, String to, String date, String? ret, int adults, String cabin);
typedef HotelQuery = (String city, String ci, String co, int guests);

final flightSearchProvider = FutureProvider.autoDispose.family<List<FlightOffer>, FlightQuery>((ref, q) async {
  final r = await ref.read(apiProvider).get('/travel/flights/search', query: {'from': q.$1, 'to': q.$2, 'date': q.$3, if (q.$4 != null) 'returnDate': q.$4!, 'adults': '${q.$5}', 'cabin': q.$6});
  return [for (final o in r['items'] as List) FlightOffer.fromJson(Map<String, dynamic>.from(o as Map))];
});

final hotelSearchProvider = FutureProvider.autoDispose.family<List<Hotel>, HotelQuery>((ref, q) async {
  final r = await ref.read(apiProvider).get('/travel/hotels/search', query: {'city': q.$1, 'checkIn': q.$2, 'checkOut': q.$3, 'guests': '${q.$4}'});
  return [for (final o in r['items'] as List) Hotel.fromJson(Map<String, dynamic>.from(o as Map))];
});

final hotelDetailProvider = FutureProvider.autoDispose.family<HotelDetail, (String, String, String, int)>((ref, q) async {
  final r = await ref.read(apiProvider).get('/travel/hotels/${q.$1}', query: {'checkIn': q.$2, 'checkOut': q.$3, 'guests': '${q.$4}'});
  return HotelDetail(Hotel.fromJson(r), [for (final o in r['rooms'] as List) Room.fromJson(Map<String, dynamic>.from(o as Map))], '${r['checkIn']}', '${r['checkOut']}', _i(r['guests']));
});

final tripsProvider = FutureProvider.autoDispose<List<Trip>>((ref) async {
  final r = await ref.read(apiProvider).get('/travel/bookings');
  return [for (final o in r['items'] as List) Trip.fromJson(Map<String, dynamic>.from(o as Map))];
});

final tripProvider = FutureProvider.autoDispose.family<Trip, String>((ref, id) async => Trip.fromJson(await ref.read(apiProvider).get('/travel/bookings/$id')));
