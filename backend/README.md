# ULVENIK Backend Platform (`/api/v1`)

Unified, scalable, offline-first backend API and background worker platform serving the ULVENIK Mobile Apps (iOS/Android), Desktop Apps, Responsive Website, and Admin Portal from a single shared PostgreSQL database.

## Stack
- **Runtime & Framework:** Node.js + TypeScript + NestJS (Fastify adapter)
- **Database:** PostgreSQL 16 + Prisma ORM (versioned migrations, UUID primary keys, optimistic locking)
- **Cache & Queues:** Redis 7 (rate limiting, device revocation, BullMQ background jobs)
- **Object Storage:** Private S3-compatible storage (MinIO locally, AWS S3 / Cloudflare R2 in production)
- **Email (Local Dev):** Mailpit (`http://localhost:8025`)
- **Observability:** Sanitized Pino JSON logs + OpenAPI 3.1 Swagger (`/docs`) + `/health/live` & `/health/ready`

## Local Development Quick Start

1. **Copy environment variables (already pre-populated for local dev):**
   ```bash
   cp .env.example .env
   ```
2. **Start local PostgreSQL, Redis, MinIO (S3), and Mailpit:**
   ```bash
   docker compose up -d
   ```
3. **Install dependencies, generate Prisma client, and apply migrations:**
   ```bash
   npm install
   npm run prisma:generate
   npm run prisma:migrate:dev -- --name init
   ```
4. **Run the API in watch mode:**
   ```bash
   npm run start:dev
   ```

## Useful Local URLs
- **API Base:** `http://localhost:3000/api/v1`
- **Swagger / OpenAPI Docs:** `http://localhost:3000/docs`
- **Liveness Probe (Public):** `http://localhost:3000/health/live`
- **Readiness Probe (DB/Redis/S3):** `http://localhost:3000/health/ready`
- **MinIO Console (Local Private S3):** `http://localhost:9001`
- **Mailpit Inbox (Local Email Testing):** `http://localhost:8025`
