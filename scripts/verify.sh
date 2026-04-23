#!/usr/bin/env bash
set -euo pipefail

echo "==> Checking management cluster..."
kubectl cluster-info --context kind-management

echo "==> Checking Crossplane..."
kubectl get pods -n crossplane-system
kubectl wait --for=condition=ready pod -l app=crossplane -n crossplane-system --timeout=60s

echo "==> Checking CAPI..."
kubectl get pods -n capi-system
kubectl get pods -n capd-system

echo "==> Checking Argo CD..."
kubectl get pods -n argocd

echo "==> Checking Monitoring..."
kubectl get pods -n monitoring

echo ""
echo "✅ All systems go. Ready for demos."
