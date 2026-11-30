# Guide Rapide - Gestion des Pneus TeslaMate

Système opérationnel en **5 minutes** !

## ✅ Prérequis

- [x] TeslaMate installé et fonctionnel
- [x] Accès Docker
- [x] Grafana accessible (`http://localhost:3000`)

## 🚀 Installation

### Étape 1 : Trouver le conteneur PostgreSQL (30 sec)

```bash
docker ps | grep postgres
```

Notez le nom du conteneur (ex: `teslamate-database-1`)

### Étape 2 : Installer le schéma (1 min)

```bash
# Cas 1 — vous avez déjà l'ancien système (tables tire_sets) : MIGRATION
docker exec -i teslamate-database-1 psql -U teslamate teslamate < migration_to_physical_sets.sql

# Cas 2 — installation neuve : schéma de base puis migration v2
docker exec -i teslamate-database-1 psql -U teslamate teslamate < tire_management.sql
docker exec -i teslamate-database-1 psql -U teslamate teslamate < migration_to_physical_sets.sql
```

Le dashboard `tire_dashboard.json` nécessite le schéma v2 (physical_tire_sets /
tire_periods), donc la migration est obligatoire dans les deux cas.

**Sortie attendue :** Messages `CREATE TABLE`, `CREATE FUNCTION`, `NOTICE: Created physical set...`

### Étape 3 : Ajouter vos pneus (2 min)

#### Option A : Migration automatique effectuée

Si vous avez lancé la migration, vos données sont déjà là ! Vérifiez :

```bash
docker exec teslamate-database-1 psql -U teslamate teslamate -c "SELECT * FROM physical_sets_with_stats;"
```

#### Option B : Nouvelle installation

```bash
docker exec -it teslamate-database-1 psql -U teslamate teslamate
```

Puis coller (adaptez à vos pneus) :

```sql
-- 1. Ajouter le modèle de pneu
INSERT INTO tire_models (brand, model, tire_size, type) VALUES
('Michelin', 'PilotSport 4', '245/45 R19', 'Summer');

-- 2. Créer le set physique
SELECT add_new_tire_set(
    'Michelin Summer #1',           -- Nom du set physique
    1,                              -- ID du tire_model (ci-dessus)
    'Été 2024',                     -- Nom de la période actuelle
    '2024-03-20',                   -- Date de montage
    1200.00                         -- Prix (optionnel, ou NULL)
);

-- 3. Calculer les stats
SELECT update_tire_statistics();

-- 4. Vérifier
SELECT * FROM physical_sets_with_stats;

-- 5. Quitter
\q
```

### Étape 4 : Importer le dashboard Grafana (1 min)

1. Ouvrir Grafana : `http://localhost:3000`
2. **☰** → **Dashboards** → **Import**
3. **Upload JSON file**
4. Sélectionner `tire_dashboard.json`
5. Choisir la source **TeslaMate**
6. Cliquer **Import**

### Étape 5 : Vérifier (30 sec)

Le dashboard affiche maintenant :
- ✅ **Sets Total** : Nombre de sets physiques (ex: 3)
- ✅ **Set Actuel** : Votre période active (ex: "Hiver 2025-2026")
- ✅ Tableau avec toutes les périodes
- ✅ Graphiques de consommation

## 🎉 Terminé !

Votre système de gestion des pneus est opérationnel !

## 📝 Utilisation Courante

### Changement de saison (remonter pneus existants)

Au printemps, vous remontez vos pneus d'été :

```sql
-- Méthode simple avec fonction helper
SELECT remount_tire_set(
    3,                  -- ID du set physique (voir ci-dessous)
    'Été 2026',         -- Nom de la nouvelle période
    '2026-04-15'        -- Date de montage
);
```

**Comment trouver l'ID du set physique ?**

```sql
SELECT id, name, tire_model, is_currently_active
FROM physical_sets_with_stats;
```

Résultat exemple :
```
 id |         name          |     tire_model      | is_currently_active
----+-----------------------+---------------------+---------------------
  1 | Michelin Summer #1    | PilotSport 3        | f
  2 | Goodyear Winter #1    | UltraGrip Perf +    | t  ← Actuellement monté
  3 | Hankook Summer #1     | Ventus iOn S IK01   | f
```

Vous voulez remonter le set #3 (Hankook).

### Nouveaux pneus (même modèle)

Vous achetez de nouveaux Goodyear identiques car les anciens sont usés :

```sql
SELECT add_new_tire_set(
    'Goodyear Winter #2',           -- Nouveau nom (#2 car c'est le 2e set)
    2,                              -- tire_model_id des Goodyear
    'Hiver 2026-2027',              -- Première période
    '2026-11-01',                   -- Date d'achat
    900.00                          -- Prix
);
```

### Nouveau modèle de pneu

Vous passez à des Pirelli :

```sql
-- 1. Créer le nouveau modèle
INSERT INTO tire_models (brand, model, tire_size, type)
VALUES ('Pirelli', 'Winter Sottozero 3', '245/45 R19', 'Winter')
RETURNING id;  -- Notez l'ID retourné (ex: 4)

-- 2. Créer le set physique
SELECT add_new_tire_set(
    'Pirelli Winter #1',
    4,                              -- ID du nouveau tire_model
    'Hiver 2026-2027',
    CURRENT_DATE,
    950.00
);
```

## 🔧 Maintenance

### Mise à jour automatique des statistiques

Créer un cron job :

