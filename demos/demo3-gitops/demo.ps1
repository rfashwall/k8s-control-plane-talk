#!/usr/bin/env pwsh
# Interactive Demo 3 - GitOps reconciliation with Argo CD + Crossplane

function Pause-ForPresenter($msg) {
    Write-Host ""
    Write-Host "  >  $msg" -ForegroundColor Cyan
    Write-Host "     Press ENTER to continue..." -ForegroundColor DarkGray
    Read-Host | Out-Null
}

function Show-Step($msg) {
    Write-Host ""
    Write-Host "--------------------------------------------------" -ForegroundColor DarkCyan
    Write-Host "  $msg" -ForegroundColor White
    Write-Host "--------------------------------------------------" -ForegroundColor DarkCyan
}

function Get-DatabaseClaims {
    kubectl get databaseclaim -A 2>$null
    if ($LASTEXITCODE -ne 0) { kubectl get platformdatabase -A 2>$null }
}

Clear-Host
Write-Host @"

  GITOPS DEMO
  Git commit -> Argo CD -> Crossplane

"@ -ForegroundColor Cyan

# Step 1: Show current state
Show-Step "STEP 1 - Current infrastructure state in Git"
Pause-ForPresenter "Let's see what's currently declared in Git (our source of truth)"
Write-Host ""
Get-Content .\infra\platformdatabase.yaml | Write-Host -ForegroundColor Yellow

# Step 2: Show Argo CD is synced
Show-Step "STEP 2 - Argo CD is watching the Git repo"
Pause-ForPresenter "Check that Argo CD has synced this to the cluster"
Write-Host ""
kubectl get application infrastructure -n argocd -o wide
Write-Host ""
Get-DatabaseClaims

# Step 3: Make a change
Show-Step "STEP 3 - Make a change via Git (scale up the database)"
Pause-ForPresenter "Changing size: small to size: medium in infra/platformdatabase.yaml"

$file = ".\infra\platformdatabase.yaml"
(Get-Content $file) -replace 'size: small', 'size: medium' | Set-Content $file

Write-Host ""
Write-Host "  Changed:" -ForegroundColor Green
Get-Content $file | Select-String "size" | Write-Host -ForegroundColor Yellow

# Step 4: Commit and push
Show-Step "STEP 4 - Commit and push to Gitea"
Pause-ForPresenter "This is the ONLY action needed - no kubectl, no manual apply"
Write-Host ""
Set-Location infra
git add .
git commit -m "scale up database to medium"
git push
Set-Location ..
Write-Host ""
Write-Host "  Pushed to Gitea" -ForegroundColor Green

# Step 5: Watch Argo CD sync
Show-Step "STEP 5 - Watch Argo CD detect drift and sync"
Pause-ForPresenter "Triggering a manual sync to show it live (auto-sync also enabled)"
Write-Host ""

# Fetch the initial admin password from the cluster secret
$encodedPass = kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}'
$ArgoCdPassword = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($encodedPass))
Write-Host "  Argo CD admin password: $ArgoCdPassword" -ForegroundColor Green

# Ensure port-forward is running so the UI is reachable
$pfRunning = Get-NetTCPConnection -LocalPort 8080 -ErrorAction SilentlyContinue
if (-not $pfRunning) {
    Write-Host "  Starting port-forward for Argo CD UI on https://localhost:8080 ..."
    Start-Process pwsh -ArgumentList "-NoExit", "-Command", "kubectl port-forward svc/argocd-server -n argocd 8080:443"
    Start-Sleep -Seconds 3
} else {
    Write-Host "  Port-forward already active on :8080" -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "  Open https://localhost:8080 in your browser" -ForegroundColor Cyan
Write-Host "  Login: admin / $ArgoCdPassword" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Watching application status (Ctrl+C to move on)..." -ForegroundColor Cyan
kubectl get application infrastructure -n argocd

# Step 6: Show Crossplane reconciled
Show-Step "STEP 6 - Crossplane reconciles the actual infrastructure"
Pause-ForPresenter "Argo CD applied the change - now Crossplane acts on it"
Write-Host ""
Get-DatabaseClaims
Write-Host ""
kubectl describe databaseclaim gitops-db -n team-alpha 2>$null
if ($LASTEXITCODE -ne 0) { kubectl describe platformdatabase gitops-db 2>$null }

# Step 7: Self-heal demo
Show-Step "STEP 7 - BONUS: Self-healing (drift detection)"
Pause-ForPresenter "What if someone manually changes the cluster? Argo CD will revert it"
Write-Host ""
Write-Host "  Patching resource to size: large (simulating drift)..." -ForegroundColor Yellow
kubectl patch databaseclaim gitops-db -n team-alpha --type=merge -p '{"spec":{"parameters":{"size":"large"}}}' 2>$null
if ($LASTEXITCODE -ne 0) {
    kubectl patch platformdatabase gitops-db --type=merge -p '{"spec":{"parameters":{"size":"large"}}}' 2>$null
}
Write-Host ""
Write-Host "  Current state (drifted to large):" -ForegroundColor Red
kubectl get databaseclaim gitops-db -n team-alpha -o jsonpath='{.spec.parameters.size}' 2>$null
Write-Host ""
Pause-ForPresenter "Wait ~30s - Argo CD selfHeal will revert it back to medium"
Write-Host ""
Write-Host "  State after Argo CD self-heal:" -ForegroundColor Green
kubectl get databaseclaim gitops-db -n team-alpha -o jsonpath='{.spec.parameters.size}' 2>$null

# Reset
Show-Step "DEMO COMPLETE"
Pause-ForPresenter "Reset database size back to small for next run?"
Set-Location infra
(Get-Content platformdatabase.yaml) -replace 'size: medium', 'size: small' | Set-Content platformdatabase.yaml
git add .
git commit -m "reset: database back to small"
git push
Set-Location ..
Write-Host ""
Write-Host "  Reset complete" -ForegroundColor Green
