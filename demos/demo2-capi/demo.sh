#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Demo 2 — Cluster API: Interactive Presenter Script (macOS/Linux)
# =============================================================================
# Walks through the full CAPI demo with pauses for narration.
# Run this from the demo2-capi/ directory.
# =============================================================================

KUBECONFIG_PATH="/tmp/demo-cluster.kubeconfig"
CALICO_URL="https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/calico.yaml"

# Helper: pause and wait for presenter to press Enter
pause() {
  echo ""
  echo "  ▶  $1"
  echo "     [Press Enter to continue]"
  read -r
}

# Helper: run a command and show it first
run() {
  echo ""
  echo "  \$ $*"
  echo ""
  eval "$@"
}

clear
echo "============================================================"
echo "  Demo 2 — Cluster API: Spin Up a Workload Cluster"
echo "============================================================"
echo ""
echo "  STORY: We need a new Kubernetes cluster for team-alpha."
echo "  Normally: file a ticket, wait days, SSH into nodes, run kubeadm..."
echo "  With CAPI: kubectl apply. That's it."
echo ""

# --- STEP 1: Show the management cluster ---
pause "STEP 1 — Show what's running on the management cluster"

run kubectl get nodes
echo ""
echo "  This is our management cluster. It runs CAPI controllers"
echo "  that know how to provision real Kubernetes clusters."

# --- STEP 2: Show the YAML ---
pause "STEP 2 — Show the cluster manifest (what we're about to apply)"

echo ""
echo "  This single file declares a complete cluster:"
echo "  - 1 control-plane node"
echo "  - 2 worker nodes"
echo "  - Kubernetes v1.35.0"
echo "  - Docker containers as nodes (no cloud account needed)"
echo ""
cat workload-cluster.yaml | grep -E "^(kind:|  name:|  replicas:|  version:)" | sed 's/^/    /'

# --- STEP 3: Apply the cluster ---
pause "STEP 3 — Apply the cluster manifest"

run kubectl apply -f workload-cluster.yaml
echo ""
echo "  CAPI has accepted the desired state."
echo "  Controllers are now working to make it real."

# --- STEP 4: Watch it provision ---
pause "STEP 4 — Watch the cluster provision (Ctrl+C when phase = Provisioned)"

echo ""
echo "  Watch the cluster move through phases:"
echo "  Pending → Provisioning → Provisioned → Ready"
echo ""
run kubectl get cluster demo-cluster -w &
WATCH_PID=$!

echo ""
echo "  [In another terminal, you can also run:]"
echo "  kubectl get machines -A -w"
echo ""
echo "  [Press Enter once you see phase = Provisioned]"
read -r
kill $WATCH_PID 2>/dev/null || true

# --- STEP 5: Show the machines ---
pause "STEP 5 — Show the provisioned machines"

run kubectl get machines -A
echo ""
echo "  Each Machine is a Kubernetes node — running as a Docker container."
echo "  CAPI created them, joined them to the cluster, and tracks their health."

# --- STEP 6: Get the kubeconfig ---
pause "STEP 6 — Get the kubeconfig for the new cluster"

run clusterctl get kubeconfig demo-cluster > "$KUBECONFIG_PATH"
echo ""
echo "  Kubeconfig saved to: $KUBECONFIG_PATH"

# --- STEP 7: Connect to the new cluster ---
pause "STEP 7 — Connect to the new cluster"

run kubectl --kubeconfig "$KUBECONFIG_PATH" get nodes
echo ""
echo "  Nodes show NotReady — that's expected. They need a CNI plugin."
echo "  Without CNI, pod networking doesn't work."

# --- STEP 8: Install CNI ---
pause "STEP 8 — Install Calico CNI so nodes become Ready"

run kubectl --kubeconfig "$KUBECONFIG_PATH" apply -f "$CALICO_URL"
echo ""
echo "  Calico is installing. Nodes will become Ready in ~30 seconds."

# --- STEP 9: Watch nodes become Ready ---
pause "STEP 9 — Watch nodes become Ready (Ctrl+C when all are Ready)"

run kubectl --kubeconfig "$KUBECONFIG_PATH" get nodes -w &
WATCH_PID=$!
echo ""
echo "  [Press Enter once all nodes show Ready]"
read -r
kill $WATCH_PID 2>/dev/null || true

# --- STEP 10: Explore the new cluster ---
pause "STEP 10 — Explore the new cluster"

echo ""
echo "  This is a real, fully functional Kubernetes cluster."
echo ""
run kubectl --kubeconfig "$KUBECONFIG_PATH" get nodes -o wide
echo ""
run kubectl --kubeconfig "$KUBECONFIG_PATH" get namespaces
echo ""
run kubectl --kubeconfig "$KUBECONFIG_PATH" get pods -A

# --- STEP 11: Scale workers (optional) ---
pause "STEP 11 — (Optional) Scale workers declaratively"

echo ""
echo "  Want 3 workers instead of 2? Change one number."
echo ""
echo "  \$ kubectl scale machinedeployment demo-cluster-workers --replicas=3"
echo ""
echo "  [Skipping for time — but it works exactly like scaling a Deployment]"

# --- STEP 12: Cleanup ---
pause "STEP 12 — Cleanup: delete the entire cluster with one command"

run kubectl delete cluster demo-cluster
echo ""
echo "  CAPI is now tearing down all nodes, cleaning up Docker containers,"
echo "  and removing all associated resources. Fully reversible."
echo ""
echo "  Watch it disappear:"
run kubectl get clusters -A

echo ""
echo "============================================================"
echo "  ✅ Demo 2 complete."
echo ""
echo "  KEY TAKEAWAY:"
echo "  A full Kubernetes cluster — declared in YAML, managed like"
echo "  any other Kubernetes resource. Same API. Same workflow."
echo "  Same reconciliation loop."
echo "============================================================"
echo ""
