-- ============================================================================
-- EXEMPLES DE REQUÊTES - MARKETPLACE LEADS B2B
-- ============================================================================
-- Collection de requêtes utiles pour tester et utiliser la marketplace
-- ============================================================================

-- ============================================================================
-- 1. SETUP & DONNÉES DE TEST
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1.1 Créer des clients de test
-- ----------------------------------------------------------------------------

-- Client 1: Entreprise PV/PAC en Île-de-France
INSERT INTO clients (email, company_name, contact_name, phone, siret, is_active, is_verified)
VALUES
    ('contact@solaire-idf.fr', 'Solaire IDF', 'Jean Martin', '0601020304', '12345678901234', true, true);

-- Client 2: Entreprise ITE en PACA
INSERT INTO clients (email, company_name, contact_name, phone, siret, is_active, is_verified)
VALUES
    ('info@isolation-sud.fr', 'Isolation Sud', 'Marie Dubois', '0605060708', '98765432109876', true, true);

-- Client 3: Multi-activités national
INSERT INTO clients (email, company_name, contact_name, phone, siret, is_active, is_verified)
VALUES
    ('ventes@energie-france.fr', 'Énergie France', 'Pierre Durand', '0609101112', '11223344556677', true, true);

-- ----------------------------------------------------------------------------
-- 1.2 Configurer zones clients
-- ----------------------------------------------------------------------------

-- Solaire IDF: Paris, 92, 93, 94, 95
INSERT INTO client_zones (client_id, department_code, activities)
SELECT
    c.id,
    dept,
    ARRAY['PV', 'PAC']::lead_activity_type[]
FROM clients c
CROSS JOIN (
    VALUES ('75'), ('92'), ('93'), ('94'), ('95')
) AS depts(dept)
WHERE c.email = 'contact@solaire-idf.fr';

-- Isolation Sud: 13, 83, 06
INSERT INTO client_zones (client_id, department_code, activities)
SELECT
    c.id,
    dept,
    ARRAY['ITE']::lead_activity_type[]
FROM clients c
CROSS JOIN (
    VALUES ('13'), ('83'), ('06')
) AS depts(dept)
WHERE c.email = 'info@isolation-sud.fr';

-- Énergie France: Toute la France, toutes activités
INSERT INTO client_zones (client_id, department_code, activities)
SELECT
    c.id,
    dept,
    ARRAY['PV', 'PAC', 'ITE']::lead_activity_type[]
FROM clients c
CROSS JOIN (
    SELECT
        CASE
            WHEN num < 10 THEN '0' || num::text
            ELSE num::text
        END AS dept
    FROM generate_series(1, 95) AS num
    WHERE num NOT IN (20) -- Exclure 20 (Corse = 2A, 2B)
) AS depts(dept)
WHERE c.email = 'ventes@energie-france.fr';

-- Ajouter 2A et 2B pour Énergie France
INSERT INTO client_zones (client_id, department_code, activities)
SELECT
    c.id,
    dept,
    ARRAY['PV', 'PAC', 'ITE']::lead_activity_type[]
FROM clients c
CROSS JOIN (VALUES ('2A'), ('2B')) AS depts(dept)
WHERE c.email = 'ventes@energie-france.fr';

-- ----------------------------------------------------------------------------
-- 1.3 Recharger wallets
-- ----------------------------------------------------------------------------

-- Solaire IDF: 500€
SELECT admin_add_wallet_credit(
    (SELECT id FROM clients WHERE email = 'contact@solaire-idf.fr'),
    500.00,
    'Rechargement initial test'
);

-- Isolation Sud: 1000€
SELECT admin_add_wallet_credit(
    (SELECT id FROM clients WHERE email = 'info@isolation-sud.fr'),
    1000.00,
    'Rechargement initial test'
);

-- Énergie France: 2000€
SELECT admin_add_wallet_credit(
    (SELECT id FROM clients WHERE email = 'ventes@energie-france.fr'),
    2000.00,
    'Rechargement initial test'
);

-- ----------------------------------------------------------------------------
-- 1.4 Créer des leads de test
-- ----------------------------------------------------------------------------

