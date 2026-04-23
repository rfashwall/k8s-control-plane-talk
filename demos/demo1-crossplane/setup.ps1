#!/usr/bin/env pwsh
$ErrorActionPreference = "Stop"

Write-Host "==> Installing provider-kubernetes..."
@"
apiVersion: pkg.crossplane.io/v1
kind: Provider
metadata:
  name: provider-kubernetes
spec:
  package: xpkg.upbound.io/crossplane-contrib/provider-kubernetes:v0.14.1
"@ | kubectl apply -f -

Write-Host "==> Waiting for provider-kubernetes to be healthy..."
$timeout = 300; $elapsed = 0
do {
    Start-Sleep -Seconds 10; $elapsed += 10
    $providerJson = kubectl get providers.pkg.crossplane.io provider-kubernetes -o json 2>$null | ConvertFrom-Json
    $health = ($providerJson.status.conditions | Where-Object { $_.type -eq "Healthy" }).status
    Write-Host "    ($elapsed`s) provider-kubernetes health: $health"
} while ($health -ne "True" -and $elapsed -lt $timeout)
if ($health -ne "True") { Write-Error "provider-kubernetes did not become healthy in time." ; exit 1 }

Write-Host "==> Granting provider-kubernetes cluster-admin (needed to create resources in-cluster)..."
$saName = kubectl get providers.pkg.crossplane.io provider-kubernetes -o jsonpath='{.status.currentRevision}'
@"
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: provider-kubernetes-admin
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: cluster-admin
subjects:
  - kind: ServiceAccount
    name: $saName
    namespace: crossplane-system
"@ | kubectl apply -f -

Write-Host "==> Creating in-cluster ProviderConfig..."
@"
apiVersion: kubernetes.crossplane.io/v1alpha1
kind: ProviderConfig
metadata:
  name: in-cluster
spec:
  credentials:
    source: InjectedIdentity
"@ | kubectl apply -f -

Write-Host "==> Installing function-patch-and-transform..."
@"
apiVersion: pkg.crossplane.io/v1
kind: Function
metadata:
  name: function-patch-and-transform
spec:
  package: xpkg.upbound.io/crossplane-contrib/function-patch-and-transform:v0.8.2
"@ | kubectl apply -f -

$timeout = 180; $elapsed = 0
do {
    Start-Sleep -Seconds 10; $elapsed += 10
    $fnJson = kubectl get functions.pkg.crossplane.io function-patch-and-transform -o json 2>$null | ConvertFrom-Json
    $fnHealth = ($fnJson.status.conditions | Where-Object { $_.type -eq "Healthy" }).status
    Write-Host "    ($elapsed`s) function health: $fnHealth"
} while ($fnHealth -ne "True" -and $elapsed -lt $timeout)
if ($fnHealth -ne "True") { Write-Error "function-patch-and-transform did not become healthy in time." ; exit 1 }

Write-Host "==> Applying XRD and Composition (v1 - hardcoded credentials)..."
kubectl apply -f xrd-v1.yaml
kubectl apply -f composition-v1.yaml

Write-Host "==> Creating team-alpha namespace..."
kubectl create namespace team-alpha --dry-run=client -o yaml | kubectl apply -f -

Write-Host "Demo 1 ready."
Write-Host "  Part 1: kubectl apply -f platformdatabase-v1.yaml"
Write-Host "  Part 2: kubectl apply -f xrd-v2.yaml"
Write-Host "          kubectl apply -f composition-v2.yaml"
Write-Host "          kubectl apply -f platformdatabase-v2.yaml"
