#!/usr/bin/env pwsh
$ErrorActionPreference = "Stop"

Write-Host "==> Installing Gitea (local Git server)..."
helm repo add gitea-charts https://dl.gitea.com/charts/
helm repo update
helm upgrade --install gitea gitea-charts/gitea `
  --namespace gitea `
  --create-namespace `
  --set service.http.type=NodePort `
  --set service.http.nodePort=30080 `
  --set gitea.admin.username=platform `
  --set gitea.admin.password=platform123 `
  --wait

Write-Host "==> Waiting for Gitea..."
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=gitea -n gitea --timeout=120s

Write-Host "==> Creating infra repo in Gitea..."
Start-Sleep -Seconds 10
$body = '{"name":"infra","private":false,"auto_init":true}'
$base64Auth = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("platform:platform123"))
try {
  Invoke-RestMethod -Uri "http://localhost:30080/api/v1/user/repos" `
    -Method Post `
    -Headers @{ "Content-Type" = "application/json"; "Authorization" = "Basic $base64Auth" } `
    -Body $body | Out-Null
} catch {
  Write-Host "    (repo already exists, skipping)"
}

Write-Host "==> Pushing initial infra content..."
Set-Location infra
# Clean up any leftover git state from previous runs.
# Git object files are read-only on Windows, so we must strip that attribute first.
if (Test-Path .git) {
    Get-ChildItem -Path .git -Recurse | ForEach-Object { $_.Attributes = 'Normal' }
    Remove-Item -Recurse -Force .git
}
git init -b main
git remote add origin http://platform:platform123@localhost:30080/platform/infra.git
git add .
git commit -m "initial infrastructure state"
git push -u origin main:main --force
Set-Location ..

Write-Host "==> Applying Argo CD Application..."
kubectl apply -f argocd-app.yaml

# Fetch and display the Argo CD admin password
$encodedPass = kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}'
$ArgoCdPassword = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($encodedPass))

# Start port-forward for Argo CD if not already running
$pfRunning = Get-NetTCPConnection -LocalPort 8080 -ErrorAction SilentlyContinue
if (-not $pfRunning) {
    Write-Host "==> Starting port-forward for Argo CD UI..."
    Start-Process -NoNewWindow pwsh -ArgumentList "-Command", "kubectl port-forward svc/argocd-server -n argocd 8080:443"
    Start-Sleep -Seconds 3
}

Write-Host ""
Write-Host "Demo 3 ready."
Write-Host "  Argo CD UI:  https://localhost:8080"
Write-Host "  Login:       admin / $ArgoCdPassword"
Write-Host "  Gitea UI:    http://localhost:30080  (platform / platform123)"
Write-Host ""
Write-Host "  Run the interactive demo:"
Write-Host "    .\demo.ps1"