-- Lead PV Paris
SELECT import_lead_from_sync(
    'TEST_PV_75_001',
    'PV',
    '75',
    jsonb_build_object(
        'first_name', 'Jean',
        'last_name', 'Dupont',
        'email', 'jean.dupont@example.com',
        'phone', '+33601020304',
        'postal_code', '75001',
        'city', 'Paris',
        'project_type', 'Installation panneaux solaires',
        'surface', '120',
        'roof_type', 'Tuiles',
        'owner', true
    ),
    NOW() - INTERVAL '2 hours',
    90,
    30
);

-- Lead PAC Hauts-de-Seine
SELECT import_lead_from_sync(
    'TEST_PAC_92_001',
    'PAC',
    '92',
    jsonb_build_object(
        'first_name', 'Marie',
        'last_name', 'Martin',
        'email', 'marie.martin@example.com',
        'phone', '+33602030405',
        'postal_code', '92100',
        'city', 'Boulogne-Billancourt',
        'project_type', 'Pompe à chaleur air-eau',
        'surface', '90',
        'heating_type', 'Gaz',
        'owner', true
    ),
    NOW() - INTERVAL '5 hours',
    85,
    30
);

-- Lead ITE Marseille
SELECT import_lead_from_sync(
    'TEST_ITE_13_001',
    'ITE',
    '13',
    jsonb_build_object(
        'first_name', 'Pierre',
        'last_name', 'Bernard',
        'email', 'pierre.bernard@example.com',
        'phone', '+33604050607',
        'postal_code', '13001',
        'city', 'Marseille',
        'project_type', 'Isolation thermique extérieure',
        'surface', '150',
        'wall_type', 'Béton',
        'owner', true
    ),
    NOW() - INTERVAL '1 hour',
    95,
    30
);

-- Lead PV Nice (vieux, va expirer bientôt)
SELECT import_lead_from_sync(
    'TEST_PV_06_EXPIRED',
    'PV',
    '06',
    jsonb_build_object(
        'first_name', 'Luc',
        'last_name', 'Petit',
        'email', 'luc.petit@example.com',
        'phone', '+33605060708',
        'postal_code', '06000',
        'city', 'Nice',
        'project_type', 'Panneaux photovoltaïques',
        'surface', '80'
    ),
    NOW() - INTERVAL '29 days',
    70,
    30
);

-- Générer 10 leads PV aléatoires en Île-de-France
DO $$
DECLARE
    i INTEGER;
    dept VARCHAR(2);
    depts VARCHAR(2)[] := ARRAY['75', '92', '93', '94', '95'];
BEGIN
    FOR i IN 1..10 LOOP
        dept := depts[1 + floor(random() * array_length(depts, 1))];

        PERFORM import_lead_from_sync(
            'TEST_PV_' || dept || '_' || LPAD(i::text, 3, '0'),
            'PV',
            dept,
            jsonb_build_object(
                'first_name', 'Client',
                'last_name', 'Test ' || i,
                'email', 'test' || i || '@example.com',
                'phone', '+336' || LPAD((1000000 + i)::text, 8, '0'),
                'postal_code', dept || LPAD((100 + i)::text, 3, '0'),
                'city', 'Ville Test',
                'project_type', 'Installation solaire',
                'surface', (50 + (i * 10))::text,
                'owner', true
            ),
            NOW() - (random() * INTERVAL '24 hours'),
            60 + (random() * 40)::INTEGER,
            30
        );
    END LOOP;
END $$;

-- ============================================================================
-- 2. REQUÊTES DE CONSULTATION
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 2.1 Leads disponibles
-- ----------------------------------------------------------------------------

-- Tous les leads disponibles
SELECT
    id,
    source_lead_id,
    activity_type,
    department_code,
    price,
    quality_score,
    lead_created_at,
    ROUND(EXTRACT(EPOCH FROM (NOW() - lead_created_at)) / 3600, 1) AS age_hours
FROM marketplace_leads
WHERE status = 'available'
ORDER BY lead_created_at DESC;

-- Leads disponibles par activité
SELECT
    activity_type,
    COUNT(*) AS count,
    AVG(quality_score) AS avg_quality,
    MIN(price) AS min_price,
    MAX(price) AS max_price
FROM marketplace_leads
WHERE status = 'available'
GROUP BY activity_type
ORDER BY activity_type;

