#!/bin/bash
# ============================================================================
# TeslaMate Tire Management - Update Script (v2 - physical tire sets)
# ============================================================================
# Updates tire statistics from TeslaMate drive data.
# Can be run manually or via cron.
#
# Usage:
#   ./update_current_tire.sh
#   POSTGRES_CONTAINER=my-db DB_USER=teslamate DB_NAME=teslamate ./update_current_tire.sh
# ============================================================================

set -e

CONTAINER_NAME="${POSTGRES_CONTAINER:-teslamate-database-1}"
DB_USER="${DB_USER:-teslamate}"
DB_NAME="${DB_NAME:-teslamate}"

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "${BLUE}🔄 Mise à jour des statistiques de pneus${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if ! docker ps | grep -q "$CONTAINER_NAME"; then
    echo -e "${RED}❌ Conteneur '$CONTAINER_NAME' introuvable${NC}"
    echo "Définissez POSTGRES_CONTAINER avec le bon nom (ex: teslamate-database-1)."
    exit 1
fi

docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" \
    -c "SELECT update_tire_statistics();" > /dev/null

echo -e "${GREEN}✅ Statistiques mises à jour${NC}"
echo ""
echo "📊 Sets physiques :"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "
SELECT
    name AS \"Set Physique\",
    tire_model AS \"Modèle\",
    COALESCE(ROUND(total_kilometers::numeric, 0), 0) AS \"Km Total\",
    total_periods AS \"Montages\",
    COALESCE(ROUND(avg_consumption_wh_km::numeric, 1), 0) AS \"Wh/km\",
    COALESCE(ROUND(avg_efficiency_percent::numeric, 1), 0) AS \"Eff %\",
    CASE WHEN is_currently_active THEN '🟢 Actif' ELSE '⚪ Repos' END AS \"Status\"
FROM physical_sets_with_stats
ORDER BY is_currently_active DESC, id;
"

echo ""
echo "📅 Période actuelle :"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "
SELECT
    period_name AS \"Période\",
    physical_set_name AS \"Set\",
    TO_CHAR(date_start, 'DD/MM/YYYY') AS \"Monté le\",
    COALESCE(ROUND(kilometers::numeric, 0), 0) AS \"Km\",
    COALESCE(ROUND(consumption_wh_km::numeric, 1), 0) AS \"Wh/km\",
    COALESCE(ROUND(efficiency_percent::numeric, 1), 0) AS \"Eff %\"
FROM tire_periods_with_stats
WHERE is_active = true;
"

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "${GREEN}✅ Dashboard Grafana est à jour${NC}"
echo ""
