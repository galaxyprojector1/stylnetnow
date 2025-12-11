-- ============================================================================
-- MARKETPLACE LEADS B2B - SCHEMA SUPABASE
-- ============================================================================
-- Architecture pour marketplace de vente de leads avec système de wallet
-- et commandes programmées. Compatible avec table LEADS_TO_SYNC existante.
-- ============================================================================

-- ============================================================================
-- 1. EXTENSIONS
-- ============================================================================

-- UUID pour les IDs
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Fonctions de date/time
CREATE EXTENSION IF NOT EXISTS "pg_trgm"; -- Pour recherche fuzzy si nécessaire

-- ============================================================================
-- 2. ENUMS & TYPES PERSONNALISÉS
-- ============================================================================

-- Type d'activité
CREATE TYPE lead_activity_type AS ENUM ('PV', 'PAC', 'ITE');

-- Statut du lead dans la marketplace
CREATE TYPE lead_status_type AS ENUM (
    'available',      -- Disponible à la vente
    'reserved',       -- Réservé temporairement (pendant checkout)
    'sold',           -- Vendu
    'expired',        -- Expiré (trop vieux)
    'rejected'        -- Rejeté (qualité insuffisante)
);

-- Statut de la transaction
CREATE TYPE transaction_status_type AS ENUM (
    'pending',        -- En attente
    'completed',      -- Complétée
    'refunded',       -- Remboursée
    'cancelled'       -- Annulée
);

-- Type de mouvement wallet
CREATE TYPE wallet_transaction_type AS ENUM (
    'credit',         -- Crédit (rechargement)
    'debit',          -- Débit (achat)
    'refund',         -- Remboursement
    'bonus',          -- Bonus promotionnel
    'adjustment'      -- Ajustement manuel
);

-- Statut de commande programmée
CREATE TYPE scheduled_order_status AS ENUM (
    'active',         -- Active
    'paused',         -- En pause
    'cancelled',      -- Annulée
    'expired'         -- Expirée (date fin dépassée)
);

-- Fréquence de livraison
CREATE TYPE delivery_frequency AS ENUM (
    'daily',          -- Quotidien (lun-ven)
    'weekly',         -- Hebdomadaire
    'biweekly',       -- Bihebdomadaire
    'monthly'         -- Mensuel
);

-- ============================================================================
-- 3. TABLES PRINCIPALES
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 3.1 CLIENTS / ACHETEURS
-- ----------------------------------------------------------------------------

CREATE TABLE clients (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),

    -- Informations de base
    email VARCHAR(255) UNIQUE NOT NULL,
    company_name VARCHAR(255) NOT NULL,
    contact_name VARCHAR(255),
    phone VARCHAR(50),
    siret VARCHAR(14),

    -- Authentification (lié à Supabase Auth si utilisé)
    auth_user_id UUID UNIQUE, -- Référence à auth.users si applicable

    -- Statut
    is_active BOOLEAN DEFAULT true,
    is_verified BOOLEAN DEFAULT false,

    -- Métadonnées
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    last_login_at TIMESTAMPTZ,

    -- Préférences de notification
    notification_email BOOLEAN DEFAULT true,
    notification_sms BOOLEAN DEFAULT false,

    -- Notes admin
    admin_notes TEXT,

    CONSTRAINT email_format CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
);

COMMENT ON TABLE clients IS 'Clients acheteurs de leads de la marketplace';

-- ----------------------------------------------------------------------------
-- 3.2 WALLET - Portefeuille clients
-- ----------------------------------------------------------------------------

CREATE TABLE wallet (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    client_id UUID NOT NULL REFERENCES clients(id) ON DELETE CASCADE,

    -- Solde
    balance DECIMAL(10, 2) DEFAULT 0.00 NOT NULL,

    -- Sécurité
    total_credited DECIMAL(10, 2) DEFAULT 0.00 NOT NULL,  -- Total crédité à vie
    total_spent DECIMAL(10, 2) DEFAULT 0.00 NOT NULL,     -- Total dépensé à vie

    -- Audit
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),

    CONSTRAINT positive_balance CHECK (balance >= 0),
    CONSTRAINT wallet_unique_client UNIQUE(client_id)
);

COMMENT ON TABLE wallet IS 'Portefeuille prépayé des clients';

-- ----------------------------------------------------------------------------
-- 3.3 MOUVEMENTS WALLET
-- ----------------------------------------------------------------------------

CREATE TABLE wallet_transactions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    wallet_id UUID NOT NULL REFERENCES wallet(id) ON DELETE CASCADE,
    client_id UUID NOT NULL REFERENCES clients(id) ON DELETE CASCADE,

    -- Transaction
    amount DECIMAL(10, 2) NOT NULL,
    type wallet_transaction_type NOT NULL,

    -- Solde avant/après (pour audit)
    balance_before DECIMAL(10, 2) NOT NULL,
    balance_after DECIMAL(10, 2) NOT NULL,

    -- Référence
    reference_id UUID,  -- ID de la transaction de lead si applicable
    reference_type VARCHAR(50), -- 'lead_purchase', 'refund', 'recharge', etc.

    -- Métadonnées
    description TEXT,
    metadata JSONB, -- Infos supplémentaires (ex: mode de paiement)

    -- Admin
    created_by UUID, -- ID admin si mouvement manuel

    -- Audit
    created_at TIMESTAMPTZ DEFAULT NOW(),

    CONSTRAINT amount_not_zero CHECK (amount != 0)
);