-- Leads disponibles par département (Top 10)
SELECT
    department_code,
    COUNT(*) AS count,
    AVG(quality_score) AS avg_quality
FROM marketplace_leads
WHERE status = 'available'
GROUP BY department_code
ORDER BY count DESC
LIMIT 10;

-- Leads les plus récents (< 24h)
SELECT
    source_lead_id,
    activity_type,
    department_code,
    lead_data->>'first_name' AS first_name,
    lead_data->>'last_name' AS last_name,
    lead_data->>'city' AS city,
    quality_score,
    lead_created_at
FROM marketplace_leads
WHERE status = 'available'
    AND lead_created_at > NOW() - INTERVAL '24 hours'
ORDER BY quality_score DESC;

-- Leads avec meilleur score qualité
SELECT
    source_lead_id,
    activity_type,
    department_code,
    quality_score,
    price,
    lead_data->>'email' AS email,
    lead_data->>'phone' AS phone
FROM marketplace_leads
WHERE status = 'available'
    AND quality_score >= 80
ORDER BY quality_score DESC, lead_created_at DESC;

-- ----------------------------------------------------------------------------
-- 2.2 Statistiques clients
-- ----------------------------------------------------------------------------

-- Vue d'ensemble de tous les clients
SELECT * FROM v_client_stats
ORDER BY total_spent DESC;

-- Client spécifique avec détails
SELECT
    c.company_name,
    c.email,
    c.is_active,
    w.balance AS wallet_balance,
    COUNT(DISTINCT cz.department_code) AS zones_count,
    COUNT(DISTINCT lt.id) AS total_purchases,
    COALESCE(SUM(lt.price), 0) AS total_spent,
    COUNT(DISTINCT so.id) FILTER (WHERE so.status = 'active') AS active_orders
FROM clients c
LEFT JOIN wallet w ON w.client_id = c.id
LEFT JOIN client_zones cz ON cz.client_id = c.id AND cz.is_active = true
LEFT JOIN lead_transactions lt ON lt.client_id = c.id AND lt.status = 'completed'
LEFT JOIN scheduled_orders so ON so.client_id = c.id
WHERE c.email = 'contact@solaire-idf.fr'
GROUP BY c.id, c.company_name, c.email, c.is_active, w.balance;

-- Clients avec solde faible et commandes actives (à relancer)
SELECT
    c.company_name,
    c.email,
    w.balance,
    COUNT(so.id) AS active_orders
FROM clients c
JOIN wallet w ON w.client_id = c.id
JOIN scheduled_orders so ON so.client_id = c.id
WHERE w.balance < 100
    AND so.status = 'active'
GROUP BY c.id, c.company_name, c.email, w.balance
ORDER BY w.balance ASC;

-- ----------------------------------------------------------------------------
-- 2.3 Transactions et historique
-- ----------------------------------------------------------------------------

-- Dernières transactions
SELECT
    lt.created_at,
    c.company_name AS buyer,
    ml.activity_type,
    ml.department_code,
    lt.price,
    lt.status,
    CASE WHEN lt.scheduled_order_id IS NOT NULL THEN 'Auto' ELSE 'Manual' END AS type
FROM lead_transactions lt
JOIN clients c ON c.id = lt.client_id
JOIN marketplace_leads ml ON ml.id = lt.lead_id
ORDER BY lt.created_at DESC
LIMIT 20;

-- CA par jour (7 derniers jours)
SELECT
    DATE(created_at) AS date,
    COUNT(*) AS transactions_count,
    SUM(price) AS revenue,
    AVG(price) AS avg_price
FROM lead_transactions
WHERE status = 'completed'
    AND created_at >= CURRENT_DATE - INTERVAL '7 days'
GROUP BY DATE(created_at)
ORDER BY date DESC;

-- CA par client (top 10)
SELECT
    c.company_name,
    COUNT(lt.id) AS purchases,
    SUM(lt.price) AS total_spent,
    AVG(lt.price) AS avg_price_per_lead,
    MAX(lt.created_at) AS last_purchase
FROM clients c
JOIN lead_transactions lt ON lt.client_id = c.id
WHERE lt.status = 'completed'
GROUP BY c.id, c.company_name
ORDER BY total_spent DESC
LIMIT 10;

