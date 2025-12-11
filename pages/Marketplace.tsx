import React, { useState, useEffect } from 'react';
import { Sun, Thermometer, Home as HomeIcon, Loader2 } from 'lucide-react';
import { Button, Card } from '../components/UIComponents';
import { useAuth } from '../context/AuthContext';
import { getAvailableLeads, purchaseLead } from '../lib/supabase';
import type { Lead as DBLead } from '../types/database';

export const Marketplace: React.FC = () => {
  const { customer, refreshCustomer } = useAuth();
  const [leads, setLeads] = useState<DBLead[]>([]);
  const [filterType, setFilterType] = useState<string>('ALL');
  const [loading, setLoading] = useState(true);
  const [purchasing, setPurchasing] = useState<string | null>(null);

  const fetchLeads = async () => {
    try {
      const data = await getAvailableLeads({
        activity: filterType === 'ALL' ? undefined : filterType
      });
      setLeads(data || []);
    } catch (err) {
      console.error(err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchLeads();
  }, [filterType]);

  const handlePurchase = async (leadId: string) => {
    if (!customer) return;
    setPurchasing(leadId);
    try {
      const result = await purchaseLead(customer.id, leadId);
      if (result.success) {
        await refreshCustomer();
        await fetchLeads();
        alert('Lead achete avec succes !');
      } else {
        alert(result.error || 'Erreur lors de l\'achat');
      }
    } catch (err: any) {
      alert(err.message || 'Erreur lors de l\'achat');
    } finally {
      setPurchasing(null);
    }
  };

  const getActivityIcon = (activity: string) => {
    switch (activity) {
      case 'PV': return <Sun size={18} />;
      case 'PAC': return <Thermometer size={18} />;
      default: return <HomeIcon size={18} />;
    }
  };

  const getActivityColor = (activity: string) => {
    switch (activity) {
      case 'PV': return 'bg-orange-100 text-orange-600';
      case 'PAC': return 'bg-blue-100 text-blue-600';
      default: return 'bg-purple-100 text-purple-600';
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row justify-between items-start sm:items-center gap-4">
        <div>
          <h1 className="text-2xl font-bold text-gray-900">Achat de Stock</h1>
          <p className="text-gray-500">Achetez instantanement des leads disponibles. Solde: <strong>{(customer?.balance || 0).toFixed(2)}€</strong></p>
        </div>
        <div className="flex gap-2">
          <Button variant={filterType === 'ALL' ? 'primary' : 'outline'} onClick={() => setFilterType('ALL')}>Tous</Button>
          <Button variant={filterType === 'PV' ? 'primary' : 'outline'} onClick={() => setFilterType('PV')}>Solaire</Button>
          <Button variant={filterType === 'PAC' ? 'primary' : 'outline'} onClick={() => setFilterType('PAC')}>PAC</Button>
          <Button variant={filterType === 'ITE' ? 'primary' : 'outline'} onClick={() => setFilterType('ITE')}>ITE</Button>
        </div>
      </div>

      {loading ? (
        <div className="flex items-center justify-center h-64">
          <Loader2 className="w-8 h-8 animate-spin text-primary" />
        </div>
      ) : (
        <Card className="overflow-hidden">
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="bg-gray-50 border-b border-gray-200">
                <tr>
                  <th className="px-6 py-4 font-semibold text-gray-700">Type</th>
                  <th className="px-6 py-4 font-semibold text-gray-700">Departement</th>
                  <th className="px-6 py-4 font-semibold text-gray-700">Date</th>
                  <th className="px-6 py-4 font-semibold text-gray-700 text-right">Prix</th>
                  <th className="px-6 py-4 font-semibold text-gray-700"></th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-100">
                {leads.map((lead) => (
                  <tr key={lead.id} className="hover:bg-blue-50/30 transition-colors">
                    <td className="px-6 py-4">
                      <div className="flex items-center gap-3">
                        <div className={`p-2 rounded-lg ${getActivityColor(lead.activity)}`}>
                          {getActivityIcon(lead.activity)}
                        </div>
                        <div>
                          <div className="font-medium text-gray-900">{lead.activity}</div>
                          <div className="text-xs text-gray-500">ID: {lead.id.slice(0, 8)}</div>
                        </div>
                      </div>
                    </td>
                    <td className="px-6 py-4">
                      <div className="font-medium text-gray-900">Dept {lead.department}</div>
                    </td>
                    <td className="px-6 py-4 text-gray-500">
                      {lead.created_at ? new Date(lead.created_at).toLocaleDateString('fr-FR') : '-'}
                    </td>
                    <td className="px-6 py-4 text-right">
                      <div className="font-bold text-lg">{lead.price}€</div>
                    </td>
                    <td className="px-6 py-4 text-right">
                      <Button
                        size="sm"
                        onClick={() => handlePurchase(lead.id)}
                        disabled={purchasing === lead.id || (customer?.balance || 0) < lead.price}
                      >
                        {purchasing === lead.id ? 'Achat...' : 'Acheter'}
                      </Button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
            {leads.length === 0 && (
              <div className="text-center py-12 text-gray-500">
                Aucun lead disponible pour ce filtre
              </div>
            )}
          </div>
        </Card>
      )}
    </div>
  );
};
