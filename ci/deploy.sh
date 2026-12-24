#!/bin/sh
# Usage: deploy.sh <backend|frontend> <image> <dev|recette|prod>
set -eu
APP=$1 IMAGE=$2 ENV=$3
IP=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}' | sed -E 's#https://([^:]+).*#\1#')
MIN=1; [ "$ENV" = prod ] && MIN=2
[ "$APP" = backend ] && kubectl -n "$ENV" apply -f k8s/data.yaml
sed -e "s#__IMAGE__#$IMAGE#g" -e "s#__ENV__#$ENV#g" -e "s#__IP__#$IP#g" -e "s#__MIN__#$MIN#g" "k8s/$APP.yaml" | kubectl -n "$ENV" apply -f -
if ! kubectl -n "$ENV" rollout status "deploy/$APP" --timeout=240s; then
  kubectl -n "$ENV" rollout undo "deploy/$APP"
  exit 1
fi
