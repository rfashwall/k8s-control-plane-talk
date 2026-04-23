# Demo Setup Guide

All demos run against a local kind cluster acting as the management cluster.
Estimated setup time: ~30 minutes. Run this the night before the talk.

## Prerequisites

**macOS/Linux**
```bash
brew install kind kubectl helm clusterctl
brew install --cask docker  # Docker Desktop must be running

# Verify
kind version       # >= 0.20
kubectl version    # >= 1.28
helm version       # >= 3.12
clusterctl version # v1.7.2
```

**Windows** (requires [Chocolatey](https://chocolatey.org/) or install manually)
```powershell
choco install kind kubectl helm
# clusterctl: download from https://github.com/kubernetes-sigs/cluster-api/releases/tag/v1.7.2
# Docker Desktop: https://www.docker.com/products/docker-desktop/

# Verify
kind version       # >= 0.20
kubectl version    # >= 1.28
helm version       # >= 3.12
clusterctl version # v1.7.2
```

> Windows scripts require PowerShell 7+ (`pwsh`). Install from https://aka.ms/powershell

> No argocd CLI required. The setup scripts fetch the admin password directly from the cluster secret.

---

## Quick Start (All Demos)

**macOS/Linux**
```bash
# 1. Bootstrap the management cluster
./scripts/bootstrap.sh

# 2. Verify everything is healthy
./scripts/verify.sh

# 3. Open browser tabs
#    - Argo CD:  https://localhost:8080  (password printed by demo3 setup)
#    - Grafana:  http://localhost:3000   (admin / admin)
```

**Windows**
```powershell
# 1. Bootstrap the management cluster
./scripts/bootstrap.ps1

# 2. Verify everything is healthy
./scripts/verify.ps1

# 3. Open browser tabs
#    - Argo CD:  https://localhost:8080  (password printed by demo3 setup)
#    - Grafana:  http://localhost:3000   (admin / admin)
```

---

## Demo 1 — Crossplane: Provision a Cloud Database with kubectl

### What it shows
A developer applies a single YAML file and gets a PostgreSQL database provisioned — connection secret and all. Part 2 upgrades the composition live to show how platform APIs evolve without breaking consumers.

### Setup

```bash
# macOS/Linux
cd demos/demo1-crossplane && ./setup.sh
```
```powershell
# Windows
Set-Location demos/demo1-crossplane; ./setup.ps1
```

### Live Demo Steps

#### Part 1 — Basic claim (default credentials)

**macOS/Linux**
```bash
kubectl apply -f xrd-v1.yaml
kubectl apply -f composition-v1.yaml

# Watch managed objects reconcile (Terminal 1)
watch kubectl get managed

# Apply the claim (Terminal 2)
kubectl apply -f platformdatabase-v1.yaml
kubectl get platformdatabase my-app-db -w

# Show the running Postgres pod and connection secret
kubectl get pods -n team-alpha
kubectl get secret my-app-db-db-conn -n team-alpha -o jsonpath='{.data.password}' | base64 -d

# Connect
kubectl port-forward svc/my-app-db-postgres -n team-alpha 5432:5432 &
PGPASSWORD=demo-password psql -h localhost -U platformadmin -d appdb
```

**Windows**
```powershell
kubectl apply -f xrd-v1.yaml
kubectl apply -f composition-v1.yaml
kubectl apply -f platformdatabase-v1.yaml
kubectl get platformdatabase my-app-db -w
kubectl get pods -n team-alpha
kubectl get secret my-app-db-db-conn -n team-alpha -o jsonpath='{.data.password}' |
  ForEach-Object { [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($_)) }

Start-Process -NoNewWindow kubectl -ArgumentList "port-forward svc/my-app-db-postgres -n team-alpha 5432:5432"
$env:PGPASSWORD = "demo-password"
psql -h localhost -U platformadmin -d appdb
```

#### Part 2 — Updated claim (custom credentials)

```bash
kubectl delete -f platformdatabase-v1.yaml
```

**macOS/Linux**
```bash
kubectl apply -f xrd-v2.yaml
kubectl apply -f composition-v2.yaml
kubectl apply -f platformdatabase-v2.yaml
kubectl get platformdatabase my-app-db -w

kubectl get secret my-app-db-db-conn -n team-alpha -o jsonpath='{.data.username}' | base64 -d
kubectl get secret my-app-db-db-conn -n team-alpha -o jsonpath='{.data.password}' | base64 -d

kubectl port-forward svc/my-app-db-postgres -n team-alpha 5432:5432 &
PGPASSWORD=mysecretpass psql -h localhost -U myuser -d appdb
```

**Windows**
```powershell
kubectl apply -f xrd-v2.yaml
kubectl apply -f composition-v2.yaml
kubectl apply -f platformdatabase-v2.yaml
kubectl get platformdatabase my-app-db -w

kubectl get secret my-app-db-db-conn -n team-alpha -o jsonpath='{.data.username}' |
  ForEach-Object { [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($_)) }
kubectl get secret my-app-db-db-conn -n team-alpha -o jsonpath='{.data.password}' |
  ForEach-Object { [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($_)) }

Start-Process -NoNewWindow kubectl -ArgumentList "port-forward svc/my-app-db-postgres -n team-alpha 5432:5432"
$env:PGPASSWORD = "mysecretpass"
psql -h localhost -U myuser -d appdb
```

### Files
- `xrd-v1.yaml` / `xrd-v2.yaml` — XRD without / with credential parameters
- `composition-v1.yaml` / `composition-v2.yaml` — hardcoded vs. claim-patched credentials
- `platformdatabase-v1.yaml` / `platformdatabase-v2.yaml` — basic vs. custom-credential claim

---

## Demo 2 — Cluster API: Spin Up a Workload Cluster

### What it shows
A brand-new Kubernetes cluster (control plane + 2 workers) provisioned by applying a single YAML file to the management cluster. The demo connects to it, installs CNI, watches nodes go Ready, then deletes the whole thing with one command.

### Setup

Verify CAPI controllers are healthy before presenting:

```bash
# macOS/Linux
cd demos/demo2-capi && ./setup.sh
```
```powershell
# Windows
Set-Location demos/demo2-capi; ./setup.ps1
```

### Live Demo (Interactive Script)

```bash
# macOS/Linux
./demo.sh
```
```powershell
# Windows
.\demo.ps1
```

The script walks through each step with presenter pauses:

1. Show management cluster nodes
2. Walk through `workload-cluster.yaml` — what each resource does
3. `kubectl apply -f workload-cluster.yaml` — watch phases: Pending -> Provisioning -> Provisioned
4. `kubectl get machines -A` — each machine is a Docker container acting as a node
5. `clusterctl get kubeconfig demo-cluster` — get access to the new cluster
6. Install Calico CNI — nodes go from NotReady -> Ready
7. Explore: nodes, namespaces, pods
8. (Optional) Scale workers: `kubectl scale machinedeployment demo-cluster-workers --replicas=3`
9. (Optional) Open in k9s
10. `kubectl delete cluster demo-cluster` — fully reversible

### Manual Steps

```bash
# Watch everything (Terminal 1)
watch kubectl get clusters,machines,machinedeployments -A

# Apply and watch phases (Terminal 2)
kubectl apply -f workload-cluster.yaml
kubectl get cluster demo-cluster -w

# Get kubeconfig and connect
clusterctl get kubeconfig demo-cluster > /tmp/demo-cluster.kubeconfig
kubectl --kubeconfig /tmp/demo-cluster.kubeconfig get nodes

# Install CNI
kubectl --kubeconfig /tmp/demo-cluster.kubeconfig \
  apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/calico.yaml

kubectl --kubeconfig /tmp/demo-cluster.kubeconfig get nodes -w

# Cleanup
kubectl delete cluster demo-cluster
```

> **Windows note:** Docker Desktop can't route the cluster's internal IP from the host. The `demo.ps1`
> script patches the kubeconfig automatically. If running manually:
> ```powershell
> $port = docker ps --filter "name=demo-cluster-control-plane" --format "{{.Ports}}" |
>   Select-String -Pattern '127\.0\.0\.1:(\d+)->6443' |
>   ForEach-Object { $_.Matches.Groups[1].Value }
> (Get-Content $env:TEMP\demo-cluster.kubeconfig) `
>   -replace 'server: https://.*:6443', "server: https://127.0.0.1:$port" |
>   Set-Content $env:TEMP\demo-cluster.kubeconfig
> (Get-Content $env:TEMP\demo-cluster.kubeconfig) `
>   -replace 'certificate-authority-data:.*', 'insecure-skip-tls-verify: true' |
>   Set-Content $env:TEMP\demo-cluster.kubeconfig
> ```

### Files
- `workload-cluster.yaml` — full cluster definition (Cluster, ControlPlane, MachineDeployment)
- `demo.sh` / `demo.ps1` — interactive presenter scripts

---

## Demo 3 — GitOps: Argo CD + Crossplane PR Workflow

### What it shows
A Git commit triggers Argo CD to sync, which triggers Crossplane to reconcile the actual infrastructure. Includes a self-healing bonus: manually drift the cluster state and watch Argo CD revert it.

### Setup

```bash
# macOS/Linux
cd demos/demo3-gitops && ./setup.sh
```
```powershell
# Windows
Set-Location demos/demo3-gitops; ./setup.ps1
```

Setup installs a local Gitea instance, pushes the initial infra state, applies the Argo CD Application, and prints the admin password + starts the port-forward automatically.

```
Argo CD UI:  https://localhost:8080
Login:       admin / <printed by setup>
Gitea UI:    http://localhost:30080  (platform / platform123)
```

### Live Demo (Interactive Script)

```powershell
# Windows
.\demo.ps1
```

The script covers:
- Show current Git state and Argo CD sync status
- Edit `platformdatabase.yaml` (small -> medium) and push to Gitea
- Watch Argo CD detect the change and sync (~30s with auto-sync)
- Watch Crossplane reconcile the managed resource
- Bonus: drift the cluster manually, watch Argo CD self-heal it
- Reset back to initial state

### Manual Steps

```bash
# Show the infrastructure app is synced
kubectl get application infrastructure -n argocd

# Edit infra/platformdatabase.yaml — change size: small to size: medium
cd demos/demo3-gitops/infra
git add . && git commit -m "scale up database to medium"
git push

# Watch Argo CD sync and Crossplane reconcile
kubectl get application infrastructure -n argocd -w
kubectl get managed -w
```

### Files
- `infra/` — standalone Git repo watched by Argo CD
- `argocd-app.yaml` — Argo CD Application pointing to local Gitea
- `demo.ps1` — interactive presenter script (Windows)

---

## Demo 4 — Observability: Infrastructure Status in Grafana

### What it shows
Crossplane managed resource health surfaces in Grafana alongside application metrics via kube-state-metrics custom resource state metrics.

### Setup

```bash
# macOS/Linux
cd demos/demo4-observability && ./setup.sh
```
```powershell
# Windows
Set-Location demos/demo4-observability; ./setup.ps1
```

Setup applies the custom resource state ConfigMap, upgrades kube-prometheus-stack with `ksm-values.yaml` to mount it, and imports the Grafana dashboard automatically.

```
Grafana:   http://localhost:3000  (admin / admin)
Dashboard: Dashboards -> Platform Infrastructure Overview
```

### Live Demo Steps

```bash
# Open Grafana — show all managed resources green

# Simulate a degraded resource
kubectl apply -f broken-resource.yaml

# Watch the dashboard update (15s scrape interval)

# Fix it
kubectl delete -f broken-resource.yaml

# Show the same data from kubectl
kubectl get managed -o wide
```

### Files
- `grafana-dashboard.json` — pre-built Platform Infrastructure Overview dashboard
- `broken-resource.yaml` — simulates a degraded managed resource
- `crossplane-crs-configmap.yaml` — kube-state-metrics custom resource state config
- `ksm-values.yaml` — helm values that mount the ConfigMap into kube-state-metrics

---

## Troubleshooting

### kind cluster won't start
```bash
docker system prune -f
kind delete cluster --name management
./scripts/bootstrap.sh   # or bootstrap.ps1
```

### Crossplane provider stuck in "Installing"
```bash
kubectl get providerrevision
kubectl describe providerrevision <name>
# Usually a network issue — check Docker DNS
```

### Argo CD not syncing
```bash
# Force sync via the UI: click "Sync" -> "Force"
# Or via kubectl:
kubectl patch application infrastructure -n argocd \
  --type merge -p '{"operation":{"sync":{"force":true}}}'
```

### CAPI cluster stuck in "Provisioning"
```bash
kubectl describe cluster demo-cluster
kubectl get machines -A
kubectl logs -n capi-system deploy/capi-controller-manager
```

### kube-state-metrics CrashLoopBackOff after demo4 setup
```bash
# Verify the ConfigMap is mounted
kubectl describe pod -n monitoring -l app.kubernetes.io/name=kube-state-metrics | grep -A5 Mounts
# If missing, re-run setup — the helm upgrade with ksm-values.yaml must complete successfully
```

### infra/.git can't be deleted on Windows
The setup script strips read-only attributes before removing `.git`. If you hit this manually:
```powershell
Get-ChildItem -Path demos/demo3-gitops/infra/.git -Recurse |
  ForEach-Object { $_.Attributes = 'Normal' }
Remove-Item -Recurse -Force demos/demo3-gitops/infra/.git
```

---

## Reset Between Demos

```bash
# macOS/Linux
./scripts/reset.sh
```
```powershell
# Windows
./scripts/reset.ps1
```

Removes all demo resources but keeps the management cluster and installed controllers running.
