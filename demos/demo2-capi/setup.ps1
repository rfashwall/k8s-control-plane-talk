#!/usr/bin/env pwsh
$ErrorActionPreference = "Stop"

# ===========================================================================
# Demo 2 - Cluster API: Workload Cluster
# ===========================================================================
# WHAT THIS DEMO SHOWS:
#   A brand-new Kubernetes cluster (control plane + 2 workers) provisioned
#   by applying a single YAML file to the management cluster.
#   No cloud console. No kubeadm. Just kubectl.
#
# WHY IT MATTERS:
#   Cluster API treats Kubernetes clusters as Kubernetes resources.
#   The same reconciliation loop that keeps your pods running keeps your
#   clusters running. Scale workers by changing a number. Upgrade by
#   changing a version string. Delete the cluster with kubectl delete.
#
# PREREQUISITES:
#   Bootstrap must have been run first: ./scripts/bootstrap.ps1
# ===========================================================================

Write-Host ""
Write-Host "==========================================================="
Write-Host "  Demo 2 - Cluster API: Workload Cluster"
Write-Host "==========================================================="
Write-Host ""

Write-Host "==> Verifying CAPI core controllers..."
kubectl get pods -n capi-system
Write-Host ""

Write-Host "==> Verifying CAPD infrastructure provider..."
kubectl get pods -n capd-system
Write-Host ""

Write-Host "==========================================================="
Write-Host "  OK - Ready. Run the demo:"
Write-Host "     .\demo.ps1"
Write-Host "==========================================================="
Write-Host ""
