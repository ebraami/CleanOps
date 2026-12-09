# CleanOps Deployment & Infrastructure Manifests

## 1. Product Stack (Docker Compose)
Run the full CleanOps local container stack (`PostgreSQL 16` + `FastAPI YOLOv8` + `Spring Boot Backend`) from the **repository root**:

```bash
cp deploy/env.example deploy/.env
docker compose -f deploy/docker-compose.yml up --build
```

- **PostgreSQL Init:** Mounts `backend/migrations/01_schema.sql` (`12` UUID tables) and `backend/migrations/02_seed.sql` (5 canonical YOLOv8 categories + realistic demo tenants).
- **AI Container (`ai/Dockerfile`):** Python 3.12 + PyTorch CPU + YOLOv8 FastAPI service on internal `:8000` (`127.0.0.1:8000` on host).
- **Backend Container (`backend/Dockerfile`):** Java 17 Maven build + Spring Boot API on `:8080`.
- **Firebase Storage Rules:** [`firebase_storage.rules`](./firebase_storage.rules) (synced with [`docs/LLD/15_Security_Implementation_and_Config/`](../docs/LLD/15_Security_Implementation_and_Config)).

> **Host-Agnostic Credentials (`ADR-006`):** Production deployments inject `CLEANOPS_JWT_SECRET`, `SPRING_DATASOURCE_*`, Google OAuth client IDs, Firebase Admin service account JSON, `CLEANOPS_AI_BASE_URL`, and `CLEANOPS_ADMIN_WEB_ORIGIN` strictly via environment variables — never commit `deploy/.env` or service account keys.

## 2. CleanOps Project Hub Governance (`mcp/` & `systemd/`)
- `mcp/` and `systemd/` (alongside root `.env.example` and `tools/`) power the team's CleanOps Graduation Project Hub (`cleanops-hq.pages.dev`) and Boss Agent automation.
