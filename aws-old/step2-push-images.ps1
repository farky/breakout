# =============================================================================
# STEP 2 — Build images and push to Amazon ECR
#
# Run from the project root (where docker-compose.yml lives)
# =============================================================================

$env:AWS_PROFILE = "mfa"

$REGION     = "eu-central-1"
$ACCOUNT_ID = (aws sts get-caller-identity --query Account --output text)
$ECR_BASE   = "$ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com"

Write-Host "==> AWS Account: $ACCOUNT_ID" -ForegroundColor Cyan
Write-Host "==> ECR base:    $ECR_BASE"   -ForegroundColor Cyan

# ── Create ECR repositories (idempotent) ──────────────────────────────────────
Write-Host "==> Creating ECR repositories..." -ForegroundColor Cyan

aws ecr create-repository --repository-name breakout-backend  --region $REGION 2>$null
aws ecr create-repository --repository-name breakout-frontend --region $REGION 2>$null

# ── Login to ECR ──────────────────────────────────────────────────────────────
Write-Host "==> Logging in to ECR..." -ForegroundColor Cyan
aws ecr get-login-password --region $REGION |
    docker login --username AWS --password-stdin "$ECR_BASE"

if ($LASTEXITCODE -ne 0) { Write-Error "ECR login failed."; exit 1 }

# ── Build & push backend ──────────────────────────────────────────────────────
Write-Host "==> Building backend image..." -ForegroundColor Cyan
$BACKEND_URI = "$ECR_BASE/breakout-backend:latest"

docker build -t breakout-backend:latest "$PSScriptRoot\..\backend"
docker tag  breakout-backend:latest $BACKEND_URI
docker push $BACKEND_URI

if ($LASTEXITCODE -ne 0) { Write-Error "Backend push failed."; exit 1 }
Write-Host "    Backend pushed: $BACKEND_URI" -ForegroundColor Green

# ── Build & push frontend ─────────────────────────────────────────────────────
Write-Host "==> Building frontend image..." -ForegroundColor Cyan
$FRONTEND_URI = "$ECR_BASE/breakout-frontend:latest"

docker build -t breakout-frontend:latest "$PSScriptRoot\..\frontend"
docker tag  breakout-frontend:latest $FRONTEND_URI
docker push $FRONTEND_URI

if ($LASTEXITCODE -ne 0) { Write-Error "Frontend push failed."; exit 1 }
Write-Host "    Frontend pushed: $FRONTEND_URI" -ForegroundColor Green

# ── Write image URIs to a shared file for later steps ────────────────────────
$envFile = "$PSScriptRoot\.env-aws"
"ACCOUNT_ID=$ACCOUNT_ID"       | Out-File $envFile -Encoding ascii
"REGION=$REGION"               | Add-Content $envFile
"ECR_BASE=$ECR_BASE"           | Add-Content $envFile
"BACKEND_IMAGE=$BACKEND_URI"   | Add-Content $envFile
"FRONTEND_IMAGE=$FRONTEND_URI" | Add-Content $envFile

Write-Host ""
Write-Host "✅ Images pushed! Run step3-install-alb.ps1 next." -ForegroundColor Green
