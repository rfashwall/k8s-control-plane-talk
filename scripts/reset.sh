#!/usr/bin/env bash
set -euo pipefail

echo "==> Deleting kind cluster 'management'..."
kind delete cluster --name management

echo "✅ Cluster deleted. Run bootstrap.sh to recreate."
