import React, { useState, useEffect } from 'react';
import { Wallet, Loader2 } from 'lucide-react';
import { Button, Card, Badge } from '../components/UIComponents';
import { useAuth } from '../context/AuthContext';
import { getTransactions } from '../lib/supabase';
import type { Transaction } from '../types/database';

export const WalletPage: React.FC = () => {
  const { customer } = useAuth();
  const [transactions, setTransactions] = useState<Transaction[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const fetchTransactions = async () => {
      if (!customer) return;
      try {
        const data = await getTransactions(customer.id);
        setTransactions(data || []);
      } catch (err) {
        console.error(err);
      } finally {
        setLoading(false);
      }
    };
    fetchTransactions();
  }, [customer]);

  return (
    <div className="space-y-8">
      <h1 className="text-2xl font-bold text-gray-900">Portefeuille</h1>

      <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
        <Card className="p-8 col-span-2 bg-gradient-to-br from-primary to-blue-700 text-white border-none">
          <div className="flex justify-between items-start">
            <div>
              <p className="text-blue-100 font-medium mb-1">Solde actuel</p>
              <h2 className="text-5xl font-bold">{(customer?.balance || 0).toFixed(2)}€</h2>
            </div>
            <div className="bg-white/20 p-3 rounded-xl backdrop-blur-sm">
              <Wallet className="text-white" size={32} />
            </div>
          </div>
          <div className="mt-8 flex gap-4">
            <Button className="bg-white text-primary hover:bg-blue-50 border-none">Ajouter des fonds</Button>
            <Button className="bg-blue-800 text-white hover:bg-blue-900 border-none">Telecharger RIB</Button>
          </div>
        </Card>

        <Card className="p-6">
          <h3 className="font-bold text-lg mb-4">Mon compte</h3>
          <div className="space-y-3">
            <div>
              <p className="text-sm text-gray-500">Entreprise</p>
              <p className="font-medium">{customer?.company_name}</p>
            </div>
            <div>
              <p className="text-sm text-gray-500">Email</p>
              <p className="font-medium">{customer?.email}</p>
            </div>
          </div>
        </Card>
      </div>

      <Card>
        <div className="p-6 border-b border-gray-200">
          <h3 className="font-bold text-lg">Historique des transactions</h3>
        </div>
        {loading ? (
          <div className="flex items-center justify-center h-32">
            <Loader2 className="w-6 h-6 animate-spin text-primary" />
          </div>
        ) : (
          <table className="w-full text-left text-sm">
            <thead className="bg-gray-50">
              <tr>
                <th className="px-6 py-3 font-medium text-gray-500">Date</th>
                <th className="px-6 py-3 font-medium text-gray-500">Description</th>
                <th className="px-6 py-3 font-medium text-gray-500">Type</th>
                <th className="px-6 py-3 font-medium text-gray-500 text-right">Montant</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {transactions.map(t => (
                <tr key={t.id}>
                  <td className="px-6 py-4 text-gray-600">
                    {t.created_at ? new Date(t.created_at).toLocaleDateString('fr-FR') : '-'}
                  </td>
                  <td className="px-6 py-4 font-medium">{t.description || '-'}</td>
                  <td className="px-6 py-4">
                    <Badge variant={t.type === 'credit' ? 'success' : 'neutral'}>
                      {t.type === 'credit' ? 'Depot' : 'Achat'}
                    </Badge>
                  </td>
                  <td className={`px-6 py-4 text-right font-bold ${t.type === 'credit' ? 'text-green-600' : 'text-gray-900'}`}>
                    {t.type === 'credit' ? '+' : '-'}{t.amount}€
                  </td>
                </tr>
              ))}
              {transactions.length === 0 && (
                <tr>
                  <td colSpan={4} className="px-6 py-8 text-center text-gray-500">
                    Aucune transaction
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        )}
      </Card>
    </div>
  );
};