-- Répartition ventes par activité
SELECT
    ml.activity_type,
    COUNT(lt.id) AS sales_count,
    SUM(lt.price) AS total_revenue,
    AVG(lt.price) AS avg_price,
    MIN(lt.created_at) AS first_sale,
    MAX(lt.created_at) AS last_sale
FROM lead_transactions lt
JOIN marketplace_leads ml ON ml.id = lt.lead_id
WHERE lt.status = 'completed'
GROUP BY ml.activity_type
ORDER BY total_revenue DESC;

-- ----------------------------------------------------------------------------
-- 2.4 Wallet et mouvements
-- ----------------------------------------------------------------------------

-- Historique wallet pour un client
SELECT
    wt.created_at,
    wt.type,
    wt.amount,
    wt.balance_before,
    wt.balance_after,
    wt.description
FROM wallet_transactions wt
JOIN clients c ON c.id = wt.client_id
WHERE c.email = 'contact@solaire-idf.fr'
ORDER BY wt.created_at DESC;

-- Soldes wallet de tous les clients
SELECT
    c.company_name,
    c.email,
    w.balance,
    w.total_credited,
    w.total_spent,
    ROUND((w.total_spent / NULLIF(w.total_credited, 0) * 100), 2) AS burn_rate_percent
FROM clients c
JOIN wallet w ON w.client_id = c.id
ORDER BY w.balance DESC;

-- Total des crédits vs dépenses (plateforme)
SELECT
    SUM(total_credited) AS total_credits,
    SUM(total_spent) AS total_spent,
    SUM(balance) AS current_balances
FROM wallet;

-- ----------------------------------------------------------------------------
-- 2.5 Commandes programmées
-- ----------------------------------------------------------------------------

-- Toutes les commandes actives
SELECT
    c.company_name,
    so.name,
    so.activity_types,
    ARRAY_LENGTH(so.department_codes, 1) AS zones_count,
    so.frequency,
    so.leads_per_delivery,
    so.leads_delivered_count,
    so.budget_spent,
    so.next_execution_at
FROM scheduled_orders so
JOIN clients c ON c.id = so.client_id
WHERE so.status = 'active'
ORDER BY so.next_execution_at ASC NULLS LAST;

-- Commandes prêtes à être exécutées
SELECT
    c.company_name,
    so.name,
    so.next_execution_at,
    w.balance AS wallet_balance,
    so.leads_per_delivery * (SELECT AVG(price) FROM pricing WHERE is_active = true) AS estimated_cost
FROM scheduled_orders so
JOIN clients c ON c.id = so.client_id
JOIN wallet w ON w.client_id = c.id
WHERE so.status = 'active'
    AND (so.next_execution_at IS NULL OR so.next_execution_at <= NOW())
ORDER BY so.created_at ASC;

-- Performance des commandes programmées
SELECT
    so.name,
    c.company_name,
    so.leads_delivered_count,
    so.budget_spent,
    CASE
        WHEN so.leads_delivered_count > 0
        THEN ROUND(so.budget_spent / so.leads_delivered_count, 2)
        ELSE 0
    END AS avg_price_per_lead,
    so.last_execution_at
FROM scheduled_orders so
JOIN clients c ON c.id = so.client_id
WHERE so.leads_delivered_count > 0
ORDER BY so.leads_delivered_count DESC;

-- ============================================================================
-- 3. REQUÊTES D'ADMINISTRATION
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 3.1 Dashboard admin
-- ----------------------------------------------------------------------------

-- Stats globales
SELECT * FROM v_admin_stats;

-- Stats complètes aujourd'hui
SELECT
    COUNT(DISTINCT ml.id) FILTER (WHERE ml.created_at >= CURRENT_DATE) AS leads_added_today,
    COUNT(DISTINCT lt.id) FILTER (WHERE lt.created_at >= CURRENT_DATE) AS sales_today,
    COALESCE(SUM(lt.price) FILTER (WHERE lt.created_at >= CURRENT_DATE), 0) AS revenue_today,
    COUNT(DISTINCT lt.client_id) FILTER (WHERE lt.created_at >= CURRENT_DATE) AS unique_buyers_today,
    COUNT(DISTINCT c.id) FILTER (WHERE c.created_at >= CURRENT_DATE) AS new_clients_today
