#!/usr/bin/env bash
set -euo pipefail

FRONT="${1:?URL du front manquante}"
BACK="${2:?URL du back manquante}"

verifier() {
  echo "Test : $1"
  curl -fsS --retry 10 --retry-delay 3 --retry-all-errors "$1" -o /tmp/smoke-reponse.txt
  grep -q "$2" /tmp/smoke-reponse.txt
  head -c 300 /tmp/smoke-reponse.txt
  echo
}

trap 'rm -f /tmp/smoke-reponse.txt' EXIT

verifier "$FRONT/" "app-root"
verifier "$BACK/entreprises" "^\["
verifier "$FRONT/api/entreprises" "^\["
echo "Chaine Front -> Back -> MySQL OK"
