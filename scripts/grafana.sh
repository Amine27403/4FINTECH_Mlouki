#!/usr/bin/env bash
set -uo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"
LOG="$SRC/logs/grafana.log"
mkdir -p "$SRC/logs"
cd "$SRC"

{
  docker compose --progress plain -f infra/docker-compose.yml up -d --force-recreate --no-deps grafana
  for _ in $(seq 40); do
    if curl -fsS -m 5 http://192.168.33.10:3000/api/health >/dev/null 2>&1; then break; fi
    sleep 3
  done
  sleep 10
  if docker exec outils-grafana-1 test -s /var/lib/grafana/dashboards/projet-devops.json; then
    echo "Fichier du dashboard visible par Grafana"
  else
    echo "ARRET : Grafana ne voit pas le fichier du dashboard"
  fi
  docker logs outils-grafana-1 2>&1 | grep -iE 'provision|dashboard|error' | tail -25 > "$SRC/logs/grafana-detail.log"
  if grep -qE 'logger=provisioning\.(dashboard|datasources).*level=error' "$SRC/logs/grafana-detail.log"; then
    echo "ARRET : Grafana signale une erreur"
  else
    echo "Dashboard : http://192.168.33.10:3000/d/projet-devops"
  fi
} 2>&1 | tee "$LOG"
