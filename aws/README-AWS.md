# Breakout — AWS Deployment Guide

Target: EKS (eu-central-1) + RDS PostgreSQL + ECR + ALB

---

## Prerequisites — install once

```powershell
winget install eksctl          # EKS cluster CLI
winget install Helm.Helm       # Kubernetes package manager
winget install Kubernetes.kubectl
```

Verify AWS CLI is configured:
```powershell
aws sts get-caller-identity    # should print your account ID
```

---

## Deployment — run steps in order

### Step 1 — Create EKS cluster (~15-20 min)
```powershell
.\aws\step1-create-cluster.ps1
```

### Step 2 — Build & push images to ECR
```powershell
.\aws\step2-push-images.ps1
```

### Step 3 — Install AWS Load Balancer Controller
```powershell
.\aws\step3-install-alb.ps1
```

### Step 4 — Create RDS PostgreSQL (~5 min)
```powershell
.\aws\step4-create-rds.ps1
```
At the end it prints the RDS endpoint. Copy it.

### Step 4b — Update the RDS endpoint in the manifest
Open `../../k8s-aws-old/01-configmap.yaml` and replace:
```
DB_HOST: "YOUR-RDS-ENDPOINT.eu-central-1.rds.amazonaws.com"
```
with the actual endpoint printed by step 4.

### Step 5 — Deploy to EKS
```powershell
.\aws\step5-deploy.ps1
```
At the end it prints the public ALB URL. Open it in your browser.

---

## After deployment

| Resource | URL |
|----------|-----|
| Game | `http://<ALB-URL>/` |
| Swagger UI | `http://<ALB-URL>/swagger-ui` |

Get the URL anytime:
```powershell
kubectl get ingress breakout-ingress -n breakout
```

Check pod status:
```powershell
kubectl get pods -n breakout
kubectl logs -n breakout deployment/breakout-backend
```

Re-deploy after code changes:
```powershell
.\aws\step2-push-images.ps1                          # push new images
kubectl rollout restart deployment/breakout-backend -n breakout
kubectl rollout restart deployment/breakout-frontend -n breakout
```

---

## Teardown (stops all billing)

```powershell
.\aws\teardown.ps1
```

---

## Estimated AWS cost (eu-central-1, running 24/7)

| Resource | ~Cost/month |
|----------|-------------|
| EKS cluster control plane | $73 |
| 2× t3.small nodes | $30 |
| RDS db.t3.micro | $15 |
| ALB | $20 |
| ECR storage | <$1 |
| **Total** | **~$138/mo** |

For occasional testing: stop/start the cluster or delete and re-create. The scripts are idempotent.
