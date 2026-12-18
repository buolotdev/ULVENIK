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

## 4. Deploying to Render (Recommended Blueprint Setup)

The repository includes a ready-to-deploy Render Blueprint at [render.yaml](../render.yaml) that provisions:
1. **`ulvenik-postgres`**: Managed PostgreSQL 16 (`pg_trgm` automatically enabled on first migration)
2. **`ulvenik-redis`**: Managed Render Key Value (`maxmemoryPolicy: noeviction` for BullMQ queues, private network only)
3. **`ulvenik-api`**: Docker Web Service (`PROCESS_ROLE=api`, `preDeployCommand: npx prisma migrate deploy`, `healthCheckPath: /health/live`)
4. **`ulvenik-worker`**: Docker Background Worker (`PROCESS_ROLE=worker`, `ffmpeg` + `sharp` + cron jobs)
5. **`ulvenik-shared-secrets`**: Shared Environment Group synced across API & Worker

### Step-by-Step Render Launch
1. **Create a Private S3/R2 Bucket** (Render does not host S3 buckets natively):
   - Create an AWS S3 or Cloudflare R2 private bucket (`Block all public access`).
   - Copy its `S3_ENDPOINT` (e.g. `https://<accountid>.r2.cloudflarestorage.com`), `S3_BUCKET`, `S3_ACCESS_KEY`, and `S3_SECRET_KEY`.
2. **Deploy via Blueprint**:
   - Push this repository to GitHub (make sure `render.yaml` is on your default branch).
   - In Render Dashboard: **New + -> Blueprint -> Connect your `ULVENIK` repository**.
   - Render auto-generates `JWT_ACCESS_SECRET`, `JWT_REFRESH_SECRET`, `TOTP_ENCRYPTION_KEY`, and `HEALTH_READY_TOKEN`.
   - Enter your S3/R2 credentials when prompted (`S3_ENDPOINT`, `S3_BUCKET`, `S3_ACCESS_KEY`, `S3_SECRET_KEY`).
   - Click **Apply**. Render builds `backend/Dockerfile`, runs `npx prisma migrate deploy` via `preDeployCommand`, boots `ulvenik-api`, and starts `ulvenik-worker`.
3. **Verify Live Deployment**:
   ```bash
   curl -fsS https://<your-service>.onrender.com/health/live
   curl -fsS -H "x-health-token: <HEALTH_READY_TOKEN>" https://<your-service>.onrender.com/health/ready
   ```
   `/health/ready` should report `database: "up"`, `redis: "up"`, and `object_storage: "up"`.
4. **Configure Web Frontend / Optional Integrations**:
   - Open Render Dashboard -> **Env Groups -> `ulvenik-shared-secrets`**:
     - Set `CORS_ORIGINS` (comma-separated HTTPS origins, e.g. `https://app.ulvenik.com`) when connecting a browser frontend (if omitted, API falls back to `RENDER_EXTERNAL_URL` for mobile/API-only setups).
     - Set `SMTP_*`, `GOOGLE_CLIENT_ID`, `STRIPE_*`, Apple Store keys, and `FIREBASE_SERVICE_ACCOUNT_JSON` as needed.

> **Free-Tier Note**: Render's Free Web Service tier does not support `preDeployCommand` or background workers (`type: worker`). If testing on Free tier temporarily via manual Web Service creation, set `plan: free`, set `RUN_MIGRATIONS=true`, and create `ulvenik-api` only (async queues/thumbs require `ulvenik-redis` + `ulvenik-worker` on `starter` or higher).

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
