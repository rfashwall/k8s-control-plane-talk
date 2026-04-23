#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Demo 2 — Cluster API: Workload Cluster
# =============================================================================
# WHAT THIS DEMO SHOWS:
#   A brand-new Kubernetes cluster — control plane + 2 workers — provisioned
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
#   Bootstrap must have been run first: ./scripts/bootstrap.sh
# =============================================================================

echo ""
echo "============================================================"
echo "  Demo 2 — Cluster API: Workload Cluster"
echo "============================================================"
echo ""

# --- Verify controllers are healthy before the demo ---
echo "==> Verifying CAPI core controllers..."
kubectl get pods -n capi-system --no-headers | awk '{print "    " $1 "\t" $3}'
echo ""

echo "==> Verifying CAPD infrastructure provider..."
kubectl get pods -n capd-system --no-headers | awk '{print "    " $1 "\t" $3}'
echo ""

echo "============================================================"
echo "  ✅ Ready. Run the demo:"
echo "     ./demo.sh"
echo "============================================================"
echo ""
