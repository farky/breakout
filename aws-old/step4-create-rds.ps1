# =============================================================================
# STEP 4 — Create RDS PostgreSQL in the EKS VPC
#
# Creates:
#   - A security group allowing port 5432 from EKS nodes
#   - A DB subnet group using the VPC's private subnets
#   - A db.t3.micro PostgreSQL 16 instance (~$15/mo)
#
# At the end, prints the RDS endpoint — you paste it into step5.
# =============================================================================

$env:AWS_PROFILE = "mfa"

$REGION   = "eu-central-1"
$CLUSTER  = "breakout-cluster"
$DB_ID    = "breakout-db"
$DB_NAME  = "breakoutdb"
$DB_USER  = "breakout"
$DB_PASS  = "Br3ak0ut!Secure"   # ← change this if you like

Write-Host "==> Fetching VPC and subnet info from EKS cluster..." -ForegroundColor Cyan

$VPC_ID = aws eks describe-cluster `
    --name $CLUSTER --region $REGION `
    --query "cluster.resourcesVpcConfig.vpcId" --output text

Write-Host "    VPC: $VPC_ID"

# Get private subnets (nodes live here; RDS should too)
$SUBNETS = (aws ec2 describe-subnets `
    --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:alpha.eksctl.io/cluster-name,Values=$CLUSTER" `
    --query "Subnets[?MapPublicIpOnLaunch==``false``].SubnetId" `
    --output text --region $REGION) -split "\s+"

Write-Host "    Private subnets: $($SUBNETS -join ', ')"

# Get EKS node security group
$NODE_SG = aws ec2 describe-security-groups `
    --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:alpha.eksctl.io/nodegroup-name,Values=ng-breakout" `
    --query "SecurityGroups[0].GroupId" --output text --region $REGION

Write-Host "    Node SG: $NODE_SG"

# ── Create RDS security group ─────────────────────────────────────────────────
Write-Host "==> Creating RDS security group..." -ForegroundColor Cyan

$RDS_SG = aws ec2 create-security-group `
    --group-name breakout-rds-sg `
    --description "Allow PostgreSQL from EKS nodes" `
    --vpc-id $VPC_ID `
    --region $REGION `
    --query GroupId --output text 2>$null

if (-not $RDS_SG) {
    # Already exists — fetch it
    $RDS_SG = aws ec2 describe-security-groups `
        --filters "Name=group-name,Values=breakout-rds-sg" "Name=vpc-id,Values=$VPC_ID" `
        --query "SecurityGroups[0].GroupId" --output text --region $REGION
}

Write-Host "    RDS SG: $RDS_SG"

# Allow port 5432 from node security group
aws ec2 authorize-security-group-ingress `
    --group-id $RDS_SG `
    --protocol tcp --port 5432 `
    --source-group $NODE_SG `
    --region $REGION 2>$null   # ignore if rule already exists

# ── Create DB subnet group ────────────────────────────────────────────────────
Write-Host "==> Creating DB subnet group..." -ForegroundColor Cyan

aws rds create-db-subnet-group `
    --db-subnet-group-name breakout-subnet-group `
    --db-subnet-group-description "Breakout RDS subnets" `
    --subnet-ids $SUBNETS `
    --region $REGION 2>$null

# ── Create RDS instance ───────────────────────────────────────────────────────
Write-Host "==> Creating RDS instance (this takes ~5 minutes)..." -ForegroundColor Cyan

aws rds create-db-instance `
    --db-instance-identifier $DB_ID `
    --db-instance-class db.t3.micro `
    --engine postgres `
    --engine-version "16.3" `
    --master-username $DB_USER `
    --master-user-password $DB_PASS `
    --db-name $DB_NAME `
    --allocated-storage 20 `
    --storage-type gp2 `
    --no-publicly-accessible `
    --db-subnet-group-name breakout-subnet-group `
    --vpc-security-group-ids $RDS_SG `
    --backup-retention-period 7 `
    --no-multi-az `
    --region $REGION 2>$null

Write-Host "==> Waiting for RDS to become available..." -ForegroundColor Yellow
aws rds wait db-instance-available --db-instance-identifier $DB_ID --region $REGION

$RDS_ENDPOINT = aws rds describe-db-instances `
    --db-instance-identifier $DB_ID --region $REGION `
    --query "DBInstances[0].Endpoint.Address" --output text

Write-Host ""
Write-Host "✅ RDS ready!" -ForegroundColor Green
Write-Host ""
Write-Host "  Host:     $RDS_ENDPOINT" -ForegroundColor Yellow
Write-Host "  Port:     5432"
Write-Host "  DB:       $DB_NAME"
Write-Host "  User:     $DB_USER"
Write-Host "  Password: $DB_PASS"
Write-Host ""
Write-Host "Copy the Host value into k8s-aws/01-configmap.yaml (DB_HOST) before running step5." -ForegroundColor Cyan

# Save to env file
"RDS_ENDPOINT=$RDS_ENDPOINT" | Add-Content "$PSScriptRoot\.env-aws"
"DB_PASS=$DB_PASS"           | Add-Content "$PSScriptRoot\.env-aws"
