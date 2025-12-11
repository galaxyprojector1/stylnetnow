# CLAUDE.md

## Projet : Marketplace de Leads

Web app pour vendre des leads B2B (rénovation énergétique : PV, PAC, ITE).

### Concept
- Acheteurs sélectionnent des départements sur carte de France
- 2 modes : achat direct (stock) ou commande programmée (livraison lun-ven)
- Leads exclusifs (1 lead = 1 acheteur)
- Wallet prépayé

### Supabase existant
- Project ref : `mmdbevzsaqbkkdgcjaql`
- Tables existantes à NE PAS TOUCHER :
  - `NEW-FACEBOOK` (6162 leads)
  - `TEST COPIE` (5112 leads)
  - `LEADS_TO_SYNC` (source leads, alimentée auto par trigger)

### Flux actuel
```
NEW-FACEBOOK → trigger → TEST COPIE → trigger → LEADS_TO_SYNC
```

### Tables marketplace (MVP - créées)
| Table | Description |
|-------|-------------|
| `mp_customers` | Clients (user_id, company_name, email, departments[], balance) |
| `mp_transactions` | Mouvements wallet (customer_id, type, amount, balance_after) |
| `mp_leads` | Leads dispo (source_id→LEADS_TO_SYNC, department, activity, price, status) |
| `mp_purchases` | Achats (customer_id, lead_id, transaction_id, price_paid) |

### Fonctions SQL
- `purchase_lead(customer_id, lead_id)` : Achat atomique avec vérification solde

### Stack
- Frontend : Next.js 14, Tailwind, Shadcn/UI
- Backend : Supabase (RLS + fonctions SQL)
- BDD : Supabase PostgreSQL
- Auth : Supabase Auth
- Paiement : Stripe (wallet prépayé)
- Carte France : react-simple-maps + GeoJSON départements

### Conventions
- Préfixe `mp_` pour toutes les tables marketplace
- Ne jamais modifier les tables existantes (NEW-FACEBOOK, TEST COPIE, LEADS_TO_SYNC)
- RLS activé sur toutes les tables mp_*

### Prochaines étapes
1. Créer trigger pour alimenter mp_leads depuis LEADS_TO_SYNC
2. Setup Next.js + Supabase Auth
3. Interface carte France (sélection départements)
4. Dashboard acheteur (wallet, leads, achats)
