# Guide d'Intégration n8n - Marketplace Leads B2B

## Vue d'ensemble

Ce guide détaille comment configurer les workflows n8n pour automatiser l'importation de leads depuis `LEADS_TO_SYNC` vers la marketplace, ainsi que d'autres automatisations utiles.

---

## Table des matières

1. [Prérequis](#prérequis)
2. [Workflow 1: Import automatique de leads](#workflow-1-import-automatique-de-leads)
3. [Workflow 2: Notifications nouveaux leads](#workflow-2-notifications-nouveaux-leads)
4. [Workflow 3: Alertes admin](#workflow-3-alertes-admin)
5. [Workflow 4: Rapports automatiques](#workflow-4-rapports-automatiques)
6. [Configuration avancée](#configuration-avancée)
7. [Monitoring et debug](#monitoring-et-debug)

---

## Prérequis

### 1. Credentials Supabase

Créer un credential Supabase dans n8n:
- **Name**: `Supabase Marketplace`
- **Host**: `https://votre-projet.supabase.co`
- **Service Role Key**: `eyJ...` (depuis Supabase Dashboard > Settings > API)

### 2. Credentials Email (pour notifications)

Option A - SMTP:
- **Name**: `Email SMTP`
- **Host**: `smtp.gmail.com` (ou autre)
- **Port**: `587`
- **Secure**: `false`
- **User**: `votre-email@gmail.com`
- **Password**: App password

Option B - SendGrid:
- **Name**: `SendGrid API`
- **API Key**: `SG.xxx`

### 3. Variables globales n8n

Ajouter dans Settings > Variables:
```json
{
  "SUPABASE_URL": "https://votre-projet.supabase.co",
  "MARKETPLACE_ADMIN_EMAIL": "admin@votredomaine.fr",
  "MARKETPLACE_BASE_URL": "https://marketplace.votredomaine.fr"
}
```

---

## Workflow 1: Import automatique de leads

### Objectif
Importer automatiquement les nouveaux leads de `LEADS_TO_SYNC` vers `marketplace_leads`.

### Architecture du workflow

```
[1. Schedule Trigger]
      ↓ (Every 5 minutes)
[2. Supabase Query: Get New Leads]
      ↓
[3. Filter: Check Not Already Imported]
      ↓
[4. Code: Transform Lead Data]
      ↓
[5. Supabase Function Call: import_lead_from_sync]
      ↓
[6. IF Node: Success?]
   ├─ Yes → [7. Update LEADS_TO_SYNC: Mark Imported]
   └─ No  → [8. Error Handler: Log & Alert]
```

### Configuration détaillée

#### Node 1: Schedule Trigger
```json
{
  "name": "Every 5 minutes",
  "type": "n8n-nodes-base.scheduleTrigger",
  "parameters": {
    "rule": {
      "interval": [
        {
          "field": "minutes",
          "minutesInterval": 5
        }
      ]
    }
  }
}
```

#### Node 2: Supabase Query - Get New Leads
```json
{
  "name": "Get New Leads from LEADS_TO_SYNC",
  "type": "n8n-nodes-base.supabase",
  "credentials": {
    "supabaseApi": "Supabase Marketplace"
  },
  "parameters": {
    "operation": "getAll",
    "tableId": "LEADS_TO_SYNC",
    "returnAll": false,
    "limit": 50,
    "filterType": "manual",
    "filters": {
      "conditions": [
        {
          "column": "imported_to_marketplace",
          "operator": "is",
          "value": "null"
        },
        {
          "column": "created_time",
          "operator": "gte",
          "value": "={{$now.minus({hours: 24}).toISO()}}"
        }
      ]
    },
    "sort": {
      "sortField": [
        {
          "field": "created_time",
          "direction": "asc"
        }
      ]
    }
  }
}
```

**Note**: Ajoutez une colonne `imported_to_marketplace` (boolean, nullable) dans `LEADS_TO_SYNC` pour éviter les doublons.

#### Node 3: Filter - Check Not Already Imported
```javascript
// Code Node
const items = [];

for (const item of $input.all()) {
  const leadId = item.json.id;

  // Vérifier si déjà importé dans marketplace
  const { data: existingLead } = await $supabase.from('marketplace_leads')
    .select('id')
    .eq('source_lead_id', leadId)
    .single();

  if (!existingLead) {
    items.push(item);
  }
}

return items;
```

**Ou** utiliser un nœud IF simple si colonne `imported_to_marketplace` existe:
```json
{
  "name": "Already Imported?",
  "type": "n8n-nodes-base.if",
  "parameters": {
    "conditions": {
      "boolean": [
        {
          "value1": "={{$json.imported_to_marketplace}}",
          "operation": "equal",
          "value2": false
        }
      ]
    }
  }
}
```

#### Node 4: Code - Transform Lead Data
```javascript
// Function Node: Transform Lead Data
const items = [];

for (const item of $input.all()) {
  const lead = item.json;

  // 1. Déterminer activity_type
  let activityType = 'PV'; // Default
  const projectType = (lead.project_type || '').toLowerCase();

  if (projectType.includes('pompe') || projectType.includes('pac') || projectType.includes('chaleur')) {
    activityType = 'PAC';
  } else if (projectType.includes('isolation') || projectType.includes('ite')) {
    activityType = 'ITE';
  } else if (projectType.includes('solaire') || projectType.includes('photovolta') || projectType.includes('panneau')) {
    activityType = 'PV';
  }

  // 2. Extraire département depuis code postal
  let departmentCode = '';
  if (lead.postal_code) {
    const postalCode = String(lead.postal_code).padStart(5, '0');

    // Départements spéciaux
    if (postalCode.startsWith('97')) {
      departmentCode = postalCode.substring(0, 3); // DOM-TOM
    } else if (postalCode.startsWith('20')) {
      // Corse
      const codeCommune = parseInt(postalCode);
      departmentCode = (codeCommune >= 20000 && codeCommune < 20200) ? '2A' : '2B';
    } else {
      departmentCode = postalCode.substring(0, 2);
    }
  }

  // 3. Construire lead_data JSONB
  const leadData = {
    first_name: lead.first_name || lead.firstname || '',
    last_name: lead.last_name || lead.lastname || '',
    email: lead.email || '',
    phone: lead.phone || lead.phone_number || '',
    postal_code: lead.postal_code || '',
    city: lead.city || '',
    address: lead.address || lead.street || '',
    project_type: lead.project_type || '',
    surface: lead.surface || lead.surface_habitable || '',
    roof_type: lead.roof_type || lead.type_toiture || '',
    heating_type: lead.heating_type || lead.type_chauffage || '',
    wall_type: lead.wall_type || lead.type_mur || '',
    owner: lead.owner === 'yes' || lead.owner === true || lead.proprietaire === 'oui',
    budget: lead.budget || '',
    timeline: lead.timeline || lead.delai || '',

    // Métadonnées source
    source_platform: 'facebook_ads',
    source_campaign: lead.campaign_name || '',
    source_ad_set: lead.adset_name || '',
    source_ad: lead.ad_name || '',
    fb_lead_id: lead.id || lead.leadgen_id || '',

    // Timestamp original
    original_created_at: lead.created_time || new Date().toISOString()
  };

  // 4. Calculer quality_score
  let qualityScore = 50; // Base score

  // Email valide (+20)
  if (leadData.email && leadData.email.includes('@') && leadData.email.includes('.')) {
    qualityScore += 20;
  }

  // Téléphone valide (+20)
  const phoneDigits = (leadData.phone || '').replace(/[^0-9]/g, '');
  if (phoneDigits.length >= 10) {
    qualityScore += 20;
  }

  // Surface renseignée (+10)
  if (leadData.surface && parseInt(leadData.surface) > 0) {
    qualityScore += 10;
  }

  // Adresse complète (+10)
  if (leadData.city && leadData.postal_code) {
    qualityScore += 10;
  }

  // Propriétaire (+10)
  if (leadData.owner === true) {
    qualityScore += 10;
  }

  // Budget renseigné (+5)
  if (leadData.budget) {
    qualityScore += 5;
  }

  // Cap à 100
  qualityScore = Math.min(qualityScore, 100);

  // 5. Date de création
  const leadCreatedAt = lead.created_time || new Date().toISOString();

  // 6. Validation minimale
  if (!departmentCode || !leadData.phone || !leadData.email) {
    console.log(`Lead ${lead.id} skipped: missing required data`);
    continue;
  }

  // 7. Ajouter aux items
  items.push({
    json: {
      source_lead_id: String(lead.id || lead.leadgen_id),
      activity_type: activityType,
      department_code: departmentCode,
      lead_data: leadData,
      lead_created_at: leadCreatedAt,
      quality_score: qualityScore,
      expires_in_days: 30,

      // Garder données originales pour update ultérieur
      _original_id: lead.id
    }
  });
}

return items;
```

#### Node 5: Supabase Function Call - import_lead_from_sync
```json
{
  "name": "Import Lead to Marketplace",
  "type": "n8n-nodes-base.supabase",
  "credentials": {
    "supabaseApi": "Supabase Marketplace"
  },
  "parameters": {
    "operation": "executeSql",
    "query": "=SELECT import_lead_from_sync(\n  p_source_lead_id := {{$json.source_lead_id}},\n  p_activity_type := {{$json.activity_type}}::lead_activity_type,\n  p_department_code := {{$json.department_code}},\n  p_lead_data := {{$json.lead_data}}::jsonb,\n  p_lead_created_at := {{$json.lead_created_at}}::timestamptz,\n  p_quality_score := {{$json.quality_score}},\n  p_expires_in_days := {{$json.expires_in_days}}\n) AS marketplace_lead_id;"
  }
}
```

**Alternative avec HTTP Request** (si fonction SQL non accessible):
```json
{
  "name": "Import Lead via RPC",
  "type": "n8n-nodes-base.httpRequest",
  "credentials": {
    "httpHeaderAuth": "Supabase Service Role"
  },
  "parameters": {
    "method": "POST",
    "url": "={{$env.SUPABASE_URL}}/rest/v1/rpc/import_lead_from_sync",
    "authentication": "predefinedCredentialType",
    "nodeCredentialType": "httpHeaderAuth",
    "sendBody": true,
    "bodyParameters": {
      "parameters": [
        {
          "name": "p_source_lead_id",
          "value": "={{$json.source_lead_id}}"
        },
        {
          "name": "p_activity_type",
          "value": "={{$json.activity_type}}"
        },
        {
          "name": "p_department_code",
          "value": "={{$json.department_code}}"
        },
        {
          "name": "p_lead_data",
          "value": "={{JSON.stringify($json.lead_data)}}"
        },
        {
          "name": "p_lead_created_at",
          "value": "={{$json.lead_created_at}}"
        },
        {
          "name": "p_quality_score",
          "value": "={{$json.quality_score}}"
        },
        {
          "name": "p_expires_in_days",
          "value": 30
        }
      ]
    },
    "options": {
      "headers": {
        "entries": [
          {
            "name": "Content-Type",
            "value": "application/json"
          },
          {
            "name": "Prefer",
            "value": "return=representation"
          }
        ]
      }
    }
  }
}
```

#### Node 6: IF Node - Success?
```json
{
  "name": "Import Success?",
  "type": "n8n-nodes-base.if",
  "parameters": {
    "conditions": {
      "boolean": [
        {
          "value1": "={{$json.marketplace_lead_id !== null && $json.marketplace_lead_id !== undefined}}",
          "operation": "equal",
          "value2": true
        }
      ]
    }
  }
}
```

#### Node 7: Update LEADS_TO_SYNC - Mark Imported
```json
{
  "name": "Mark as Imported",
  "type": "n8n-nodes-base.supabase",
  "credentials": {
    "supabaseApi": "Supabase Marketplace"
  },
  "parameters": {
    "operation": "update",
    "tableId": "LEADS_TO_SYNC",
    "filterType": "manual",
    "filters": {
      "conditions": [
        {
          "column": "id",
          "operator": "equals",
          "value": "={{$json._original_id}}"
        }
      ]
    },
    "updateFields": {
      "fields": [
        {
          "column": "imported_to_marketplace",
          "fieldValue": true
        },
        {
          "column": "imported_at",
          "fieldValue": "={{$now.toISO()}}"
        },
        {
          "column": "marketplace_lead_id",
          "fieldValue": "={{$json.marketplace_lead_id}}"
        }
      ]
    }
  }
}
```

#### Node 8: Error Handler
```javascript
// Error Trigger Node (connecté au workflow principal)
const errorData = $input.first().json;

// Logger l'erreur
console.error('Lead import failed:', errorData);

// Préparer email d'alerte
return [{
  json: {
    subject: '[Marketplace] Erreur import lead',
    body: `
      <h2>Erreur lors de l'import d'un lead</h2>
      <p><strong>Lead ID:</strong> ${errorData.source_lead_id}</p>
      <p><strong>Erreur:</strong> ${errorData.error || 'Unknown error'}</p>
      <p><strong>Timestamp:</strong> ${new Date().toISOString()}</p>

      <h3>Données du lead:</h3>
      <pre>${JSON.stringify(errorData, null, 2)}</pre>
    `,
    to: '{{$env.MARKETPLACE_ADMIN_EMAIL}}'
  }
}];
```

Puis connecter à un nœud **Send Email**.

---

## Workflow 2: Notifications nouveaux leads

### Objectif
Notifier les clients lorsque des leads correspondant à leurs critères sont disponibles.

### Architecture
```
[1. Database Trigger: New Lead Available]
      ↓
[2. Supabase Query: Get Matching Clients]
      ↓
[3. For Each Client]
      ↓
[4. Check if Scheduled Order Active]
      ↓
[5. Send Email Notification]
```

### Configuration

#### Node 1: Database Trigger (Webhook)
Utiliser un **Webhook** déclenché par un **trigger PostgreSQL**:

**Trigger PostgreSQL à ajouter**:
```sql
CREATE OR REPLACE FUNCTION notify_new_lead_available()
RETURNS TRIGGER AS $$
DECLARE
    v_webhook_url TEXT := 'https://votre-n8n.com/webhook/new-lead-available';
BEGIN
    -- Appeler webhook n8n
    PERFORM http_post(
        v_webhook_url,
        jsonb_build_object(
            'lead_id', NEW.id,
            'source_lead_id', NEW.source_lead_id,
            'activity_type', NEW.activity_type,
            'department_code', NEW.department_code,
            'price', NEW.price,
            'quality_score', NEW.quality_score
        )::text,
        'application/json'
    );

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_notify_new_lead
    AFTER INSERT ON marketplace_leads
    FOR EACH ROW
    WHEN (NEW.status = 'available')
    EXECUTE FUNCTION notify_new_lead_available();
```

**Note**: Nécessite l'extension `pg_net` ou `http` pour les appels HTTP depuis PostgreSQL.

**Alternative simple**: Polling régulier au lieu de webhook.

#### Node 2: Get Matching Clients
```javascript
// Code Node
const lead = $input.first().json;

// Trouver clients avec zones correspondantes
const { data: matchingClients } = await $supabase
  .from('client_zones')
  .select(`
    client_id,
    clients!inner (
      id,
      email,
      company_name,
      notification_email
    )
  `)
  .eq('department_code', lead.department_code)
  .contains('activities', [lead.activity_type])
  .eq('is_active', true);

// Filtrer clients avec notif activées
const items = matchingClients
  .filter(cz => cz.clients.notification_email)
  .map(cz => ({
    json: {
      client_id: cz.clients.id,
      client_email: cz.clients.email,
      client_company: cz.clients.company_name,
      lead: lead
    }
  }));

return items;
```

#### Node 3-5: Send Email
```json
{
  "name": "Send Email Notification",
  "type": "n8n-nodes-base.emailSend",
  "credentials": {
    "smtp": "Email SMTP"
  },
  "parameters": {
    "fromEmail": "notifications@votredomaine.fr",
    "toEmail": "={{$json.client_email}}",
    "subject": "Nouveau lead {{$json.lead.activity_type}} disponible - {{$json.lead.department_code}}",
    "emailType": "html",
    "message": "=<h2>Nouveau lead disponible</h2>\n\n<p>Bonjour {{$json.client_company}},</p>\n\n<p>Un nouveau lead correspondant à vos critères est disponible :</p>\n\n<ul>\n  <li><strong>Type:</strong> {{$json.lead.activity_type}}</li>\n  <li><strong>Département:</strong> {{$json.lead.department_code}}</li>\n  <li><strong>Prix:</strong> {{$json.lead.price}}€</li>\n  <li><strong>Score qualité:</strong> {{$json.lead.quality_score}}/100</li>\n</ul>\n\n<p><a href=\"{{$env.MARKETPLACE_BASE_URL}}/marketplace?id={{$json.lead.id}}\">Voir le lead</a></p>\n\n<p>Cordialement,<br>L'équipe Marketplace</p>"
  }
}
```

---

## Workflow 3: Alertes admin

### Objectif
Alerter l'admin sur événements importants (stock bas, erreurs, clients à relancer).

### Alertes à configurer

#### Alerte 1: Stock leads bas par activité
```javascript
// Schedule Trigger: Daily at 9:00

const { data: stats } = await $supabase
  .from('marketplace_leads')
  .select('activity_type')
  .eq('status', 'available');

const counts = stats.reduce((acc, lead) => {
  acc[lead.activity_type] = (acc[lead.activity_type] || 0) + 1;
  return acc;
}, {});

const alerts = [];
const threshold = 10;

for (const [type, count] of Object.entries(counts)) {
  if (count < threshold) {
    alerts.push(`${type}: ${count} leads (seuil: ${threshold})`);
  }
}

if (alerts.length > 0) {
  return [{
    json: {
      subject: '[Marketplace] Alerte stock leads bas',
      body: `Stock faible détecté:\n${alerts.join('\n')}`,
      to: '{{$env.MARKETPLACE_ADMIN_EMAIL}}'
    }
  }];
}

return [];
```

#### Alerte 2: Clients avec solde faible et commandes actives
```javascript
// Schedule Trigger: Daily at 10:00

const { data: lowBalanceClients } = await $supabase
  .from('clients')
  .select(`
    id,
    email,
    company_name,
    wallet!inner(balance),
    scheduled_orders!inner(id, name, leads_per_delivery)
  `)
  .lt('wallet.balance', 100)
  .eq('scheduled_orders.status', 'active');

if (lowBalanceClients.length > 0) {
  const list = lowBalanceClients.map(c =>
    `${c.company_name} (${c.email}): ${c.wallet.balance}€ - ${c.scheduled_orders.length} commande(s) active(s)`
  ).join('\n');

  return [{
    json: {
      subject: '[Marketplace] Clients à relancer - Solde faible',
      body: `Clients avec solde < 100€ et commandes actives:\n\n${list}`,
      to: '{{$env.MARKETPLACE_ADMIN_EMAIL}}'
    }
  }];
}

return [];
```

---

## Workflow 4: Rapports automatiques

### Rapport quotidien
```javascript
// Schedule Trigger: Daily at 18:00

// Stats du jour
const { data: stats } = await $supabase.rpc('get_stats_for_period', {
  p_start_date: new Date().toISOString().split('T')[0] + 'T00:00:00Z',
  p_end_date: new Date().toISOString()
});

const stat = stats[0];

// Top clients du jour
const { data: topClients } = await $supabase
  .from('lead_transactions')
  .select(`
    client_id,
    price,
    clients(company_name)
  `)
  .eq('status', 'completed')
  .gte('created_at', new Date().toISOString().split('T')[0])
  .order('price', { ascending: false })
  .limit(5);

const htmlBody = `
<h2>Rapport quotidien Marketplace</h2>
<p><strong>Date:</strong> ${new Date().toLocaleDateString('fr-FR')}</p>

<h3>Statistiques du jour</h3>
<ul>
  <li>Leads ajoutés: ${stat.total_leads_added}</li>
  <li>Leads vendus: ${stat.total_leads_sold}</li>
  <li>CA: ${stat.total_revenue}€</li>
  <li>Prix moyen: ${stat.avg_price_per_lead}€</li>
  <li>Acheteurs uniques: ${stat.unique_buyers}</li>
</ul>

<h3>Répartition par activité (ajouts)</h3>
<ul>
  <li>PV: ${stat.leads_pv}</li>
  <li>PAC: ${stat.leads_pac}</li>
  <li>ITE: ${stat.leads_ite}</li>
</ul>

<h3>Top 5 clients (CA du jour)</h3>
<ol>
  ${topClients.map(c => `<li>${c.clients.company_name}: ${c.price}€</li>`).join('\n')}
</ol>
`;

return [{
  json: {
    subject: `[Marketplace] Rapport quotidien - ${new Date().toLocaleDateString('fr-FR')}`,
    body: htmlBody,
    to: '{{$env.MARKETPLACE_ADMIN_EMAIL}}'
  }
}];
```

---

## Configuration avancée

### Gestion des erreurs globale

Activer **Error Workflow** dans Settings:
1. Créer workflow dédié aux erreurs
2. Logger dans Supabase table `n8n_errors`:
   ```sql
   CREATE TABLE n8n_errors (
     id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
     workflow_name TEXT,
     error_message TEXT,
     error_stack TEXT,
     input_data JSONB,
     created_at TIMESTAMPTZ DEFAULT NOW()
   );
   ```
3. Configurer alertes critiques (email + Slack)

### Rate limiting

Ajouter **Wait** nodes entre opérations massives:
```json
{
  "name": "Wait 100ms",
  "type": "n8n-nodes-base.wait",
  "parameters": {
    "time": 0.1
  }
}
```

### Retry logic

Activer **Retry On Fail** sur nœuds critiques:
- Max retries: 3
- Backoff strategy: Exponential
- Initial delay: 1s

---

## Monitoring et debug

### Logs Supabase

Créer table de logs:
```sql
CREATE TABLE n8n_import_logs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  source_lead_id TEXT,
  marketplace_lead_id UUID,
  success BOOLEAN,
  error_message TEXT,
  execution_time_ms INTEGER,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_n8n_logs_created ON n8n_import_logs(created_at DESC);
CREATE INDEX idx_n8n_logs_success ON n8n_import_logs(success);
```

Ajouter nœud logging dans workflow:
```javascript
// Après chaque import (succès ou échec)
const startTime = Date.now();

await $supabase.from('n8n_import_logs').insert({
  source_lead_id: $json.source_lead_id,
  marketplace_lead_id: $json.marketplace_lead_id || null,
  success: !!$json.marketplace_lead_id,
  error_message: $json.error || null,
  execution_time_ms: Date.now() - startTime
});
```

### Dashboard monitoring

Requêtes utiles:
```sql
-- Taux de succès import (dernières 24h)
SELECT
  COUNT(*) AS total_imports,
  COUNT(*) FILTER (WHERE success = true) AS successful,
  COUNT(*) FILTER (WHERE success = false) AS failed,
  ROUND(
    COUNT(*) FILTER (WHERE success = true)::DECIMAL / COUNT(*) * 100,
    2
  ) AS success_rate_percent
FROM n8n_import_logs
WHERE created_at >= NOW() - INTERVAL '24 hours';

-- Temps d'exécution moyen
SELECT
  AVG(execution_time_ms) AS avg_ms,
  MIN(execution_time_ms) AS min_ms,
  MAX(execution_time_ms) AS max_ms,
  PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY execution_time_ms) AS p95_ms
FROM n8n_import_logs
WHERE created_at >= NOW() - INTERVAL '24 hours'
  AND success = true;
```

---

## Commandes MCP utiles

Avec le serveur MCP `n8n-api` configuré:

```bash
# Lister workflows
@n8n-api list workflows

# Activer/désactiver workflow
@n8n-api activate workflow "Import Leads to Marketplace"
@n8n-api deactivate workflow "Import Leads to Marketplace"

# Exécuter manuellement
@n8n-api execute workflow "Import Leads to Marketplace"

# Voir dernières exécutions
@n8n-api get executions "Import Leads to Marketplace" --limit 10

# Exporter workflow (backup)
@n8n-api export workflow "Import Leads to Marketplace" > backup-import-leads.json
```

---

## Checklist déploiement

- [ ] Credentials Supabase configurés
- [ ] Credentials Email configurés
- [ ] Variables d'environnement définies
- [ ] Colonne `imported_to_marketplace` ajoutée à `LEADS_TO_SYNC`
- [ ] Table `n8n_import_logs` créée
- [ ] Workflow import créé et testé avec 1 lead
- [ ] Workflow notifications créé
- [ ] Workflow alertes configuré
- [ ] Error workflow global configuré
- [ ] Monitoring dashboard créé
- [ ] Documentation mise à jour avec URLs webhooks
- [ ] Tests en production (10 leads)
- [ ] Activation workflows

---

**Dernière mise à jour**: 2025-12-11
