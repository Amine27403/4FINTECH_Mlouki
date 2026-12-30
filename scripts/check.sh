#!/usr/bin/env bash

ok() { echo "[OK]     $1"; }
ko() { echo "[ECHEC]  $1"; ERREURS=$((ERREURS + 1)); }
ERREURS=0

page() {
  if curl -fsS -m 10 -o /dev/null "$2" 2>/dev/null; then ok "$1"; else ko "$1 ($2)"; fi
}

VM=http://192.168.33.10
page "Jenkins" "$VM:8080/login"
page "SonarQube" "$VM:9000"
page "Prometheus" "$VM:9090/-/ready"
page "Alertmanager" "$VM:9093/-/ready"
page "Grafana" "$VM:3000/login"
page "Mailpit" "$VM:8025"

for APP in mysql spring frontend; do
  if kubectl rollout status "deployment/$APP" -n devops --timeout=5s >/dev/null 2>&1; then
    ok "Pod(s) $APP Ready"
  else
    ko "Pod(s) $APP pas Ready"
  fi
done

page "Front" "$VM:30080"
page "Back + MySQL : GET /entreprises" "$VM:30081/entreprises"
page "Front -> Back -> MySQL : GET /api/entreprises" "$VM:30080/api/entreprises"

for JOB in vm jenkins spring; do
  if curl -fsS -m 10 -G "$VM:9090/api/v1/query" --data-urlencode "query=up{job=\"$JOB\"}" 2>/dev/null | grep -q '"1"\]'; then
    ok "Prometheus : cible $JOB UP"
  else
    ko "Prometheus : cible $JOB DOWN"
  fi
done

echo
echo "Echecs : $ERREURS"
[ "$ERREURS" -eq 0 ]
