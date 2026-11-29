import { createHash } from 'node:crypto';
import { AIRLINES, AIRPORTS, CITIES, airport, city, type Airport } from './data';

// Deterministic pseudo-random numbers: the same search always returns the same results.
function rng(seed: string) {
  let h = createHash('sha256').update(seed).digest().readUInt32LE(0) || 1;
  return () => {
    h ^= h << 13; h >>>= 0; h ^= h >>> 17; h ^= h << 5; h >>>= 0;
    return h / 0xffffffff;
  };
}
const pick = <T,>(r: () => number, a: T[]): T => a[Math.floor(r() * a.length) % a.length]!;
const km = (a: Airport, b: Airport) => {
  const R = 6371, d = Math.PI / 180;
  const x = Math.sin(((b.lat - a.lat) * d) / 2) ** 2 + Math.cos(a.lat * d) * Math.cos(b.lat * d) * Math.sin(((b.lon - a.lon) * d) / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(x));
};
const round500 = (n: number) => Math.round(n / 500) * 500;
const iso = (d: Date) => d.toISOString().slice(0, 19);

export interface Slice {
  from: { code: string; city: string; time: string };
  to: { code: string; city: string; time: string };
  durationMin: number;
  airline: { code: string; name: string };
  flightNo: string;
  stops: { code: string; city: string; layoverMin: number }[];
}
export interface FlightOffer {
  id: string; provider: string; slices: Slice[]; cabin: string; adults: number;
  pricePerAdult: number; total: number; currency: 'NGN'; refundable: boolean;
  baggage: string; seatsLeft: number; providerRef?: Record<string, unknown>;
}

function slice(from: Airport, to: Airport, day: string, r: () => number, airlineIdx: number, domestic: boolean): Slice {
  const pool = AIRLINES.filter((a) => (domestic ? a.domestic : !a.domestic));
  const al = pool[airlineIdx % pool.length]!;
  const direct = domestic || al.hub === from.code || al.hub === to.code;
  const hub = direct ? undefined : airport(al.hub!)!;
  const dist = hub ? km(from, hub) + km(hub, to) : km(from, to);
  const layover = hub ? 100 + Math.floor(r() * 150) : 0;
  const flightMin = Math.round((dist / 790) * 60 + 35);
  const dep = new Date(`${day}T00:00:00Z`);
  dep.setUTCMinutes(Math.floor(5 * 60 + r() * 16 * 60 / 15) * 15);
  const arr = new Date(dep.getTime() + (flightMin + layover) * 60000);
  return {
    from: { code: from.code, city: from.city, time: iso(dep) },
    to: { code: to.code, city: to.city, time: iso(arr) },
    durationMin: flightMin + layover,
    airline: { code: al.code, name: al.name },
    flightNo: `${al.code}${100 + Math.floor(r() * 880)}`,
    stops: hub ? [{ code: hub.code, city: hub.city, layoverMin: layover }] : [],
  };
}

export function searchFlights(p: { from: string; to: string; date: string; returnDate?: string; adults: number; cabin: string }): FlightOffer[] {
  const a = airport(p.from), b = airport(p.to);
  if (!a || !b || a.code === b.code) return [];
  const domestic = a.cc === 'NG' && b.cc === 'NG';
  const dist = km(a, b);
  const mult = p.cabin === 'business' ? 2.8 : p.cabin === 'premium' ? 1.6 : 1;
  const out: FlightOffer[] = [];
  const count = domestic ? 8 : 9;
  for (let i = 0; i < count; i++) {
    const r = rng(`${a.code}${b.code}${p.date}${p.returnDate ?? ''}${p.cabin}${i}`);
    const s1 = slice(a, b, p.date, r, i, domestic);
    const slices = [s1];
    if (p.returnDate) slices.push(slice(b, a, p.returnDate, r, i, domestic));
    const base = domestic ? 46000 + dist * 52 : 190000 + dist * 92;
    const stopsPenalty = slices.reduce((n, s) => n + s.stops.length, 0) * (domestic ? 0 : -22000);
    const per = round500((base + stopsPenalty) * mult * (.88 + r() * .4) * (p.returnDate ? 1.9 : 1));
    out.push({
      id: `sbx_${createHash('sha1').update(`${a.code}${b.code}${p.date}${p.returnDate ?? ''}${p.cabin}${i}`).digest('hex').slice(0, 14)}`,
      provider: 'sandbox', slices, cabin: p.cabin, adults: p.adults, pricePerAdult: per, total: per * p.adults, currency: 'NGN',
      refundable: r() > .55, baggage: p.cabin === 'economy' ? (domestic ? '20 kg checked' : '23 kg checked') : '2 × 32 kg checked', seatsLeft: 2 + Math.floor(r() * 7),
    });
  }
  return out.sort((x, y) => x.total - y.total);
}