FROM marketplace_leads ml
LEFT JOIN lead_transactions lt ON lt.lead_id = ml.id AND lt.status = 'completed'
LEFT JOIN clients c ON true;

-- Taux de conversion (leads vendus / leads ajoutés)
SELECT
    DATE(ml.created_at) AS date,
    COUNT(DISTINCT ml.id) AS leads_added,
    COUNT(DISTINCT lt.id) AS leads_sold,
    ROUND(
        (COUNT(DISTINCT lt.id)::DECIMAL / NULLIF(COUNT(DISTINCT ml.id), 0) * 100),
        2
    ) AS conversion_rate_percent
FROM marketplace_leads ml
LEFT JOIN lead_transactions lt ON lt.lead_id = ml.id AND lt.status = 'completed'
WHERE ml.created_at >= CURRENT_DATE - INTERVAL '30 days'
GROUP BY DATE(ml.created_at)
ORDER BY date DESC;

-- ----------------------------------------------------------------------------
-- 3.2 Qualité des leads
-- ----------------------------------------------------------------------------

-- Distribution des scores qualité
SELECT
    CASE
        WHEN quality_score >= 90 THEN 'Excellent (90-100)'
        WHEN quality_score >= 70 THEN 'Bon (70-89)'
        WHEN quality_score >= 50 THEN 'Moyen (50-69)'
        ELSE 'Faible (<50)'
    END AS quality_range,
    COUNT(*) AS count,
    ROUND(AVG(quality_score), 1) AS avg_score
FROM marketplace_leads
WHERE status = 'available'
GROUP BY quality_range
ORDER BY avg_score DESC;

-- Leads à problème (faible qualité et non vendus depuis longtemps)
SELECT
    source_lead_id,
    activity_type,
    department_code,
    quality_score,
    ROUND(EXTRACT(EPOCH FROM (NOW() - created_at)) / 86400, 1) AS days_in_stock
FROM marketplace_leads
WHERE status = 'available'
    AND quality_score < 60
    AND created_at < NOW() - INTERVAL '7 days'
ORDER BY days_in_stock DESC, quality_score ASC;

-- ----------------------------------------------------------------------------
-- 3.3 Maintenance
-- ----------------------------------------------------------------------------

-- Marquer leads expirés manuellement
SELECT mark_expired_leads();

-- Vérifier cohérence wallet (balance = total_credited - total_spent)
SELECT
    c.company_name,
    w.balance,
    w.total_credited,
    w.total_spent,
    (w.total_credited - w.total_spent) AS calculated_balance,
    (w.balance - (w.total_credited - w.total_spent)) AS difference
FROM wallet w
JOIN clients c ON c.id = w.client_id
WHERE ABS(w.balance - (w.total_credited - w.total_spent)) > 0.01
ORDER BY ABS(difference) DESC;

-- Leads réservés depuis trop longtemps (> 15 min)
SELECT
    id,
    source_lead_id,
    reserved_until,
    EXTRACT(EPOCH FROM (NOW() - reserved_until)) / 60 AS minutes_over
FROM marketplace_leads
WHERE status = 'available'
    AND reserved_until IS NOT NULL
    AND reserved_until < NOW();

-- Nettoyer réservations expirées
UPDATE marketplace_leads
SET reserved_until = NULL
WHERE reserved_until < NOW();

-- ============================================================================
-- 4. OPÉRATIONS COURANTES
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 4.1 Achat manuel de lead
-- ----------------------------------------------------------------------------

-- 1. Trouver lead disponible
SELECT id, source_lead_id, activity_type, department_code, price
FROM marketplace_leads
WHERE status = 'available'
    AND activity_type = 'PV'
    AND department_code = '75'
LIMIT 1;

-- 2. Vérifier solde client
SELECT balance FROM wallet
WHERE client_id = (SELECT id FROM clients WHERE email = 'contact@solaire-idf.fr');

-- 3. Créer transaction (trigger gère le reste)
INSERT INTO lead_transactions (client_id, lead_id, price, status)
VALUES (
    (SELECT id FROM clients WHERE email = 'contact@solaire-idf.fr'),
    'UUID_DU_LEAD',
    15.00,
    'completed'
);

