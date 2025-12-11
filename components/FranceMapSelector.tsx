import React, { useState, useEffect, useMemo } from 'react';
import { Loader2, Map as MapIcon, ZoomIn, ZoomOut, Info } from 'lucide-react';
import { Button } from './UIComponents';

// --- TYPES ---
interface GeoJsonFeature {
  type: string;
  properties: {
    code: string;
    nom: string;
  };
  geometry: {
    type: string;
    coordinates: number[][][] | number[][][][]; // Polygon or MultiPolygon
  };
}

interface GeoJsonCollection {
  type: string;
  features: GeoJsonFeature[];
}

interface BoundingBox {
  minLon: number;
  maxLon: number;
  minLat: number;
  maxLat: number;
}

interface FranceMapSelectorProps {
  selectedDepts: string[];
  onToggleDept: (code: string) => void;
  className?: string;
}

// --- CONSTANTES ---
const IDF_CODES = ['75', '77', '78', '91', '92', '93', '94', '95'];

// --- UTILITAIRES DE PROJECTION ---
const calculateBoundingBox = (features: GeoJsonFeature[]): BoundingBox => {
  let minLon = Infinity, maxLon = -Infinity, minLat = Infinity, maxLat = -Infinity;

  const processCoord = (coord: number[]) => {
    const [lon, lat] = coord;
    if (lon < minLon) minLon = lon;
    if (lon > maxLon) maxLon = lon;
    if (lat < minLat) minLat = lat;
    if (lat > maxLat) maxLat = lat;
  };

  features.forEach(feature => {
    if (feature.geometry.type === 'Polygon') {
      (feature.geometry.coordinates as number[][][]).forEach(ring => ring.forEach(processCoord));
    } else if (feature.geometry.type === 'MultiPolygon') {
      (feature.geometry.coordinates as number[][][][]).forEach(poly => poly.forEach(ring => ring.forEach(processCoord)));
    }
  });

  const padding = 0.1; 
  return { 
    minLon: minLon - padding, 
    maxLon: maxLon + padding, 
    minLat: minLat - padding, 
    maxLat: maxLat + padding 
  };
};

const projectCoordinates = (
  lon: number, 
  lat: number, 
  width: number, 
  height: number, 
  bbox: BoundingBox
) => {
  const aspectCorrection = Math.cos(46 * Math.PI / 180); 
  const lonRange = (bbox.maxLon - bbox.minLon) * aspectCorrection;
  const latRange = bbox.maxLat - bbox.minLat;

  const scale = Math.min(width / lonRange, height / latRange) * 0.95;

  const cx = width / 2;
  const cy = height / 2;

  const centerLon = (bbox.minLon + bbox.maxLon) / 2;
  const centerLat = (bbox.minLat + bbox.maxLat) / 2;

  const x = (lon - centerLon) * aspectCorrection * scale + cx;
  const y = -(lat - centerLat) * scale + cy;

  return [x, y];
};

const generatePath = (
  geometry: GeoJsonFeature['geometry'], 
  width: number, 
  height: number,
  bbox: BoundingBox
): string => {
  const processRing = (ring: number[][]) => {
    return ring.map((coord, i) => {
      const [x, y] = projectCoordinates(coord[0], coord[1], width, height, bbox);
      return `${i === 0 ? 'M' : 'L'}${x.toFixed(2)},${y.toFixed(2)}`;
    }).join(' ') + 'Z';
  };

  if (geometry.type === 'Polygon') {
    return (geometry.coordinates as number[][][]).map(processRing).join(' ');
  } else if (geometry.type === 'MultiPolygon') {
    return (geometry.coordinates as number[][][][])
      .map(polygon => polygon.map(processRing).join(' '))
      .join(' ');
  }
  return '';
};

