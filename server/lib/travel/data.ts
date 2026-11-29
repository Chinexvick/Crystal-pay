export interface Airport { code: string; city: string; name: string; country: string; cc: string; lat: number; lon: number }

export const AIRPORTS: Airport[] = [
  { code: 'LOS', city: 'Lagos', name: 'Murtala Muhammed International', country: 'Nigeria', cc: 'NG', lat: 6.577, lon: 3.321 },
  { code: 'ABV', city: 'Abuja', name: 'Nnamdi Azikiwe International', country: 'Nigeria', cc: 'NG', lat: 9.007, lon: 7.263 },
  { code: 'PHC', city: 'Port Harcourt', name: 'Port Harcourt International', country: 'Nigeria', cc: 'NG', lat: 5.015, lon: 6.949 },
  { code: 'KAN', city: 'Kano', name: 'Mallam Aminu Kano International', country: 'Nigeria', cc: 'NG', lat: 12.048, lon: 8.525 },
  { code: 'ENU', city: 'Enugu', name: 'Akanu Ibiam International', country: 'Nigeria', cc: 'NG', lat: 6.474, lon: 7.562 },
  { code: 'QOW', city: 'Owerri', name: 'Sam Mbakwe International', country: 'Nigeria', cc: 'NG', lat: 5.427, lon: 7.206 },
  { code: 'CBQ', city: 'Calabar', name: 'Margaret Ekpo International', country: 'Nigeria', cc: 'NG', lat: 4.976, lon: 8.347 },
  { code: 'QUO', city: 'Uyo', name: 'Victor Attah International', country: 'Nigeria', cc: 'NG', lat: 5.0, lon: 7.84 },
  { code: 'BNI', city: 'Benin City', name: 'Benin Airport', country: 'Nigeria', cc: 'NG', lat: 6.317, lon: 5.595 },
  { code: 'KAD', city: 'Kaduna', name: 'Kaduna International', country: 'Nigeria', cc: 'NG', lat: 10.696, lon: 7.32 },
  { code: 'JOS', city: 'Jos', name: 'Yakubu Gowon Airport', country: 'Nigeria', cc: 'NG', lat: 9.64, lon: 8.869 },
  { code: 'ILR', city: 'Ilorin', name: 'Ilorin International', country: 'Nigeria', cc: 'NG', lat: 8.44, lon: 4.494 },
  { code: 'ACC', city: 'Accra', name: 'Kotoka International', country: 'Ghana', cc: 'GH', lat: 5.605, lon: -0.167 },
  { code: 'NBO', city: 'Nairobi', name: 'Jomo Kenyatta International', country: 'Kenya', cc: 'KE', lat: -1.319, lon: 36.927 },
  { code: 'JNB', city: 'Johannesburg', name: 'O. R. Tambo International', country: 'South Africa', cc: 'ZA', lat: -26.139, lon: 28.246 },
  { code: 'CAI', city: 'Cairo', name: 'Cairo International', country: 'Egypt', cc: 'EG', lat: 30.122, lon: 31.406 },
  { code: 'ADD', city: 'Addis Ababa', name: 'Bole International', country: 'Ethiopia', cc: 'ET', lat: 8.978, lon: 38.799 },
  { code: 'DKR', city: 'Dakar', name: 'Blaise Diagne International', country: 'Senegal', cc: 'SN', lat: 14.67, lon: -17.07 },
  { code: 'CMN', city: 'Casablanca', name: 'Mohammed V International', country: 'Morocco', cc: 'MA', lat: 33.367, lon: -7.59 },
  { code: 'LHR', city: 'London', name: 'Heathrow', country: 'United Kingdom', cc: 'GB', lat: 51.47, lon: -0.454 },
  { code: 'CDG', city: 'Paris', name: 'Charles de Gaulle', country: 'France', cc: 'FR', lat: 49.009, lon: 2.548 },
  { code: 'AMS', city: 'Amsterdam', name: 'Schiphol', country: 'Netherlands', cc: 'NL', lat: 52.31, lon: 4.768 },
  { code: 'FRA', city: 'Frankfurt', name: 'Frankfurt am Main', country: 'Germany', cc: 'DE', lat: 50.033, lon: 8.571 },
  { code: 'IST', city: 'Istanbul', name: 'Istanbul Airport', country: 'Türkiye', cc: 'TR', lat: 41.275, lon: 28.752 },
  { code: 'DXB', city: 'Dubai', name: 'Dubai International', country: 'United Arab Emirates', cc: 'AE', lat: 25.253, lon: 55.366 },
  { code: 'DOH', city: 'Doha', name: 'Hamad International', country: 'Qatar', cc: 'QA', lat: 25.273, lon: 51.608 },
  { code: 'JFK', city: 'New York', name: 'John F. Kennedy International', country: 'United States', cc: 'US', lat: 40.641, lon: -73.778 },
  { code: 'ATL', city: 'Atlanta', name: 'Hartsfield-Jackson International', country: 'United States', cc: 'US', lat: 33.64, lon: -84.428 },
  { code: 'YYZ', city: 'Toronto', name: 'Pearson International', country: 'Canada', cc: 'CA', lat: 43.677, lon: -79.631 },
  { code: 'BOM', city: 'Mumbai', name: 'Chhatrapati Shivaji Maharaj International', country: 'India', cc: 'IN', lat: 19.089, lon: 72.866 },
  { code: 'SIN', city: 'Singapore', name: 'Changi', country: 'Singapore', cc: 'SG', lat: 1.359, lon: 103.989 },
];

