# TeslaMate Tire Management System

A tire tracking and performance analytics system for TeslaMate: **physical tire sets**, usage periods, automatic statistics and a 15-panel Grafana dashboard.

**[Version française ci-dessous](#système-de-gestion-des-pneus-pour-teslamate)**

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![TeslaMate](https://img.shields.io/badge/TeslaMate-Compatible-blue.svg)](https://github.com/teslamate-org/teslamate)

---

## Features

- **Physical tire sets** - Track the tires you actually own (`physical_tire_sets`)
- **Usage periods** - Track when each set was mounted (`tire_periods`), including re-mounting the same set across seasons
- **Automatic statistics** - Calculated from TeslaMate drive data
- **Consumption** - Wh/km with calibrated factor **162**, short trips excluded
- **Efficiency** - Compared to the car's typical consumption (`cars.efficiency`, e.g. 189 Wh/km = 19 kWh/100 km)
- **Temperature correlation** - See how temperature affects performance
- **Historical comparison** - Compare sets and periods over time
- **TPMS panels** - Current pressures and pressure history
- **Alerts** - Low pressure and wrong-season tire alerts
- **Multi-vehicle** - `$car_id` dashboard variable
- **Migration** - Upgrade from the legacy `tire_sets` schema

## Screenshots

![Tire Management Dashboard](screenshots/dashboard.png)

*Dashboard example (screenshot may predate the current 15-panel v2 layout)*

## Why This System?

- Correct counting: **3 physical sets** instead of **10 seasonal sets**
- A set can be mounted several times and keep its lifetime statistics
- Statistics are calculated automatically from your TeslaMate drives
- Consumption is calibrated against real TeslaFi data
- Efficiency is independent of battery ageing: it compares consumption, not range

## Quick Start

### Prerequisites

- TeslaMate installed and running
- PostgreSQL access (Docker)
- Grafana (included with TeslaMate)

### Installation

**Existing v1 installation** (tables `tire_sets`, `update_current_tire_stats`):

```bash
docker exec -i teslamate-database-1 psql -U teslamate teslamate < migration_to_physical_sets.sql
```

**Fresh installation** (the migration assumes the legacy tables exist, so run both files):

```bash
docker exec -i teslamate-database-1 psql -U teslamate teslamate < tire_management.sql
docker exec -i teslamate-database-1 psql -U teslamate teslamate < migration_to_physical_sets.sql
```

The migration keeps the old tables as `tire_sets_backup_pre_migration` and
`tire_set_statistics_backup_pre_migration`.

### Add your tires

```sql
-- 1. Tire model
INSERT INTO tire_models (brand, model, tire_size, type)
VALUES ('Michelin', 'PilotSport 4', '245/45 R19', 'Summer')
RETURNING id;

-- 2. Physical set + first period
SELECT add_new_tire_set(
    'Michelin Summer #1',   -- physical set name
    1,                      -- tire_model_id
    'Été 2026',             -- period name
    '2026-04-15',           -- mounting date
    1200.00                 -- purchase price, optional
);

-- 3. Statistics
SELECT update_tire_statistics();
```

### Import the dashboard

1. Grafana → **Dashboards** → **Import**
2. Upload `tire_dashboard.json`
3. Select the **TeslaMate** datasource
4. Import

## Dashboard Overview

The v2 dashboard (title: **Gestion des Pneus V2**) contains 15 panels:

- Physical sets count, current period, total km, best efficiency
- Current physical set km and wear thresholds
- Pressure and season alerts
- Current set details and all periods
- Lifetime statistics per physical set
- TPMS current pressures (gauge) and history
- Consumption by tire type, summer/winter split
- Historical comparison per set

Efficiency cells and the best-efficiency stat are colored:
green ≥ 100 %, yellow 90–100 %, red < 90 %.
The consumption chart shows a dashed reference line at 189 Wh/km.

## Usage

### Remount an existing set (season change)

```sql
SELECT remount_tire_set(
    3,                  -- physical_set_id
    'Été 2027',         -- new period name
    '2027-04-10'        -- mounting date
);
SELECT update_tire_statistics();
```

### Add new tires (same model)

```sql
SELECT add_new_tire_set(
    'Goodyear Winter #2',
    2,                  -- tire_model_id
    'Hiver 2027-2028',
    '2027-11-01',
    900.00
);
```

### Update statistics

```bash
./update_current_tire.sh
```

Cron example (daily at 02:00):

```cron
0 2 * * * /home/jack/teslamate/gestion_pneus/update_current_tire.sh >> /home/jack/tire_update.log 2>&1
```

### View statistics

```sql
-- Physical sets
SELECT * FROM physical_sets_with_stats ORDER BY id;

-- Periods
SELECT * FROM tire_periods_with_stats ORDER BY date_start DESC;

-- Current period
SELECT * FROM tire_periods_with_stats WHERE is_active = true;
```

## Database Schema

### Tables

| Table | Purpose |
|---|---|
| `tire_models` | Tire catalogue (brand, model, size, type) |
| `physical_tire_sets` | The tires you own (purchase date, price, notes) |
| `tire_periods` | When a physical set was mounted (`date_end = NULL` = active) |
| `tire_set_statistics` | Statistics per usage period |
| `physical_set_statistics` | Lifetime statistics per physical set |

### Views

- `physical_sets_with_stats` - physical sets + lifetime statistics
- `tire_periods_with_stats` - periods + statistics + tire model
- `current_tire_set`, `tire_stats_live`, `tire_history_stats` - auxiliary views

### Functions

- `update_tire_statistics()` - Recalculates all periods and all physical sets
- `add_new_tire_set(name, tire_model_id, period_name, date_start, price)` - Creates a physical set + first period
- `remount_tire_set(physical_set_id, period_name, date_start)` - Closes the active period and mounts an existing set

## Technical Details

### Consumption: factor 162

```sql
consumption_wh_km = SUM((start_ideal_range_km - end_ideal_range_km) * 162) / SUM(distance)
```

- Trips shorter than **5 km** are excluded (HVAC/preheating outliers)
- The **162** factor is calibrated for the Model S 75D against TeslaFi data
  (theoretical 187.5 Wh/km would overestimate consumption)

### Efficiency: typical consumption

```sql
efficiency_percent = (cars.efficiency * 1000 / consumption_wh_km) * 100
```

- `cars.efficiency` is the car's typical consumption in kWh/km
- For the reference Model S 75D: `0.189 kWh/km` → **189 Wh/km = 19 kWh/100 km**
- **100 %** = typical consumption; **> 100 %** = lower consumption (better)
- Independent of battery ageing, which makes it suitable for comparing tires
- If `cars.efficiency` is NULL, the function falls back to 187.5 Wh/km

### Period boundaries

`tire_periods.date_end` is **exclusive**: the next period starts on the same date,
so every drive is counted exactly once (`d.start_date < tp.date_end`).

## Troubleshooting

### Statistics are 0 or NULL

```sql
-- Check that drives exist and overlap your periods
SELECT COUNT(*), MIN(start_date), MAX(start_date) FROM drives WHERE car_id = 1;

-- Recalculate
SELECT update_tire_statistics();
```

### Dashboard shows "No Data"

1. Check the time range (top right) → try "Last 2 years"
2. Check the datasource is **TeslaMate**
3. Recalculate statistics

### Pressure alert shows "Pas de données TPMS"

No complete TPMS reading was found in the last 14 days. The alert does not show a
false "OK" anymore.

### Wrong consumption values

- Check the 162 factor and the `>= 5 km` filter
- Compare with TeslaMate's own drives/efficiency dashboard

### "Function does not exist"

The v2 schema is not installed. For a fresh install run `tire_management.sql`
then `migration_to_physical_sets.sql`; for an existing v1 run only the migration.

## Advanced Usage

### Backup tire data only

```bash
docker exec teslamate-database-1 pg_dump -U teslamate -d teslamate \
  -t tire_models -t physical_tire_sets -t tire_periods \
  -t tire_set_statistics -t physical_set_statistics \
  > backup_pneus_$(date +%Y%m%d).sql
```

### Custom query: km per period

```sql
SELECT
    physical_set_name,
    period_name,
    date_start,
    date_end,
    ROUND(kilometers, 0) AS km,
    ROUND(consumption_wh_km, 1) AS wh_km,
    ROUND(efficiency_percent, 1) AS efficiency_pct
FROM tire_periods_with_stats
ORDER BY date_start DESC;
```

## Contributing

Contributions are welcome! Please see [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT License - See [LICENSE](LICENSE).

## Acknowledgments

- [TeslaMate](https://github.com/teslamate-org/teslamate)
- TeslaMate community
- Contributors who tested and improved the system

## Support

- **Bug reports / feature requests:** [open an issue](https://github.com/jackseg80/teslamate-tire-management/issues)

---

# Système de Gestion des Pneus pour TeslaMate

Suivi et analyse des pneus pour TeslaMate : **sets physiques**, périodes de montage, statistiques automatiques et dashboard Grafana 15 panneaux.

## Fonctionnalités

- **Sets physiques** - Les pneus que vous possédez réellement
- **Périodes d'utilisation** - Quand chaque set a été monté, y compris les remontages saisonniers
- **Statistiques automatiques** - Calculées depuis les trajets TeslaMate
- **Consommation** - Wh/km avec facteur calibré **162**, trajets courts exclus
- **Efficacité** - Comparée à la consommation typique de la voiture (`cars.efficiency`, ex. 189 Wh/km = 19 kWh/100 km)
- **Température** - Corrélation avec la température extérieure
- **Comparaison historique** - Entre sets et périodes
- **TPMS** - Pressions actuelles et historique
- **Alertes** - Pression basse et pneus hors saison
- **Multi-véhicule** - Variable `$car_id`
- **Migration** - Depuis l'ancien schéma `tire_sets`

## Démarrage rapide

### Installation

**Installation existante v1** (tables `tire_sets`, `update_current_tire_stats`) :

```bash
docker exec -i teslamate-database-1 psql -U teslamate teslamate < migration_to_physical_sets.sql
```

**Installation neuve** (la migration suppose les tables v1 existantes, lancez les deux) :

```bash
docker exec -i teslamate-database-1 psql -U teslamate teslamate < tire_management.sql
docker exec -i teslamate-database-1 psql -U teslamate teslamate < migration_to_physical_sets.sql
```

Les anciennes tables sont conservées en `tire_sets_backup_pre_migration` et
`tire_set_statistics_backup_pre_migration`.

### Ajouter vos pneus

```sql
-- 1. Modèle
INSERT INTO tire_models (brand, model, tire_size, type)
VALUES ('Michelin', 'PilotSport 4', '245/45 R19', 'Summer')
RETURNING id;

-- 2. Set physique + première période
SELECT add_new_tire_set(
    'Michelin Summer #1',
    1,                      -- tire_model_id
    'Été 2026',
    '2026-04-15',
    1200.00                 -- prix, optionnel
);

-- 3. Statistiques
SELECT update_tire_statistics();
```

### Importer le dashboard

1. Grafana → **Dashboards** → **Import**
2. Charger `tire_dashboard.json`
3. Choisir la source **TeslaMate**
4. Importer

## Dashboard

Le dashboard **Gestion des Pneus V2** contient 15 panneaux :

- Sets physiques, période actuelle, km total, meilleure efficacité
- Km cumulés du set physique actif et seuils d'usure
- Alertes pression et saison
- Détail du set actuel et de toutes les périodes
- Statistiques cumulées par set physique
- Pressions TPMS actuelles (jauge) et historique
- Consommation par type, répartition été/hiver
- Comparaison historique par set

Les cellules « Efficacité % » sont colorées : vert ≥ 100 %, jaune 90–100 %,
rouge < 90 %. Le graphique de consommation affiche une ligne de référence à
189 Wh/km.

## Utilisation

### Remonter un set existant

```sql
SELECT remount_tire_set(3, 'Été 2027', '2027-04-10');
SELECT update_tire_statistics();
```

### Nouveaux pneus (même modèle)

```sql
SELECT add_new_tire_set(
    'Goodyear Winter #2',
    2,
    'Hiver 2027-2028',
    '2027-11-01',
    900.00
);
```

### Mettre à jour les statistiques

```bash
./update_current_tire.sh
```

Cron quotidien à 2h :

```cron
0 2 * * * /home/jack/teslamate/gestion_pneus/update_current_tire.sh >> /home/jack/tire_update.log 2>&1
```

## Schéma de base de données

### Tables

| Table | Rôle |
|---|---|
| `tire_models` | Catalogue des modèles (marque, modèle, taille, type) |
| `physical_tire_sets` | Les pneus physiques que vous possédez |
| `tire_periods` | Périodes de montage (`date_end = NULL` = actif) |
| `tire_set_statistics` | Statistiques par période |
| `physical_set_statistics` | Statistiques cumulées par set physique |

### Vues

- `physical_sets_with_stats` - sets physiques + stats cumulées
- `tire_periods_with_stats` - périodes + stats + modèle
- `current_tire_set`, `tire_stats_live`, `tire_history_stats` - vues auxiliaires

### Fonctions

- `update_tire_statistics()` - Recalcule toutes les périodes et tous les sets
- `add_new_tire_set(...)` - Crée un set physique + sa première période
- `remount_tire_set(...)` - Clôture la période active et remonte un set existant

## Détails techniques

### Consommation : facteur 162

```sql
consumption_wh_km = SUM((start_ideal_range_km - end_ideal_range_km) * 162) / SUM(distance)
```

- Les trajets de moins de **5 km** sont exclus
- Le facteur **162** est calibré pour la Model S 75D d'après TeslaFi
  (le théorique 187.5 Wh/km surestime la consommation)

### Efficacité : consommation typique

```sql
efficiency_percent = (cars.efficiency * 1000 / consumption_wh_km) * 100
```

- `cars.efficiency` est la consommation typique de la voiture en kWh/km
- Pour la Model S 75D de référence : `0,189 kWh/km` → **189 Wh/km = 19 kWh/100 km**
- **100 %** = consommation typique ; **> 100 %** = consommation plus basse (mieux)
- Indépendant du vieillissement de la batterie, donc adapté à la comparaison des pneus
- Si `cars.efficiency` est NULL, repli sur 187.5 Wh/km

### Bornes des périodes

`tire_periods.date_end` est **exclusif** : la période suivante commence le même
jour, donc chaque trajet est compté une seule fois (`d.start_date < tp.date_end`).

## Dépannage

### Statistiques à 0 ou NULL

```sql
-- Vérifier les trajets et leur chevauchement avec les périodes
SELECT COUNT(*), MIN(start_date), MAX(start_date) FROM drives WHERE car_id = 1;

-- Recalculer
SELECT update_tire_statistics();
```

### Dashboard « No Data »

1. Vérifier la plage temporelle
2. Vérifier la source **TeslaMate**
3. Recalculer les statistiques

### Alerte pression « Pas de données TPMS »

Aucune lecture TPMS complète trouvée dans les 14 derniers jours. L'alerte
n'affiche plus un faux « OK ».

### « Function does not exist »

Le schéma v2 n'est pas installé : `tire_management.sql` puis
`migration_to_physical_sets.sql` pour une installation neuve, ou uniquement la
migration si vous êtes déjà en v1.

## Sauvegarde

```bash
docker exec teslamate-database-1 pg_dump -U teslamate -d teslamate \
  -t tire_models -t physical_tire_sets -t tire_periods \
  -t tire_set_statistics -t physical_set_statistics \
  > backup_pneus_$(date +%Y%m%d).sql
```

## Licence

Licence MIT - Voir [LICENSE](LICENSE).

## Remerciements

- [TeslaMate](https://github.com/teslamate-org/teslamate)
- La communauté TeslaMate
- Les contributeurs qui ont testé et amélioré le système

---

**Made with ❤️ for the TeslaMate community**
