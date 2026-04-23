#!/usr/bin/env pwsh
$ErrorActionPreference = "Stop"

Write-Host "==> Checking management cluster..."
kubectl cluster-info --context kind-management

Write-Host "==> Checking Crossplane..."
kubectl get pods -n crossplane-system
kubectl wait --for=condition=ready pod -l app=crossplane -n crossplane-system --timeout=60s

Write-Host "==> Checking CAPI..."
kubectl get pods -n capi-system
kubectl get pods -n capd-system

Write-Host "==> Checking Argo CD..."
kubectl get pods -n argocd

Write-Host "==> Checking Monitoring..."
kubectl get pods -n monitoring

Write-Host ""
Write-Host "✅ All systems go. Ready for demos."
