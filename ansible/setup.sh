#!/bin/bash
# Idempotent : peut être relancé sans effet de bord.
set -euo pipefail
cd /opt/ecomflow
apply() { kubectl create "$@" --dry-run=client -o yaml | kubectl apply -f -; }
helm repo add jetstack https://charts.jetstack.io
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo add grafana-community https://grafana-community.github.io/helm-charts
helm repo update
helm upgrade --install cert-manager jetstack/cert-manager -n cert-manager --create-namespace --set crds.enabled=true --wait
kubectl apply -f k8s/issuer.yaml
apply namespace monitoring
apply -n monitoring secret generic slack --from-literal=url="${SLACK_WEBHOOK_URL:?}"
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack -n monitoring -f monitoring/values.yaml --wait --timeout 10m
helm upgrade --install loki grafana-community/loki -n monitoring -f monitoring/loki.yaml --wait --timeout 10m
helm upgrade --install alloy grafana/alloy -n monitoring -f monitoring/alloy.yaml --wait
kubectl apply -f monitoring/alerts.yaml -f monitoring/dashboard.yaml
for env in dev recette prod; do
  apply namespace "$env"
  kubectl -n "$env" apply -f k8s/policies.yaml
  if ! kubectl -n "$env" get secret app-secrets >/dev/null 2>&1; then
    pw=$(openssl rand -hex 16)
    kubectl -n "$env" create secret generic app-secrets \
      --from-literal=DB_USERNAME=ecommerce --from-literal=DB_PASSWORD="$pw" \
      --from-literal=POSTGRES_USER=ecommerce --from-literal=POSTGRES_PASSWORD="$pw" \
      --from-literal=JWT_SECRET="$(openssl rand -hex 32)"
  fi
done
