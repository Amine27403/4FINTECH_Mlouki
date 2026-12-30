#!/usr/bin/env bash
set -euo pipefail

URL="$(sed -n 's/^ceTaskUrl=//p' "$1")"

while true; do
  REPONSE="$(curl -fsS -m 10 -u "$SONAR_AUTH_TOKEN:" "$URL" || true)"
  case "$REPONSE" in
    *'"status":"SUCCESS"'*) echo "Analyse SonarQube terminee"; exit 0 ;;
    *'"status":"FAILED"'*|*'"status":"CANCELED"'*) echo "Analyse SonarQube en echec"; exit 1 ;;
  esac
  sleep 3
done
