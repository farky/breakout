# Breakout Arcade — Full-Stack AI-Generated Project

React + Quarkus + PostgreSQL · Docker Compose · Kubernetes

---

## Project structure

```
breakout/
├── backend/          Quarkus 3 REST API (Java 21)
├── frontend/         React 18 + Vite (Canvas game)
├── k8s/              Kubernetes manifests
└── docker-compose.yml
```

---

## Option A — Local dev with Docker Compose (quickest)

```bash
# From the project root
docker compose up --build

# Game:        http://localhost:3000
# Swagger UI:  http://localhost:8080/swagger-ui
```

---

## Option B — Local Kubernetes (minikube)

### 1. Build images into minikube's Docker daemon

```bash
eval $(minikube docker-env)
docker build -t breakout-backend:latest ./backend
docker build -t breakout-frontend:latest ./frontend
```

### 2. Apply manifests

```bash
kubectl apply -f k8s/
```

### 3. Open the game

```bash
minikube service breakout-frontend -n breakout
# or navigate to http://$(minikube ip):30080
```

### 4. Tear down

```bash
kubectl delete -f k8s/
```

---

## Option B — Local Kubernetes (kind)

```bash
# Load images into kind cluster
kind load docker-image breakout-backend:latest
kind load docker-image breakout-frontend:latest

kubectl apply -f k8s/

# Forward frontend port
kubectl port-forward svc/breakout-frontend 3000:80 -n breakout
# Then open http://localhost:3000
```

---

## REST API reference

| Method | Path | Description |
|--------|------|-------------|
| GET | /api/players | List all nicknames |
| GET | /api/players?nickname=X | Find player by nickname |
| POST | /api/players | Create player `{ nickname }` |
| POST | /api/sessions | Save game session `{ nickname, score, durationSeconds }` |
| GET | /api/leaderboard?limit=20 | Top scores |
| GET | /q/health/ready | Readiness probe |
| GET | /swagger-ui | Interactive API docs |

---

## Environment variables (backend)

| Variable | Default | Description |
|----------|---------|-------------|
| DB_HOST | localhost | Postgres hostname |
| DB_PORT | 5432 | Postgres port |
| DB_NAME | breakoutdb | Database name |
| DB_USER | breakout | DB username |
| DB_PASSWORD | breakout | DB password |
| DB_GENERATION | update | Hibernate DDL mode |

---

## Next step — AWS

The planned AWS deployment will use:
- **ECR** — container registry for both images
- **EKS** — managed Kubernetes cluster
- **RDS PostgreSQL** — managed database (replace the postgres pod)
- **ALB Ingress Controller** — replace NodePort with a proper load balancer