CREATE INDEX idx_wallet_transactions_wallet ON wallet_transactions(wallet_id);
CREATE INDEX idx_wallet_transactions_client ON wallet_transactions(client_id);
CREATE INDEX idx_wallet_transactions_created ON wallet_transactions(created_at DESC);
CREATE INDEX idx_wallet_transactions_type ON wallet_transactions(type);

COMMENT ON TABLE wallet_transactions IS 'Historique des mouvements de wallet';

-- ----------------------------------------------------------------------------
-- 3.4 TARIFICATION PAR TYPE DE LEAD
-- ----------------------------------------------------------------------------

CREATE TABLE pricing (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),

    -- Type de lead
    activity_type lead_activity_type NOT NULL,

    -- Prix
    price DECIMAL(10, 2) NOT NULL,

    -- Validité
    valid_from TIMESTAMPTZ DEFAULT NOW(),
    valid_until TIMESTAMPTZ,
    is_active BOOLEAN DEFAULT true,

    -- Description
    name VARCHAR(255) NOT NULL,
    description TEXT,

    -- Audit
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),

    CONSTRAINT positive_price CHECK (price >= 0),
    CONSTRAINT valid_date_range CHECK (valid_until IS NULL OR valid_until > valid_from)
);

CREATE INDEX idx_pricing_activity ON pricing(activity_type);
CREATE INDEX idx_pricing_active ON pricing(is_active) WHERE is_active = true;

COMMENT ON TABLE pricing IS 'Tarification par type de lead';

-- ----------------------------------------------------------------------------
-- 3.5 ZONES CLIENTS - Départements sélectionnés
-- ----------------------------------------------------------------------------

CREATE TABLE client_zones (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    client_id UUID NOT NULL REFERENCES clients(id) ON DELETE CASCADE,

    -- Zone géographique
    department_code VARCHAR(3) NOT NULL, -- '01' à '95' + '2A', '2B', '971', etc.

    -- Types d'activité souhaités dans cette zone
    activities lead_activity_type[] DEFAULT ARRAY['PV', 'PAC', 'ITE']::lead_activity_type[],

    -- Statut
    is_active BOOLEAN DEFAULT true,

    -- Audit
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),

    CONSTRAINT unique_client_department UNIQUE(client_id, department_code)
);

CREATE INDEX idx_client_zones_client ON client_zones(client_id);
CREATE INDEX idx_client_zones_department ON client_zones(department_code);
CREATE INDEX idx_client_zones_active ON client_zones(is_active) WHERE is_active = true;

COMMENT ON TABLE client_zones IS 'Départements et activités sélectionnés par client';

-- ----------------------------------------------------------------------------
-- 3.6 LEADS MARKETPLACE - Leads disponibles à la vente
-- ----------------------------------------------------------------------------

CREATE TABLE marketplace_leads (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),

    -- Référence au lead source (LEADS_TO_SYNC)
    source_lead_id VARCHAR(255) UNIQUE NOT NULL, -- ID du lead dans LEADS_TO_SYNC

    -- Informations du lead
    activity_type lead_activity_type NOT NULL,
    department_code VARCHAR(3) NOT NULL,

    -- Données lead (dénormalisées pour perfs)
    lead_data JSONB NOT NULL, -- Toutes les données du lead (nom, tel, email, etc.)

    -- Qualité
    quality_score INTEGER CHECK (quality_score >= 0 AND quality_score <= 100),
    is_verified BOOLEAN DEFAULT false,

    -- Statut marketplace
    status lead_status_type DEFAULT 'available',

    -- Prix au moment de l'ajout
    price DECIMAL(10, 2) NOT NULL,

    -- Exclusivité
    sold_to_client_id UUID REFERENCES clients(id) ON DELETE SET NULL,
    sold_at TIMESTAMPTZ,
    reserved_until TIMESTAMPTZ, -- Réservation temporaire pendant checkout

    -- Fraîcheur
    lead_created_at TIMESTAMPTZ NOT NULL, -- Date de création du lead original
    expires_at TIMESTAMPTZ, -- Date d'expiration

    -- Audit
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Index critiques pour les performances
CREATE INDEX idx_marketplace_leads_status ON marketplace_leads(status) WHERE status = 'available';
CREATE INDEX idx_marketplace_leads_activity ON marketplace_leads(activity_type);
CREATE INDEX idx_marketplace_leads_department ON marketplace_leads(department_code);
CREATE INDEX idx_marketplace_leads_created ON marketplace_leads(lead_created_at DESC);
CREATE INDEX idx_marketplace_leads_source ON marketplace_leads(source_lead_id);

-- Index composite pour recherche optimale
CREATE INDEX idx_marketplace_leads_search ON marketplace_leads(status, activity_type, department_code)
    WHERE status = 'available';

-- Index JSONB si recherche dans lead_data
CREATE INDEX idx_marketplace_leads_data ON marketplace_leads USING gin(lead_data);

COMMENT ON TABLE marketplace_leads IS 'Leads disponibles à la vente sur la marketplace';

-- ----------------------------------------------------------------------------
-- 3.7 TRANSACTIONS / ACHATS DE LEADS
-- ----------------------------------------------------------------------------