export const FranceMapSelector: React.FC<FranceMapSelectorProps> = ({ selectedDepts, onToggleDept, className = '' }) => {
  const [geoData, setGeoData] = useState<GeoJsonCollection | null>(null);
  const [globalBbox, setGlobalBbox] = useState<BoundingBox | null>(null);
  const [idfBbox, setIdfBbox] = useState<BoundingBox | null>(null);
  const [currentView, setCurrentView] = useState<'FRANCE' | 'IDF'>('FRANCE');
  
  const [loading, setLoading] = useState(true);
  const [hoveredDept, setHoveredDept] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  
  const width = 800;
  const height = 750;

  useEffect(() => {
    const fetchData = async () => {
      try {
        // Using a reliable source for simplified departments GeoJSON
        const response = await fetch(
          'https://raw.githubusercontent.com/gregoiredavid/france-geojson/master/departements-version-simplifiee.geojson'
        );
        if (!response.ok) throw new Error("Erreur réseau");
        const data: GeoJsonCollection = await response.json();
        
        const gBbox = calculateBoundingBox(data.features);
        const idfFeatures = data.features.filter(f => IDF_CODES.includes(f.properties.code));
        const iBbox = calculateBoundingBox(idfFeatures);
        
        setGeoData(data);
        setGlobalBbox(gBbox);
        setIdfBbox(iBbox);
        setLoading(false);
      } catch (err) {
        setError("Impossible de charger la carte.");
        setLoading(false);
      }
    };

    fetchData();
  }, []);

  const toggleView = () => {
    setCurrentView(prev => prev === 'FRANCE' ? 'IDF' : 'FRANCE');
  };

  const activeBbox = currentView === 'IDF' ? idfBbox : globalBbox;

  if (loading) {
    return (
      <div className={`flex flex-col items-center justify-center bg-gray-50 text-gray-500 rounded-xl border border-gray-200 ${className}`}>
        <Loader2 className="w-8 h-8 animate-spin mb-2 text-primary" />
        <p className="text-sm">Chargement de la carte...</p>
      </div>
    );
  }

  if (error) {
    return <div className={`text-red-500 p-8 text-center bg-gray-50 rounded-xl border border-gray-200 ${className}`}>{error}</div>;
  }

  return (
    <div className={`flex flex-col relative bg-white rounded-xl border border-gray-200 shadow-sm overflow-hidden ${className}`}>
      <div className="absolute top-4 left-4 z-10 flex flex-col gap-2">
         <div className="bg-white/90 backdrop-blur-sm p-2 rounded-lg shadow border border-gray-100">
            <h3 className="font-bold text-sm text-gray-900">{currentView === 'IDF' ? 'Île-de-France' : 'France'}</h3>
            <p className="text-xs text-gray-500 hidden sm:block">
              {currentView === 'IDF' ? 'Vue détaillée' : 'Zoomer sur Paris pour détails'}
            </p>
         </div>
      </div>

      <div className="absolute top-4 right-4 z-10">
        <Button
            size="sm"
            onClick={toggleView}
            className="bg-white/90 backdrop-blur-sm hover:bg-white text-primary border border-gray-200 shadow-sm"
        >
            {currentView === 'FRANCE' ? (
              <div className="flex items-center gap-1"><ZoomIn size={14} /> <span className="hidden sm:inline">IDF</span></div>
            ) : (
              <div className="flex items-center gap-1"><ZoomOut size={14} /> <span className="hidden sm:inline">France</span></div>
            )}
        </Button>
      </div>

      <div className="flex-1 flex items-center justify-center relative w-full h-full bg-slate-50/50">
        {hoveredDept && geoData && (
            <div className="absolute top-16 left-1/2 transform -translate-x-1/2 bg-gray-900/90 text-white text-xs py-1 px-3 rounded-full shadow-lg pointer-events-none z-20 whitespace-nowrap border border-gray-700">
              <span className="font-semibold">{geoData.features.find(f => f.properties.code === hoveredDept)?.properties.nom}</span> 
              <span className="ml-1 opacity-75">({hoveredDept})</span>
            </div>
          )}

        {geoData && activeBbox && (
          <svg 
            viewBox={`0 0 ${width} ${height}`} 
            className="w-full h-full max-w-full max-h-full"
            preserveAspectRatio="xMidYMid meet"
          >
            <g>
              {geoData.features.map((feature) => {
                const isSelected = selectedDepts.includes(feature.properties.code);
                const isHovered = hoveredDept === feature.properties.code;
                const isIdf = IDF_CODES.includes(feature.properties.code);
                const isFaded = currentView === 'IDF' && !isIdf;

                const pathData = generatePath(feature.geometry, width, height, activeBbox);
                if (!pathData) return null;

                return (
                  <path
                    key={feature.properties.code}
                    d={pathData}
                    onClick={() => onToggleDept(feature.properties.code)}
                    onMouseEnter={() => setHoveredDept(feature.properties.code)}
                    onMouseLeave={() => setHoveredDept(null)}
                    className={`
                      transition-colors duration-200 ease-out cursor-pointer
                      ${isSelected 
                        ? 'fill-primary stroke-blue-700 z-10' 
                        : isFaded
                          ? 'fill-gray-100 stroke-gray-200' 
                          : 'fill-gray-200 stroke-white hover:fill-blue-200'
                      }
                      ${isHovered && !isSelected && !isFaded ? 'fill-blue-200' : ''}
                    `}
                    strokeWidth={isSelected ? 1.5 : (currentView === 'IDF' ? 1 : 0.75)}
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  />
                );
              })}
            </g>
          </svg>
        )}
      </div>
    </div>
  );
};
