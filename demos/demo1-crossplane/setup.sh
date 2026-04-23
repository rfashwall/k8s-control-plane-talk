#!/usr/bin/env bash
set -euo pipefail

echo "==> Installing provider-kubernetes..."
kubectl apply -f - <<EOF
apiVersion: pkg.crossplane.io/v1
kind: Provider
metadata:
  name: provider-kubernetes
spec:
  package: xpkg.upbound.io/crossplane-contrib/provider-kubernetes:v0.14.1
EOF

echo "==> Waiting for provider-kubernetes to be healthy..."
kubectl wait providers.pkg.crossplane.io/provider-kubernetes --for=condition=healthy --timeout=300s

echo "==> Granting provider-kubernetes cluster-admin..."
SA_NAME=$(kubectl get providers.pkg.crossplane.io provider-kubernetes -o jsonpath='{.status.currentRevision}')
kubectl apply -f - <<EOF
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
    name: $SA_NAME
    namespace: crossplane-system
EOF

echo "==> Creating in-cluster ProviderConfig..."
kubectl apply -f - <<EOF
apiVersion: kubernetes.crossplane.io/v1alpha1
kind: ProviderConfig
metadata:
  name: in-cluster
spec:
  credentials:
    source: InjectedIdentity
EOF

echo "==> Installing function-patch-and-transform..."
kubectl apply -f - <<EOF
apiVersion: pkg.crossplane.io/v1
kind: Function
metadata:
  name: function-patch-and-transform
spec:
  package: xpkg.upbound.io/crossplane-contrib/function-patch-and-transform:v0.8.2
EOF
kubectl wait functions.pkg.crossplane.io/function-patch-and-transform --for=condition=healthy --timeout=180s

echo "==> Applying XRD and Composition (v1 — hardcoded credentials)..."
kubectl apply -f xrd-v1.yaml
kubectl apply -f composition-v1.yaml

echo "==> Creating team-alpha namespace..."
kubectl create namespace team-alpha --dry-run=client -o yaml | kubectl apply -f -

echo "Demo 1 ready."
echo "  Part 1: kubectl apply -f platformdatabase-v1.yaml"
echo "  Part 2: kubectl apply -f xrd-v2.yaml && kubectl apply -f composition-v2.yaml && kubectl apply -f platformdatabase-v2.yaml"
