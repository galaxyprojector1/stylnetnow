import { createClient } from '@supabase/supabase-js';
import type { Database } from '../types/database';

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY;

if (!supabaseUrl || !supabaseAnonKey) {
  throw new Error('Missing Supabase environment variables');
}

export const supabase = createClient<Database>(supabaseUrl, supabaseAnonKey);

// Helper to get current user
export const getCurrentUser = async () => {
  const { data: { user } } = await supabase.auth.getUser();
  return user;
};

// Helper to get customer profile
export const getCustomerProfile = async (userId: string) => {
  const { data, error } = await supabase
    .from('mp_customers')
    .select('*')
    .eq('user_id', userId)
    .single();

  if (error) throw error;
  return data;
};

// Helper to get available leads
export const getAvailableLeads = async (filters?: {
  department?: string;
  activity?: string;
  limit?: number;
}) => {
  let query = supabase
    .from('mp_leads')
    .select('*')
    .eq('status', 'available')
    .order('created_at', { ascending: false });

  if (filters?.department) {
    query = query.eq('department', filters.department);
  }
  if (filters?.activity) {
    query = query.eq('activity', filters.activity);
  }
  if (filters?.limit) {
    query = query.limit(filters.limit);
  }

  const { data, error } = await query;
  if (error) throw error;
  return data;
};

// Helper to purchase a lead
export const purchaseLead = async (customerId: string, leadId: string) => {
  const { data, error } = await supabase
    .rpc('purchase_lead', {
      p_customer_id: customerId,
      p_lead_id: leadId
    });

  if (error) throw error;
  return data;
};

// Helper to get wallet transactions
export const getTransactions = async (customerId: string) => {
  const { data, error } = await supabase
    .from('mp_transactions')
    .select('*')
    .eq('customer_id', customerId)
    .order('created_at', { ascending: false });

  if (error) throw error;
  return data;
};

// Helper to get purchase history
export const getPurchases = async (customerId: string) => {
  const { data, error } = await supabase
    .from('mp_purchases')
    .select(`
      *,
      mp_leads (*)
    `)
    .eq('customer_id', customerId)
    .order('created_at', { ascending: false });

  if (error) throw error;
  return data;
};
