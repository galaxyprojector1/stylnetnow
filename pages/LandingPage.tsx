import React, { useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import { Sun, Thermometer, Zap, Home as HomeIcon } from 'lucide-react';
import { Button, Card } from '../components/UIComponents';
import { useAuth } from '../context/AuthContext';
import { APP_NAME } from '../constants';

export const LandingPage: React.FC = () => {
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