CREATE TABLE lead_transactions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),

    -- Parties
    client_id UUID NOT NULL REFERENCES clients(id) ON DELETE RESTRICT,
    lead_id UUID NOT NULL REFERENCES marketplace_leads(id) ON DELETE RESTRICT,

    -- Transaction
    price DECIMAL(10, 2) NOT NULL,
    status transaction_status_type DEFAULT 'completed',

    -- Référence commande programmée (si applicable)
    scheduled_order_id UUID, -- FK ajoutée après création table

    -- Métadonnées
    metadata JSONB, -- Infos supplémentaires

    -- Remboursement
    refunded_at TIMESTAMPTZ,
    refund_reason TEXT,

    -- Audit
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),

    CONSTRAINT positive_price CHECK (price >= 0)
);

CREATE INDEX idx_lead_transactions_client ON lead_transactions(client_id);
CREATE INDEX idx_lead_transactions_lead ON lead_transactions(lead_id);
CREATE INDEX idx_lead_transactions_status ON lead_transactions(status);
CREATE INDEX idx_lead_transactions_created ON lead_transactions(created_at DESC);
CREATE INDEX idx_lead_transactions_scheduled_order ON lead_transactions(scheduled_order_id);

COMMENT ON TABLE lead_transactions IS 'Historique des achats de leads';

-- ----------------------------------------------------------------------------
-- 3.8 COMMANDES PROGRAMMÉES
-- ----------------------------------------------------------------------------

CREATE TABLE scheduled_orders (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    client_id UUID NOT NULL REFERENCES clients(id) ON DELETE CASCADE,

    -- Configuration commande
    name VARCHAR(255) NOT NULL,
    description TEXT,

    -- Filtres
    activity_types lead_activity_type[] NOT NULL,
    department_codes VARCHAR(3)[] NOT NULL,

    -- Quantité
    leads_per_delivery INTEGER NOT NULL CHECK (leads_per_delivery > 0),
    max_total_leads INTEGER, -- Limite totale (NULL = illimité)
    leads_delivered_count INTEGER DEFAULT 0,

    -- Fréquence et timing
    frequency delivery_frequency DEFAULT 'daily',
    delivery_days INTEGER[] DEFAULT ARRAY[1,2,3,4,5], -- 1=lundi, 5=vendredi
    delivery_time TIME DEFAULT '09:00:00',

    -- Période de validité
    start_date DATE NOT NULL,
    end_date DATE,

    -- Statut
    status scheduled_order_status DEFAULT 'active',

    -- Budget
    budget_limit DECIMAL(10, 2), -- Budget max
    budget_spent DECIMAL(10, 2) DEFAULT 0.00,

    -- Dernière exécution
    last_execution_at TIMESTAMPTZ,
    next_execution_at TIMESTAMPTZ,

    -- Audit
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),

    CONSTRAINT valid_date_range CHECK (end_date IS NULL OR end_date >= start_date),
    CONSTRAINT valid_leads_limit CHECK (max_total_leads IS NULL OR max_total_leads >= leads_delivered_count)
);

CREATE INDEX idx_scheduled_orders_client ON scheduled_orders(client_id);
CREATE INDEX idx_scheduled_orders_status ON scheduled_orders(status) WHERE status = 'active';
CREATE INDEX idx_scheduled_orders_next_execution ON scheduled_orders(next_execution_at) WHERE status = 'active';
CREATE INDEX idx_scheduled_orders_departments ON scheduled_orders USING gin(department_codes);
CREATE INDEX idx_scheduled_orders_activities ON scheduled_orders USING gin(activity_types);

COMMENT ON TABLE scheduled_orders IS 'Commandes programmées/abonnements de leads';

-- Ajouter la FK manquante dans lead_transactions
ALTER TABLE lead_transactions
    ADD CONSTRAINT fk_scheduled_order
    FOREIGN KEY (scheduled_order_id)
    REFERENCES scheduled_orders(id) ON DELETE SET NULL;

-- ============================================================================
-- 4. VUES UTILES
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 4.1 Vue: Leads disponibles avec prix actuel
-- ----------------------------------------------------------------------------

CREATE VIEW v_available_leads AS
SELECT
    ml.id,
    ml.source_lead_id,
    ml.activity_type,
    ml.department_code,
    ml.lead_data,
    ml.quality_score,
    ml.price,
    ml.lead_created_at,
    ml.expires_at,
    ml.created_at,
    -- Âge du lead
    EXTRACT(EPOCH FROM (NOW() - ml.lead_created_at)) / 3600 AS age_hours,
    -- Statut d'expiration
    CASE
        WHEN ml.expires_at IS NOT NULL AND ml.expires_at < NOW() THEN true
        ELSE false
    END AS is_expired
FROM marketplace_leads ml
WHERE ml.status = 'available'
    AND (ml.expires_at IS NULL OR ml.expires_at > NOW())
    AND ml.reserved_until IS NULL OR ml.reserved_until < NOW()
ORDER BY ml.lead_created_at DESC;

COMMENT ON VIEW v_available_leads IS 'Leads actuellement disponibles à l''achat';

-- ----------------------------------------------------------------------------
-- 4.2 Vue: Stats client
-- ----------------------------------------------------------------------------

