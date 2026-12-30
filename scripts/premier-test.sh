#!/usr/bin/env bash
set -euo pipefail

reessayer() {
  local essai
  for essai in 1 2 3 4 5 6; do
    "$@" && return 0
    echo "Essai $essai rate : $*"
    sleep 15
  done
  return 1
}

SRC="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$HOME/build"
BACK=gestionprojets-backend:local
FRONT=gestionprojets-frontend:local
VM=http://192.168.33.10

echo "== Compilation et tests du back =="
rm -rf "$BUILD"
mkdir -p "$BUILD"
cp -r "$SRC/backend" "$SRC/frontend" "$BUILD/"
cd "$BUILD/backend"
reessayer mvn -B -ntp dependency:go-offline -q || true
mvn -B -ntp clean package

echo "== Images Docker =="
for IMAGE in eclipse-temurin:17-jre-alpine node:24-alpine nginx:alpine mysql:8.0 busybox:1.36; do
  reessayer docker pull -q "$IMAGE"
done
docker build --progress=plain -t "$BACK" "$BUILD/backend"
reessayer docker build --progress=plain -t "$FRONT" "$BUILD/frontend"

echo "== Chargement dans Minikube =="
minikube image load "$BACK" --overwrite=true
minikube image load "$FRONT" --overwrite=true
minikube image load mysql:8.0
minikube image load busybox:1.36

echo "== Deploiement =="
bash "$SRC/scripts/deploy-k8s.sh" "$BACK" "$FRONT"

echo "== Test fonctionnel =="
bash "$SRC/scripts/smoke-test.sh" "$VM:30080" "$VM:30081"
echo "PREMIER TEST REUSSI"
