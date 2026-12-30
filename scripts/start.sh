#!/usr/bin/env bash
set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
  echo "Lance ce script avec l'utilisateur vagrant, sans sudo."
  exit 1
fi

reessayer() {
  local essai
  for essai in 1 2 3 4 5 6; do
    "$@" && return 0
    echo "Essai $essai rate : $*"
    sleep 15
  done
  return 1
}

cd "$(dirname "$0")/.."

echo "== SonarQube, Prometheus, Grafana, Alertmanager, Mailpit =="
export COMPOSE_PARALLEL_LIMIT=2
reessayer docker compose --progress quiet -f infra/docker-compose.yml pull --policy missing
docker compose --progress plain -f infra/docker-compose.yml up -d
bash scripts/grafana.sh

echo "== Minikube =="
reessayer minikube start --driver=docker --cpus=2 --memory=3072 \
  --ports=30080:30080 --ports=30081:30081

echo "== Acces de Jenkins au cluster =="
sudo install -d -m 700 -o jenkins -g jenkins /var/lib/jenkins/.kube
kubectl config view --raw --flatten --minify --context=minikube \
  | sudo tee /var/lib/jenkins/.kube/config >/dev/null
sudo chown jenkins:jenkins /var/lib/jenkins/.kube/config
sudo chmod 600 /var/lib/jenkins/.kube/config
sudo -u jenkins -H kubectl get nodes

cat <<'FIN'

Jenkins       http://192.168.33.10:8080
SonarQube     http://192.168.33.10:9000
Prometheus    http://192.168.33.10:9090
Alertmanager  http://192.168.33.10:9093
Grafana       http://192.168.33.10:3000
Mailpit       http://192.168.33.10:8025
Front K8s     http://192.168.33.10:30080
Back K8s      http://192.168.33.10:30081/entreprises
FIN
