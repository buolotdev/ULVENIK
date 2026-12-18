# ULVENIK Backend Production Deployment Guide

This guide covers deploying the ULVENIK NestJS + Fastify API (`dist/main`) and BullMQ background worker (`dist/worker`) to Docker, VPS hosts, or managed container PaaS providers (Railway, Render, Fly.io, AWS ECS).

---

## 1. Prerequisites

- **PostgreSQL 16+** (with `pg_trgm` extension allowed — automatically enabled by `prisma/migrations/20261218100000_prod_completion`)
- **Redis 7+** (persistent AOF enabled for BullMQ queues & cron schedulers)
- **Private S3-compatible object storage** (AWS S3, Cloudflare R2, Backblaze B2, or self-hosted MinIO/RustFS with **public read disabled**)
- **SMTP provider** (Resend, Postmark, Amazon SES, Mailgun) for email verification, password reset, email-change confirmation, and account deletion confirmation
- **Production TLS reverse proxy** (Cloudflare, Caddy, Nginx, ALB, or PaaS edge) forwarding `X-Forwarded-Proto` and `X-Forwarded-For`

---

## 2. Environment Configuration & Secret Generation

Copy the production template (never commit `.env.production` to git):

```bash
cp .env.production.example .env.production
```

Generate cryptographically strong secrets:

```bash
openssl rand -hex 32   # JWT_ACCESS_SECRET
openssl rand -hex 32   # JWT_REFRESH_SECRET
openssl rand -hex 32   # TOTP_ENCRYPTION_KEY (exact 64 hex chars = 32 bytes)
openssl rand -hex 24   # HEALTH_READY_TOKEN
```

### Mandatory Production Guards (`src/config/env.validation.ts`)
Outside `development` and `test`, startup **fails closed** if:
- `JWT_ACCESS_SECRET` or `JWT_REFRESH_SECRET` uses the dev default or is shorter than 32 characters
- `TOTP_ENCRYPTION_KEY` is still the dev placeholder or not 64 hex chars
- `HEALTH_READY_TOKEN` is missing, dev placeholder, or shorter than 16 chars
- `S3_ACCESS_KEY` / `S3_SECRET_KEY` are empty or use dev defaults
- `CORS_ORIGINS` points only to `localhost` in `production`

### External Integration Credentials
1. **Google Sign-In (`POST /api/v1/auth/google`)**: set `GOOGLE_CLIENT_ID` (supports comma-separated iOS / Android / Web OAuth client IDs).
2. **Apple Sign-In (`POST /api/v1/auth/apple`)**: set `APPLE_CLIENT_ID` / `APPLE_BUNDLE_ID`.
3. **In-App & Web Purchases (`POST /api/v1/subscriptions/verify-receipt` + `/webhooks/:platform`)**:
   - Stripe: `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET`
   - Apple App Store: `APPLE_BUNDLE_ID`, `APPLE_APPSTORE_ISSUER_ID`, `APPLE_APPSTORE_KEY_ID`, `APPLE_APPSTORE_PRIVATE_KEY`, `APPLE_WEBHOOK_SECRET`
   - Google Play: `GOOGLE_PLAY_PACKAGE_NAME`, `GOOGLE_PLAY_SERVICE_ACCOUNT`, `GOOGLE_WEBHOOK_SECRET`
   - All webhooks fail closed with `401 Unauthorized` when their platform secret env var is empty.
4. **Push Notifications (FCM)**: set `FIREBASE_SERVICE_ACCOUNT_JSON` (minified single-line Firebase Admin service account JSON).
5. **Malware Scanning (optional)**: set `MALWARE_SCAN_ENABLED=true`, `CLAMAV_HOST=clamav`, `CLAMAV_PORT=3310`.

---

## 3. Deploying with Docker Compose (VPS / Single Host)

Run API + Worker + Postgres + Redis cleanly:

```bash
docker compose --env-file .env.production -f docker-compose.prod.yml up -d --build
```

To enable ClamAV malware scanning on uploaded media:

```bash
docker compose --env-file .env.production -f docker-compose.prod.yml --profile security up -d --build
```

Verify health:

```bash
curl -fsS https://api.yourdomain.com/health/live
curl -fsS -H "x-health-token: $HEALTH_READY_TOKEN" https://api.yourdomain.com/health/ready
```

Check logs:

```bash
docker compose -f docker-compose.prod.yml logs -f api worker
```

---

## 4. Deploying to Render ($0/month Free Tier via Blueprint)

