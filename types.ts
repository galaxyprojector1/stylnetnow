export type LeadType = 'SOLAR_PANEL' | 'HEAT_PUMP' | 'INSULATION';

export interface Lead {
  id: string;
  type: LeadType;
  department: string;
  zipCode: string;
  city: string;
  prospectName: string; // Obfuscated in public view
  generatedAt: string;
  price: number;
  status: 'AVAILABLE' | 'SOLD';
  incomeCategory: 'VERY_LOW' | 'LOW' | 'MIDDLE' | 'HIGH';
  homeowner: boolean;
}

export interface Order {
  id: string;
  date: string;
  items: number;
  total: number;
  status: 'COMPLETED' | 'PENDING' | 'CANCELLED';
  type: 'INSTANT_BUY' | 'PROGRAMMED';
}

export interface WalletTransaction {
  id: string;
  date: string;
  amount: number;
  type: 'CREDIT' | 'DEBIT';
  description: string;
}

export interface Department {
  code: string;
  name: string;
  region: string;
}

export interface User {
  id: string;
  name: string;
  companyName: string;
  balance: number;
  role: 'BUYER' | 'ADMIN';
}
