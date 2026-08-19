# =============================================================================
# STEP 5 — Deploy to EKS
#
# Before running:
#   1. Open k8s-aws/01-configmap.yaml and set DB_HOST to your RDS endpoint
#
# FIX NOTES vs original:
#   - Automatically patches configmap with SSL JDBC URL (RDS requires SSL)
#   - Opens ALB security group port 80 to the internet automatically
#   - Replaces <ACCOUNT_ID> placeholder in manifests
# =============================================================================

$REGION     = "eu-central-1"
$CLUSTER    = "breakout-cluster"
$ACCOUNT_ID = (aws sts get-caller-identity --query Account --output text).Trim()

Write-Host "==> Ensuring kubeconfig is current..." -ForegroundColor Cyan
aws eks update-kubeconfig --region $REGION --name $CLUSTER

# ── Replace <ACCOUNT_ID> placeholder in manifests ────────────────────────────
Write-Host "==> Patching image URIs in manifests..." -ForegroundColor Cyan
$manifestsDir = "$PSScriptRoot\..\k8s-aws"

Get-ChildItem "$manifestsDir\*.yaml" | ForEach-Object {
    (Get-Content $_.FullName) -replace '<ACCOUNT_ID>', $ACCOUNT_ID |
    Set-Content $_.FullName
    Write-Host "    Patched: $($_.Name)"
}

# ── Apply manifests ───────────────────────────────────────────────────────────
Write-Host "==> Applying Kubernetes manifests..." -ForegroundColor Cyan
kubectl apply -f "$manifestsDir\"

# ── Patch configmap with SSL JDBC URL (RDS requires SSL) ─────────────────────
Write-Host "==> Adding SSL JDBC URL to configmap..." -ForegroundColor Cyan

$DB_HOST = (kubectl get configmap breakout-config -n breakout `
    -o jsonpath='{.data.DB_HOST}').Trim()

if ($DB_HOST -eq "" -or $DB_HOST -eq "YOUR-RDS-ENDPOINT.eu-central-1.rds.amazonaws.com") {
    Write-Host ""
    Write-Warning "DB_HOST is not set in k8s-aws/01-configmap.yaml!"
    Write-Host "Edit the file, set DB_HOST to your RDS endpoint, re-run kubectl apply -f k8s-aws\ and then re-run this script."
    exit 1
}

$JDBC_URL = "jdbc:postgresql://${DB_HOST}:5432/breakoutdb?sslmode=require"

kubectl patch configmap breakout-config -n breakout `
    --type merge `
    -p "{`"data`":{`"QUARKUS_DATASOURCE_JDBC_URL`":`"$JDBC_URL`"}}"

Write-Host "    JDBC URL set: $JDBC_URL"

# ── Rollout ───────────────────────────────────────────────────────────────────
Write-Host "==> Restarting backend to pick up SSL config..." -ForegroundColor Cyan
kubectl rollout restart deployment/breakout-backend -n breakout

Write-Host "==> Waiting for backend rollout..." -ForegroundColor Cyan
kubectl rollout status deployment/breakout-backend -n breakout --timeout=180s

Write-Host "==> Waiting for frontend rollout..." -ForegroundColor Cyan
kubectl rollout status deployment/breakout-frontend -n breakout --timeout=120s

# ── Open ALB port 80 ──────────────────────────────────────────────────────────
Write-Host "==> Waiting for ALB to be provisioned (up to 3 min)..." -ForegroundColor Cyan
$ALB_URL = ""
for ($i = 0; $i -lt 18; $i++) {
    $ALB_URL = (kubectl get ingress breakout-ingress -n breakout `
        -o jsonpath='{.status.loadBalancer.ingress[0].hostname}').Trim()
    if ($ALB_URL) { break }
    Write-Host "    Still waiting..." -ForegroundColor Gray
    Start-Sleep -Seconds 10
}

if ($ALB_URL) {
    Write-Host "==> Opening port 80 on ALB security group..." -ForegroundColor Cyan

    $ALB_SG = (aws elbv2 describe-load-balancers --region $REGION `
        --query "LoadBalancers[?contains(DNSName,'$($ALB_URL.Split('.')[0])')].SecurityGroups[0]" `
        --output text 2>$null).Trim()

    if (-not $ALB_SG -or $ALB_SG -eq "None") {
        # Fallback: get first ALB SG
        $ALB_SG = (aws elbv2 describe-load-balancers --region $REGION `
            --query "LoadBalancers[0].SecurityGroups[0]" --output text).Trim()
    }

    if ($ALB_SG) {
        aws ec2 authorize-security-group-ingress `
            --group-id $ALB_SG `
            --protocol tcp --port 80 `
            --cidr 0.0.0.0/0 `
            --region $REGION 2>$null
        Write-Host "    Port 80 opened on SG: $ALB_SG"
    }

    Write-Host ""
    Write-Host "✅ Deployment complete!" -ForegroundColor Green
    Write-Host ""
    Write-Host "  Game URL:   http://$ALB_URL" -ForegroundColor Yellow
    Write-Host "  Swagger UI: http://$ALB_URL/swagger-ui" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Note: DNS may take a few extra minutes to propagate." -ForegroundColor Gray
} else {
    Write-Host ""
    Write-Host "✅ Manifests applied but ALB URL not ready yet." -ForegroundColor Yellow
    Write-Host "Run this to check:"
    Write-Host "  kubectl get ingress breakout-ingress -n breakout" -ForegroundColor Cyan
    Write-Host "Then open port 80 on the ALB security group manually."
}