-- 4. Vérifier résultat
SELECT
    lt.created_at,
    c.company_name,
    ml.source_lead_id,
    ml.status AS lead_status,
    lt.status AS transaction_status,
    w.balance AS new_balance
FROM lead_transactions lt
JOIN clients c ON c.id = lt.client_id
JOIN marketplace_leads ml ON ml.id = lt.lead_id
JOIN wallet w ON w.client_id = c.id
WHERE lt.id = 'UUID_TRANSACTION';

-- ----------------------------------------------------------------------------
-- 4.2 Créer commande programmée
-- ----------------------------------------------------------------------------

INSERT INTO scheduled_orders (
    client_id,
    name,
    description,
    activity_types,
    department_codes,
    leads_per_delivery,
    max_total_leads,
    frequency,
    delivery_days,
    delivery_time,
    start_date,
    end_date,
    budget_limit,
    status
)
VALUES (
    (SELECT id FROM clients WHERE email = 'contact@solaire-idf.fr'),
    'PV Quotidien IDF',
    'Livraison quotidienne de leads PV en Île-de-France',
    ARRAY['PV']::lead_activity_type[],
    ARRAY['75', '92', '93', '94', '95'],
    5, -- 5 leads par jour
    100, -- Max 100 leads total
    'daily',
    ARRAY[1,2,3,4,5], -- Lundi à vendredi
    '09:00:00',
    CURRENT_DATE,
    CURRENT_DATE + INTERVAL '30 days',
    750.00, -- Budget max 750€
    'active'
);

-- ----------------------------------------------------------------------------
-- 4.3 Remboursement
-- ----------------------------------------------------------------------------

-- 1. Trouver transaction à rembourser
SELECT
    lt.id,
    lt.created_at,
    c.company_name,
    ml.source_lead_id,
    lt.price
FROM lead_transactions lt
JOIN clients c ON c.id = lt.client_id
JOIN marketplace_leads ml ON ml.id = lt.lead_id
WHERE lt.status = 'completed'
ORDER BY lt.created_at DESC
LIMIT 10;

-- 2. Effectuer remboursement
UPDATE lead_transactions
SET
    status = 'refunded',
    refund_reason = 'Lead de mauvaise qualité - doublon',
    refunded_at = NOW()
WHERE id = 'UUID_TRANSACTION';

-- 3. Vérifier remboursement
SELECT
    lt.id,
    lt.status,
    lt.refunded_at,
    lt.refund_reason,
    ml.status AS lead_status,
    w.balance AS client_balance
FROM lead_transactions lt
JOIN marketplace_leads ml ON ml.id = lt.lead_id
JOIN wallet w ON w.client_id = lt.client_id
WHERE lt.id = 'UUID_TRANSACTION';

-- ----------------------------------------------------------------------------
-- 4.4 Modifier prix
-- ----------------------------------------------------------------------------

-- Désactiver ancien prix
UPDATE pricing
SET is_active = false
WHERE activity_type = 'PV' AND is_active = true;

-- Créer nouveau prix
INSERT INTO pricing (activity_type, price, name, description, is_active)
VALUES
    ('PV', 18.00, 'Lead Photovoltaïque', 'Nouveau tarif 2025', true);

-- ============================================================================
-- 5. ANALYSES AVANCÉES
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 5.1 Analyse temporelle
-- ----------------------------------------------------------------------------

-- Ventes par heure de la journée
SELECT
    EXTRACT(HOUR FROM created_at) AS hour,
    COUNT(*) AS sales_count,
    SUM(price) AS revenue
FROM lead_transactions
WHERE status = 'completed'
    AND created_at >= CURRENT_DATE - INTERVAL '30 days'
GROUP BY hour
ORDER BY hour;

-- Ventes par jour de la semaine
SELECT
    TO_CHAR(created_at, 'Day') AS day_name,
    EXTRACT(ISODOW FROM created_at) AS day_num,
    COUNT(*) AS sales_count,
    SUM(price) AS revenue
FROM lead_transactions
WHERE status = 'completed'
    AND created_at >= CURRENT_DATE - INTERVAL '30 days'
