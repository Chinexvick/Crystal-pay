import { env } from '../env';
import type { FlightOffer, Slice } from './sandbox';

// Duffel (flights). Active only when DUFFEL_TOKEN is set. A token starting `duffel_test_` is the free test mode.
const BASE = 'https://api.duffel.com';
const FX: Record<string, number> = { NGN: 1, USD: Number(process.env.FX_USD_NGN || 1500), GBP: Number(process.env.FX_GBP_NGN || 1900), EUR: Number(process.env.FX_EUR_NGN || 1650) };

export const duffelEnabled = () => !!process.env.DUFFEL_TOKEN;

async function call(path: string, method: 'GET' | 'POST', body?: unknown): Promise<any> {
  const res = await fetch(BASE + path, { method, headers: { Authorization: `Bearer ${process.env.DUFFEL_TOKEN}`, 'Duffel-Version': 'v2', 'Content-Type': 'application/json', Accept: 'application/json' }, body: body ? JSON.stringify(body) : undefined });
  const j: any = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(j?.errors?.[0]?.message || `Duffel ${res.status}`);
  return j;
}

const mins = (iso: string) => { const m = /P(?:(\d+)D)?T?(?:(\d+)H)?(?:(\d+)M)?/.exec(iso) ?? []; return Number(m[1] ?? 0) * 1440 + Number(m[2] ?? 0) * 60 + Number(m[3] ?? 0); };

export async function duffelSearch(p: { from: string; to: string; date: string; returnDate?: string; adults: number; cabin: string }): Promise<FlightOffer[]> {
  const slices = [{ origin: p.from, destination: p.to, departure_date: p.date }, ...(p.returnDate ? [{ origin: p.to, destination: p.from, departure_date: p.returnDate }] : [])];
  const j = await call('/air/offer_requests?return_offers=true&supplier_timeout=15000', 'POST', { data: { slices, passengers: Array.from({ length: p.adults }, () => ({ type: 'adult' })), cabin_class: p.cabin } });
  const offers: any[] = j?.data?.offers ?? [];
  return offers.slice(0, 25).map((o) => {
    const fx = FX[o.total_currency] ?? 1;
    const total = Math.round((Number(o.total_amount) * fx) / 500) * 500;
    const sl: Slice[] = (o.slices as any[]).map((s) => {
      const segs: any[] = s.segments;
      const first = segs[0], last = segs[segs.length - 1];
      return {
        from: { code: s.origin.iata_code, city: s.origin.city_name || s.origin.name, time: String(first.departing_at).slice(0, 19) },
        to: { code: s.destination.iata_code, city: s.destination.city_name || s.destination.name, time: String(last.arriving_at).slice(0, 19) },
        durationMin: mins(s.duration),
        airline: { code: first.marketing_carrier?.iata_code ?? o.owner.iata_code, name: first.marketing_carrier?.name ?? o.owner.name },
        flightNo: `${first.marketing_carrier?.iata_code ?? ''}${first.marketing_carrier_flight_number ?? ''}`,
        stops: segs.slice(1).map((sg, i) => ({ code: sg.origin.iata_code, city: sg.origin.city_name || sg.origin.name, layoverMin: Math.max(0, Math.round((Date.parse(sg.departing_at) - Date.parse(segs[i].arriving_at)) / 60000)) })),
      };
    });
    return {
      id: String(o.id), provider: 'duffel', slices: sl, cabin: p.cabin, adults: p.adults, pricePerAdult: Math.round(total / p.adults), total, currency: 'NGN' as const,
      refundable: !!o.conditions?.refund_before_departure?.allowed, baggage: 'As per fare', seatsLeft: 9,
      providerRef: { offerId: o.id, amount: o.total_amount, currency: o.total_currency, passengerIds: (o.passengers as any[]).map((x) => x.id) },
    };
  });
}

export interface PaxIn { title: string; firstName: string; lastName: string; dob: string; gender: 'm' | 'f' }

export async function duffelBook(ref: { offerId: string; amount: string; currency: string; passengerIds: string[] }, pax: PaxIn[], email: string, phoneE164: string): Promise<{ id: string; pnr: string }> {
  const j = await call('/air/orders', 'POST', {
    data: {
      type: 'instant', selected_offers: [ref.offerId],
      passengers: pax.map((x, i) => ({ id: ref.passengerIds[i], title: x.title.toLowerCase(), gender: x.gender, given_name: x.firstName, family_name: x.lastName, born_on: x.dob, email, phone_number: phoneE164 })),
      payments: [{ type: 'balance', currency: ref.currency, amount: ref.amount }],
    },
  });
  return { id: String(j.data.id), pnr: String(j.data.booking_reference) };
}
void env;
