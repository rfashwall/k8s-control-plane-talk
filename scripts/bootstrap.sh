#!/usr/bin/env bash
set -euo pipefail

echo "==> Creating management cluster..."
kind create cluster --name management --config ../kind-config.yaml

echo "==> Installing Crossplane..."
helm repo add crossplane-stable https://charts.crossplane.io/stable
helm repo update
helm install crossplane crossplane-stable/crossplane \
  --namespace crossplane-system \
  --create-namespace \
  --wait

echo "==> Installing Cluster API..."
export CLUSTER_TOPOLOGY=true
clusterctl init --infrastructure docker

echo "==> Installing Argo CD..."
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl wait --for=condition=available --timeout=120s deployment/argocd-server -n argocd

echo "==> Port-forwarding Argo CD..."
kubectl port-forward svc/argocd-server -n argocd 8080:443 &

echo "==> Installing Prometheus + Grafana..."
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm install monitoring prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace \
  --set grafana.adminPassword=admin \
  --wait

echo "==> Port-forwarding Grafana..."
kubectl port-forward svc/monitoring-grafana -n monitoring 3000:80 &

echo ""
echo "✅ Management cluster ready!"
echo ""
echo "   Argo CD:  https://localhost:8080"
echo "   Grafana:  http://localhost:3000  (admin/admin)"
echo ""
ARGOCD_PASS=$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d)
echo "   Argo CD password: $ARGOCD_PASS"
