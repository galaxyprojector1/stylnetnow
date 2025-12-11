import React, { useState, useEffect, createContext, useContext, useMemo } from 'react';
import { HashRouter, Routes, Route, useNavigate, Navigate } from 'react-router-dom';
import {
  BarChart, Bar, XAxis, YAxis, Tooltip, ResponsiveContainer, AreaChart, Area
} from 'recharts';
import {
  CreditCard,
  CheckCircle2,
  Clock,
  Sun,
  Thermometer,
  Zap,
  Wallet,
  Map as MapIcon,
  List,
  Home as HomeIcon,
  Loader2
} from 'lucide-react';
import { Layout } from './components/Layout';
import { Button, Card, Badge, Input } from './components/UIComponents';
import { FranceMapSelector } from './components/FranceMapSelector';
import { LoginPage, SignupPage } from './components/AuthPages';
import { supabase, getCustomerProfile, getAvailableLeads, purchaseLead, getTransactions } from './lib/supabase';
import { APP_NAME, MOCK_ORDERS, DEPARTMENTS } from './constants';
import type { User as SupabaseUser } from '@supabase/supabase-js';
import type { Customer, Lead as DBLead, Transaction } from './types/database';

// --- CONTEXT ---
interface AuthContextType {
  user: SupabaseUser | null;
  customer: Customer | null;
  loading: boolean;
  logout: () => Promise<void>;
  refreshCustomer: () => Promise<void>;
}
const AuthContext = createContext<AuthContextType>({} as AuthContextType);
export const useAuth = () => useContext(AuthContext);

// --- PROTECTED ROUTE ---
const ProtectedRoute: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const { user, loading } = useAuth();

  if (loading) {
    return (
      <div className="min-h-screen flex items-center justify-center">
        <Loader2 className="w-8 h-8 animate-spin text-primary" />
      </div>
    );
  }

  if (!user) {
    return <Navigate to="/login" replace />;
  }

  return <>{children}</>;
};

// --- PAGES ---

// 1. LANDING PAGE
const LandingPage = () => {
  const navigate = useNavigate();
  const { user } = useAuth();

  useEffect(() => {
    if (user) navigate('/dashboard');
  }, [user, navigate]);

  return (
    <div className="min-h-screen bg-white text-dark">
      <nav className="border-b border-gray-100 sticky top-0 bg-white/80 backdrop-blur-md z-50">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <div className="flex items-center gap-2 font-bold text-xl text-primary">
            <div className="w-8 h-8 bg-primary rounded-full flex items-center justify-center text-white">
              <Zap size={18} fill="currentColor" />
            </div>
            {APP_NAME}
          </div>
          <div className="flex gap-4">
            <Button variant="ghost" onClick={() => navigate('/login')}>Connexion</Button>
            <Button onClick={() => navigate('/signup')}>Commencer</Button>
          </div>
        </div>
      </nav>

      <section className="relative overflow-hidden pt-20 pb-32">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 text-center">
          <h1 className="text-5xl md:text-7xl font-bold tracking-tight mb-6">
            Le futur de l'achat de <br className="hidden md:block"/>
            <span className="text-primary">leads renovation</span>
          </h1>
          <p className="text-xl text-gray-500 max-w-2xl mx-auto mb-10">
            Accedez a des leads exclusifs et qualifies en temps reel. Solaire, PAC, Isolation.
            Achat direct ou programme par zone geographique.
          </p>
          <div className="flex justify-center gap-4">
            <Button size="lg" className="rounded-full px-8" onClick={() => navigate('/signup')}>
              Voir les leads disponibles
            </Button>
            <Button size="lg" variant="outline" className="rounded-full px-8" onClick={() => navigate('/login')}>
              Se connecter
            </Button>
          </div>
        </div>
      </section>

      <section className="bg-gray-50 py-24">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="grid md:grid-cols-3 gap-8">
            <Card className="p-8 border-none shadow-lg">
              <div className="w-12 h-12 bg-blue-100 rounded-xl flex items-center justify-center text-primary mb-6">
                <Sun size={24} />
              </div>
              <h3 className="text-xl font-bold mb-3">Leads Solaires (PV)</h3>
              <p className="text-gray-500">Proprietaires interesses par l'autoconsommation photovoltaique.</p>
            </Card>
            <Card className="p-8 border-none shadow-lg">
              <div className="w-12 h-12 bg-green-100 rounded-xl flex items-center justify-center text-green-600 mb-6">
                <Thermometer size={24} />
              </div>
              <h3 className="text-xl font-bold mb-3">Pompe a Chaleur (PAC)</h3>
              <p className="text-gray-500">Projets de remplacement de chaudiere fioul/gaz par PAC.</p>
            </Card>
            <Card className="p-8 border-none shadow-lg">
              <div className="w-12 h-12 bg-purple-100 rounded-xl flex items-center justify-center text-purple-600 mb-6">
                <HomeIcon size={24} />
              </div>
              <h3 className="text-xl font-bold mb-3">Isolation (ITE)</h3>
              <p className="text-gray-500">Demandes d'isolation thermique par l'exterieur.</p>
            </Card>
          </div>
        </div>
      </section>
    </div>
  );
};

