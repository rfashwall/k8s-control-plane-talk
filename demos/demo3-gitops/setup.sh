#!/usr/bin/env bash
set -euo pipefail

echo "==> Installing Gitea (local Git server)..."
helm repo add gitea-charts https://dl.gitea.com/charts/
helm repo update
helm install gitea gitea-charts/gitea \
  --namespace gitea \
  --create-namespace \
  --set service.http.type=NodePort \
  --set service.http.nodePort=30080 \
  --set gitea.admin.username=platform \
  --set gitea.admin.password=platform123 \
  --wait

echo "==> Waiting for Gitea..."
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=gitea -n gitea --timeout=120s

echo "==> Creating infra repo in Gitea..."
sleep 10
curl -s -X POST http://localhost:30080/api/v1/user/repos \
  -u platform:platform123 \
  -H "Content-Type: application/json" \
  -d '{"name":"infra","private":false,"auto_init":true}'

echo "==> Pushing initial infra content..."
cd infra
git init
git remote add origin http://platform:platform123@localhost:30080/platform/infra.git
git add .
git commit -m "initial infrastructure state"
git push -u origin main
cd ..

echo "==> Applying Argo CD Application..."
kubectl apply -f argocd-app.yaml

# Fetch the Argo CD admin password
ARGOCD_PASSWORD=$(kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d)

# Start port-forward in the background if not already running
if ! lsof -i :8080 &>/dev/null; then
  echo "==> Starting port-forward for Argo CD UI on https://localhost:8080 ..."
  kubectl port-forward svc/argocd-server -n argocd 8080:443 &>/dev/null &
  sleep 2
fi

echo ""
echo "Demo 3 ready."
echo "  Argo CD UI:  https://localhost:8080"
echo "  Login:       admin / ${ARGOCD_PASSWORD}"
echo "  Gitea UI:    http://localhost:30080  (platform / platform123)"
echo ""
echo "  Run the interactive demo:"
echo "    ./demo.sh  (or demo.ps1 on Windows)"
