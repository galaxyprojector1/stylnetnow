# StylNetNow

Marketplace de leads B2B pour la renovation energetique (PV, PAC, ITE).

## Features

- **Achat de leads** : Achetez des leads exclusifs en temps reel
- **Carte France** : Selectionnez vos departements d'intervention
- **Wallet prepaye** : Gerez votre solde et transactions
- **Commandes programmees** : Planifiez vos achats de leads

## Tech Stack

- **Frontend** : React 19 + TypeScript + Vite
- **Styling** : Tailwind CSS (CDN)
- **Backend** : Supabase (Auth + PostgreSQL)
- **Charts** : Recharts
- **Icons** : Lucide React

## Getting Started

### Prerequisites

- Node.js 18+
- Compte Supabase

### Installation

```bash
npm install
```

### Configuration

Creer un fichier `.env.local` :

```env
VITE_SUPABASE_URL=your_supabase_url
VITE_SUPABASE_ANON_KEY=your_anon_key
```

### Development

```bash
npm run dev
```

L'app sera disponible sur http://localhost:3000

### Build

```bash
npm run build
```

## Structure

```
├── App.tsx                 # Router principal
├── components/             # Composants React
│   ├── AuthPages.tsx       # Login/Signup
│   ├── FranceMapSelector.tsx
│   ├── Layout.tsx          # Layout dashboard
│   ├── ProtectedRoute.tsx  # Route authentifiee
│   └── UIComponents.tsx    # Button, Card, Badge, Input
├── context/
│   └── AuthContext.tsx     # Context Supabase Auth
├── lib/
│   └── supabase.ts         # Client Supabase + helpers
├── pages/                  # Pages de l'application
│   ├── Dashboard.tsx
│   ├── LandingPage.tsx
│   ├── Marketplace.tsx
│   ├── Orders.tsx
│   └── WalletPage.tsx
├── types/
│   └── database.ts         # Types TypeScript Supabase
├── constants.ts            # Constantes app
└── index.tsx               # Entry point
```

## Database Schema (Supabase)

- `mp_customers` : Clients (wallet integre)
- `mp_leads` : Leads disponibles
- `mp_transactions` : Historique wallet
- `mp_purchases` : Achats de leads

## License

Private - All rights reserved
