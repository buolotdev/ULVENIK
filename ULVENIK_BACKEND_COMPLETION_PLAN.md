# ULVENIK Backend — What Is Missing for 100% Completion & Action Plan

**Current Status:** ~85–90% complete.  
The core NestJS + Fastify + PostgreSQL (Prisma) + Redis (BullMQ) + S3 backend in `backend/` already implements the API envelope, `/api/v1/` versioning, Swagger (`/docs`), `/health/live` & `/health/ready`, normalized database schema, auth + 2FA TOTP + Apple Sign-In, all core/Trainer/Sport CRUD modules, offline-first `/sync/push` & `/sync/pull` with conflict resolution, and async PDF/CSV/JSON/ZIP exports with AES-256-GCM encryption.

Below is **everything still missing** compared to the specifications in `docs/ulvenik-specs/` (and `BACKEND_DEVELOPMENT_GUIDE.md`), along with **what is needed to complete each item**.

---

## 1. Media Processing Pipeline & Malware Scanning
**Current Gap:**
- In `backend/src/modules/workers/workers.service.ts` (`handleMediaProcessing`), the worker only checks `storage.headObject(cloudStorageKey)` and marks the record `READY`. Line 86 has a placeholder comment:
  `// Hook point for Sharp (EXIF orientation fix + WebP thumbnail) & FFmpeg (video transcode + poster frame)`
- There is no malware/antivirus scanning on uploaded files (`Backend Part 6` & `Part 7 p. 7`).

**What We Need to Do:**
1. Install and wire **`sharp`** in the media worker to:
   - Auto-fix image EXIF orientation.
   - Generate optimized resolutions and WebP thumbnails, then upload them to S3 (`thumbnailStorageKey`).
2. Install and wire **`ffmpeg` / `fluent-ffmpeg`** (and include `ffmpeg` in `backend/Dockerfile`) to:
   - Transcode/compress uploaded videos.
   - Extract video duration/dimensions and generate a poster thumbnail.
3. Add a **malware scan step** (e.g., ClamAV sidecar container in `docker-compose.yml` / cloud scanner) before marking media `READY` (quarantining/failing infected uploads).

---

## 2. Push Notifications & Scheduled Background Jobs
**Current Gap:**
- `backend/src/modules/notifications/notifications.service.ts` only provides in-app DB inbox endpoints (`list`, `markRead`, `markAllRead`).
- There is **no actual push delivery** (APNs / FCM) and **no recurring scheduler** for reminders, weekly summaries, or subscription alerts (`Backend Part 5 p. 7`).

**What We Need to Do:**
1. Add device push token storage on `TrustedDevice` (FCM token for Android/Web, APNs/FCM token for iOS) in `backend/prisma/schema.prisma` + migration.
2. Integrate **Firebase Admin SDK (`firebase-admin`)** for FCM (and/or APNs) inside `NotificationsService` / a BullMQ notification worker.
3. Add scheduled BullMQ repeatable jobs in `WorkersService`:
   - **Health & training reminder dispatcher** (checking user `notifyKeys` opt-in preferences).
   - **Weekly summary digest** job.
   - **Export completion & subscription status** push notifications.

---

## 3. Real App Store, Google Play & Stripe Verification
**Current Gap:**
- In `backend/src/modules/subscriptions/subscriptions.service.ts`:
  - `verifyPurchaseReceipt()` only checks if `APPLE_APPSTORE_PRIVATE_KEY`, `GOOGLE_PLAY_SERVICE_ACCOUNT`, or `STRIPE_SECRET_KEY` is non-empty, then hashes `receiptOrToken` and immediately grants `ACTIVE` status for 30 days **without calling Apple, Google, or Stripe**.
  - `handleWebhook()` only compares a static `${platform}_WEBHOOK_SECRET` header instead of verifying Apple JWS payloads or Stripe HMAC signatures.

**What We Need to Do:**
1. **Apple App Store:** Integrate `@apple/app-store-server-library` to verify signed transactions/receipts and decode App Store Server Notifications V2 (JWS).
2. **Google Play:** Integrate `googleapis` (`androidpublisher` v3) to verify purchase tokens via `purchases.subscriptionsv2.get` and handle Google Real-Time Developer Notifications (Pub/Sub).
3. **Web / Stripe:** Integrate `stripe` SDK and verify `stripe-signature` using `stripe.webhooks.constructEvent(...)`.
4. **Credentials Needed:**
   - Apple App Store Connect API Key (`.p8` private key, Key ID, Issuer ID, Bundle ID)
   - Google Play Service Account JSON
   - Stripe Secret Key & Webhook Signing Secret