CREATE VIEW v_client_stats AS
SELECT
    c.id AS client_id,
    c.email,
    c.company_name,
    c.is_active,

    -- Wallet
    COALESCE(w.balance, 0) AS wallet_balance,

    -- Transactions
    COUNT(DISTINCT lt.id) AS total_purchases,
    COALESCE(SUM(lt.price), 0) AS total_spent,

    -- Par activité
    COUNT(DISTINCT lt.id) FILTER (WHERE ml.activity_type = 'PV') AS purchases_pv,
    COUNT(DISTINCT lt.id) FILTER (WHERE ml.activity_type = 'PAC') AS purchases_pac,
    COUNT(DISTINCT lt.id) FILTER (WHERE ml.activity_type = 'ITE') AS purchases_ite,

    -- Zones configurées
    COUNT(DISTINCT cz.department_code) AS configured_zones,

    -- Commandes programmées
    COUNT(DISTINCT so.id) FILTER (WHERE so.status = 'active') AS active_scheduled_orders,

    -- Dates
    c.created_at AS member_since,
    MAX(lt.created_at) AS last_purchase_at

FROM clients c
LEFT JOIN wallet w ON w.client_id = c.id
LEFT JOIN lead_transactions lt ON lt.client_id = c.id AND lt.status = 'completed'
LEFT JOIN marketplace_leads ml ON ml.id = lt.lead_id
LEFT JOIN client_zones cz ON cz.client_id = c.id AND cz.is_active = true
LEFT JOIN scheduled_orders so ON so.client_id = c.id
GROUP BY c.id, c.email, c.company_name, c.is_active, w.balance, c.created_at;

COMMENT ON VIEW v_client_stats IS 'Statistiques agrégées par client';

-- ----------------------------------------------------------------------------
-- 4.3 Vue: Stats admin globales
-- ----------------------------------------------------------------------------

CREATE VIEW v_admin_stats AS
SELECT
    -- Leads
    COUNT(*) FILTER (WHERE status = 'available') AS leads_available,
    COUNT(*) FILTER (WHERE status = 'sold') AS leads_sold,
    COUNT(*) FILTER (WHERE status = 'expired') AS leads_expired,

    -- Par activité (disponibles)
    COUNT(*) FILTER (WHERE status = 'available' AND activity_type = 'PV') AS available_pv,
    COUNT(*) FILTER (WHERE status = 'available' AND activity_type = 'PAC') AS available_pac,
    COUNT(*) FILTER (WHERE status = 'available' AND activity_type = 'ITE') AS available_ite,

    -- Revenus
    (SELECT COALESCE(SUM(price), 0) FROM lead_transactions WHERE status = 'completed') AS total_revenue,
    (SELECT COALESCE(SUM(price), 0) FROM lead_transactions WHERE status = 'completed' AND created_at >= CURRENT_DATE) AS revenue_today,
    (SELECT COALESCE(SUM(price), 0) FROM lead_transactions WHERE status = 'completed' AND created_at >= date_trunc('month', CURRENT_DATE)) AS revenue_month,

    -- Clients
    (SELECT COUNT(*) FROM clients WHERE is_active = true) AS active_clients,
    (SELECT COALESCE(SUM(balance), 0) FROM wallet) AS total_wallet_balance,

    -- Date du dernier lead ajouté
    MAX(created_at) AS last_lead_added_at

FROM marketplace_leads;

COMMENT ON VIEW v_admin_stats IS 'Dashboard admin: stats globales marketplace';

-- ============================================================================
-- 5. FONCTIONS & TRIGGERS
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 5.1 Fonction: Mettre à jour updated_at automatiquement
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Appliquer aux tables concernées
CREATE TRIGGER update_clients_updated_at BEFORE UPDATE ON clients
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_wallet_updated_at BEFORE UPDATE ON wallet
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_pricing_updated_at BEFORE UPDATE ON pricing
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_client_zones_updated_at BEFORE UPDATE ON client_zones
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_marketplace_leads_updated_at BEFORE UPDATE ON marketplace_leads
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_lead_transactions_updated_at BEFORE UPDATE ON lead_transactions
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_scheduled_orders_updated_at BEFORE UPDATE ON scheduled_orders
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ----------------------------------------------------------------------------
-- 5.2 Fonction: Créer wallet automatiquement pour nouveau client
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION create_wallet_for_new_client()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO wallet (client_id, balance)
    VALUES (NEW.id, 0.00);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_create_wallet_for_new_client
    AFTER INSERT ON clients
    FOR EACH ROW EXECUTE FUNCTION create_wallet_for_new_client();

-- ----------------------------------------------------------------------------
-- 5.3 Fonction: Mettre à jour le solde wallet lors d'un mouvement
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION update_wallet_balance()
RETURNS TRIGGER AS $$
BEGIN
    -- Mettre à jour le solde
    UPDATE wallet
    SET
        balance = NEW.balance_after,
        total_credited = CASE
            WHEN NEW.type IN ('credit', 'refund', 'bonus')
            THEN total_credited + NEW.amount
            ELSE total_credited
        END,
        total_spent = CASE
            WHEN NEW.type = 'debit'
            THEN total_spent + ABS(NEW.amount)
            ELSE total_spent
        END,
        updated_at = NOW()
    WHERE id = NEW.wallet_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_wallet_balance
    AFTER INSERT ON wallet_transactions
    FOR EACH ROW EXECUTE FUNCTION update_wallet_balance();