// ───── hotels ─────
const PRE = ['Marina', 'Crest', 'Palm', 'Harbour', 'Saffron', 'Ivory', 'Cedar', 'Lantern', 'Coral', 'Baobab', 'Sterling', 'Azure', 'Heritage', 'Summit', 'Meridian', 'Orchid'];
const SUF = ['Hotel', 'Suites', 'Residence', 'Grand Hotel', 'Lodge', 'Plaza', 'Towers', 'Inn'];
const AMEN = ['Free Wi-Fi', 'Pool', 'Gym', 'Restaurant', 'Airport shuttle', 'Air conditioning', 'Bar', 'Spa', '24h front desk', 'Parking', 'Generator backup', 'Conference rooms'];

export interface RoomRate { id: string; name: string; board: string; sleeps: number; pricePerNight: number; total: number; refundable: boolean; token?: string }
export interface Hotel {
  id: string; provider: string; name: string; city: string; country: string; area: string; stars: number; rating: number; reviews: number;
  fromPrice: number; amenities: string[]; description: string; distanceKm: number; tone: number; rooms?: RoomRate[];
}

export function hotelsIn(cityId: string): Hotel[] {
  const c = city(cityId);
  if (!c) return [];
  const list: Hotel[] = [];
  for (let i = 0; i < 14; i++) {
    const r = rng(`hotel-${c.id}-${i}`);
    const stars = i < 3 ? 5 : i < 7 ? 4 : i < 11 ? 3 : 2;
    const area = c.area[i % c.area.length]!;
    const name = `${PRE[(i + c.id.length) % PRE.length]} ${SUF[(i * 3 + c.name.length) % SUF.length]}`;
    const base = [0, 0, 24000, 42000, 80000, 150000][stars]! * c.factor * (.85 + r() * .35);
    const amen = [...AMEN].sort(() => r() - .5).slice(0, 5 + stars);
    list.push({
      id: `sbxh_${c.id}_${i}`, provider: 'sandbox', name,
      city: c.name, country: c.country, area, stars, rating: Math.round((6.8 + stars * .45 + r() * 1.1) * 10) / 10, reviews: 80 + Math.floor(r() * 2400),
      fromPrice: round500(base), amenities: amen, distanceKm: Math.round((.4 + r() * 9) * 10) / 10, tone: Math.floor(r() * 6),
      description: `${stars}-star stay in ${area}, ${c.name}. ${stars >= 4 ? 'Polished rooms, a good restaurant and a calm lobby.' : 'Clean, quiet rooms and friendly service at a fair price.'} Reliable power backup and Wi-Fi throughout.`,
    });
  }
  return list;
}

export function hotelRooms(h: Hotel, nights: number, guests: number): RoomRate[] {
  const defs = [
    { k: 'std', name: 'Standard Room', board: 'Room only', m: 1, sleeps: 2, ref: false },
    { k: 'dlx', name: 'Deluxe Room', board: 'Breakfast included', m: 1.28, sleeps: 2, ref: true },
    { k: 'fam', name: 'Family Room', board: 'Breakfast included', m: 1.6, sleeps: 4, ref: true },
    { k: 'ste', name: 'Executive Suite', board: 'Breakfast included', m: 2.1, sleeps: 3, ref: true },
  ];
  return defs.filter((d) => d.sleeps >= Math.min(guests, 2)).map((d) => {
    const per = round500(h.fromPrice * d.m);
    return { id: `${h.id}:${d.k}`, name: d.name, board: d.board, sleeps: d.sleeps, pricePerNight: per, total: per * nights, refundable: d.ref };
  });
}

export const nightsBetween = (a: string, b: string) => Math.max(0, Math.round((Date.parse(b) - Date.parse(a)) / 86400000));
export { AIRPORTS, CITIES };
