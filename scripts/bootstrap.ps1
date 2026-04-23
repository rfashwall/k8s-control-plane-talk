#!/usr/bin/env pwsh
$ErrorActionPreference = "Stop"

Write-Host "==> Creating management cluster..."
kind create cluster --name management --config ../kind-config.yaml

# Docker Desktop on Windows can have clock skew causing x509 cert errors.
# Restarting the control-plane container forces a fresh cert to be issued.
Write-Host "==> Fixing potential x509 cert skew (restarting control-plane)..."
docker restart management-control-plane 2>&1 | Out-Null
Write-Host "    Waiting for API server to come back..."
Start-Sleep -Seconds 15
kubectl wait --for=condition=ready node --all --timeout=60s --context kind-management

Write-Host "==> Installing Crossplane..."
helm repo add crossplane-stable https://charts.crossplane.io/stable
helm repo update
helm install crossplane crossplane-stable/crossplane `
  --namespace crossplane-system `
  --create-namespace `
  --wait

Write-Host "==> Installing Cluster API..."
$clusterctlFound = Get-Command clusterctl -ErrorAction SilentlyContinue
if (-not $clusterctlFound) {
    Write-Host "    clusterctl not found - installing..."
    $clusterctlVersion = "v1.7.2"
    $clusterctlUrl = "https://github.com/kubernetes-sigs/cluster-api/releases/download/$clusterctlVersion/clusterctl-windows-amd64.exe"
    $toolsDir = "C:\tools"
    if (-not (Test-Path $toolsDir)) { New-Item -ItemType Directory -Path $toolsDir | Out-Null }
    $clusterctlPath = "$toolsDir\clusterctl.exe"
    Invoke-WebRequest -Uri $clusterctlUrl -OutFile $clusterctlPath
    $env:PATH = "$toolsDir;$env:PATH"
    [Environment]::SetEnvironmentVariable("PATH", "$toolsDir;" + [Environment]::GetEnvironmentVariable("PATH", "User"), "User")
    Write-Host "    clusterctl installed to $clusterctlPath"
}
$env:CLUSTER_TOPOLOGY = "true"
clusterctl init --infrastructure docker

Write-Host "==> Installing Argo CD..."
kubectl create namespace argocd
# Apply CRDs first separately to avoid annotation size limit with 'apply'
kubectl create -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/crds/applicationset-crd.yaml 2>&1 | Out-Null
kubectl create -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/crds/application-crd.yaml 2>&1 | Out-Null
kubectl create -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/crds/appproject-crd.yaml 2>&1 | Out-Null
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl wait --for=condition=available --timeout=120s deployment/argocd-server -n argocd

Write-Host "==> Port-forwarding Argo CD..."
Start-Process -NoNewWindow kubectl -ArgumentList "port-forward svc/argocd-server -n argocd 8080:443"

Write-Host "==> Installing Prometheus + Grafana..."
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm install monitoring prometheus-community/kube-prometheus-stack `
  --namespace monitoring `
  --create-namespace `
  --set grafana.adminPassword=admin `
  --wait

Write-Host "==> Port-forwarding Grafana..."
Start-Process -NoNewWindow kubectl -ArgumentList "port-forward svc/monitoring-grafana -n monitoring 3000:80"

Write-Host ""
Write-Host "Management cluster ready!"
Write-Host ""
Write-Host "   Argo CD:  https://localhost:8080"
Write-Host "   Grafana:  http://localhost:3000  (admin/admin)"
Write-Host ""
$encodedPass = kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}'
$ARGOCD_PASS = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($encodedPass))
Write-Host "   Argo CD password: $ARGOCD_PASS"
