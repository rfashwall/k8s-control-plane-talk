#!/usr/bin/env pwsh
$ErrorActionPreference = "Stop"

# ===========================================================================
# Demo 2 - Cluster API: Interactive Presenter Script (Windows)
# ===========================================================================
# Walks through the full CAPI demo with pauses for narration.
# Run this from the demo2-capi/ directory.
# ===========================================================================

$KubeconfigPath = "$env:TEMP\demo-cluster.kubeconfig"
$CalicoUrl = "https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/calico.yaml"

# Resolve the shell executable (pwsh may not be on PATH in all terminals)
$Shell = if (Get-Command pwsh -ErrorAction SilentlyContinue) { "pwsh" }
         elseif (Test-Path "$env:ProgramFiles\PowerShell\7\pwsh.exe") { "$env:ProgramFiles\PowerShell\7\pwsh.exe" }
         else { "powershell" }

function Pause-Demo($message) {
    Write-Host "-------------------------------------------------------------"
    Write-Host "  >> $message" -ForegroundColor Cyan
    Write-Host "--------[Press Enter to continue]----------------------------" -ForegroundColor DarkGray
    Read-Host | Out-Null
}

function Run-Step($description, [scriptblock]$cmd) {
    Write-Host ""
    Write-Host "  `$ $description" -ForegroundColor Yellow
    Write-Host ""
    & $cmd
}

Clear-Host
Write-Host "==========================================================="
Write-Host "  Demo 2 - Cluster API: Spin Up a Workload Cluster"
Write-Host "==========================================================="
Write-Host ""
Write-Host "  STORY: We need a new Kubernetes cluster for team-alpha."
Write-Host "  Normally: file a ticket, wait days, SSH into nodes, run kubeadm..."
Write-Host "  With CAPI: kubectl apply. That's it."
Write-Host ""

# ---------------------------------------------------------------------------
Pause-Demo "STEP 1 - Show what's running on the management cluster"

Run-Step "kubectl get nodes" { kubectl get nodes }
Write-Host ""
Write-Host "  This is our management cluster. It runs CAPI controllers"
Write-Host "  that know how to provision real Kubernetes clusters."

# ---------------------------------------------------------------------------
Pause-Demo "STEP 2 - Show the cluster manifest (what we're about to apply)"

Write-Host ""
Write-Host "  This single file declares a complete cluster:"
Write-Host "  - 1 control-plane node"
Write-Host "  - 2 worker nodes"
Write-Host "  - Kubernetes v1.35.0"
Write-Host "  - Docker containers as nodes (no cloud account needed)"
Write-Host ""
Get-Content workload-cluster.yaml |
    Select-String -Pattern "^(kind:|  name:|  replicas:|  version:)" |
    ForEach-Object { Write-Host "    $_" }

# ---------------------------------------------------------------------------
Pause-Demo "STEP 3 - Apply the cluster manifest"

Run-Step "kubectl apply -f workload-cluster.yaml" { kubectl apply -f workload-cluster.yaml }
Write-Host ""
Write-Host "  CAPI has accepted the desired state."
Write-Host "  Controllers are now working to make it real."

# ---------------------------------------------------------------------------
Pause-Demo "STEP 4 - Watch the cluster provision"

Write-Host ""
Write-Host "  Watch the cluster move through phases:"
Write-Host "  Pending -> Provisioning -> Provisioned -> Ready"
Write-Host ""
Write-Host "  Opening watch in a new window. Come back when phase = Provisioned."
Start-Process $Shell -ArgumentList "-NoExit", "-Command", "kubectl get cluster demo-cluster -w"
Write-Host ""
Pause-Demo "Continue once you see phase = Provisioned"

# ---------------------------------------------------------------------------
Pause-Demo "STEP 5 - Show the provisioned machines"

Run-Step "kubectl get machines -A" { kubectl get machines -A }
Write-Host ""
Write-Host "  Each Machine is a Kubernetes node running as a Docker container."
Write-Host "  CAPI created them, joined them to the cluster, and tracks their health."

# ---------------------------------------------------------------------------
Pause-Demo "STEP 6 - Get the kubeconfig for the new cluster"

Run-Step "clusterctl get kubeconfig demo-cluster" {
    clusterctl get kubeconfig demo-cluster | Set-Content $KubeconfigPath
}
Write-Host ""
Write-Host "  Kubeconfig saved to: $KubeconfigPath"

# Patch kubeconfig for Docker Desktop on Windows.
# Docker Desktop cannot route the cluster's internal IP from the Windows host,
# so we find the mapped port and rewrite the server address.
Write-Host ""
Write-Host "  Patching server address for Docker Desktop networking..." -ForegroundColor DarkGray

