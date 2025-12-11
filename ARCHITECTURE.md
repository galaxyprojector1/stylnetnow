# Architecture Marketplace Leads B2B - Documentation Complète

## Table des Matières

1. [Vue d'ensemble](#vue-densemble)
2. [Schéma de base de données](#schéma-de-base-de-données)
3. [Flux de données](#flux-de-données)
4. [Intégration avec LEADS_TO_SYNC](#intégration-avec-leads_to_sync)
5. [Sécurité et RLS](#sécurité-et-rls)
6. [Automatisations](#automatisations)
7. [APIs et fonctions](#apis-et-fonctions)
8. [Guide d'implémentation](#guide-dimplémentation)

---

## Vue d'ensemble

### Objectif
Marketplace de vente de leads B2B (Photovoltaïque, Pompe à Chaleur, ITE) avec:
- **Exclusivité**: Un lead ne peut être vendu qu'une seule fois
- **Wallet prépayé**: Les clients rechargent leur compte avant d'acheter
- **Commandes programmées**: Abonnements automatiques avec livraison quotidienne (lun-ven)
- **Filtrage géographique**: Par département
- **Gestion de stock**: Leads disponibles en temps réel

### Architecture technique
- **Base de données**: PostgreSQL (Supabase)
- **Sécurité**: Row Level Security (RLS)
- **Automatisation**: Triggers PostgreSQL + n8n workflows
- **Source de leads**: Table existante `LEADS_TO_SYNC`

---

## Schéma de base de données

### Diagramme relationnel

```
┌─────────────────┐
│   LEADS_TO_SYNC │ (Existant - Ne pas modifier)
│   (n8n feed)    │
└────────┬────────┘
         │
         │ Import via fonction
         │ import_lead_from_sync()
         ▼
┌─────────────────────┐
│ marketplace_leads   │◄──────────────┐
│ ─────────────────── │               │
│ + source_lead_id    │               │
│ + activity_type     │               │
│ + department_code   │               │
│ + lead_data (JSONB) │               │
│ + status            │               │
│ + price             │               │
└──────────┬──────────┘               │
           │                          │
           │ Vente                    │ Remboursement
           │                          │
           ▼                          │
┌─────────────────────┐               │
│ lead_transactions   │───────────────┘
│ ─────────────────── │
│ + client_id         │◄──────────┐
│ + lead_id           │           │
│ + price             │           │
│ + status            │           │
│ + scheduled_order_id│           │
└──────────┬──────────┘           │
           │                      │
           │ Débit wallet         │
           ▼                      │
┌─────────────────────┐           │
│ wallet_transactions │           │
│ ─────────────────── │           │
│ + wallet_id         │           │
│ + amount            │           │
│ + type (debit/credit)│          │
└──────────┬──────────┘           │
           │                      │
           │ Update balance       │
           ▼                      │
┌─────────────────────┐           │
│      wallet         │           │
│ ─────────────────── │           │
│ + client_id         │◄──────────┤
│ + balance           │           │
└──────────┬──────────┘           │
           │                      │
           │ Belongs to           │
           ▼                      │
┌─────────────────────┐           │
│      clients        │───────────┘
│ ─────────────────── │
│ + email             │
│ + company_name      │
│ + auth_user_id      │
└──────────┬──────────┘
           │
           │ Configure zones
           ▼
┌─────────────────────┐
│   client_zones      │
│ ─────────────────── │
│ + client_id         │
│ + department_code   │
│ + activities[]      │
└─────────────────────┘
           │
           │ Create scheduled orders
           ▼
┌─────────────────────┐
│  scheduled_orders   │
│ ─────────────────── │
│ + client_id         │
│ + activity_types[]  │
│ + department_codes[]│
│ + frequency         │
│ + leads_per_delivery│
└─────────────────────┘

┌─────────────────────┐
│      pricing        │
│ ─────────────────── │
│ + activity_type     │
│ + price             │
│ + valid_from/until  │
└─────────────────────┘
```

### Tables principales

#### 1. **clients** - Acheteurs de leads
- Informations entreprise (nom, SIRET, contact)
- Lien avec Supabase Auth (`auth_user_id`)
- Statut actif/vérifié
- Préférences de notification

#### 2. **wallet** - Portefeuille prépayé
- Un wallet par client (création automatique)
- Solde actuel
- Total crédité et dépensé à vie (audit)
- Contrainte: solde toujours positif ou nul

#### 3. **wallet_transactions** - Mouvements financiers
- Crédit: rechargement, bonus, remboursement
- Débit: achat de lead
- Balance avant/après (traçabilité)
- Référence à la transaction source

#### 4. **marketplace_leads** - Leads disponibles
- Référence au lead source (`source_lead_id` → `LEADS_TO_SYNC`)
- Type d'activité (PV/PAC/ITE)
- Département
- Données lead complètes en JSONB
- Statut: available, sold, expired, reserved
- Prix au moment de l'ajout
- Exclusivité: `sold_to_client_id` (nullable)

#### 5. **lead_transactions** - Historique des ventes
- Client acheteur
- Lead acheté
- Prix payé
- Statut: pending, completed, refunded
- Lien avec commande programmée si applicable

#### 6. **scheduled_orders** - Abonnements automatiques
- Configuration client (zones, activités)
- Quantité par livraison
- Fréquence (daily, weekly, etc.)
- Jours de livraison (1-5 = lundi-vendredi)
- Budget max et leads max
- Prochaine exécution calculée

#### 7. **client_zones** - Zones géographiques client
- Départements sélectionnés par client
- Types d'activité par zone
- Filtrage des leads disponibles

#### 8. **pricing** - Tarification
- Prix par type d'activité
- Validité temporelle
- Historique des prix

---

## Flux de données

### 1. Importation de leads (n8n → Marketplace)

```
┌──────────────┐
│   Facebook   │
│     Ads      │
└──────┬───────┘
       │
       │ Webhook
       ▼
┌──────────────┐
│     n8n      │
│   Workflow   │
└──────┬───────┘
       │
       │ INSERT
       ▼
┌──────────────────┐
│ LEADS_TO_SYNC    │ ◄── Table existante (ne pas toucher)
└──────┬───────────┘
       │
       │ Appel fonction PostgreSQL
       │ import_lead_from_sync()
       ▼
┌──────────────────┐
│marketplace_leads │ ◄── Nouvelle table
│ status: available│
└──────┬───────────┘
       │
       │ TRIGGER auto_assign_leads_to_scheduled_orders()
       │ Vérifie si commandes programmées correspondent
       ▼
┌──────────────────┐
│ scheduled_orders │
│ (si match)       │
└──────┬───────────┘
       │
       │ Si solde suffisant
       ▼
┌──────────────────┐
│lead_transactions │ ◄── Transaction automatique créée
│ status: completed│
└──────────────────┘
```

**Fonction d'import à appeler depuis n8n**:
```sql
SELECT import_lead_from_sync(
    p_source_lead_id := 'FB_LEAD_12345',
    p_activity_type := 'PV',
    p_department_code := '75',
    p_lead_data := '{"nom": "Dupont", "tel": "0601020304", ...}'::jsonb,
    p_lead_created_at := NOW(),
    p_quality_score := 85,
    p_expires_in_days := 30
);
```

### 2. Achat manuel de lead

```
┌──────────────┐
│   Client     │
│  (Frontend)  │
└──────┬───────┘
       │
       │ 1. Browse leads
       │ GET /marketplace_leads
       │ (RLS filtre par zones client)
       ▼
┌──────────────────┐
│ Available leads  │
│ in client zones  │
└──────┬───────────┘
       │
       │ 2. Purchase lead
       │ INSERT INTO lead_transactions
       ▼
┌──────────────────┐
│  TRIGGER         │
│  process_lead_   │
│  purchase()      │
└──────┬───────────┘
       │
       ├─► Vérifie solde wallet
       │
       ├─► Crée wallet_transaction (debit)
       │
       └─► Update marketplace_leads
           (status = 'sold', sold_to_client_id)
```

### 3. Commande programmée (automatique)

```
┌──────────────────┐
│  Supabase Cron   │
│   (pg_cron)      │
│  Every 5 minutes │
└──────┬───────────┘
       │
       │ Check scheduled_orders
       │ WHERE next_execution_at <= NOW()
       │   AND status = 'active'
       ▼
┌──────────────────┐
│ Trigger exécution│
│ de commande      │
└──────┬───────────┘
       │
       │ Pour chaque commande active:
       │
       ├─► Cherche leads disponibles matchant critères
       │   (activity_types, department_codes)
       │
       ├─► Vérifie solde wallet client
       │
       └─► Crée lead_transactions automatiquement
           (jusqu'à leads_per_delivery)
```

**OU** utiliser le trigger automatique sur insertion de lead:
- À chaque nouveau lead `available`, le trigger `auto_assign_leads_to_scheduled_orders()` s'exécute
- Trouve la première commande active correspondante (FIFO)
- Assigne le lead si solde suffisant

### 4. Remboursement

```
┌──────────────┐
│    Admin     │
└──────┬───────┘
       │
       │ UPDATE lead_transactions
       │ SET status = 'refunded',
       │     refund_reason = '...'
       ▼
┌──────────────────┐
│  TRIGGER         │
│  process_lead_   │
│  refund()        │
└──────┬───────────┘
       │
       ├─► Crée wallet_transaction (refund)
       │
       └─► Update marketplace_leads
           (status = 'available', sold_to_client_id = NULL)
```

---

## Intégration avec LEADS_TO_SYNC

### Stratégie d'intégration

**Important**: Ne jamais modifier les tables existantes (`LEADS_TO_SYNC`, `NEW-FACEBOOK`, `TEST COPIE`).

#### Approche recommandée: Workflow n8n

```
┌────────────────────────────────────────────────────────────┐
│                     Workflow n8n                           │
├────────────────────────────────────────────────────────────┤
│                                                            │
│  1. TRIGGER: Nouveau lead dans LEADS_TO_SYNC              │
│     - Webhook OU Polling (toutes les X minutes)           │
│                                                            │
│  2. FILTER: Vérifier qualité lead                         │
│     - Lead valide (email/tel présent)                     │
│     - Pas déjà importé dans marketplace                   │
│                                                            │
│  3. TRANSFORM: Mapper les données                         │
│     - Déterminer activity_type (PV/PAC/ITE)              │
│     - Extraire department_code (code postal → dept)       │
│     - Construire lead_data JSONB                          │
│     - Calculer quality_score                              │
│                                                            │
│  4. ACTION: Appel fonction Supabase                       │
│     - import_lead_from_sync(...)                          │
│                                                            │
│  5. LOG: Enregistrer résultat                             │
│     - Success: lead_id retourné                           │
│     - Error: logger dans table n8n_logs                   │
│                                                            │
└────────────────────────────────────────────────────────────┘
```

#### Exemple mapping pour n8n

**Input** (depuis `LEADS_TO_SYNC`):
```json
{
  "id": "FB_12345",
  "first_name": "Jean",
  "last_name": "Dupont",
  "email": "jean.dupont@example.com",
  "phone": "+33601020304",
  "postal_code": "75001",
  "city": "Paris",
  "project_type": "Panneaux solaires",
  "surface": "100",
  "created_time": "2025-12-11T10:30:00Z"
}
```

**Transform** (n8n Function node):
```javascript
// Déterminer activity_type
let activityType = 'PV'; // Default
if (item.project_type.toLowerCase().includes('pompe')) {
  activityType = 'PAC';
} else if (item.project_type.toLowerCase().includes('isolation')) {
  activityType = 'ITE';
}

// Extraire département
const departmentCode = item.postal_code.substring(0, 2);

// Construire lead_data
const leadData = {
  first_name: item.first_name,
  last_name: item.last_name,
  email: item.email,
  phone: item.phone,
  postal_code: item.postal_code,
  city: item.city,
  project_type: item.project_type,
  surface: item.surface,
  original_source: 'facebook_ads'
};

// Calculer quality_score basique
let qualityScore = 50;
if (item.email && item.email.includes('@')) qualityScore += 20;
if (item.phone && item.phone.length >= 10) qualityScore += 20;
if (item.surface && parseInt(item.surface) > 0) qualityScore += 10;

return {
  source_lead_id: item.id,
  activity_type: activityType,
  department_code: departmentCode,
  lead_data: leadData,
  lead_created_at: item.created_time,
  quality_score: qualityScore,
  expires_in_days: 30
};
```

**Output** (appel Supabase):
```sql
SELECT import_lead_from_sync(
    p_source_lead_id := $1,
    p_activity_type := $2::lead_activity_type,
    p_department_code := $3,
    p_lead_data := $4::jsonb,
    p_lead_created_at := $5::timestamptz,
    p_quality_score := $6,
    p_expires_in_days := 30
);
```

#### Configuration n8n MCP

Utiliser le serveur MCP `n8n-api` configuré globalement:

```bash
# Créer le workflow via Claude Code
@n8n-api create workflow "Import Leads to Marketplace"

# Ou importer workflow existant
@n8n-api import workflow ./n8n-workflows/import-leads.json
```

---

## Sécurité et RLS

### Row Level Security activé sur toutes les tables

#### Principes:
1. **Clients** voient uniquement leurs données
2. **Admins** (role='admin' dans JWT) voient tout
3. **Leads disponibles** visibles uniquement dans zones configurées du client
4. **Transactions** visibles uniquement par le client concerné

#### Exemples de policies

**Clients peuvent voir leads disponibles dans leurs zones**:
```sql
CREATE POLICY "Clients can view available leads in their zones"
    ON marketplace_leads FOR SELECT
    USING (
        status = 'available'
        AND department_code IN (
            SELECT cz.department_code
            FROM client_zones cz
            JOIN clients c ON c.id = cz.client_id
            WHERE c.auth_user_id = auth.uid()
              AND cz.is_active = true
        )
    );
```

**Admins peuvent tout voir**:
```sql
CREATE POLICY "Admins can view all leads"
    ON marketplace_leads FOR SELECT
    USING (auth.jwt()->>'role' = 'admin');
```

### Configuration Supabase Auth

1. **Créer rôle admin**:
```sql
-- Ajouter custom claim 'role' dans JWT
-- Via Supabase Dashboard ou fonction
```

2. **Assigner role aux users**:
```sql
-- Exemple: Donner role admin à un user
UPDATE auth.users
SET raw_app_meta_data =
  raw_app_meta_data || '{"role": "admin"}'::jsonb
WHERE email = 'admin@example.com';
```

### Permissions MCP Supabase

Avec le serveur MCP `supabase` configuré:

```typescript
// Accès RLS automatique via Supabase client
const { data: leads, error } = await supabase
  .from('marketplace_leads')
  .select('*')
  .eq('status', 'available');
// RLS filtre automatiquement par zones du client
```

---

## Automatisations

### 1. Triggers PostgreSQL (temps réel)

#### a. Auto-assignation de leads aux commandes programmées
- **Quand**: Nouveau lead `available` inséré
- **Action**: Cherche commandes actives correspondantes, crée transaction si solde OK
- **Avantage**: Temps réel, pas de délai

```sql
CREATE TRIGGER trigger_auto_assign_leads
    AFTER INSERT OR UPDATE ON marketplace_leads
    FOR EACH ROW
    EXECUTE FUNCTION auto_assign_leads_to_scheduled_orders();
```

#### b. Gestion wallet lors de transaction
- **Quand**: Transaction lead créée avec status='completed'
- **Action**: Débite wallet, marque lead comme vendu

```sql
CREATE TRIGGER trigger_process_lead_purchase
    AFTER INSERT OR UPDATE ON lead_transactions
    FOR EACH ROW
    EXECUTE FUNCTION process_lead_purchase();
```

#### c. Remboursement automatique
- **Quand**: Transaction passe à status='refunded'
- **Action**: Crédite wallet, remet lead disponible

```sql
CREATE TRIGGER trigger_process_lead_refund
    AFTER UPDATE ON lead_transactions
    FOR EACH ROW
    EXECUTE FUNCTION process_lead_refund();
```

### 2. Jobs planifiés (pg_cron)

#### a. Marquer leads expirés
```sql
-- Toutes les heures
SELECT cron.schedule(
    'mark-expired-leads',
    '0 * * * *',
    'SELECT mark_expired_leads();'
);
```

#### b. Calculer prochaine exécution des commandes programmées
```sql
-- Tous les jours à minuit
SELECT cron.schedule(
    'update-scheduled-orders-next-execution',
    '0 0 * * *',
    $$
    UPDATE scheduled_orders
    SET next_execution_at = calculate_next_execution(
        frequency,
        delivery_days,
        delivery_time
    )
    WHERE status = 'active';
    $$
);
```

#### c. Exécuter commandes programmées (si pas de trigger auto)
```sql
-- Toutes les 5 minutes (lun-ven uniquement)
SELECT cron.schedule(
    'execute-scheduled-orders',
    '*/5 * * * 1-5', -- Lundi à vendredi
    $$
    SELECT execute_scheduled_orders();
    $$
);
```

### 3. Workflows n8n complémentaires

#### a. Import continu de leads
- **Fréquence**: Toutes les 5 minutes
- **Action**: Polling `LEADS_TO_SYNC`, import nouveaux leads

#### b. Notifications clients
- **Trigger**: Nouveau lead disponible dans zone client
- **Action**: Email/SMS au client
- **Conditions**: Lead correspond aux critères + commande programmée active

#### c. Alertes admin
- **Trigger**: Wallet client < seuil + commandes actives
- **Action**: Email admin pour relance client

#### d. Rapports automatiques
- **Fréquence**: Quotidien/hebdomadaire
- **Action**: Stats ventes, CA, stock restant

---

## APIs et fonctions

### Fonctions PostgreSQL principales

#### 1. `import_lead_from_sync()`
**Usage**: Importer lead depuis `LEADS_TO_SYNC` vers marketplace

**Paramètres**:
- `p_source_lead_id`: ID unique du lead source
- `p_activity_type`: 'PV', 'PAC', ou 'ITE'
- `p_department_code`: Code département (2-3 caractères)
- `p_lead_data`: Données complètes en JSONB
- `p_lead_created_at`: Date création lead original
- `p_quality_score`: Score qualité 0-100 (optionnel)
- `p_expires_in_days`: Validité en jours (défaut: 30)

**Retour**: UUID du lead créé

**Exemple**:
```sql
SELECT import_lead_from_sync(
    'FB_12345',
    'PV',
    '75',
    '{"nom": "Dupont", "tel": "0601020304"}'::jsonb,
    NOW(),
    85,
    30
);
```

#### 2. `admin_add_wallet_credit()`
**Usage**: Recharger wallet client (admin uniquement)

**Paramètres**:
- `p_client_id`: UUID du client
- `p_amount`: Montant à créditer
- `p_description`: Description (optionnel)
- `p_admin_id`: UUID admin effectuant l'opération

**Retour**: UUID de la transaction wallet

**Exemple**:
```sql
SELECT admin_add_wallet_credit(
    'uuid-client',
    100.00,
    'Rechargement manuel suite appel client',
    'uuid-admin'
);
```

#### 3. `mark_expired_leads()`
**Usage**: Marquer leads expirés (à appeler via cron)

**Retour**: Nombre de leads marqués comme expirés

**Exemple**:
```sql
SELECT mark_expired_leads();
-- Retour: 5 (5 leads expirés)
```

#### 4. `get_stats_for_period()`
**Usage**: Récupérer stats pour période donnée

**Paramètres**:
- `p_start_date`: Date début
- `p_end_date`: Date fin (défaut: NOW())

**Retour**: Table avec stats agrégées

**Exemple**:
```sql
SELECT * FROM get_stats_for_period(
    '2025-12-01'::timestamptz,
    '2025-12-31'::timestamptz
);
```

### Vues utiles

#### `v_available_leads`
Leads actuellement disponibles à l'achat (non expirés, non réservés)

```sql
SELECT * FROM v_available_leads
WHERE activity_type = 'PV'
  AND department_code = '75'
ORDER BY age_hours ASC
LIMIT 10;
```

#### `v_client_stats`
Stats agrégées par client (achats, wallet, zones)

```sql
SELECT * FROM v_client_stats
WHERE total_purchases > 0
ORDER BY total_spent DESC;
```

#### `v_admin_stats`
Dashboard admin global

```sql
SELECT * FROM v_admin_stats;
```

---

## Guide d'implémentation

### Phase 1: Setup base de données (Jour 1)

1. **Créer base Supabase**
   - Nouveau projet Supabase
   - Copier connection string

2. **Exécuter schema SQL**
   ```bash
   psql $DATABASE_URL -f supabase-schema.sql
   ```

3. **Vérifier tables créées**
   ```sql
   SELECT table_name
   FROM information_schema.tables
   WHERE table_schema = 'public'
   ORDER BY table_name;
   ```

4. **Configurer Supabase Auth**
   - Activer Email/Password provider
   - Créer premier compte admin
   - Ajouter custom claim `role: 'admin'`

5. **Tester RLS**
   - Se connecter comme client test
   - Vérifier accès restreint aux données

### Phase 2: Intégration n8n (Jour 2-3)

1. **Créer workflow import leads**
   - Trigger: Polling `LEADS_TO_SYNC` (toutes les 5 min)
   - Filter: Leads non encore importés
   - Transform: Mapper vers format marketplace
   - Action: Appel `import_lead_from_sync()`

2. **Tester import**
   - Insérer lead test dans `LEADS_TO_SYNC`
   - Vérifier apparition dans `marketplace_leads`
   - Vérifier logs n8n

3. **Créer workflow notifications**
   - Trigger: Nouveau lead disponible
   - Action: Email aux clients avec zones correspondantes

### Phase 3: Frontend admin (Jour 4-5)

1. **Dashboard admin**
   - Vue stats globales (`v_admin_stats`)
   - Liste clients (`v_client_stats`)
   - Liste leads marketplace (filtres)

2. **Gestion clients**
   - CRUD clients
   - Recharge wallet (`admin_add_wallet_credit()`)
   - Visualisation zones configurées

3. **Gestion leads**
   - Import manuel (formulaire → `import_lead_from_sync()`)
   - Remboursement (UPDATE `lead_transactions`)
   - Marquer lead rejeté

4. **Gestion pricing**
   - CRUD tarifs
   - Historique prix

### Phase 4: Frontend client (Jour 6-8)

1. **Marketplace**
   - Browse leads disponibles (`v_available_leads` + RLS)
   - Filtres (activité, département, fraîcheur)
   - Panier (réservation temporaire)
   - Checkout (INSERT `lead_transactions`)

2. **Mon compte**
   - Wallet balance
   - Historique transactions
   - Leads achetés (avec données complètes)

3. **Zones & préférences**
   - CRUD `client_zones`
   - Multi-select départements
   - Sélection activités par zone

4. **Commandes programmées**
   - CRUD `scheduled_orders`
   - Configuration fréquence, quantité
   - Pause/reprise
   - Historique livraisons

### Phase 5: Tests & optimisations (Jour 9-10)

1. **Tests unitaires**
   - Fonctions PostgreSQL
   - RLS policies
   - Triggers

2. **Tests d'intégration**
   - Workflow complet achat manuel
   - Workflow commande programmée
   - Remboursement

3. **Load testing**
   - Import massif de leads
   - Requêtes concurrentes clients

4. **Monitoring**
   - Logs n8n
   - Slow queries PostgreSQL
   - Alertes Supabase

### Phase 6: Déploiement (Jour 11)

1. **Production Supabase**
   - Passer en plan payant si nécessaire
   - Configurer backups automatiques
   - Activer Point-in-Time Recovery

2. **Production n8n**
   - Déployer workflows sur instance prod
   - Configurer webhooks production

3. **Frontend**
   - Build production
   - Déploiement Vercel
   - Configuration variables d'environnement

4. **DNS & certificats**
   - Configurer domaine custom
   - SSL automatique via Vercel

---

## Recommandations finales

### Performance

1. **Indexes**
   - Déjà créés sur colonnes critiques
   - Monitorer `pg_stat_user_indexes` pour identifier indexes manquants

2. **Pagination**
   - Toujours limiter résultats (LIMIT + OFFSET)
   - Utiliser cursor-based pagination pour grandes tables

3. **JSONB**
   - Créer indexes GIN sur champs JSONB si recherches fréquentes
   ```sql
   CREATE INDEX idx_lead_data_email
   ON marketplace_leads ((lead_data->>'email'));
   ```

### Sécurité

1. **Secrets**
   - Jamais en dur dans le code
   - Utiliser variables d'environnement
   - Vault pour production

2. **Rate limiting**
   - Configurer limites Supabase par endpoint
   - Captcha sur formulaires publics

3. **Validation**
   - Contraintes PostgreSQL (CHECK)
   - Validation côté API (Zod, Joi)
   - Sanitization inputs

### Monitoring

1. **Métriques clés**
   - Temps de réponse API
   - Taux d'erreur n8n workflows
   - Leads disponibles vs vendus (ratio)
   - Wallet balance moyen

2. **Alertes**
   - Stock leads < seuil
   - Erreurs import > X%
   - Commandes programmées échouées

3. **Logs**
   - Conserver 30 jours minimum
   - Centraliser (Supabase Logs + n8n logs)

### Évolutions futures

1. **V2 features**
   - Lead scoring ML (prédire conversion)
   - Enchères temps réel (plusieurs acheteurs)
   - API publique marketplace
   - Mobile app

2. **Scaling**
   - Read replicas PostgreSQL
   - Redis cache pour leads disponibles
   - CDN pour assets statiques

3. **Business**
   - Programme parrainage
   - Tarifs volume (dégressif)
   - Leads premium (exclusivité géographique étendue)

---

## Support & Contact

- **Documentation Supabase**: https://supabase.com/docs
- **Documentation n8n**: https://docs.n8n.io
- **PostgreSQL**: https://www.postgresql.org/docs/

---

**Dernière mise à jour**: 2025-12-11
