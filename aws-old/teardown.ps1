# =============================================================================
# TEARDOWN — Delete all AWS resources (stops billing)
#
# ⚠️  This is irreversible. All data in RDS will be lost.
# =============================================================================

$env:AWS_PROFILE = "mfa"

$REGION  = "eu-central-1"
$CLUSTER = "breakout-cluster"
$DB_ID   = "breakout-db"

Write-Host "⚠️  This will DELETE the EKS cluster, RDS instance, and ECR images." -ForegroundColor Red
$confirm = Read-Host "Type 'yes' to confirm"
if ($confirm -ne "yes") { Write-Host "Aborted."; exit 0 }

# Delete K8s resources (removes ALB, target groups, etc.)
Write-Host "==> Deleting Kubernetes resources (removes ALB)..." -ForegroundColor Cyan
kubectl delete -f "$PSScriptRoot\..\k8s-aws\" --ignore-not-found

Start-Sleep -Seconds 30   # give time for ALB to be deleted

# Delete EKS cluster
Write-Host "==> Deleting EKS cluster (10-15 min)..." -ForegroundColor Cyan
eksctl delete cluster --name $CLUSTER --region $REGION

# Delete RDS (skip final snapshot for dev teardown)
Write-Host "==> Deleting RDS instance..." -ForegroundColor Cyan
aws rds delete-db-instance `
    --db-instance-identifier $DB_ID `
    --skip-final-snapshot `
    --region $REGION 2>$null

aws rds wait db-instance-deleted --db-instance-identifier $DB_ID --region $REGION 2>$null

# Delete DB subnet group
aws rds delete-db-subnet-group --db-subnet-group-name breakout-subnet-group --region $REGION 2>$null

# Delete ECR repos
Write-Host "==> Deleting ECR repositories..." -ForegroundColor Cyan
aws ecr delete-repository --repository-name breakout-backend  --force --region $REGION 2>$null
aws ecr delete-repository --repository-name breakout-frontend --force --region $REGION 2>$null

Write-Host ""
Write-Host "✅ All resources deleted. Billing stopped." -ForegroundColor Green
