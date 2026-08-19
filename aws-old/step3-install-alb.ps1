# =============================================================================
# STEP 3 — Install AWS Load Balancer Controller
#
# Prerequisites: Helm installed (winget install Helm.Helm)
# =============================================================================

$env:AWS_PROFILE = "mfa"

$REGION  = "eu-central-1"
$CLUSTER = "breakout-cluster"
$ACCOUNT_ID = (aws sts get-caller-identity --query Account --output text)

Write-Host "==> Downloading ALB Controller IAM policy..." -ForegroundColor Cyan

$policyUrl = "https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v2.7.2/docs/install/iam_policy.json"
Invoke-WebRequest -Uri $policyUrl -OutFile "$PSScriptRoot\alb-iam-policy.json"

# Create the IAM policy (ignore error if it already exists)
aws iam create-policy `
    --policy-name AWSLoadBalancerControllerIAMPolicy `
    --policy-document file://"$PSScriptRoot\alb-iam-policy.json" 2>$null

Write-Host "==> Creating IAM service account for ALB controller..." -ForegroundColor Cyan

eksctl create iamserviceaccount `
    --cluster=$CLUSTER `
    --namespace=kube-system `
    --name=aws-load-balancer-controller `
    --role-name AmazonEKSLoadBalancerControllerRole `
    --attach-policy-arn="arn:aws:iam::$ACCOUNT_ID:policy/AWSLoadBalancerControllerIAMPolicy" `
    --approve `
    --override-existing-serviceaccounts

Write-Host "==> Installing ALB controller via Helm..." -ForegroundColor Cyan

helm repo add eks https://aws.github.io/eks-charts 2>$null
helm repo update

helm install aws-load-balancer-controller eks/aws-load-balancer-controller `
    -n kube-system `
    --set clusterName=$CLUSTER `
    --set serviceAccount.create=false `
    --set serviceAccount.name=aws-load-balancer-controller `
    --set region=$REGION `
    --set vpcId=(aws eks describe-cluster --name $CLUSTER --region $REGION --query "cluster.resourcesVpcConfig.vpcId" --output text)

Write-Host "==> Waiting for ALB controller to be ready..." -ForegroundColor Cyan
kubectl rollout status deployment/aws-load-balancer-controller -n kube-system --timeout=120s

Write-Host ""
Write-Host "✅ ALB Controller installed! Run step4-create-rds.ps1 next." -ForegroundColor Green