---

## 4. Google Sign-In (Backend + Frontend) & Apple Frontend Wiring
**Current Gap:**
- **Google Sign-In** does not exist anywhere in `backend/src/` (no endpoint, no `googleSubjectId` column).
- **Apple Sign-In** is implemented on the backend (`POST /api/v1/auth/apple`), but both Google and Apple buttons in Flutter (`lib/screens/login_screen.dart` & `lib/screens/register_screen.dart`) currently show `"isn't available/connected in this build yet"`.

**What We Need to Do:**
1. **Backend:**
   - Add `googleSubjectId String? @unique @map("google_subject_id")` to `Account` in `backend/prisma/schema.prisma` and run a Prisma migration.
   - Add `POST /api/v1/auth/google` in `auth.controller.ts` and `signInWithGoogle()` in `auth.service.ts` to verify Google `idToken` against Google's JWKS / `GOOGLE_CLIENT_ID`, auto-register new accounts or sign in existing ones, and issue JWT + refresh tokens.
2. **Frontend (Flutter):**
   - Add `google_sign_in` and `sign_in_with_apple` packages to `pubspec.yaml`.
   - Add `signInWithGoogle` and `signInWithApple` methods in `lib/services/api_client.dart`.
   - Replace the placeholder snackbar handlers in `login_screen.dart` and `register_screen.dart`.
3. **Credentials Needed:**
   - Google Cloud OAuth Client IDs (Android, iOS, Web)
   - `APPLE_CLIENT_ID` (Bundle ID / Service ID)

---

## 5. Typo-Tolerant Full-Text Search
**Current Gap:**
- `backend/src/modules/search/search.module.ts` uses basic Prisma `contains` (`ILIKE`) queries, which do not support typo tolerance or ranked full-text search (`Backend Part 5 p. 14`).

**What We Need to Do:**
1. Enable PostgreSQL `pg_trgm` extension in a Prisma migration (`CREATE EXTENSION IF NOT EXISTS pg_trgm;`).
2. Add GIN trigram / `tsvector` indexes on searchable columns (`dogs.name`, `dogs.breed`, `sessions.name`, `sessions.notes`, `skills_exercises.name`, etc.).
3. Update `SearchService` to use similarity / full-text ranking queries via `prisma.$queryRaw`.

---

## 6. Cloud Deployment, Security Hardening & Verification
**Current Gap:**
- `backend/` currently only has local dev config (`.env.example` + `docker-compose.yml` for local Postgres, Redis, RustFS S3, and Mailpit).
- `backend/node_modules` is not installed in this checkout, so `npm run build` and `npm test` have not been verified locally.

**What We Need to Do:**
1. **Cloud Hosting & Managed Services (Staging + Production):**
   - Deploy **API** (`npm run start:prod`) and **Worker** (`npm run start:worker`) containers separately.
   - Provision managed **PostgreSQL 16**, **Redis 7**, **Private S3 / Cloudflare R2** bucket (all public ACLs blocked), and **Transactional Email** (Resend, AWS SES, or Postmark).
   - Configure HTTPS/TLS termination, KMS-managed secrets (`JWT_ACCESS_SECRET`, `JWT_REFRESH_SECRET`, `TOTP_ENCRYPTION_KEY`), and strict `CORS_ORIGINS`.
2. **Backups & Disaster Recovery (`Backend Part 7`):**
   - Enable automated encrypted daily DB snapshots + S3 versioning/replication.
   - Document and rehearse a backup restoration drill before launch.
3. **Verification & Testing:**
   - Run `npm install`, `npx prisma migrate deploy`, `npm run build`, and `npm test` in CI and against staging.
   - Point Flutter's `lib/services/api_config.dart` (`ULVENIK_API_URL`) to the deployed HTTPS endpoint.

---

## Summary Checklist of External Accounts / Keys Needed
- [ ] Cloud Host (AWS / Railway / Render / Fly.io) + Managed Postgres & Redis
- [ ] Private Object Storage (AWS S3 or Cloudflare R2)
- [ ] Transactional Email (Resend / AWS SES / Postmark)
- [ ] Firebase Project (for FCM Push Notifications)
- [ ] Apple Developer Account (Sign in with Apple + App Store Server API key + APNs)
- [ ] Google Cloud / Play Console (Google OAuth Client IDs + Play Developer Service Account)
- [ ] Stripe Account (if selling subscriptions on Web)
