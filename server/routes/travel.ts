import { createHmac, randomBytes, randomUUID, timingSafeEqual } from 'node:crypto';
import { ApiError, limit, str, toKobo, type Ctx } from '../lib/http';
import { one, q } from '../lib/db';
import { env } from '../lib/env';
import { requirePin } from './me';
import { credit, debit, refund, settle } from '../lib/wallet';
import { notify } from '../lib/notify';
import { flightBooked, hotelBooked, travelCancelled } from '../lib/emails';
import { AIRPORTS, CITIES, airport, city } from '../lib/travel/data';
import { hotelRooms, hotelsIn, nightsBetween, searchFlights, type FlightOffer, type Hotel } from '../lib/travel/sandbox';
import { duffelBook, duffelEnabled, duffelSearch, type PaxIn } from '../lib/travel/duffel';
import { liteEnabled, liteSearch } from '../lib/travel/liteapi';

// ───── signed tokens: the app can only book exactly what search returned, at exactly that price ─────
const sign = (o: object) => { const b = Buffer.from(JSON.stringify({ ...o, exp: Date.now() + 30 * 60_000 })).toString('base64url'); return `${b}.${createHmac('sha256', env.otpPepper).update(b).digest('base64url')}`; };
function unsign<T>(t: unknown): T {
  const s = String(t ?? '');
  const [b, m] = s.split('.');
  const want = b ? createHmac('sha256', env.otpPepper).update(b).digest('base64url') : '';
  if (!b || !m || m.length !== want.length || !timingSafeEqual(Buffer.from(m), Buffer.from(want))) throw new ApiError(400, 'invalid_offer', 'This offer is no longer valid. Search again.');
  const o = JSON.parse(Buffer.from(b, 'base64url').toString());
  if (!o.exp || o.exp < Date.now()) throw new ApiError(410, 'offer_expired', 'This price has expired. Search again to see the latest price.');
  return o as T;
}