export const airport = (code: string) => AIRPORTS.find((a) => a.code === code.toUpperCase());

export interface Airline { code: string; name: string; hub?: string; domestic?: boolean }
export const AIRLINES: Airline[] = [
  { code: 'P4', name: 'Air Peace', hub: 'LOS', domestic: true },
  { code: 'QI', name: 'Ibom Air', hub: 'QUO', domestic: true },
  { code: 'UN', name: 'United Nigeria Airlines', hub: 'ABV', domestic: true },
  { code: 'OJ', name: 'Overland Airways', hub: 'LOS', domestic: true },
  { code: 'ET', name: 'Ethiopian Airlines', hub: 'ADD' },
  { code: 'TK', name: 'Turkish Airlines', hub: 'IST' },
  { code: 'QR', name: 'Qatar Airways', hub: 'DOH' },
  { code: 'EK', name: 'Emirates', hub: 'DXB' },
  { code: 'BA', name: 'British Airways', hub: 'LHR' },
  { code: 'KL', name: 'KLM', hub: 'AMS' },
  { code: 'LH', name: 'Lufthansa', hub: 'FRA' },
  { code: 'KQ', name: 'Kenya Airways', hub: 'NBO' },
  { code: 'AT', name: 'Royal Air Maroc', hub: 'CMN' },
];

export interface City { id: string; name: string; country: string; cc: string; area: string[]; factor: number }
export const CITIES: City[] = [
  { id: 'lagos', name: 'Lagos', country: 'Nigeria', cc: 'NG', area: ['Victoria Island', 'Ikoyi', 'Lekki Phase 1', 'Ikeja GRA', 'Maryland', 'Yaba', 'Surulere', 'Oniru'], factor: 1.15 },
  { id: 'abuja', name: 'Abuja', country: 'Nigeria', cc: 'NG', area: ['Maitama', 'Wuse 2', 'Asokoro', 'Garki', 'Jabi', 'Central Business District'], factor: 1.1 },
  { id: 'port-harcourt', name: 'Port Harcourt', country: 'Nigeria', cc: 'NG', area: ['GRA Phase 2', 'Trans-Amadi', 'Rumuola', 'Old GRA'], factor: 1 },
  { id: 'kano', name: 'Kano', country: 'Nigeria', cc: 'NG', area: ['Nassarawa GRA', 'Bompai', 'Sabon Gari'], factor: .8 },
  { id: 'enugu', name: 'Enugu', country: 'Nigeria', cc: 'NG', area: ['Independence Layout', 'GRA', 'Ogui'], factor: .85 },
  { id: 'calabar', name: 'Calabar', country: 'Nigeria', cc: 'NG', area: ['Marina Resort Area', 'Ekorinim', 'Diamond Hill'], factor: .85 },
  { id: 'accra', name: 'Accra', country: 'Ghana', cc: 'GH', area: ['Airport Residential', 'Osu', 'Cantonments', 'East Legon'], factor: 1.2 },
  { id: 'nairobi', name: 'Nairobi', country: 'Kenya', cc: 'KE', area: ['Westlands', 'Kilimani', 'Upper Hill', 'Karen'], factor: 1.25 },
  { id: 'dubai', name: 'Dubai', country: 'United Arab Emirates', cc: 'AE', area: ['Downtown', 'Dubai Marina', 'Deira', 'Business Bay'], factor: 2.6 },
  { id: 'london', name: 'London', country: 'United Kingdom', cc: 'GB', area: ['Westminster', 'Kensington', 'Shoreditch', 'Canary Wharf'], factor: 3.2 },
  { id: 'paris', name: 'Paris', country: 'France', cc: 'FR', area: ['Le Marais', 'Latin Quarter', 'Montmartre', 'Champs-Élysées'], factor: 3 },
  { id: 'istanbul', name: 'Istanbul', country: 'Türkiye', cc: 'TR', area: ['Sultanahmet', 'Beyoğlu', 'Şişli', 'Beşiktaş'], factor: 1.6 },
];
export const city = (id: string) => CITIES.find((c) => c.id === id.toLowerCase());
