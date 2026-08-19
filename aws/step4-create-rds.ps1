# =============================================================================
# STEP 4 — Create RDS PostgreSQL in the EKS VPC
#
# FIX NOTES vs original:
#   - Finds private subnets via MapPublicIpOnLaunch=false (not eksctl tags)
#   - Finds node SG by name containing 'ClusterSharedNodeSecurityGroup'
#   - Uses VPC CIDR rule for RDS SG (source-group rule didn't work with CNI)
#   - Queries available PG versions dynamically (no hardcoded 16.3)
#   - Handles "already exists" gracefully for SG and subnet group
# =============================================================================

$REGION   = "eu-central-1"
$CLUSTER  = "breakout-cluster"
$DB_ID    = "breakout-db"
$DB_NAME  = "breakoutdb"
$DB_USER  = "breakout"
$DB_PASS  = "Br3ak0ut!Secure"   # ← change if you like

Write-Host "==> Fetching VPC info from EKS cluster..." -ForegroundColor Cyan

$VPC_ID = (aws eks describe-cluster `
    --name $CLUSTER --region $REGION `
    --query "cluster.resourcesVpcConfig.vpcId" --output text).Trim()

Write-Host "    VPC: $VPC_ID"

# ── Private subnets (filter by MapPublicIpOnLaunch=false, not eksctl tags) ────
$SUBNETS = (aws ec2 describe-subnets `
    --filters "Name=vpc-id,Values=$VPC_ID" `
              "Name=map-public-ip-on-launch,Values=false" `
    --query "Subnets[*].SubnetId" `
    --output text --region $REGION).Trim() -split "\s+"

if ($SUBNETS.Count -lt 2) {
    Write-Error "Need at least 2 private subnets. Found: $($SUBNETS -join ', ')"
    exit 1
}
Write-Host "    Private subnets: $($SUBNETS -join ', ')"

# ── Latest available PostgreSQL 16.x version ─────────────────────────────────
Write-Host "==> Finding latest PostgreSQL 16.x version in $REGION..." -ForegroundColor Cyan

$PG_VERSION = (aws rds describe-db-engine-versions `
    --engine postgres --region $REGION `
    --query "DBEngineVersions[?starts_with(EngineVersion,'16')].EngineVersion" `
    --output json | ConvertFrom-Json | Sort-Object | Select-Object -Last 1)

Write-Host "    Using PostgreSQL version: $PG_VERSION"

# ── RDS Security Group (allow entire VPC CIDR — works with EKS pod networking) ──
Write-Host "==> Creating RDS security group..." -ForegroundColor Cyan

$VPC_CIDR = (aws ec2 describe-vpcs --vpc-ids $VPC_ID --region $REGION `
    --query "Vpcs[0].CidrBlock" --output text).Trim()

Write-Host "    VPC CIDR: $VPC_CIDR"

$RDS_SG = aws ec2 describe-security-groups `
    --filters "Name=group-name,Values=breakout-rds-sg" "Name=vpc-id,Values=$VPC_ID" `
    --query "SecurityGroups[0].GroupId" --output text --region $REGION 2>$null

if (-not $RDS_SG -or $RDS_SG -eq "None") {
    $RDS_SG = (aws ec2 create-security-group `
        --group-name breakout-rds-sg `
        --description "Allow PostgreSQL from within VPC" `
        --vpc-id $VPC_ID --region $REGION `
        --query GroupId --output text).Trim()
    Write-Host "    Created RDS SG: $RDS_SG"
} else {
    Write-Host "    Using existing RDS SG: $RDS_SG"
}

# Allow entire VPC CIDR on port 5432 (handles pod IPs from any subnet)
aws ec2 authorize-security-group-ingress `
    --group-id $RDS_SG `
    --protocol tcp --port 5432 `
    --cidr $VPC_CIDR `
    --region $REGION 2>$null   # ignore "already exists" error

# ── DB Subnet Group ───────────────────────────────────────────────────────────
Write-Host "==> Creating DB subnet group..." -ForegroundColor Cyan

aws rds create-db-subnet-group `
    --db-subnet-group-name breakout-subnet-group `
    --db-subnet-group-description "Breakout RDS private subnets" `
    --subnet-ids $SUBNETS `
    --region $REGION 2>$null   # ignore "already exists" error

# ── RDS Instance ──────────────────────────────────────────────────────────────
Write-Host "==> Creating RDS instance (this takes ~5 minutes)..." -ForegroundColor Yellow

aws rds create-db-instance `
    --db-instance-identifier $DB_ID `
    --db-instance-class db.t3.micro `
    --engine postgres `
    --engine-version $PG_VERSION `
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
    --region $REGION

if ($LASTEXITCODE -ne 0) { Write-Error "RDS create failed."; exit 1 }

Write-Host "==> Waiting for RDS to become available (~5 min)..." -ForegroundColor Yellow
aws rds wait db-instance-available --db-instance-identifier $DB_ID --region $REGION

$RDS_ENDPOINT = (aws rds describe-db-instances `
    --db-instance-identifier $DB_ID --region $REGION `
    --query "DBInstances[0].Endpoint.Address" --output text).Trim()

Write-Host ""
Write-Host "✅ RDS ready!" -ForegroundColor Green
Write-Host ""
Write-Host "  Host:     $RDS_ENDPOINT"     -ForegroundColor Yellow
Write-Host "  Port:     5432"
Write-Host "  DB:       $DB_NAME"
Write-Host "  User:     $DB_USER"
Write-Host "  Password: $DB_PASS"
Write-Host ""
Write-Host "Open k8s-aws/01-configmap.yaml and set DB_HOST to the Host above." -ForegroundColor Cyan

# Save for step5
$envFile = "$PSScriptRoot\.env-aws"
"RDS_ENDPOINT=$RDS_ENDPOINT" | Add-Content $envFile
"DB_PASS=$DB_PASS"           | Add-Content $envFile