$portsOutput = docker ps --filter "name=demo-cluster-control-plane" --format "{{.Ports}}"
$portMatch = [regex]::Match($portsOutput, '127\.0\.0\.1:(\d+)->6443')
if (-not $portMatch.Success) {
    Write-Host "  WARNING: Could not detect mapped port. Patch manually if kubectl fails." -ForegroundColor Yellow
} else {
    $port = $portMatch.Groups[1].Value
    (Get-Content $KubeconfigPath) `
        -replace 'server: https://.*:6443', "server: https://127.0.0.1:$port" |
        Set-Content $KubeconfigPath
    (Get-Content $KubeconfigPath) `
        -replace 'certificate-authority-data:.*', 'insecure-skip-tls-verify: true' |
        Set-Content $KubeconfigPath
    Write-Host "  Patched server address -> https://127.0.0.1:$port" -ForegroundColor Green
}

# ---------------------------------------------------------------------------
Pause-Demo "STEP 7 - Connect to the new cluster"

Run-Step "kubectl --kubeconfig <path> get nodes" {
    kubectl --kubeconfig $KubeconfigPath get nodes
}
Write-Host ""
Write-Host "  Nodes show NotReady - expected. They need a CNI plugin."
Write-Host "  Without CNI, pod networking does not work."

# ---------------------------------------------------------------------------
Pause-Demo "STEP 8 - Install Calico CNI so nodes become Ready"

Run-Step "kubectl --kubeconfig <path> apply -f calico.yaml" {
    kubectl --kubeconfig $KubeconfigPath apply -f $CalicoUrl
}
Write-Host ""
Write-Host "  Calico is installing. Nodes will become Ready in ~30 seconds."

# ---------------------------------------------------------------------------
Pause-Demo "STEP 9 - Watch nodes become Ready"

Write-Host ""
Write-Host "  Opening watch in a new window. Come back when all nodes are Ready."
Start-Process $Shell -ArgumentList "-NoExit", "-Command", "kubectl --kubeconfig '$KubeconfigPath' get nodes -w"
Write-Host ""
Pause-Demo "Continue once all nodes show Ready"

# ---------------------------------------------------------------------------
Pause-Demo "STEP 10 - Explore the new cluster"

Write-Host ""
Write-Host "  This is a real, fully functional Kubernetes cluster."
Write-Host ""
Run-Step "kubectl --kubeconfig <path> get nodes -o wide" {
    kubectl --kubeconfig $KubeconfigPath get nodes -o wide
}
Write-Host ""
Run-Step "kubectl --kubeconfig <path> get namespaces" {
    kubectl --kubeconfig $KubeconfigPath get namespaces
}
Write-Host ""
Run-Step "kubectl --kubeconfig <path> get pods -A" {
    kubectl --kubeconfig $KubeconfigPath get pods -A
}

# ---------------------------------------------------------------------------
Pause-Demo "STEP 11 - Scale workers declaratively"

Write-Host ""
Write-Host "  Want 3 workers instead of 2? Change one number:"
Write-Host ""
Write-Host "  kubectl scale machinedeployment demo-cluster-workers --replicas=3" -ForegroundColor Yellow
Write-Host ""
Write-Host "  Works exactly like scaling a Deployment. Skipping for time."

# ---------------------------------------------------------------------------
Pause-Demo "STEP 12 - Open the new cluster in k9s"

Write-Host ""
Write-Host "  k9s --kubeconfig $KubeconfigPath" -ForegroundColor Yellow
Write-Host ""
Write-Host "  Run this in a separate terminal to explore the cluster visually."

# ---------------------------------------------------------------------------
Pause-Demo "STEP 13 - Cleanup: delete the entire cluster with one command"

Run-Step "kubectl delete cluster demo-cluster" { kubectl delete cluster demo-cluster }
Write-Host ""
Write-Host "  CAPI is tearing down all nodes, cleaning up Docker containers,"
Write-Host "  and removing all associated resources. Fully reversible."
Write-Host ""
Run-Step "kubectl get clusters -A" { kubectl get clusters -A }

Write-Host ""
Write-Host "==========================================================="
Write-Host "  Demo 2 complete."
Write-Host ""
Write-Host "  KEY TAKEAWAY:"
Write-Host "  A full Kubernetes cluster declared in YAML, managed like"
Write-Host "  any other Kubernetes resource. Same API. Same workflow."
Write-Host "  Same reconciliation loop."
Write-Host "==========================================================="
Write-Host ""
