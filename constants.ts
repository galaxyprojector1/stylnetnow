import { Department, Lead, User, WalletTransaction, Order } from './types';

export const APP_NAME = "StylNetNow";

export const MOCK_USER: User = {
  id: 'u1',
  name: 'Alexandre Dubois',
  companyName: 'EcoRénov France',
  balance: 1250.00,
  role: 'BUYER'
};

export const DEPARTMENTS: Department[] = [
  { code: '01', name: 'Ain', region: 'Auvergne-Rhône-Alpes' },
  { code: '06', name: 'Alpes-Maritimes', region: 'PACA' },
  { code: '13', name: 'Bouches-du-Rhône', region: 'PACA' },
  { code: '31', name: 'Haute-Garonne', region: 'Occitanie' },
  { code: '33', name: 'Gironde', region: 'Nouvelle-Aquitaine' },
  { code: '44', name: 'Loire-Atlantique', region: 'Pays de la Loire' },
  { code: '59', name: 'Nord', region: 'Hauts-de-France' },
  { code: '67', name: 'Bas-Rhin', region: 'Grand Est' },
  { code: '69', name: 'Rhône', region: 'Auvergne-Rhône-Alpes' },
  { code: '75', name: 'Paris', region: 'Île-de-France' },
  { code: '77', name: 'Seine-et-Marne', region: 'Île-de-France' },
  { code: '78', name: 'Yvelines', region: 'Île-de-France' },
  { code: '83', name: 'Var', region: 'PACA' },
  { code: '91', name: 'Essonne', region: 'Île-de-France' },
  { code: '92', name: 'Hauts-de-Seine', region: 'Île-de-France' },
  { code: '93', name: 'Seine-Saint-Denis', region: 'Île-de-France' },
];

export const MOCK_LEADS: Lead[] = Array.from({ length: 15 }).map((_, i) => ({
  id: `L-${1000 + i}`,
  type: i % 3 === 0 ? 'SOLAR_PANEL' : i % 3 === 1 ? 'HEAT_PUMP' : 'INSULATION',
  department: DEPARTMENTS[i % DEPARTMENTS.length].code,
  zipCode: `${DEPARTMENTS[i % DEPARTMENTS.length].code}000`,
  city: DEPARTMENTS[i % DEPARTMENTS.length].name,
  prospectName: 'M. *****',
  generatedAt: new Date(Date.now() - Math.random() * 86400000 * 2).toISOString(),
  price: 32, // Prix de base 32€
  status: 'AVAILABLE',
  incomeCategory: 'MIDDLE',
  homeowner: true,
}));

export const RECENT_TRANSACTIONS: WalletTransaction[] = [
  { id: 't1', date: '2023-10-25', amount: -250, type: 'DEBIT', description: 'Achat leads (Pack 5)' },
  { id: 't2', date: '2023-10-24', amount: 500, type: 'CREDIT', description: 'Rechargement CB' },
  { id: 't3', date: '2023-10-20', amount: -120, type: 'DEBIT', description: 'Achat leads unitaires' },
  { id: 't4', date: '2023-10-15', amount: 1000, type: 'CREDIT', description: 'Virement bancaire' },
];

export const MOCK_ORDERS: Order[] = [
  { id: 'CMD-8832', date: '2023-10-25', items: 5, total: 225, status: 'COMPLETED', type: 'INSTANT_BUY' },
  { id: 'CMD-8801', date: '2023-10-20', items: 3, total: 135, status: 'COMPLETED', type: 'INSTANT_BUY' },
  { id: 'CMD-PROG-1', date: '2023-10-18', items: 10, total: 450, status: 'PENDING', type: 'PROGRAMMED' },
];
