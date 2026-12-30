#!/usr/bin/env bash
set -uo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"
LOG="$SRC/logs/demarrage.log"
mkdir -p "$SRC/logs"

{
  echo "Debut : $(date)"
  bash "$SRC/scripts/start.sh"

  if kubectl get namespace devops >/dev/null 2>&1; then
    echo
    echo "== Attente des pods (5 minutes maximum par composant) =="
    for APP in mysql spring frontend; do
      kubectl rollout status "deployment/$APP" -n devops --timeout=300s
    done
    echo "Attente de Prometheus et Jenkins (40 secondes)"
    sleep 40
  fi

  echo
  echo "== Verification =="
  if bash "$SRC/scripts/check.sh"; then
    echo "TOUT EST PRET"
  else
    echo
    echo "== Diagnostic =="
    kubectl get nodes
    kubectl get pods,svc,pvc -n devops -o wide
    kubectl get events -n devops --sort-by=.lastTimestamp | tail -25
    for APP in mysql spring frontend; do
      echo "--- $APP ---"
      kubectl logs "deployment/$APP" -n devops --all-containers --tail=30
    done
    docker ps --format '{{.Names}} {{.Status}} {{.Ports}}'
    free -h
    df -h /
    echo "ARRET : verification en echec"
  fi
} 2>&1 | tee "$LOG"