-- ----------------------------------------------------------------------------
-- 5.4 Fonction: Marquer lead comme vendu et créer mouvement wallet
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION process_lead_purchase()
RETURNS TRIGGER AS $$
DECLARE
    v_wallet_id UUID;
    v_balance_before DECIMAL(10, 2);
    v_balance_after DECIMAL(10, 2);
BEGIN
    -- Uniquement pour les nouvelles transactions 'completed'
    IF NEW.status = 'completed' AND (OLD IS NULL OR OLD.status != 'completed') THEN

        -- Récupérer le wallet
        SELECT id, balance INTO v_wallet_id, v_balance_before
        FROM wallet
        WHERE client_id = NEW.client_id;

        IF v_wallet_id IS NULL THEN
            RAISE EXCEPTION 'Wallet not found for client %', NEW.client_id;
        END IF;

        -- Vérifier solde suffisant
        IF v_balance_before < NEW.price THEN
            RAISE EXCEPTION 'Insufficient balance. Required: %, Available: %', NEW.price, v_balance_before;
        END IF;

        v_balance_after := v_balance_before - NEW.price;

        -- Créer mouvement de débit
        INSERT INTO wallet_transactions (
            wallet_id,
            client_id,
            amount,
            type,
            balance_before,
            balance_after,
            reference_id,
            reference_type,
            description
        ) VALUES (
            v_wallet_id,
            NEW.client_id,
            -NEW.price,
            'debit',
            v_balance_before,
            v_balance_after,
            NEW.id,
            'lead_purchase',
            'Purchase of lead ' || NEW.lead_id
        );

        -- Marquer le lead comme vendu
        UPDATE marketplace_leads
        SET
            status = 'sold',
            sold_to_client_id = NEW.client_id,
            sold_at = NEW.created_at,
            updated_at = NOW()
        WHERE id = NEW.lead_id;

    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_process_lead_purchase
    AFTER INSERT OR UPDATE ON lead_transactions
    FOR EACH ROW EXECUTE FUNCTION process_lead_purchase();

-- ----------------------------------------------------------------------------
-- 5.5 Fonction: Gérer les remboursements
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION process_lead_refund()
RETURNS TRIGGER AS $$
DECLARE
    v_wallet_id UUID;
    v_balance_before DECIMAL(10, 2);
    v_balance_after DECIMAL(10, 2);
BEGIN
    -- Uniquement pour les changements vers 'refunded'
    IF NEW.status = 'refunded' AND (OLD IS NULL OR OLD.status != 'refunded') THEN

        -- Récupérer le wallet
        SELECT id, balance INTO v_wallet_id, v_balance_before
        FROM wallet
        WHERE client_id = NEW.client_id;

        v_balance_after := v_balance_before + NEW.price;

        -- Créer mouvement de remboursement
        INSERT INTO wallet_transactions (
            wallet_id,
            client_id,
            amount,
            type,
            balance_before,
            balance_after,
            reference_id,
            reference_type,
            description
        ) VALUES (
            v_wallet_id,
            NEW.client_id,
            NEW.price,
            'refund',
            v_balance_before,
            v_balance_after,
            NEW.id,
            'lead_refund',
            'Refund for lead ' || NEW.lead_id || COALESCE(': ' || NEW.refund_reason, '')
        );

        -- Remettre le lead disponible
        UPDATE marketplace_leads
        SET
            status = 'available',
            sold_to_client_id = NULL,
            sold_at = NULL,
            updated_at = NOW()
        WHERE id = NEW.lead_id;

    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_process_lead_refund
    AFTER UPDATE ON lead_transactions
    FOR EACH ROW EXECUTE FUNCTION process_lead_refund();

-- ----------------------------------------------------------------------------
-- 5.6 Fonction: Auto-assigner leads aux commandes programmées
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION auto_assign_leads_to_scheduled_orders()
RETURNS TRIGGER AS $$
DECLARE
    v_order RECORD;
    v_client_wallet_balance DECIMAL(10, 2);
    v_assigned_count INTEGER;
BEGIN
    -- Uniquement pour les nouveaux leads 'available'
    IF NEW.status = 'available' THEN

        -- Parcourir les commandes actives correspondantes
        FOR v_order IN
            SELECT so.*
            FROM scheduled_orders so
            WHERE so.status = 'active'
                AND NEW.activity_type = ANY(so.activity_types)
                AND NEW.department_code = ANY(so.department_codes)
                AND (so.next_execution_at IS NULL OR so.next_execution_at <= NOW())
                AND (so.max_total_leads IS NULL OR so.leads_delivered_count < so.max_total_leads)
                AND (so.end_date IS NULL OR so.end_date >= CURRENT_DATE)
            ORDER BY so.created_at ASC -- FIFO
            LIMIT 1 -- Un lead = un client (exclusivité)
        LOOP

            -- Vérifier solde wallet du client
            SELECT balance INTO v_client_wallet_balance
            FROM wallet
            WHERE client_id = v_order.client_id;

            -- Si solde suffisant
            IF v_client_wallet_balance >= NEW.price THEN

                -- Créer la transaction
                INSERT INTO lead_transactions (
                    client_id,
                    lead_id,
                    price,
                    status,
                    scheduled_order_id,
                    metadata
                ) VALUES (
                    v_order.client_id,
                    NEW.id,
                    NEW.price,
                    'completed',
                    v_order.id,
                    jsonb_build_object('auto_assigned', true)
                );

                -- Mettre à jour compteurs commande
                UPDATE scheduled_orders
                SET
                    leads_delivered_count = leads_delivered_count + 1,
                    budget_spent = budget_spent + NEW.price,
                    last_execution_at = NOW(),
                    updated_at = NOW()
                WHERE id = v_order.id;

                -- Lead assigné, sortir de la boucle
                EXIT;

            END IF;

        END LOOP;

    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_auto_assign_leads
    AFTER INSERT OR UPDATE ON marketplace_leads
    FOR EACH ROW EXECUTE FUNCTION auto_assign_leads_to_scheduled_orders();

