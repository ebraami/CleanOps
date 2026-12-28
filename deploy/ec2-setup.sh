#!/usr/bin/env bash
set -euo pipefail

# CleanOps AWS EC2 (Ubuntu 24.04 t3.small) Bootstrap & Neon DB Wiring Script
# Run as root (sudo bash deploy/ec2-setup.sh) from the cloned repository root.

if [ "$(id -u)" -ne 0 ]; then
  echo "Please run with sudo: sudo bash deploy/ec2-setup.sh" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "$REPO_ROOT"

TARGET_USER="${SUDO_USER:-ubuntu}"
if ! id "$TARGET_USER" >/dev/null 2>&1; then
  TARGET_USER="root"
fi

echo "=== [1/6] Configuring 2 GB swap safety net for t3.small (2 GiB RAM) ==="
if [ -z "$(swapon --show --noheadings)" ]; then
  if [ ! -f /swapfile ]; then
    fallocate -l 2G /swapfile || dd if=/dev/zero of=/swapfile bs=1M count=2048
    chmod 600 /swapfile
    mkswap /swapfile
  fi
  swapon /swapfile
  if ! grep -q '^/swapfile ' /etc/fstab; then
    echo '/swapfile none swap sw 0 0' >> /etc/fstab
  fi
  echo "Swap enabled (2G)."
else
  echo "Swap already active."
fi

echo "=== [2/6] Installing prerequisites & Docker Engine + Compose v2 ==="
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq curl git openssl ca-certificates python3

if ! command -v docker >/dev/null 2>&1; then
  curl -fsSL https://get.docker.com | sh
fi
if ! docker compose version >/dev/null 2>&1; then
  apt-get install -y -qq docker-compose-v2 || true
fi
systemctl enable --now docker
if [ "$TARGET_USER" != "root" ]; then
  usermod -aG docker "$TARGET_USER" || true
fi

echo "=== [3/6] Detecting EC2 Public IPv4 for free HTTPS (sslip.io) ==="
IMDS_TOKEN="$(curl -fsS -X PUT 'http://169.254.169.254/latest/api/token' -H 'X-aws-ec2-metadata-token-ttl-seconds: 60' 2>/dev/null || true)"
PUBLIC_IP=""
if [ -n "$IMDS_TOKEN" ]; then
  PUBLIC_IP="$(curl -fsS -H "X-aws-ec2-metadata-token: ${IMDS_TOKEN}" 'http://169.254.169.254/latest/meta-data/public-ipv4' 2>/dev/null || true)"
fi
if [ -z "$PUBLIC_IP" ]; then
  PUBLIC_IP="$(curl -fsS https://checkip.amazonaws.com | tr -d '[:space:]')"
fi
DEFAULT_HOST="${PUBLIC_IP//./-}.sslip.io"
read -r -p "HTTPS hostname [Press Enter for ${DEFAULT_HOST}]: " INPUT_HOST
API_HOST="${INPUT_HOST:-$DEFAULT_HOST}"

echo "=== [4/6] Configuring Neon PostgreSQL & JWT Secrets ==="
echo "Paste your Neon connection string from Neon Dashboard -> Connect"
echo "(Example: postgresql://neondb_owner:xxxx@ep-xxxx.aws.neon.tech/cleanops?sslmode=require)"
read -r -s -p "Neon URI (hidden while typing/pasting, then press Enter): " RAW_NEON
echo ""

PARSED_ENV="$(NEON_INPUT="$RAW_NEON" python3 - <<'PY'
import os, re, shlex, sys
from urllib.parse import urlparse, parse_qs, unquote, urlencode

raw = os.environ.get("NEON_INPUT", "").strip()
# Strip optional "psql '...'" wrapper copied directly from Neon Dashboard
m = re.match(r"^(?:psql\s+)?['\"]?(postgresql://.+?|postgres://.+?)['\"]?$", raw)
if m:
    raw = m.group(1)

if raw.startswith("jdbc:postgresql://"):
    print("MODE=jdbc")
    print(f"DB_URL={shlex.quote(raw)}")
    sys.exit(0)

if not raw.startswith(("postgresql://", "postgres://")):
    print("ERROR=Unsupported connection string format. Expected postgresql://...", file=sys.stderr)
    sys.exit(1)

u = urlparse(raw)
if not u.hostname or not u.username or u.password is None:
    print("ERROR=Neon URI must include username, password, hostname, and database name.", file=sys.stderr)
    sys.exit(1)

db_name = (u.path or "/cleanops").lstrip("/") or "cleanops"
port = f":{u.port}" if u.port else ""
qs = parse_qs(u.query, keep_blank_values=False)
# Keep sslmode=require; strip channel_binding if present to avoid older JDBC quirks
filtered = {k: v[-1] for k, v in qs.items() if k.lower() != "channel_binding"}
if "sslmode" not in filtered:
    filtered["sslmode"] = "require"
query_str = urlencode(filtered)

jdbc_url = f"jdbc:postgresql://{u.hostname}{port}/{db_name}?{query_str}"
psql_url = f"postgresql://{u.username}:{unquote(u.password)}@{u.hostname}{port}/{db_name}?sslmode=require"

print("MODE=uri")
print(f"DB_URL={shlex.quote(jdbc_url)}")
print(f"DB_USER={shlex.quote(unquote(u.username))}")
print(f"DB_PASSWORD={shlex.quote(unquote(u.password))}")
print(f"PSQL_URL={shlex.quote(psql_url)}")
PY
)"
eval "$PARSED_ENV"