The repository includes a `$0/month` Render Free Tier Blueprint at [render.yaml](../render.yaml) that provisions:
1. **`ulvenik-postgres`** (`plan: free`): Managed PostgreSQL 16 (`pg_trgm` automatically installed via Prisma migration; note Render Free Postgres expires 30 days after creation unless upgraded).
2. **`ulvenik-redis`** (`type: keyvalue`, `plan: free`): Managed Valkey cache & queue backend (`maxmemoryPolicy: noeviction`, private internal access only).
3. **`ulvenik-api`** (`type: web`, `plan: free`): Docker Web Service running the HTTP API **plus in-process BullMQ workers** (`ENABLE_IN_PROCESS_WORKERS=true`) and automatic boot-time migrations (`RUN_MIGRATIONS=true`). Note: Free Web Services sleep after 15 minutes of inactivity (~50s cold start on first wake).
4. **`ulvenik-shared-secrets`**: Shared Environment Group auto-generating `JWT_ACCESS_SECRET`, `JWT_REFRESH_SECRET`, `TOTP_ENCRYPTION_KEY`, and `HEALTH_READY_TOKEN`.

### Step-by-Step Free Render Launch
1. **Create a Free Private S3/R2 Bucket** (Render has no built-in S3 bucket):
   - Recommended free option: **Cloudflare R2** (10 GB/month free, `$0` egress fees) or AWS S3 Free Tier (`Block all public access` ON).
   - Copy its `S3_ENDPOINT` (e.g. `https://<accountid>.r2.cloudflarestorage.com`), `S3_BUCKET`, `S3_ACCESS_KEY`, and `S3_SECRET_KEY`.
2. **Deploy via Blueprint**:
   - Push this repository to GitHub (make sure `render.yaml` is on `main`).
   - In Render Dashboard: **New + -> Blueprint -> Connect `buolotdev/ULVENIK`**.
   - Enter a Blueprint Name (e.g. `ulvenik-free`), enter your 4 S3/R2 values when prompted, and click **Deploy Blueprint** (`Estimated pricing: $0.00 / month`).
3. **Verify Live Deployment**:
   ```bash
   curl -fsS https://<your-service>.onrender.com/health/live
   curl -fsS -H "x-health-token: <HEALTH_READY_TOKEN>" https://<your-service>.onrender.com/health/ready
   ```
   `/health/ready` should report `database: "up"`, `redis: "up"`, and `object_storage: "up"`.
4. **Upgrading to Paid Zero-Downtime Production Later**:
   - Switch `ulvenik-postgres` to `0.1c-256mb` ($10.50/mo), `ulvenik-redis` to `256mb` ($10/mo), and `ulvenik-api` to `0.5c-512mb` ($7/mo).
   - Set `RUN_MIGRATIONS: "false"`, `ENABLE_IN_PROCESS_WORKERS: "false"`, restore `preDeployCommand: npx prisma migrate deploy`, and add back a `type: worker` service running `PROCESS_ROLE=worker`.

---

## 5. Generic PaaS Topology (Railway / Fly.io / ECS)

Use the same Docker image (`backend/Dockerfile`) for **two separate services** sharing the same `DATABASE_URL`, `REDIS_URL` (or `REDIS_*`), and `S3_*` environment variables:

| Service | `PROCESS_ROLE` | `RUN_MIGRATIONS` | Healthcheck | Replicas |
|---|---|---|---|---|
| **API Server** | `api` | `true` (on 1 instance or pre-deploy step) | `GET /health/live` | 2+ behind HTTPS LB |
| **Background Worker** | `worker` | `false` | Process health | 1–2 |

> Recommended release pattern on multi-replica deployments: run a pre-deploy release command (`PROCESS_ROLE=migrate` or `npx prisma migrate deploy`) with `RUN_MIGRATIONS=false` on API replicas so concurrent instances never race during migrations.

---

## 6. Backups & Disaster Recovery

1. **PostgreSQL Daily Snapshots**: schedule daily encrypted `pg_dump -Fc` backups to a separate bucket/region, plus managed PITR (Point-in-Time Recovery) enabled.
2. **S3 Bucket Versioning & Retention**: enable bucket versioning and block all public ACLs/policies on `S3_BUCKET`. Soft-deleted user media is automatically purged cleanly after the 30-day retention grace period via the daily `03:00 UTC` BullMQ retention job.
3. **CORS & Media Bucket Policy**: because media uploads/downloads are authenticated and proxied/signed via `/api/v1/media/:id/content` (with HTTP `206` Range streaming), the S3 bucket should remain strictly private with no public ingress required.
4. **Restore Verification**: quarterly restore `pg_dump` into a staging database and verify `npx prisma migrate status` and row counts match expectations.