-- ----------------------------------------------------------------------------
-- 5.7 Fonction: Marquer leads expirés automatiquement
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION mark_expired_leads()
RETURNS INTEGER AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE marketplace_leads
    SET
        status = 'expired',
        updated_at = NOW()
    WHERE status = 'available'
        AND expires_at IS NOT NULL
        AND expires_at < NOW();

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;
    RETURN v_updated_count;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION mark_expired_leads IS 'Marque les leads expirés (à appeler via cron/scheduler)';

-- ============================================================================
-- 6. ROW LEVEL SECURITY (RLS)
-- ============================================================================

-- Activer RLS sur toutes les tables
ALTER TABLE clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE wallet ENABLE ROW LEVEL SECURITY;
ALTER TABLE wallet_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE pricing ENABLE ROW LEVEL SECURITY;
ALTER TABLE client_zones ENABLE ROW LEVEL SECURITY;
ALTER TABLE marketplace_leads ENABLE ROW LEVEL SECURITY;
ALTER TABLE lead_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE scheduled_orders ENABLE ROW LEVEL SECURITY;

-- ----------------------------------------------------------------------------
-- 6.1 Policies pour CLIENTS
-- ----------------------------------------------------------------------------

-- Les clients peuvent voir et modifier leurs propres données
CREATE POLICY "Clients can view own data"
    ON clients FOR SELECT
    USING (auth.uid() = auth_user_id);

CREATE POLICY "Clients can update own data"
    ON clients FOR UPDATE
    USING (auth.uid() = auth_user_id);

-- Les admins peuvent tout voir/modifier (role 'admin' dans JWT)
CREATE POLICY "Admins can view all clients"
    ON clients FOR SELECT
    USING (auth.jwt()->>'role' = 'admin');

CREATE POLICY "Admins can update all clients"
    ON clients FOR UPDATE
    USING (auth.jwt()->>'role' = 'admin');

CREATE POLICY "Admins can insert clients"
    ON clients FOR INSERT
    WITH CHECK (auth.jwt()->>'role' = 'admin');

-- ----------------------------------------------------------------------------
-- 6.2 Policies pour WALLET
-- ----------------------------------------------------------------------------

CREATE POLICY "Clients can view own wallet"
    ON wallet FOR SELECT
    USING (client_id IN (
        SELECT id FROM clients WHERE auth_user_id = auth.uid()
    ));

CREATE POLICY "Admins can view all wallets"
    ON wallet FOR SELECT
    USING (auth.jwt()->>'role' = 'admin');

CREATE POLICY "Admins can update wallets"
    ON wallet FOR UPDATE
    USING (auth.jwt()->>'role' = 'admin');

-- ----------------------------------------------------------------------------
-- 6.3 Policies pour WALLET_TRANSACTIONS
-- ----------------------------------------------------------------------------

CREATE POLICY "Clients can view own wallet transactions"
    ON wallet_transactions FOR SELECT
    USING (client_id IN (
        SELECT id FROM clients WHERE auth_user_id = auth.uid()
    ));

CREATE POLICY "Admins can view all wallet transactions"
    ON wallet_transactions FOR SELECT
    USING (auth.jwt()->>'role' = 'admin');

CREATE POLICY "Admins can insert wallet transactions"
    ON wallet_transactions FOR INSERT
    WITH CHECK (auth.jwt()->>'role' = 'admin');

-- ----------------------------------------------------------------------------
-- 6.4 Policies pour PRICING
-- ----------------------------------------------------------------------------

-- Tout le monde peut voir les prix actifs
CREATE POLICY "Anyone can view active pricing"
    ON pricing FOR SELECT
    USING (is_active = true);

-- Seuls les admins peuvent modifier
CREATE POLICY "Admins can manage pricing"
    ON pricing FOR ALL
    USING (auth.jwt()->>'role' = 'admin');

-- ----------------------------------------------------------------------------
-- 6.5 Policies pour CLIENT_ZONES
-- ----------------------------------------------------------------------------

CREATE POLICY "Clients can view own zones"
    ON client_zones FOR SELECT
    USING (client_id IN (
        SELECT id FROM clients WHERE auth_user_id = auth.uid()
    ));

CREATE POLICY "Clients can manage own zones"
    ON client_zones FOR ALL
    USING (client_id IN (
        SELECT id FROM clients WHERE auth_user_id = auth.uid()
    ));