if [ "${MODE}" = "jdbc" ]; then
  read -r -p "Neon DB username (e.g. neondb_owner): " DB_USER
  read -r -s -p "Neon DB password (hidden): " DB_PASSWORD
  echo ""
  PSQL_URL=""
fi

ENV_FILE="${REPO_ROOT}/deploy/.env"
JWT_SECRET=""
if [ -f "$ENV_FILE" ]; then
  EXISTING_JWT="$(grep -E '^JWT_SECRET=' "$ENV_FILE" | head -n1 | cut -d= -f2- | tr -d "'\"" || true)"
  if [ -n "$EXISTING_JWT" ] && [ ${#EXISTING_JWT} -ge 44 ]; then
    read -r -p "Keep existing JWT_SECRET in deploy/.env? [Y/n]: " KEEP_JWT
    if [[ ! "$KEEP_JWT" =~ ^[Nn]$ ]]; then
      JWT_SECRET="$EXISTING_JWT"
    fi
  fi
fi
if [ -z "$JWT_SECRET" ]; then
  JWT_SECRET="$(openssl rand -base64 32)"
fi

API_HOST="$API_HOST" DB_URL="$DB_URL" DB_USER="$DB_USER" DB_PASSWORD="$DB_PASSWORD" JWT_SECRET="$JWT_SECRET" ENV_FILE="$ENV_FILE" python3 - <<'PY'
import os
def fmt(k, v):
    # Single-quote secrets so Compose --env-file preserves any literal '$' characters safely
    if "'" in v:
        raise ValueError(f"{k} cannot contain single quotes")
    return f"{k}='{v}'"

lines = [
    f"API_HOST={os.environ['API_HOST']}",
    fmt("DB_URL", os.environ["DB_URL"]),
    fmt("DB_USER", os.environ["DB_USER"]),
    fmt("DB_PASSWORD", os.environ["DB_PASSWORD"]),
    fmt("JWT_SECRET", os.environ["JWT_SECRET"]),
    "JWT_EXPIRATION_MINUTES=60",
    "CONF_THRESHOLD=0.25",
    "CONFIDENT_THRESHOLD=0.50",
    "CLEANOPS_AI_INTERNAL_KEY=",
    "CLEANOPS_MAIL_PROVIDER=resend",
    "CLEANOPS_RESEND_API_KEY=",
    "CLEANOPS_RESEND_FROM=",
    "CLEANOPS_ADMIN_WEB_ORIGIN=",
    "CLEANOPS_RATE_LIMITING_ENABLED=true",
    "FIREBASE_CREDENTIALS=",
    "LOG_LEVEL=INFO",
]
with open(os.environ["ENV_FILE"], "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(lines) + "\n")
PY
chmod 600 "$ENV_FILE"

echo "=== [5/6] Verifying Neon connectivity & schema tables ==="
if [ -n "${PSQL_URL:-}" ]; then
  if TABLE_COUNT="$(docker run --rm -e PSQL_URL="$PSQL_URL" postgres:16-alpine sh -c 'psql "$PSQL_URL" -tAc "SELECT count(*) FROM information_schema.tables WHERE table_schema = current_schema();"' 2>/dev/null | tr -d '[:space:]')"; then
    echo "Neon connection succeeded. Public tables found: ${TABLE_COUNT}"
    if [ "${TABLE_COUNT:-0}" -eq 0 ]; then
      read -r -p "No tables found in Neon. Apply 01_schema.sql + 02_seed.sql now? [Y/n]: " RUN_SQL
      if [[ ! "$RUN_SQL" =~ ^[Nn]$ ]]; then
        docker run --rm -e PSQL_URL="$PSQL_URL" -v "${REPO_ROOT}/backend/migrations:/migrations:ro" postgres:16-alpine \
          sh -c 'psql "$PSQL_URL" -v ON_ERROR_STOP=1 -f /migrations/01_schema.sql -f /migrations/02_seed.sql -f /migrations/04_proof_ai_audit.sql -f /migrations/05_password_reset_tokens.sql -f /migrations/03_verify_schema.sql'
      fi
    fi
  else
    echo "WARNING: Could not verify Neon via psql check; continuing container startup (check Spring Boot logs if needed)."
  fi
fi

# Ensure TARGET_USER owns repo + .env so non-root CI/CD SSH deployments succeed cleanly
if [ "$TARGET_USER" != "root" ]; then
  chown -R "${TARGET_USER}:${TARGET_USER}" "$REPO_ROOT"
  chmod 600 "$ENV_FILE"
fi

echo "=== [6/6] Pulling & launching CleanOps containers (AI + Backend + Caddy HTTPS) ==="
if docker compose --env-file "$ENV_FILE" -f deploy/docker-compose.aws.yml pull ai backend caddy; then
  docker compose --env-file "$ENV_FILE" -f deploy/docker-compose.aws.yml up -d --remove-orphans
else
  echo "GHCR pull unavailable (private package or network hiccup); building images locally on EC2..."
  docker compose --env-file "$ENV_FILE" -f deploy/docker-compose.aws.yml up -d --build --remove-orphans
fi

echo "Waiting for Spring Boot /health ..."
for i in $(seq 1 24); do
  if curl -fsS http://127.0.0.1:8080/health >/dev/null 2>&1; then
    break
  fi
  sleep 5
done

echo ""
echo "Local backend health: $(curl -sS http://127.0.0.1:8080/health || echo 'starting...')"
echo "Public HTTPS URL:     https://${API_HOST}/health"
echo "Flutter dart-define:  --dart-define=CLEANOPS_API_URL=https://${API_HOST}"
echo "Check logs anytime:   docker compose --env-file deploy/.env -f deploy/docker-compose.aws.yml logs -f --tail=100"
