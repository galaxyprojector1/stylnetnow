import React, { useState, useEffect } from 'react';
import { CreditCard, CheckCircle2, Clock, Sun, Thermometer, Home as HomeIcon, Loader2 } from 'lucide-react';
import { ResponsiveContainer, AreaChart, Area } from 'recharts';
import { Button, Card } from '../components/UIComponents';
import { useAuth } from '../context/AuthContext';
import { getAvailableLeads, getTransactions } from '../lib/supabase';
import type { Lead as DBLead, Transaction } from '../types/database';

export const Dashboard: React.FC = () => {
  const { customer } = useAuth();
  const [leads, setLeads] = useState<DBLead[]>([]);
  const [transactions, setTransactions] = useState<Transaction[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const fetchData = async () => {
      if (!customer) return;
      try {
        const [leadsData, transData] = await Promise.all([
          getAvailableLeads({ limit: 5 }),
          getTransactions(customer.id)
        ]);
        setLeads(leadsData || []);
        setTransactions(transData || []);
      } catch (err) {
        console.error(err);
      } finally {
        setLoading(false);
      }
    };
    fetchData();
  }, [customer]);

  const chartData = [
    { name: 'Lun', value: 12 },
    { name: 'Mar', value: 18 },
    { name: 'Mer', value: 15 },
    { name: 'Jeu', value: 25 },
    { name: 'Ven', value: 20 },
  ];

  const getActivityIcon = (activity: string) => {
    switch (activity) {
      case 'PV': return <Sun size={16} className="text-orange-500" />;
      case 'PAC': return <Thermometer size={16} className="text-blue-500" />;
      default: return <HomeIcon size={16} className="text-purple-500" />;
    }
  };

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <Loader2 className="w-8 h-8 animate-spin text-primary" />
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
        <Card className="p-6">
          <div className="flex justify-between items-start">
            <div>
              <p className="text-sm font-medium text-gray-500">Solde disponible</p>
              <h2 className="text-3xl font-bold mt-2">{(customer?.balance || 0).toFixed(2)}€</h2>
            </div>
            <div className="p-2 bg-blue-50 rounded-lg">
              <CreditCard className="text-primary" size={24} />
            </div>
          </div>
          <div className="mt-4 flex gap-2">
            <Button size="sm" className="w-full">Recharger</Button>
            <Button size="sm" variant="outline" className="w-full">Factures</Button>
          </div>
        </Card>

        <Card className="p-6">
          <div className="flex justify-between items-start">
            <div>
              <p className="text-sm font-medium text-gray-500">Leads disponibles</p>
              <h2 className="text-3xl font-bold mt-2">{leads.length}+</h2>
            </div>
            <div className="p-2 bg-green-50 rounded-lg">
              <CheckCircle2 className="text-green-600" size={24} />
            </div>
          </div>
          <div className="mt-4 h-12 w-full">
            <ResponsiveContainer width="100%" height="100%">
              <AreaChart data={chartData}>
                <Area type="monotone" dataKey="value" stroke="#05B169" fill="#E6F7F0" />
              </AreaChart>
            </ResponsiveContainer>
          </div>
        </Card>

        <Card className="p-6">
          <div className="flex justify-between items-start">
            <div>
              <p className="text-sm font-medium text-gray-500">Transactions</p>
              <h2 className="text-3xl font-bold mt-2">{transactions.length}</h2>
            </div>
            <div className="p-2 bg-purple-50 rounded-lg">
              <Clock className="text-purple-600" size={24} />
            </div>
          </div>
          <p className="text-sm text-gray-500 mt-4">Historique complet dans Wallet</p>
        </Card>
      </div>

      <Card className="flex flex-col">
        <div className="p-6 border-b border-gray-100 flex justify-between items-center">
          <h3 className="font-bold text-lg">Derniers Leads Disponibles</h3>
          <Button variant="ghost" size="sm">Voir tout</Button>
        </div>
        <div className="flex-1 overflow-auto">
          <table className="w-full text-sm text-left">
            <thead className="bg-gray-50 text-gray-500">
              <tr>
                <th className="px-6 py-3 font-medium">Type</th>
                <th className="px-6 py-3 font-medium">Dept</th>
                <th className="px-6 py-3 font-medium text-right">Prix</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {leads.map(lead => (
                <tr key={lead.id} className="hover:bg-gray-50">
                  <td className="px-6 py-4">
                    <div className="flex items-center gap-2">
                      {getActivityIcon(lead.activity)}
                      <span className="font-medium">{lead.activity}</span>
                    </div>
                  </td>
                  <td className="px-6 py-4 text-gray-500">{lead.department}</td>
                  <td className="px-6 py-4 text-right font-medium">{lead.price}€</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </Card>
    </div>
  );
};