const today = () => new Date().toISOString().slice(0, 10);
function date(v: unknown, name: string, min = today()): string {
  const s = String(v ?? '');
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s) || Number.isNaN(Date.parse(s))) throw new ApiError(400, 'invalid_input', `${name} must be a date.`);
  if (s < min) throw new ApiError(400, 'invalid_input', `${name} cannot be in the past.`);
  if (s > new Date(Date.now() + 360 * 86400000).toISOString().slice(0, 10)) throw new ApiError(400, 'invalid_input', `${name} is too far ahead.`);
  return s;
}
const pnr = () => Array.from(randomBytes(6)).map((x) => 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'[x % 32]).join('');
const e164 = (p: string) => { const d = p.replace(/\D/g, ''); return d.startsWith('234') ? `+${d}` : d.startsWith('0') ? `+234${d.slice(1)}` : `+${d}`; };

// ───── lookups ─────
export async function airports(c: Ctx) {
  const t = (c.query.get('q') ?? '').trim().toLowerCase();
  const l = AIRPORTS.filter((a) => !t || a.code.toLowerCase() === t || a.city.toLowerCase().includes(t) || a.name.toLowerCase().includes(t) || a.country.toLowerCase().includes(t));
  return { items: l.slice(0, 20).map(({ code, city, name, country }) => ({ code, city, name, country })) };
}
export async function cities(c: Ctx) {
  const t = (c.query.get('q') ?? '').trim().toLowerCase();
  return { items: CITIES.filter((x) => !t || x.name.toLowerCase().includes(t) || x.country.toLowerCase().includes(t)).map((x) => ({ id: x.id, name: x.name, country: x.country })) };
}

// ───── flights ─────
export async function flightSearch(c: Ctx) {
  await limit(`fs:${c.user!.id}`, 60, 600);
  const from = String(c.query.get('from') ?? '').toUpperCase(), to = String(c.query.get('to') ?? '').toUpperCase();
  if (!airport(from) || !airport(to) || from === to) throw new ApiError(400, 'invalid_input', 'Choose two different airports.');
  const d = date(c.query.get('date'), 'Departure date');
  const rd = c.query.get('returnDate') ? date(c.query.get('returnDate'), 'Return date', d) : undefined;
  const adults = Math.min(6, Math.max(1, Number(c.query.get('adults') ?? 1) | 0));
  const cabin = ['economy', 'premium', 'business'].includes(String(c.query.get('cabin'))) ? String(c.query.get('cabin')) : 'economy';
  const p = { from, to, date: d, returnDate: rd, adults, cabin };
  let offers: FlightOffer[] = [], source = 'sandbox';
  if (duffelEnabled()) {
    try { offers = await duffelSearch(p); source = 'duffel'; } catch { /* fall back below in test mode */ }
  }
  if (!offers.length && (source === 'sandbox' || env.isTest)) { offers = searchFlights(p); source = 'sandbox'; }
  return { source, test: env.isTest, items: offers.map((o) => ({ ...o, token: sign({ k: 'flight', uid: c.user!.id, offer: o }) })) };
}

interface Booked { id: string; reference: string; kind: string; status: string; title: string; subtitle: string; amount: number; details: any; createdAt: string; balance?: number }
const bookingJson = (r: any): Booked => ({ id: r.id, reference: r.reference, kind: r.kind, status: r.status, title: r.title, subtitle: r.subtitle, amount: Number(r.amount_kobo) / 100, details: r.details, createdAt: r.created_at });

function validPax(v: any, i: number): PaxIn {
  const title = ['Mr', 'Mrs', 'Ms', 'Miss', 'Mx'].includes(v?.title) ? v.title : 'Mr';
  const gender = v?.gender === 'f' ? 'f' : 'm';
  const dob = String(v?.dob ?? '');
  if (!/^\d{4}-\d{2}-\d{2}$/.test(dob) || Date.parse(dob) > Date.now()) throw new ApiError(400, 'invalid_input', `Passenger ${i + 1}: enter a valid date of birth.`);
  return { title, gender, dob, firstName: str(v?.firstName, `Passenger ${i + 1} first name`, { min: 2, max: 40 }), lastName: str(v?.lastName, `Passenger ${i + 1} last name`, { min: 2, max: 40 }) };
}

export async function flightBook(c: Ctx) {
  const uid = c.user!.id;
  await limit(`fb:${uid}`, 10, 3600);
  const t = unsign<{ k: string; uid: string; offer: FlightOffer }>(c.body?.token);
  if (t.k !== 'flight' || t.uid !== uid) throw new ApiError(400, 'invalid_offer', 'This offer is no longer valid. Search again.');
  const o = t.offer;
  if (!Array.isArray(c.body?.passengers) || c.body.passengers.length !== o.adults) throw new ApiError(400, 'invalid_input', `Enter details for ${o.adults} passenger${o.adults > 1 ? 's' : ''}.`);
  const pax = (c.body.passengers as any[]).map(validPax);
  const seats: string[] = Array.isArray(c.body?.seats) ? (c.body.seats as unknown[]).map(String).filter((s) => /^\d{1,2}[A-F]$/.test(s)).slice(0, o.adults) : [];
  const u = await one<{ email: string; phone: string | null }>(`SELECT email, phone FROM users WHERE id = $1`, [uid]);
  const phone = c.body?.phone ? str(c.body.phone, 'Phone', { min: 7, max: 20 }) : u?.phone ?? '';
  await requirePin(uid, c.body?.pin);
  const th = createHmac('sha256', 'dedupe').update(String(c.body.token)).digest('hex').slice(0, 24);
  const dup = await one<any>(`SELECT * FROM travel_bookings WHERE user_id = $1 AND details->>'tokenHash' = $2 AND created_at > now() - interval '15 minutes'`, [uid, th]);
  if (dup) return bookingJson(dup);

  const id = randomUUID(), ref = `travel:${id}`, kobo = toKobo(o.total);
  const first = o.slices[0]!, last = o.slices[o.slices.length - 1]!;
  const route = `${first.from.city} → ${first.to.city}`;
  const title = `Flight · ${first.from.code} → ${first.to.code}${o.slices.length > 1 ? ' (return)' : ''}`;
  const d = await debit(uid, kobo, { ref, kind: 'flight', title, meta: { route, pnr: '' } });
  if (!d) throw new ApiError(400, 'insufficient_funds', 'Your wallet balance is too low. Add money and try again.');
  let code = pnr(), providerRef = '';
  try {
    if (o.provider === 'duffel') {
      const pr = o.providerRef as any;
      const b = await duffelBook(pr, pax, u!.email, e164(phone));
      code = b.pnr; providerRef = b.id;
    }
    const details = { tokenHash: th, route, cabin: o.cabin, slices: o.slices, passengers: pax, seats, baggage: o.baggage, refundable: o.refundable, source: o.provider, test: env.isTest && o.provider !== 'duffel', totalNgn: o.total };
    const sub = `${first.from.city} → ${first.to.city} · ${first.airline.name} ${first.flightNo}`;
    await q(`INSERT INTO travel_bookings (id, user_id, kind, reference, status, provider, provider_ref, title, subtitle, amount_kobo, details, ledger_ref) VALUES ($1,$2,'flight',$3,'confirmed',$4,$5,$6,$7,$8,$9::jsonb,$10)`, [id, uid, code, o.provider, providerRef, title, sub, kobo, JSON.stringify(details), ref]);
    await settle(ref, 'success', { pnr: code, Reference: code, Route: route, Passengers: pax.map((x) => `${x.firstName} ${x.lastName}`).join(', ') });
    await notify(uid, 'travel', `Flight booked · ${code}`, `${route} · ₦${o.total.toLocaleString('en-NG')}`, (n) => flightBooked(n, { pnr: code, route, legs: o.slices.map((s) => ({ from: `${s.from.city} (${s.from.code})`, to: `${s.to.city} (${s.to.code})`, depart: s.from.time, arrive: s.to.time, flight: s.flightNo })), passengers: pax.map((x) => `${x.firstName} ${x.lastName}`), cabin: o.cabin, seats, amount: o.total, balance: d.balanceKobo / 100, test: details.test }));
    void last;
    return { ...bookingJson({ id, reference: code, kind: 'flight', status: 'confirmed', title, subtitle: sub, amount_kobo: kobo, details, created_at: new Date().toISOString() }), balance: d.balanceKobo / 100 };
  } catch (e) {
    await q(`DELETE FROM travel_bookings WHERE id = $1`, [id]).catch(() => {});
    await refund(uid, kobo, ref, `${title} refunded`);
    await notify(uid, 'travel', 'Flight booking failed', 'We returned your money.');
    throw new ApiError(502, 'booking_failed', 'The airline could not confirm this booking. Your money was returned to your wallet.');
  }
}

// ───── hotels ─────
function stay(c: Ctx) {
  const ci = date(c.query.get('checkIn'), 'Check-in date'), co = date(c.query.get('checkOut'), 'Check-out date', ci);
  const nights = nightsBetween(ci, co);
  if (nights < 1 || nights > 30) throw new ApiError(400, 'invalid_input', 'Stay between 1 and 30 nights.');
  const guests = Math.min(8, Math.max(1, Number(c.query.get('guests') ?? 2) | 0));
  return { ci, co, nights, guests };
}
const hotelJson = (h: Hotel, nights: number) => ({ ...h, nights, total: h.fromPrice * nights });

export async function hotelSearch(c: Ctx) {
  await limit(`hs:${c.user!.id}`, 60, 600);
  const cid = String(c.query.get('city') ?? '');
  if (!city(cid)) throw new ApiError(400, 'invalid_input', 'Choose a destination.');
  const { ci, co, nights, guests } = stay(c);
  let list: Hotel[] = [], source = 'sandbox';
  if (liteEnabled()) { try { list = await liteSearch({ city: cid, checkIn: ci, checkOut: co, guests }); source = 'liteapi'; } catch { /* fall back */ } }
  if (!list.length) { list = hotelsIn(cid); source = 'sandbox'; }
  return { source, test: env.isTest, nights, items: list.map((h) => hotelJson(h, nights)) };
}

export async function hotelDetail(c: Ctx) {
  const id = c.params.id!;
  const m = /^sbxh_([a-z-]+)_(\d+)$/.exec(id);
  if (!m) throw new ApiError(404, 'not_found', 'Hotel not found.');
  const h = hotelsIn(m[1]!)[Number(m[2])];
  if (!h) throw new ApiError(404, 'not_found', 'Hotel not found.');
  const { ci, co, nights, guests } = stay(c);
  const rooms = hotelRooms(h, nights, guests).map((r) => ({ ...r, token: sign({ k: 'hotel', uid: c.user!.id, hotelId: h.id, hotel: h.name, city: h.city, area: h.area, stars: h.stars, room: r, ci, co, nights, guests }) }));
  return { ...hotelJson(h, nights), rooms, checkIn: ci, checkOut: co, guests };
}

export async function hotelBook(c: Ctx) {
  const uid = c.user!.id;
  await limit(`hb:${uid}`, 10, 3600);
  const t = unsign<any>(c.body?.token);
  if (t.k !== 'hotel' || t.uid !== uid) throw new ApiError(400, 'invalid_offer', 'This offer is no longer valid. Search again.');
  const g = c.body?.guest ?? {};
  const guest = { firstName: str(g.firstName, 'First name', { min: 2, max: 40 }), lastName: str(g.lastName, 'Last name', { min: 2, max: 40 }), phone: str(g.phone, 'Phone', { min: 7, max: 20 }), requests: String(g.requests ?? '').slice(0, 300) };
  await requirePin(uid, c.body?.pin);
  const th = createHmac('sha256', 'dedupe').update(String(c.body.token)).digest('hex').slice(0, 24);
  const dup = await one<any>(`SELECT * FROM travel_bookings WHERE user_id = $1 AND details->>'tokenHash' = $2 AND created_at > now() - interval '15 minutes'`, [uid, th]);
  if (dup) return bookingJson(dup);
  const total: number = t.room.total, kobo = toKobo(total);
  const id = randomUUID(), ref = `travel:${id}`, code = `H${pnr()}`;
  const title = `Hotel · ${t.hotel}`;
  const d = await debit(uid, kobo, { ref, kind: 'hotel', title, meta: { Reference: code } });
  if (!d) throw new ApiError(400, 'insufficient_funds', 'Your wallet balance is too low. Add money and try again.');
  try {
    const details = { tokenHash: th, hotelId: t.hotelId, hotel: t.hotel, city: t.city, area: t.area, stars: t.stars, room: t.room.name, board: t.room.board, checkIn: t.ci, checkOut: t.co, nights: t.nights, guests: t.guests, guest, refundable: t.room.refundable, test: env.isTest, source: 'sandbox' };
    const sub = `${t.city} · ${t.nights} night${t.nights > 1 ? 's' : ''} · ${t.ci}`;
    await q(`INSERT INTO travel_bookings (id, user_id, kind, reference, status, provider, provider_ref, title, subtitle, amount_kobo, details, ledger_ref) VALUES ($1,$2,'hotel',$3,'confirmed','sandbox','',$4,$5,$6,$7::jsonb,$8)`, [id, uid, code, title, sub, kobo, JSON.stringify(details), ref]);
    await settle(ref, 'success', { Reference: code, Hotel: t.hotel, 'Check-in': t.ci, 'Check-out': t.co });
    await notify(uid, 'travel', `Hotel booked · ${t.hotel}`, `${t.nights} night(s) · ₦${total.toLocaleString('en-NG')}`, (n) => hotelBooked(n, { ref: code, hotel: t.hotel, city: t.city, room: t.room.name, checkIn: t.ci, checkOut: t.co, nights: t.nights, guests: t.guests, amount: total, balance: d.balanceKobo / 100, refundable: t.room.refundable, test: true }));
    return { ...bookingJson({ id, reference: code, kind: 'hotel', status: 'confirmed', title, subtitle: sub, amount_kobo: kobo, details, created_at: new Date().toISOString() }), balance: d.balanceKobo / 100 };
  } catch {
    await q(`DELETE FROM travel_bookings WHERE id = $1`, [id]).catch(() => {});
    await refund(uid, kobo, ref, `${title} refunded`);
    throw new ApiError(502, 'booking_failed', 'We could not confirm this booking. Your money was returned to your wallet.');
  }
}

// ───── my trips ─────
export async function myBookings(c: Ctx) {
  const rows = await q<any>(`SELECT * FROM travel_bookings WHERE user_id = $1 ORDER BY created_at DESC LIMIT 100`, [c.user!.id]);
  return { items: rows.map(bookingJson) };
}
export async function bookingDetail(c: Ctx) {
  const r = await one<any>(`SELECT * FROM travel_bookings WHERE id = $1 AND user_id = $2`, [c.params.id, c.user!.id]);
  if (!r) throw new ApiError(404, 'not_found', 'Booking not found.');
  return bookingJson(r);
}
export async function cancelBooking(c: Ctx) {
  const uid = c.user!.id;
  const r = await one<any>(`SELECT * FROM travel_bookings WHERE id = $1 AND user_id = $2`, [c.params.id, uid]);
  if (!r) throw new ApiError(404, 'not_found', 'Booking not found.');
  if (r.status !== 'confirmed') throw new ApiError(400, 'not_cancellable', 'This booking is already cancelled.');
  if (r.provider !== 'sandbox') throw new ApiError(400, 'not_cancellable', 'Contact support to cancel this booking.');
  const det = r.details, paid = Number(r.amount_kobo);
  const start = r.kind === 'hotel' ? Date.parse(det.checkIn) : Date.parse(det.slices[0].from.time + 'Z');
  const early = r.kind === 'hotel' ? start - Date.now() > 86400000 : start - Date.now() > 24 * 3600000;
  if (!det.refundable || !early) throw new ApiError(400, 'not_refundable', r.kind === 'hotel' ? 'This room is non-refundable or free cancellation has ended.' : 'This fare is non-refundable or too close to departure to cancel.');
  const fee = r.kind === 'flight' ? Math.round(paid * 0.1) : 0;
  const upd = await q(`UPDATE travel_bookings SET status = 'cancelled' WHERE id = $1 AND status = 'confirmed' RETURNING id`, [r.id]);
  if (!upd.length) throw new ApiError(400, 'not_cancellable', 'This booking is already cancelled.');
  const back = await credit(uid, paid - fee, { ref: `refund:travel:${r.id}`, kind: 'refund', title: `${r.title} cancelled`, meta: { Reference: r.reference, fee: fee / 100 } });
  await notify(uid, 'travel', `Booking ${r.reference} cancelled`, `₦${((paid - fee) / 100).toLocaleString('en-NG')} returned to your wallet`, (n) => travelCancelled(n, { ref: r.reference, title: r.title, refund: (paid - fee) / 100, fee: fee / 100 }));
  return { ok: true, refunded: (paid - fee) / 100, fee: fee / 100, balance: back.balanceKobo / 100 };
}