CREATE POLICY "Admins can view all zones"
    ON client_zones FOR SELECT
    USING (auth.jwt()->>'role' = 'admin');

-- ----------------------------------------------------------------------------
-- 6.6 Policies pour MARKETPLACE_LEADS
-- ----------------------------------------------------------------------------

-- Clients peuvent voir leads disponibles dans leurs zones
CREATE POLICY "Clients can view available leads in their zones"
    ON marketplace_leads FOR SELECT
    USING (
        status = 'available'
        AND department_code IN (
            SELECT cz.department_code
            FROM client_zones cz
            JOIN clients c ON c.id = cz.client_id
            WHERE c.auth_user_id = auth.uid() AND cz.is_active = true
        )
    );

-- Clients peuvent voir leurs leads achetés
CREATE POLICY "Clients can view purchased leads"
    ON marketplace_leads FOR SELECT
    USING (
        sold_to_client_id IN (
            SELECT id FROM clients WHERE auth_user_id = auth.uid()
        )
    );

-- Admins peuvent tout voir/modifier
CREATE POLICY "Admins can view all leads"
    ON marketplace_leads FOR SELECT
    USING (auth.jwt()->>'role' = 'admin');

CREATE POLICY "Admins can manage leads"
    ON marketplace_leads FOR ALL
    USING (auth.jwt()->>'role' = 'admin');

-- ----------------------------------------------------------------------------
-- 6.7 Policies pour LEAD_TRANSACTIONS
-- ----------------------------------------------------------------------------

CREATE POLICY "Clients can view own transactions"
    ON lead_transactions FOR SELECT
    USING (client_id IN (
        SELECT id FROM clients WHERE auth_user_id = auth.uid()
    ));

CREATE POLICY "Clients can create transactions"
    ON lead_transactions FOR INSERT
    WITH CHECK (client_id IN (
        SELECT id FROM clients WHERE auth_user_id = auth.uid()
    ));

CREATE POLICY "Admins can view all transactions"
    ON lead_transactions FOR SELECT
    USING (auth.jwt()->>'role' = 'admin');

CREATE POLICY "Admins can manage transactions"
    ON lead_transactions FOR ALL
    USING (auth.jwt()->>'role' = 'admin');

-- ----------------------------------------------------------------------------
-- 6.8 Policies pour SCHEDULED_ORDERS
-- ----------------------------------------------------------------------------

CREATE POLICY "Clients can view own scheduled orders"
    ON scheduled_orders FOR SELECT
    USING (client_id IN (
        SELECT id FROM clients WHERE auth_user_id = auth.uid()
    ));

CREATE POLICY "Clients can manage own scheduled orders"
    ON scheduled_orders FOR ALL
    USING (client_id IN (
        SELECT id FROM clients WHERE auth_user_id = auth.uid()
    ));

CREATE POLICY "Admins can view all scheduled orders"
    ON scheduled_orders FOR SELECT
    USING (auth.jwt()->>'role' = 'admin');

CREATE POLICY "Admins can manage scheduled orders"
    ON scheduled_orders FOR ALL
    USING (auth.jwt()->>'role' = 'admin');

-- ============================================================================
-- 7. FONCTIONS UTILITAIRES ADMIN
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 7.1 Fonction: Ajouter crédit au wallet
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION admin_add_wallet_credit(
    p_client_id UUID,
    p_amount DECIMAL(10, 2),
    p_description TEXT DEFAULT NULL,
    p_admin_id UUID DEFAULT NULL
)
RETURNS UUID AS $$
DECLARE
    v_wallet_id UUID;
    v_balance_before DECIMAL(10, 2);
    v_balance_after DECIMAL(10, 2);
    v_transaction_id UUID;
BEGIN
    -- Validation
    IF p_amount <= 0 THEN
        RAISE EXCEPTION 'Amount must be positive';
    END IF;

    -- Récupérer wallet
    SELECT id, balance INTO v_wallet_id, v_balance_before
    FROM wallet
    WHERE client_id = p_client_id;

    IF v_wallet_id IS NULL THEN
        RAISE EXCEPTION 'Wallet not found for client %', p_client_id;
    END IF;

    v_balance_after := v_balance_before + p_amount;

    -- Créer transaction
    INSERT INTO wallet_transactions (
        wallet_id,
        client_id,
        amount,
        type,
        balance_before,
        balance_after,
        description,
        created_by
    ) VALUES (
        v_wallet_id,
        p_client_id,
        p_amount,
        'credit',
        v_balance_before,
        v_balance_after,
        COALESCE(p_description, 'Manual credit by admin'),
        p_admin_id
    )
    RETURNING id INTO v_transaction_id;

    RETURN v_transaction_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

COMMENT ON FUNCTION admin_add_wallet_credit IS 'Ajoute du crédit au wallet d''un client (admin only)';

-- ----------------------------------------------------------------------------
-- 7.2 Fonction: Importer lead depuis LEADS_TO_SYNC
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION import_lead_from_sync(
    p_source_lead_id VARCHAR(255),
    p_activity_type lead_activity_type,
    p_department_code VARCHAR(3),
    p_lead_data JSONB,
    p_lead_created_at TIMESTAMPTZ DEFAULT NOW(),
    p_quality_score INTEGER DEFAULT NULL,
    p_expires_in_days INTEGER DEFAULT 30
)
RETURNS UUID AS $$
DECLARE
    v_lead_id UUID;
    v_price DECIMAL(10, 2);
