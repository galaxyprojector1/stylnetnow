import React, { useState } from 'react';
import { Sun, Thermometer, Home as HomeIcon, List, Map as MapIcon } from 'lucide-react';
import { Button, Card, Badge, Input } from '../components/UIComponents';
import { FranceMapSelector } from '../components/FranceMapSelector';

export const Orders: React.FC = () => {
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
