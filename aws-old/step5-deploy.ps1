# =============================================================================
# STEP 5 — Deploy to EKS
#
# Before running:
#   1. Open k8s-aws/01-configmap.yaml and set DB_HOST to your RDS endpoint
#   2. Open k8s-aws/02-secret.yaml and set DB_PASSWORD (base64 encoded)
#      PowerShell: [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("Br3ak0ut!Secure"))
#   3. Open k8s-aws/04-backend.yaml and k8s-aws/05-frontend.yaml
#      and replace <ACCOUNT_ID> with your AWS account ID
# =============================================================================

$env:AWS_PROFILE = "mfa"

$REGION  = "eu-central-1"
$CLUSTER = "breakout-cluster"
$ACCOUNT_ID = (aws sts get-caller-identity --query Account --output text)

Write-Host "==> Ensuring kubeconfig is current..." -ForegroundColor Cyan
aws eks update-kubeconfig --region $REGION --name $CLUSTER

Write-Host "==> Replacing ACCOUNT_ID placeholder in manifests..." -ForegroundColor Cyan

$manifestsDir = "$PSScriptRoot\..\k8s-aws"

# Substitute placeholders in-place (creates .bak files)
Get-ChildItem "$manifestsDir\*.yaml" | ForEach-Object {
    (Get-Content $_.FullName) -replace '<ACCOUNT_ID>', $ACCOUNT_ID |
    Set-Content $_.FullName
    Write-Host "    Patched: $($_.Name)"
}

Write-Host "==> Applying Kubernetes manifests..." -ForegroundColor Cyan
kubectl apply -f "$manifestsDir\"

Write-Host "==> Waiting for backend rollout..." -ForegroundColor Cyan
kubectl rollout status deployment/breakout-backend -n breakout --timeout=180s

Write-Host "==> Waiting for frontend rollout..." -ForegroundColor Cyan
kubectl rollout status deployment/breakout-frontend -n breakout --timeout=120s

Write-Host "==> Fetching ALB URL (may take 1-2 minutes to provision)..." -ForegroundColor Cyan
Start-Sleep -Seconds 30

$ALB_URL = kubectl get ingress breakout-ingress -n breakout `
    -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'

Write-Host ""
if ($ALB_URL) {
    Write-Host "✅ Deployment complete!" -ForegroundColor Green
    Write-Host ""
    Write-Host "  Game URL:    http://$ALB_URL" -ForegroundColor Yellow
    Write-Host "  Swagger UI:  http://$ALB_URL/swagger-ui" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Note: DNS propagation can take a few minutes after ALB is created." -ForegroundColor Gray
} else {
    Write-Host "✅ Manifests applied. ALB is still provisioning — run this to get the URL:" -ForegroundColor Green
    Write-Host "   kubectl get ingress breakout-ingress -n breakout" -ForegroundColor Yellow
}