```bash
# Rendre le script exécutable
chmod +x update_current_tire.sh

# Éditer crontab
crontab -e

# Ajouter cette ligne (mise à jour quotidienne à 2h)
0 2 * * * cd /home/jack/teslamate/gestion_pneus && ./update_current_tire.sh >> tire_update.log 2>&1
```

### Mise à jour manuelle

```bash
./update_current_tire.sh
```

Ou directement :

```sql
SELECT update_tire_statistics();
```

## 🔍 Requêtes Utiles

### Voir tous mes sets physiques

```sql
SELECT
    name,
    tire_model,
    total_kilometers as km_total,
    total_periods as nb_fois_monte,
    ROUND(avg_consumption_wh_km, 1) as conso_moy,
    is_currently_active as actif
FROM physical_sets_with_stats
ORDER BY id;
```

### Voir toutes mes périodes (historique détaillé)

```sql
SELECT
    physical_set_name as set,
    period_name as periode,
    date_start,
    date_end,
    ROUND(kilometers, 0) as km,
    ROUND(consumption_wh_km, 1) as wh_km
FROM tire_periods_with_stats
ORDER BY date_start DESC;
```

### Historique complet d'un set physique

```sql
-- Exemple : Historique des Goodyear Winter #1 (ID=2)
SELECT
    name as periode,
    TO_CHAR(date_start, 'DD/MM/YYYY') as monte,
    TO_CHAR(date_end, 'DD/MM/YYYY') as demonte,
    ROUND(tss.kilometers, 0) as km
FROM tire_periods tp
LEFT JOIN tire_set_statistics tss ON tp.id = tss.tire_period_id
WHERE tp.physical_set_id = 2
ORDER BY date_start;
```

## 🆘 Problèmes Courants

### "Container not found"

```bash
# Vérifier le nom exact
docker ps | grep postgres

# Utiliser le bon nom dans les commandes
docker exec -it VOTRE_NOM_CONTAINER psql -U teslamate teslamate
```

### "No data" dans le dashboard

1. **Vérifier la plage temporelle** (coin supérieur droit) → Essayer "Last 2 years"
2. **Vérifier les dates des pneus** correspondent aux dates de conduite
3. **Recalculer les stats** : `SELECT update_tire_statistics();`

### Les statistiques sont à 0

```sql
-- Vérifier qu'il y a des trajets
SELECT COUNT(*), MIN(start_date), MAX(start_date)
FROM drives WHERE car_id = 1;

-- Vérifier les dates des périodes
SELECT period_name, date_start, date_end
FROM tire_periods_with_stats
ORDER BY date_start DESC;
```

Les dates doivent se chevaucher !

### "Function does not exist"

Le schéma n'a pas été installé correctement :

```bash
# Installation neuve
docker exec -i teslamate-database-1 psql -U teslamate teslamate < tire_management.sql
docker exec -i teslamate-database-1 psql -U teslamate teslamate < migration_to_physical_sets.sql

# Ou, si vous êtes déjà en v1 (tire_sets)
docker exec -i teslamate-database-1 psql -U teslamate teslamate < migration_to_physical_sets.sql
```

## 💡 Astuces Pro

1. **Notation** : Utilisez le champ `notes` pour documenter l'état des pneus
   ```sql
   UPDATE physical_tire_sets
   SET notes = 'Usure 6mm, pression 2.5 bar'
   WHERE id = 2;
   ```

2. **Prix** : Gardez une trace des coûts
   ```sql
   UPDATE physical_tire_sets
   SET purchase_price = 850.00, purchase_date = '2022-12-01'
   WHERE id = 2;
   ```

3. **Comparaison** : Utilisez le dashboard pour comparer été/hiver

4. **Export données** : Backup régulier
   ```bash
   docker exec teslamate-database-1 pg_dump -U teslamate -d teslamate \
     -t tire_models -t physical_tire_sets -t tire_periods -t tire_set_statistics \
     > backup_pneus_$(date +%Y%m%d).sql
   ```

## 📊 Comprendre l'Architecture

```
TIRE_MODELS (catalogue)
    ↓
PHYSICAL_TIRE_SETS (vos pneus physiques)
    ↓
TIRE_PERIODS (quand ils étaient montés)
    ↓
TIRE_SET_STATISTICS (stats par période)

PHYSICAL_SET_STATISTICS (stats totales)
```

**Exemple concret :**
- Vous avez **3 sets physiques** de pneus
- Set Goodyear Winter #1 a été monté **4 fois** (4 périodes)
- Chaque période a ses propres stats
- Le set physique a des stats **totales cumulées**

## 📈 Comprendre l'Efficacité

L'efficacité compare la consommation réelle à la consommation **typique de la
voiture** (`cars.efficiency`, en kWh/km) :

```
efficacité = cars.efficiency × 1000 ÷ consommation_Wh/km × 100
```

- **100 %** = consommation typique (ex. 189 Wh/km = 19 kWh/100 km pour la Model S 75D)
- **> 100 %** = consommation plus basse que la typique (été, conduite douce)
- **< 100 %** = consommation plus élevée (hiver, autoroute, chauffage)

Le graphique de consommation affiche une ligne pointillée à 189 Wh/km, et les
cellules « Efficacité % » sont colorées : vert ≥ 100 %, jaune 90–100 %, rouge < 90 %.

## 📚 Documentation Complète

- [README.md](README.md) - Documentation détaillée
- [tire_management.sql](tire_management.sql) - Schéma de base
- [migration_to_physical_sets.sql](migration_to_physical_sets.sql) - Script de migration

## ⏱️ Temps Total : ~5 minutes

**Questions ?** Consultez le [README](README.md) !

---

**Bonne route avec vos nouveaux pneus ! 🚗💨**
