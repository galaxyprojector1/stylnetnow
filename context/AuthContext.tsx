import React, { createContext, useContext, useState, useEffect } from 'react';
import { supabase, getCustomerProfile } from '../lib/supabase';
import type { User as SupabaseUser } from '@supabase/supabase-js';
import type { Customer } from '../types/database';

interface AuthContextType {
  user: SupabaseUser | null;
  customer: Customer | null;
  loading: boolean;
  logout: () => Promise<void>;
  refreshCustomer: () => Promise<void>;
}

const AuthContext = createContext<AuthContextType>({} as AuthContextType);

export const useAuth = () => useContext(AuthContext);

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [user, setUser] = useState<SupabaseUser | null>(null);
  const [customer, setCustomer] = useState<Customer | null>(null);
  const [loading, setLoading] = useState(true);

  const refreshCustomer = async () => {
    if (!user) return;
    try {
      const profile = await getCustomerProfile(user.id);
      setCustomer(profile);
    } catch (err) {
      console.error('Error fetching customer:', err);
    }
  };

  useEffect(() => {
    // Check initial session
    supabase.auth.getSession().then(({ data: { session } }) => {
      setUser(session?.user ?? null);
      setLoading(false);
    });

    // Listen for auth changes
    const { data: { subscription } } = supabase.auth.onAuthStateChange(async (_event, session) => {
      setUser(session?.user ?? null);
      if (session?.user) {
        try {
          const profile = await getCustomerProfile(session.user.id);
          setCustomer(profile);
        } catch (err) {
          console.error('Error fetching customer:', err);
        }
      } else {
        setCustomer(null);
      }
    });

    return () => subscription.unsubscribe();
  }, []);

  useEffect(() => {
    if (user) {
      refreshCustomer();
    }
  }, [user]);

  const logout = async () => {
    await supabase.auth.signOut();
    setUser(null);
    setCustomer(null);
  };

  return (
    <AuthContext.Provider value={{ user, customer, loading, logout, refreshCustomer }}>
      {children}
    </AuthContext.Provider>
  );
};
