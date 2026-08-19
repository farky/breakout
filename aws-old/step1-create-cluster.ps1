# =============================================================================
# STEP 1 — Create EKS cluster with eksctl
#
# Prerequisites:
#   - AWS CLI configured (aws configure)
#   - eksctl installed: winget install eksctl (or https://eksctl.io)
#   - kubectl installed: winget install Kubernetes.kubectl
#
# Run time: ~15-20 minutes (eksctl provisions VPC, IAM roles, node group)
# =============================================================================

$env:AWS_PROFILE = "mfa"

$REGION  = "eu-central-1"
$CLUSTER = "breakout-cluster"

Write-Host "==> Checking prerequisites..." -ForegroundColor Cyan
aws sts get-caller-identity | Out-Null
if ($LASTEXITCODE -ne 0) { Write-Error "AWS CLI not configured. Run: aws configure"; exit 1 }
eksctl version | Out-Null
if ($LASTEXITCODE -ne 0) { Write-Error "eksctl not found. Run: winget install eksctl"; exit 1 }

Write-Host "==> Creating EKS cluster '$CLUSTER' in $REGION ..." -ForegroundColor Cyan
Write-Host "    This takes 15-20 minutes. Go grab a coffee." -ForegroundColor Yellow

eksctl create cluster -f "$PSScriptRoot\eksctl-cluster.yaml"

if ($LASTEXITCODE -ne 0) { Write-Error "Cluster creation failed."; exit 1 }

Write-Host "==> Updating kubeconfig..." -ForegroundColor Cyan
aws eks update-kubeconfig --region $REGION --name $CLUSTER

Write-Host "==> Verifying nodes..." -ForegroundColor Cyan
kubectl get nodes

Write-Host ""
Write-Host "✅ Cluster ready! Run step2-push-images.ps1 next." -ForegroundColor Green
