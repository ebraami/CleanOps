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

## 2. Live Production Demo (AWS EC2 + Neon PostgreSQL + Caddy HTTPS)
For the live hosted Backend + AI stack backed by external serverless **Neon PostgreSQL 16**:

1. Provision an Ubuntu 24.04 LTS EC2 instance (`t3.small`, `25 GiB gp3`, inbound TCP `22`, `80`, `443`).
2. Clone the repo on EC2 and run the interactive bootstrap script:

```bash
sudo git clone https://github.com/ebraami/CleanOps.git /opt/cleanops && cd /opt/cleanops && sudo bash deploy/ec2-setup.sh
```

- Uses [`docker-compose.aws.yml`](./docker-compose.aws.yml) (`ai` + `backend` + `caddy`, memory-capped for `2 GiB` RAM + `2 GB` swap) and [`Caddyfile`](./Caddyfile) (`https://<ip-dashed>.sslip.io` automatic TLS).
- Prompts securely for your Neon PostgreSQL URI, generates a `256-bit` Base64 `JWT_SECRET` in `deploy/.env` (`chmod 600`, gitignored), verifies or applies `01_schema.sql` + `02_seed.sql`, and starts all services.
- Optional CI/CD auto-deploy on push to `main`: set GitHub Actions variable `EC2_DEPLOY_ENABLED=true` and secrets `EC2_HOST`, `EC2_USER` (`ubuntu`), and `EC2_SSH_KEY`.

## 3. CleanOps Project Hub Governance (`mcp/` & `systemd/`)
- `mcp/` and `systemd/` (alongside root `.env.example` and `tools/`) power the team's CleanOps Graduation Project Hub (`cleanops-hq.pages.dev`) and Boss Agent automation.