GROUP BY day_name, day_num
ORDER BY day_num;

-- Évolution du stock disponible par jour
SELECT
    DATE(created_at) AS date,
    COUNT(*) FILTER (WHERE status = 'available') AS available_count,
    COUNT(*) FILTER (WHERE status = 'sold') AS sold_count,
    COUNT(*) FILTER (WHERE status = 'expired') AS expired_count
FROM marketplace_leads
WHERE created_at >= CURRENT_DATE - INTERVAL '30 days'
GROUP BY DATE(created_at)
ORDER BY date DESC;

-- ----------------------------------------------------------------------------
-- 5.2 Analyse géographique
-- ----------------------------------------------------------------------------

-- Performance par département (Top 20)
SELECT
    ml.department_code,
    COUNT(DISTINCT ml.id) AS leads_added,
    COUNT(DISTINCT lt.id) AS leads_sold,
    ROUND(
        (COUNT(DISTINCT lt.id)::DECIMAL / NULLIF(COUNT(DISTINCT ml.id), 0) * 100),
        2
    ) AS conversion_rate,
    COALESCE(SUM(lt.price), 0) AS revenue,
    ROUND(AVG(lt.price), 2) AS avg_price
FROM marketplace_leads ml
LEFT JOIN lead_transactions lt ON lt.lead_id = ml.id AND lt.status = 'completed'
GROUP BY ml.department_code
ORDER BY revenue DESC
LIMIT 20;

-- Départements avec le plus de demande (zones configurées)
SELECT
    department_code,
    COUNT(DISTINCT client_id) AS clients_count,
    STRING_AGG(DISTINCT c.company_name, ', ') AS clients
FROM client_zones cz
JOIN clients c ON c.id = cz.client_id
WHERE cz.is_active = true
GROUP BY department_code
ORDER BY clients_count DESC
LIMIT 20;

-- ----------------------------------------------------------------------------
-- 5.3 Cohort analysis
-- ----------------------------------------------------------------------------

-- Rétention clients (achats par mois depuis inscription)
WITH client_cohorts AS (
    SELECT
        c.id AS client_id,
        c.company_name,
        DATE_TRUNC('month', c.created_at) AS cohort_month,
        DATE_TRUNC('month', lt.created_at) AS purchase_month
    FROM clients c
    LEFT JOIN lead_transactions lt ON lt.client_id = c.id AND lt.status = 'completed'
    WHERE c.created_at >= CURRENT_DATE - INTERVAL '6 months'
)
SELECT
    cohort_month,
    COUNT(DISTINCT client_id) AS cohort_size,
    COUNT(DISTINCT client_id) FILTER (WHERE purchase_month = cohort_month) AS month_0,
    COUNT(DISTINCT client_id) FILTER (WHERE purchase_month = cohort_month + INTERVAL '1 month') AS month_1,
    COUNT(DISTINCT client_id) FILTER (WHERE purchase_month = cohort_month + INTERVAL '2 months') AS month_2
FROM client_cohorts
GROUP BY cohort_month
ORDER BY cohort_month DESC;

-- ============================================================================
-- 6. EXPORTS
-- ============================================================================

-- Export leads vendus (pour facturation client)
SELECT
    lt.created_at AS purchase_date,
    c.company_name AS client,
    c.email AS client_email,
    ml.source_lead_id,
    ml.activity_type,
    ml.department_code,
    ml.lead_data->>'first_name' AS lead_first_name,
    ml.lead_data->>'last_name' AS lead_last_name,
    ml.lead_data->>'email' AS lead_email,
    ml.lead_data->>'phone' AS lead_phone,
    ml.lead_data->>'city' AS lead_city,
    lt.price,
    CASE WHEN lt.scheduled_order_id IS NOT NULL THEN 'Auto' ELSE 'Manual' END AS purchase_type
FROM lead_transactions lt
JOIN clients c ON c.id = lt.client_id
JOIN marketplace_leads ml ON ml.id = lt.lead_id
WHERE lt.status = 'completed'
    AND lt.created_at >= '2025-12-01'
    AND lt.created_at < '2026-01-01'
ORDER BY c.company_name, lt.created_at;

-- ============================================================================
-- FIN DES EXEMPLES
-- ============================================================================
