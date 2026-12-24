#!/bin/sh
# Usage: rollback.sh <backend|frontend> <dev|recette|prod>
set -eu
kubectl -n "$2" rollout undo "deploy/$1"
kubectl -n "$2" rollout status "deploy/$1" --timeout=240s