// 2. DASHBOARD
const Dashboard = () => {
  const { customer, refreshCustomer } = useAuth();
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

// 3. MARKETPLACE (STOCK)
const Marketplace = () => {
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

// 4. ORDERS (Programmed)
const Orders = () => {
  const [selectedDepts, setSelectedDepts] = useState<string[]>([]);
  const [leadType, setLeadType] = useState<string>('PV');
  const [activeTab, setActiveTab] = useState<'CONFIG' | 'MAP'>('CONFIG');

  const toggleDept = (code: string) => {
    setSelectedDepts(prev =>
      prev.includes(code) ? prev.filter(c => c !== code) : [...prev, code]
    );
  };

  return (
    <div className="flex flex-col h-full lg:h-[calc(100vh-100px)]">
      <div className="lg:hidden flex gap-2 mb-4">
        <Button
          variant={activeTab === 'CONFIG' ? 'primary' : 'secondary'}
          className="flex-1"
          onClick={() => setActiveTab('CONFIG')}
        >
          <List size={16} className="mr-2" /> Configuration
        </Button>
        <Button
          variant={activeTab === 'MAP' ? 'primary' : 'secondary'}
          className="flex-1"
          onClick={() => setActiveTab('MAP')}
        >
          <MapIcon size={16} className="mr-2" /> Carte
        </Button>
      </div>

      <div className="flex flex-col lg:flex-row gap-6 h-full min-h-0">
        <div className={`w-full lg:w-1/3 space-y-6 lg:overflow-y-auto lg:pr-2 ${activeTab === 'MAP' ? 'hidden lg:block' : 'block'}`}>
          <div>
            <h1 className="text-2xl font-bold text-gray-900">Programmer</h1>
            <p className="text-gray-500">Recevez les leads des leur creation.</p>
          </div>

          <Card className="p-6 space-y-6">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">Type de lead</label>
              <div className="grid grid-cols-3 gap-3">
                {['PV', 'PAC', 'ITE'].map((type) => (
                  <div
                    key={type}
                    onClick={() => setLeadType(type)}
                    className={`cursor-pointer border rounded-lg p-4 text-center transition-all ${leadType === type ? 'border-primary bg-blue-50 ring-1 ring-primary' : 'border-gray-200 hover:border-gray-300'}`}
                  >
                    {type === 'PV' && <Sun className={`mx-auto mb-2 ${leadType === type ? 'text-primary' : 'text-gray-400'}`} />}
                    {type === 'PAC' && <Thermometer className={`mx-auto mb-2 ${leadType === type ? 'text-primary' : 'text-gray-400'}`} />}
                    {type === 'ITE' && <HomeIcon className={`mx-auto mb-2 ${leadType === type ? 'text-primary' : 'text-gray-400'}`} />}
                    <span className={`text-sm font-medium ${leadType === type ? 'text-primary' : 'text-gray-600'}`}>{type}</span>
                  </div>
                ))}
              </div>
            </div>

            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">Budget Hebdomadaire</label>
              <Input type="number" placeholder="ex: 500" />
              <p className="text-xs text-gray-500 mt-1">Estime a ~{Math.floor(500 / 32)} leads / semaine</p>
            </div>

            <div className="pt-4 border-t border-gray-100">
              <div className="flex justify-between text-sm mb-2">
                <span className="text-gray-500">Departements</span>
                <span className="font-bold">{selectedDepts.length}</span>
              </div>
              <div className="flex justify-between text-lg font-bold mb-4">
                <span>Total estime</span>
                <span>{selectedDepts.length * 32 * 5}€ <span className="text-xs font-normal text-gray-500">/sem</span></span>
              </div>
              <Button className="w-full py-3" disabled={selectedDepts.length === 0}>
                Activer la commande
              </Button>
            </div>
          </Card>
        </div>

        <div className={`w-full lg:w-2/3 flex flex-col h-[60vh] lg:h-auto ${activeTab === 'CONFIG' ? 'hidden lg:flex' : 'flex'}`}>
          <FranceMapSelector
            selectedDepts={selectedDepts}
            onToggleDept={toggleDept}
            className="h-full w-full"
          />
          <div className="mt-4 flex flex-wrap gap-2 lg:hidden">
            {selectedDepts.length > 0 ? selectedDepts.map(code => (
              <Badge key={code} variant="neutral">
                {code} <span className="ml-1 text-gray-400 cursor-pointer" onClick={() => toggleDept(code)}>x</span>
              </Badge>
            )) : <p className="text-sm text-gray-500 italic">Aucun departement selectionne</p>}
          </div>
        </div>
      </div>
    </div>
  );
};

// 5. WALLET
const WalletPage = () => {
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

// --- APP ROUTER ---
const AppContent = () => {
  return (
    <Routes>
      <Route path="/" element={<LandingPage />} />
      <Route path="/login" element={<LoginPage />} />
      <Route path="/signup" element={<SignupPage />} />
      <Route path="/dashboard" element={
        <ProtectedRoute>
          <Layout><Dashboard /></Layout>
        </ProtectedRoute>
      } />
      <Route path="/marketplace" element={
        <ProtectedRoute>
          <Layout><Marketplace /></Layout>
        </ProtectedRoute>
      } />
      <Route path="/orders" element={
        <ProtectedRoute>
          <Layout><Orders /></Layout>
        </ProtectedRoute>
      } />
      <Route path="/wallet" element={
        <ProtectedRoute>
          <Layout><WalletPage /></Layout>
        </ProtectedRoute>
      } />
      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  );
};

const App = () => {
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
      <HashRouter>
        <AppContent />
      </HashRouter>
    </AuthContext.Provider>
  );
};

export default App;
