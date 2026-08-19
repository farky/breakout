# =============================================================================
# STEP 3 — Install AWS Load Balancer Controller
#
# Prerequisites: Helm installed (winget install Helm.Helm)
#
# FIX NOTES vs original:
#   - Does NOT use eksctl create iamserviceaccount (causes broken CF state)
#   - Creates IAM role manually with proper trust policy
#   - Handles "already exists" gracefully for every resource
#   - Fixes PowerShell OIDC string extraction (trim + replace)
# =============================================================================

$REGION  = "eu-central-1"
$CLUSTER = "breakout-cluster"
$ACCOUNT_ID = (aws sts get-caller-identity --query Account --output text).Trim()
$ROLE_NAME  = "AmazonEKSLoadBalancerControllerRole"
$POLICY_NAME = "AWSLoadBalancerControllerIAMPolicy"

Write-Host "==> Account: $ACCOUNT_ID  Region: $REGION" -ForegroundColor Cyan

# ── 1. IAM Policy ─────────────────────────────────────────────────────────────
Write-Host "==> Creating ALB Controller IAM policy..." -ForegroundColor Cyan

$POLICY_ARN = "arn:aws:iam::$ACCOUNT_ID`:policy/$POLICY_NAME"

$policyExists = aws iam get-policy --policy-arn $POLICY_ARN `
    --query "Policy.PolicyName" --output text 2>$null

if (-not $policyExists) {
    Invoke-WebRequest `
        -Uri "https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v2.7.2/docs/install/iam_policy.json" `
        -OutFile "$PSScriptRoot\alb-iam-policy.json"

    aws iam create-policy `
        --policy-name $POLICY_NAME `
        --policy-document file://"$PSScriptRoot\alb-iam-policy.json" | Out-Null
    Write-Host "    Policy created."
} else {
    Write-Host "    Policy already exists — skipping."
}

# ── 2. OIDC Provider ──────────────────────────────────────────────────────────
Write-Host "==> Associating OIDC provider..." -ForegroundColor Cyan

eksctl utils associate-iam-oidc-provider `
    --cluster $CLUSTER --region $REGION --approve 2>$null

# ── 3. IAM Role with trust policy ─────────────────────────────────────────────
Write-Host "==> Creating IAM role with trust policy..." -ForegroundColor Cyan

$roleExists = aws iam get-role --role-name $ROLE_NAME `
    --query "Role.RoleName" --output text 2>$null

if (-not $roleExists) {
    # Get OIDC issuer — strip https:// and trim whitespace
    $OIDC_ID = (aws eks describe-cluster --name $CLUSTER --region $REGION `
        --query "cluster.identity.oidc.issuer" --output text).Trim() `
        -replace "^https://", ""

    Write-Host "    OIDC provider: $OIDC_ID"

    $FEDERATED = "arn:aws:iam::$ACCOUNT_ID`:oidc-provider/$OIDC_ID"
    $SUB_KEY   = "$OIDC_ID`:sub"
    $AUD_KEY   = "$OIDC_ID`:aud"
    $SA_VALUE  = "system:serviceaccount:kube-system:aws-load-balancer-controller"

    # Build trust policy as object then convert to JSON (avoids escaping hell)
    $trustPolicy = @{
        Version   = "2012-10-17"
        Statement = @(@{
            Effect    = "Allow"
            Principal = @{ Federated = $FEDERATED }
            Action    = "sts:AssumeRoleWithWebIdentity"
            Condition = @{
                StringEquals = @{
                    $SUB_KEY = $SA_VALUE
                    $AUD_KEY = "sts.amazonaws.com"
                }
            }
        })
    } | ConvertTo-Json -Depth 10

    $trustPolicy | Out-File -FilePath "$PSScriptRoot\trust-policy.json" -Encoding ascii -NoNewline

    aws iam create-role `
        --role-name $ROLE_NAME `
        --assume-role-policy-document file://"$PSScriptRoot\trust-policy.json" | Out-Null

    Write-Host "    Role created."
} else {
    Write-Host "    Role already exists — skipping."
}

aws iam attach-role-policy `
    --role-name $ROLE_NAME `
    --policy-arn $POLICY_ARN 2>$null

# ── 4. Kubernetes service account ─────────────────────────────────────────────
Write-Host "==> Creating Kubernetes service account..." -ForegroundColor Cyan

$ROLE_ARN = "arn:aws:iam::$ACCOUNT_ID`:role/$ROLE_NAME"

$saExists = kubectl get serviceaccount aws-load-balancer-controller `
    -n kube-system --ignore-not-found 2>$null

if (-not $saExists) {
    kubectl create serviceaccount aws-load-balancer-controller -n kube-system
} else {
    Write-Host "    Service account already exists."
}

kubectl annotate serviceaccount aws-load-balancer-controller -n kube-system `
    "eks.amazonaws.com/role-arn=$ROLE_ARN" --overwrite

# ── 5. Helm install ───────────────────────────────────────────────────────────
Write-Host "==> Installing ALB controller via Helm..." -ForegroundColor Cyan

$VPC_ID = (aws eks describe-cluster --name $CLUSTER --region $REGION `
    --query "cluster.resourcesVpcConfig.vpcId" --output text).Trim()

helm repo add eks https://aws.github.io/eks-charts 2>$null
helm repo update | Out-Null

# Uninstall first if a broken release exists
helm uninstall aws-load-balancer-controller -n kube-system 2>$null
Start-Sleep -Seconds 5

helm install aws-load-balancer-controller eks/aws-load-balancer-controller `
    -n kube-system `
    --set clusterName=$CLUSTER `
    --set serviceAccount.create=false `
    --set serviceAccount.name=aws-load-balancer-controller `
    --set region=$REGION `
    --set vpcId=$VPC_ID

if ($LASTEXITCODE -ne 0) { Write-Error "Helm install failed."; exit 1 }

Write-Host "==> Waiting for ALB controller pods..." -ForegroundColor Cyan
Start-Sleep -Seconds 10
kubectl rollout status deployment/aws-load-balancer-controller -n kube-system --timeout=180s

Write-Host ""
Write-Host "✅ ALB Controller installed! Run step4-create-rds.ps1 next." -ForegroundColor Green
