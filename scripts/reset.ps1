#!/usr/bin/env pwsh
$ErrorActionPreference = "Stop"

Write-Host "==> Deleting kind cluster 'management'..."
kind delete cluster --name management

Write-Host "Cluster deleted. Run bootstrap.ps1 to recreate."
