import { CITIES, city } from './data';
import type { Hotel } from './sandbox';

// LiteAPI (hotels). Active only when LITEAPI_KEY is set (a sandbox key is free). Search only for now.
const BASE = 'https://api.liteapi.travel/v3.0';
export const liteEnabled = () => !!process.env.LITEAPI_KEY;

async function call(path: string, method: 'GET' | 'POST', body?: unknown): Promise<any> {
  const res = await fetch(BASE + path, { method, headers: { 'X-API-Key': String(process.env.LITEAPI_KEY), accept: 'application/json', 'content-type': 'application/json' }, body: body ? JSON.stringify(body) : undefined });
  const j: any = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(j?.error?.message || `LiteAPI ${res.status}`);
  return j;
}

export async function liteSearch(p: { city: string; checkIn: string; checkOut: string; guests: number }): Promise<Hotel[]> {
  const c = city(p.city) ?? CITIES[0]!;
  const list = await call(`/data/hotels?countryCode=${c.cc}&cityName=${encodeURIComponent(c.name)}&limit=25`, 'GET');
  const hotels: any[] = list.data ?? [];
  if (!hotels.length) return [];
  const rates = await call('/hotels/rates', 'POST', { hotelIds: hotels.map((h) => h.id), occupancies: [{ adults: p.guests }], currency: 'NGN', guestNationality: 'NG', checkin: p.checkIn, checkout: p.checkOut });
  const byId = new Map<string, number>();
  for (const r of rates.data ?? []) {
    const totals = (r.roomTypes ?? []).map((t: any) => Number(t.rates?.[0]?.retailRate?.total?.[0]?.amount)).filter((n: number) => n > 0);
    if (totals.length) byId.set(r.hotelId, Math.min(...totals));
  }
  const nights = Math.max(1, Math.round((Date.parse(p.checkOut) - Date.parse(p.checkIn)) / 86400000));
  return hotels.filter((h) => byId.has(h.id)).map((h, i) => ({
    id: `lite_${h.id}`, provider: 'liteapi', name: h.name, city: h.city || c.name, country: c.country, area: h.address || c.name, stars: Math.round(h.stars || 3), rating: Math.round((h.rating || 8) * 10) / 10,
    reviews: h.reviewCount || 0, fromPrice: Math.round(byId.get(h.id)! / nights / 500) * 500, amenities: [], description: String(h.hotelDescription || '').replace(/<[^>]+>/g, '').slice(0, 280), distanceKm: 0, tone: i % 6,
  }));
}