BEGIN
    -- Vérifier que le lead n'existe pas déjà
    IF EXISTS (SELECT 1 FROM marketplace_leads WHERE source_lead_id = p_source_lead_id) THEN
        RAISE EXCEPTION 'Lead % already exists in marketplace', p_source_lead_id;
    END IF;

    -- Récupérer le prix actuel pour ce type
    SELECT price INTO v_price
    FROM pricing
    WHERE activity_type = p_activity_type
        AND is_active = true
        AND valid_from <= NOW()
        AND (valid_until IS NULL OR valid_until > NOW())
    ORDER BY valid_from DESC
    LIMIT 1;

    IF v_price IS NULL THEN
        RAISE EXCEPTION 'No active pricing found for activity type %', p_activity_type;
    END IF;

    -- Créer le lead marketplace
    INSERT INTO marketplace_leads (
        source_lead_id,
        activity_type,
        department_code,
        lead_data,
        quality_score,
        price,
        lead_created_at,
        expires_at,
        status
    ) VALUES (
        p_source_lead_id,
        p_activity_type,
        p_department_code,
        p_lead_data,
        p_quality_score,
        v_price,
        p_lead_created_at,
        p_lead_created_at + (p_expires_in_days || ' days')::INTERVAL,
        'available'
    )
    RETURNING id INTO v_lead_id;

    RETURN v_lead_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

COMMENT ON FUNCTION import_lead_from_sync IS 'Importe un lead depuis LEADS_TO_SYNC vers la marketplace';

-- ----------------------------------------------------------------------------
-- 7.3 Fonction: Stats détaillées pour période donnée
-- ----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION get_stats_for_period(
    p_start_date TIMESTAMPTZ,
    p_end_date TIMESTAMPTZ DEFAULT NOW()
)
RETURNS TABLE (
    period_start TIMESTAMPTZ,
    period_end TIMESTAMPTZ,
    total_leads_added INTEGER,
    total_leads_sold INTEGER,
    total_revenue DECIMAL(10, 2),
    avg_price_per_lead DECIMAL(10, 2),
    unique_buyers INTEGER,
    leads_pv INTEGER,
    leads_pac INTEGER,
    leads_ite INTEGER
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        p_start_date,
        p_end_date,
        COUNT(DISTINCT ml.id)::INTEGER AS total_leads_added,
        COUNT(DISTINCT lt.id)::INTEGER AS total_leads_sold,
        COALESCE(SUM(lt.price), 0) AS total_revenue,
        COALESCE(AVG(lt.price), 0) AS avg_price_per_lead,
        COUNT(DISTINCT lt.client_id)::INTEGER AS unique_buyers,
        COUNT(DISTINCT ml.id) FILTER (WHERE ml.activity_type = 'PV')::INTEGER AS leads_pv,
        COUNT(DISTINCT ml.id) FILTER (WHERE ml.activity_type = 'PAC')::INTEGER AS leads_pac,
        COUNT(DISTINCT ml.id) FILTER (WHERE ml.activity_type = 'ITE')::INTEGER AS leads_ite
    FROM marketplace_leads ml
    LEFT JOIN lead_transactions lt ON lt.lead_id = ml.id
        AND lt.status = 'completed'
        AND lt.created_at BETWEEN p_start_date AND p_end_date
    WHERE ml.created_at BETWEEN p_start_date AND p_end_date;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION get_stats_for_period IS 'Retourne les stats de vente pour une période donnée';

-- ============================================================================
-- 8. DONNÉES INITIALES
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 8.1 Tarification par défaut
-- ----------------------------------------------------------------------------

INSERT INTO pricing (activity_type, price, name, description, is_active) VALUES
    ('PV', 15.00, 'Lead Photovoltaïque', 'Lead pour installation de panneaux photovoltaïques', true),
    ('PAC', 20.00, 'Lead Pompe à Chaleur', 'Lead pour installation de pompe à chaleur', true),
    ('ITE', 25.00, 'Lead Isolation Thermique Extérieure', 'Lead pour travaux d''isolation thermique par l''extérieur', true);

-- ============================================================================
-- 9. INDEXES COMPLÉMENTAIRES POUR PERFORMANCES
-- ============================================================================

-- Index pour recherches fréquentes
CREATE INDEX idx_clients_email ON clients(email) WHERE is_active = true;
CREATE INDEX idx_clients_auth_user ON clients(auth_user_id);
CREATE INDEX idx_wallet_client ON wallet(client_id);

-- Index pour le scheduler de commandes programmées
CREATE INDEX idx_scheduled_orders_execution ON scheduled_orders(status, next_execution_at)
    WHERE status = 'active';

-- Index partiel pour leads frais (< 48h)
CREATE INDEX idx_marketplace_leads_fresh ON marketplace_leads(lead_created_at DESC)
    WHERE status = 'available' AND lead_created_at > NOW() - INTERVAL '48 hours';

-- ============================================================================
-- FIN DU SCHEMA
-- ============================================================================

-- Pour vérifier les tables créées:
-- SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' ORDER BY table_name;

-- Pour vérifier les triggers:
-- SELECT trigger_name, event_object_table FROM information_schema.triggers WHERE trigger_schema = 'public';
