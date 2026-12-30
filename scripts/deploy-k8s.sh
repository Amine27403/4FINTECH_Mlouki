#!/usr/bin/env bash
set -euo pipefail

if [ $# -ne 2 ]; then
  echo "Usage : $0 <image-backend> <image-frontend>"
  exit 1
fi

cd "$(dirname "$0")/../k8s"

kubectl apply -f namespace.yaml
kubectl apply -f mysql-deployment.yaml
kubectl rollout status deployment/mysql -n devops --timeout=600s

sed "s|__BACKEND_IMAGE__|$1|" spring-deployment.yaml | kubectl apply -f -
if ! kubectl rollout status deployment/spring -n devops --timeout=420s; then
  kubectl get pods -n devops
  kubectl rollout undo deployment/spring -n devops || true
  exit 1
fi

sed "s|__FRONTEND_IMAGE__|$2|" frontend-deployment.yaml | kubectl apply -f -
if ! kubectl rollout status deployment/frontend -n devops --timeout=180s; then
  kubectl get pods -n devops
  kubectl rollout undo deployment/frontend -n devops || true
  exit 1
fi

kubectl get pods,svc -n devops
