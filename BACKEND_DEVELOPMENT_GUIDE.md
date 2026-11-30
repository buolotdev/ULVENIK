# ULVENIK — Backend Development & Architecture Startup Guide

This guide consolidates **all backend, database, synchronisation, authentication, API, media storage, security, compliance, and DevOps requirements** from the official Ulvenik specifications located in `docs/ulvenik-specs/`.

> **Important Note on Technology Stack:**  
> Per *Backend & Database Architecture Part 1 (p. 1)*, specific backend frameworks, languages, and cloud vendors are left to the backend engineering team (for example: TypeScript/Node.js, Go, or Python API services + PostgreSQL + Redis/worker queue + S3-compatible private object storage), **provided the implemented platform satisfies every requirement defined across these specification documents.**

---

## 1. Source Specification Index (`docs/ulvenik-specs/`)

Always treat the PDFs in `docs/ulvenik-specs/` as authoritative when designing schemas, endpoints, and worker flows:

1. `Backend & Database Architecture Part 1 – Core Architecture .pdf`
2. `Backend & Database Architecture Part 2 – Database Structure & Relationships .pdf`
3. `Backend & Database Architecture Part 3 – Synchronisation Engine & Conflict Resolution .pdf`
4. `Backend & Database Architecture Part 4 – Authentication, User Accounts & Permissions .pdf`
5. `Backend & Database Architecture Part 5 – API Architecture & Backend Services .pdf`
6. `Backend & Database Architecture Part 6 – Media Storage, File Management & Data Retention .pdf`
7. `Backend & Database Architecture Part 7 – Security, Privacy, Compliance & Disaster Recovery .pdf`
8. `Backend & Database Architecture Part 8 – Deployment, Maintenance, Monitoring & Future Development .pdf`
9. `Data Architecture, Integrations & Future-Proofing.pdf` *(Parts 1–6: Three-layer module structure, single source of truth, offline-first flow, privacy/audit model, engineering & launch criteria)*
10. `Developer Rules & Global Technical Specification.pdf` *(Master rules taking precedence wherever screen specs omit details)*
11. `Project Delivery, Acceptance Criteria & Handover Part 3 – Source Code, Assets & Final Project Handover .pdf`
12. Key feature-backed backend specs:
    - `MORE Page 4 – Backup & Sync .pdf`
    - `MORE Page 6 – Storage Management .pdf`
    - `Export my data .pdf`
    - `Two factor authentication .pdf`
    - `Subscription Details .pdf` & `Restore Purchases .pdf`

---

## 2. Current Frontend State & Client Gap (`lib/data/`)

Before writing backend services or client integration adapters, note what the Flutter repository currently implements:

- All client persistence currently runs **100% locally on device** using `Persist` (`lib/data/persist.dart` backed by `SharedPreferences` JSON keys).
- Existing local stores and domain entities in `lib/data/`:
  - `AppSettings` (`app_settings.dart`): profile names/photo, theme (`Dark`/`Light`/`Device`), text size scale, notification category keys (`notifyKeys`), units/regional settings.
  - `DogsStore` (`dogs_store.dart`): `DogInfo`, `DogCoverCrop` (name, breed, age, sex, photoUrl, localPhotoPath, coverCrop, `isClient`, `ownerName`, `sessionCount`, `totalMinutes`, `archived`).
  - `GoalsStore` (`goals_store.dart`): `GoalInfo`, `GoalStatus` (`active`, `completed`, `overdue`), `GoalTracking` (`automatic`, `manual`).
  - `HealthStore` (`health_store.dart`): `WeightEntry`, `BcsEntry`, `HealthReminder`, `HealthLog`, `ReminderType`.
  - `SCStore` (`sc_store.dart`): `SCActivity`, `SCSession`, `SCEntry`, `SCValue`, `SCMeasure` (`reps`, `sets`, `duration`, `distance`, `weight`).
  - `SportStore` (`sport_store.dart`): `Sport`, `SportItem` (`skill`/`exercise`), `SportSession`, `SportEntry`, `Competition`, `CompetitionResult`.
  - `ItemLibraryStore` (`item_library.dart`): `LibraryItem`, `LibraryKind` (`rewards`, `equipment`).
  - `MediaStore` (`media_store.dart`): `MediaItem`, `MediaFile` (`photo`, `video`, `document`), `MediaLink`, `MediaCollection`.
  - `TimelineStore` (`timeline_store.dart`): `TimelineEvent`, `Milestone`, `ArchivedRef`, `SmartCollection`.
  - `TrainerStore` (`trainer_store.dart`): `TrainerClient`, `Homework`, `TrainerNote`, `AccessGrant`, `AccessChange`, `TrainerProfile`.
- **Integration Target:** Replace or back these prototype JSON stores with an **encrypted local device database** (`Part 1 p. 3`) paired with a **synchronisation outbox queue** (`Part 3 p. 2`) that reads locally first (`Part 1 p. 4`) and syncs asynchronously against the cloud `/api/v1/` backend.

---

## 3. Core Architecture & Three-Layer Platform Design

*(Source: Backend Part 1 & Data Architecture Parts 1–2)*

### 3.1 System Topology
Ulvenik operates as an **offline-first cloud platform** connecting:
1. Mobile Applications (iOS & Android) + Responsive Web Application
2. **Encrypted Local Device Database** (primary read/write store for instant UI, draft sessions, temp media cache, sync queue)
3. **Synchronisation Engine** (background delta upload/download, conflict detection, exponential retry)
4. **Secure Backend API** (`/api/v1/...`, modular logical services)
5. **Cloud Database** (authoritative master relational record per account, multi-device source of truth, backups, analytics, exports)
6. **Cloud Media Storage** (private object storage separated from structured relational DB)
7. **Authentication Service**, **Subscription Validation Service**, **Push Notification Service**, and **Administrative Portal**

### 3.2 Three-Layer Product Boundaries
Build one modular backend — **never parallel/duplicate systems per pack**:
- **Core Layer** (every account): Accounts, Dogs, Skills, Exercises, Training Sessions, Strength & Conditioning, Health Records, Goals, Calendar, Timeline, Statistics, Notifications, Search, Documents, Photos, Videos, Equipment, Rewards, Settings.
- **Trainer Pack** (subscription-gated): Extends Core for professional client management (`Clients`, `Client Dogs`, `Homework`, `Lesson Records`, `Trainer Notes`, `Reports`, `Business Statistics`, `Permissions`). **A Client Dog must reference an existing Dog + permissions — never duplicate Dog records.**
- **Sport Pack** (subscription-gated): Extends Core for structured sport/competition management (`Sports`, `Competitions`, `Results`, `Qualifications`, `Titles`, `Awards`).
- **Shared Core Services:** Search, Timeline, Calendar, Statistics, Notifications, Media Library, Document Storage, Permissions, and Synchronisation are **shared services** consumed uniformly across Core, Trainer Pack, and Sport Pack.

### 3.3 Unlimited Entries & Record Lifecycle Rules
- **No arbitrary limits:** Never hardcode caps on dogs, client dogs, sports, skills, exercises, sessions, photos, videos, notes, equipment, activities, goals, templates, tags, or health records (`Developer Rules p. 3–4`). Constraints may only reflect subscription entitlements or physical storage limits.
- **Single Source of Truth:** Store each entity once and reference by stable UUID (`Backend Part 2 p. 1`, `Data Architecture p. 5–6`). Never duplicate dog names/equipment/activities inside session rows.
- **Soft Delete vs Archiving (`Backend Part 1 p. 8–9`, `Data Architecture p. 14–16`):**
  - **Archiving:** Preserves history, links, searchability where relevant, and historical statistics; hides from active lists; reversible anytime.
  - **Soft Delete (`Deleted Status`):** Default behaviour for `DELETE` endpoints; hides record from UI while keeping it recoverable and propagating deletions across offline devices via sync; hard purge occurs only after retention expiry or verified account deletion.
  - Deleting an entity (`Skill`, `Equipment`, `Goal`, `Competition`) must **never silently destroy historical `Sessions` or `Qualifications`**.

---

## 4. Relational Database Schema, Standard Fields & Indexing

*(Source: Backend Part 1 pp. 5–10 & Backend Part 2 pp. 1–13)*

### 4.1 Mandatory Standard Fields on Every Synced Table
Every domain table/collection **must** support offline client creation with zero ID collisions and include these standard columns:

| Field | Specification |
|---|---|
| `id` (Record ID) | Globally unique identifier (UUIDv4 / UUIDv7). **Must support offline generation with zero collisions.** Never expose sequential integers, user emails, user PII, or subscription info in IDs. Never mutate permanent IDs even if display names change. |
| `owner_user_id` | Stable foreign key to owning account (`Accounts.id`). |
| `created_at` | UTC ISO-8601 creation timestamp (`Created Date`). |
| `updated_at` | UTC ISO-8601 last modification timestamp (`Last Modified Date`). |
| `created_by_device_id` | Originating client `Device ID`. |
| `last_modified_by_device_id` | Most recent mutating `Device ID`. |
| `sync_status` | Local/sync state (`Synced`, `Waiting to Sync`, `Syncing`, `Conflict Detected`, `Failed`, `Retry Pending`). |
| `record_version` | Integer counter (`>= 1`), incremented on every successful edit for optimistic locking, conflict detection, recovery, and audit trails. |
| `is_archived` | Boolean (`Archived Status`, default `false`). |
| `is_deleted` / `deleted_at` | Soft-delete flag (`Deleted Status`) + soft-deletion timestamp for retention sweeping & delta sync propagation. |

### 4.2 Core Entities & Relationships
Design a normalized relational schema covering:
1. **`accounts`:** User profile, email/password hash, verification state, auth providers, preferences/settings, active subscription state, notification preferences, role/permissions, 2FA/TOTP encrypted secrets & recovery codes (`Two factor authentication.pdf`).
2. **`trusted_devices`:** `device_id`, `user_id`, `device_name`, `platform` (`iOS`/`Android`/`Web`/`Desktop`), `app_version`, `last_active_at`, token revocation state.
3. **`dogs`:** Belongs to one `owner_user_id`; profile, breed, sex, date of birth, hero image reference (crop/media ID), health summary, `is_archived`.
4. **`client_dogs` (Trainer Pack):** Links trainer account + client account/profile (`client relationship`) + shared permissions (`AccessGrant` / `AccessChange`) + assigned trainer + client notes.
5. **`sports`:** User-created sports per account (`name`, settings); contains skills, exercises, competition records.
6. **`skills` & `exercises`:** User-created; belong to account + dog (+ optional `sport_id`); own notes, linked videos, sessions, goals, stats.
7. **`sc_activities`:** Strength & Conditioning custom activities per account (`name`, measurement modes: `reps`/`sets`/`duration`/`distance`/`weight`, equipment links).
8. **`sessions`:** Unified or typed training / S&C / sport session logs referencing `dog_id`, `sport_id`, `skill_ids`, `activity_ids`, `equipment_ids`, `reward_ids`, `media_ids`, notes, weather, location, tags, duration, rating, draft state. **Never copy duplicated entity fields into session rows.**
9. **`health_records`:** Weight, Medication, Vaccinations, Injuries, Veterinary Visits, Treatments, Supplements (one dog per record) + `health_reminders`.
10. **`goals`:** Type (`automatic`/`manual`), target, current progress, completion/overdue status; links to `dog_id`, optional `skill_id` or `activity_id`.
11. **`timeline_events` & `milestones` & `smart_collections`:** Chronological ledger referencing `sessions`, `goals`, `health_records`, `competitions`, manual `milestones`.
12. **`equipment` & `rewards`:** User-created library items (`name`, `icon`, `colour`, type, usage statistics, `is_archived`).
13. **`competitions`, `competition_results`, `qualifications`, `titles`, `awards` (Sport Pack):** Linked to `sport_id`, `dog_id`.
14. **`media`:** **Metadata only inside DB** — `media_id`, `owner_user_id`, `dog_id`, `session_id`, `activity_id`, `upload_date`, `file_type` (`photo`/`video`/`document`), `file_size`, `duration` (videos), `thumbnail_storage_key`, `cloud_storage_key`, `checksum`, `sync_status`. Never store binary blobs in PostgreSQL/SQL.
15. **`notifications`:** Reminder schedule, notification category/type, read status, delivery history.
16. **`statistics` (Derived Cache):** Cached calculated metrics/summaries rebuilt automatically on session/record change and **always rebuildable from primary `sessions` / source records** (`Part 2 p. 10`). Never treat `statistics` as primary truth.
17. **`subscriptions`, `entitlements`, `billing_history`, `redeem_codes`:** Confirmed platform receipts (`Apple`, `Google`, `Web`), active plan/packs, cycle, renewal/trial dates, status (`Active`, `Trial`, `Cancelled`, `Expired`, `Billing Retry`, `Payment Failed`, `Grace Period`, `Pending`, `Refunded`).
18. **`audit_logs` & `feature_flags` & `exports`:** Immutable append-only audit logs (no update/delete allowed on audit log rows!), remote feature flag definitions, async data export job state/expiry.

### 4.3 Many-to-Many Join Tables & Required Indexes
- **Many-to-Many:** `session_equipment` (sessions <-> equipment), `dog_sports` (dogs <-> sports), `sport_skills` (sports <-> skills), `session_tags` (sessions <-> tags), `session_rewards`, `media_links`.
- **Mandatory Indexes (`Part 2 p. 12`):** Index `dog_id`, `owner_user_id`, `session_date`, `activity_id`, `skill_id`, `timeline_date`, `goal_status`, `equipment_id`, `tags`, `(owner_user_id, updated_at)` (critical for incremental delta sync!).
- **Migrations & Scale (`Part 1 pp. 9–10`, `Part 2 p. 13`, `Part 8 p. 5`):**
  - Target scale: **millions of users, millions of dogs, hundreds of millions of sessions, large media libraries, thousands of simultaneous syncs** (client target `500+` dogs & `100,000+` sessions).
  - Use version-controlled, repeatable, reversible migration scripts only — never apply manual schema edits in staging/production.

---

## 5. Authentication, Accounts, Permissions & Subscriptions

*(Source: Backend Part 4, Subscription Details, Two Factor Authentication, Data Architecture Part 4)*

### 5.1 Registration, Login & Providers
- **Primary Auth (`v1`):** Email + Password (`8–128` chars, must include uppercase, lowercase, number, and special character) + **Sign in with Apple** (where platform-supported).
- **Extensible Providers:** Design auth adapter cleanly so **Google**, **Microsoft**, and **Enterprise SSO** plug in later without schema refactoring.
- **Password Security:** Hash via strong adaptive hashing (`Argon2id` or `bcrypt`); **never plain text, never reversible, never in logs, never viewable by administrators**.
- **Email Verification:** Send expiring verification link + resend endpoint + soft in-app reminders until verified.
- **Login Response Contract (`Part 4 p. 5`):** Return access token, refresh token, user profile, verified subscription status, feature entitlements, and sync cursor metadata — then trigger client sync automatically.

### 5.2 Session Lifecycle, Trusted Devices & Biometrics
- Sessions stay active across launches until explicit sign-out, expiration, password change (invalidate older sessions/refresh tokens as security policy dictates), or trusted-device revocation.
- **`trusted_devices` tracking:** `Device ID`, `Device Name`, `Platform`, `Last Active Date`, `App Version`. Revoking a device via Settings (`Backup & Sync` / `Devices`) **immediately invalidates its refresh/access tokens** (`Part 4 p. 6`). Note: UI prevents revoking the active current device from the connected-device list (`MORE Page 4 p. 5`).
- **Biometrics (`local_auth` — Face ID / Touch ID / PIN):** Local unlock guard ONLY for an already authenticated session — **never substitutes for server JWT/token validation** (`Part 4 p. 9`).
- **2FA Ready (`Two factor authentication.pdf`):** Build backend schema/endpoints ready for TOTP (`secret` encrypted at rest, 6-digit verification, `10` single-use encrypted recovery codes regenerated atomically, trusted-device bypass, recent-auth check required to disable, audit-logged). Hide/feature-flag in UI until enabled.

### 5.3 Server-Enforced Permissions & Subscription Entitlements
- **Never trust the client (`Part 4 pp. 1, 9–10`, `Subscription Details p. 18`):** Every API handler must verify **authentication -> permission/entitlement -> record ownership** (`owner_user_id` or active trainer `AccessGrant`) before returning or mutating data.
- **Entitlement Tiers:** `Core Membership`, `Trainer Pack`, `Sport Pack`, `Trial Access`, `Beta Features`, `Administrator Permissions`, plus extensible roles (`Moderator`, `Beta Tester`, `Organisation`, `Club`, `Kennel`, `Team Account`).
- **Server-Side Receipt Verification:** Validate Apple App Store Server API / Google Play Developer API / Web billing webhooks server-side before unlocking any Pack. Never unlock on unverified client purchase success callbacks.
- **Downgrade/Expiry Data Retention Rule (`Subscription Details p. 10–11`):** Expiring or cancelling `Trainer Pack` or `Sport Pack` gates Pack endpoints/UI access **only** — **never delete existing Client, Sport, Competition, or Achievement data**. Reactivation immediately restores access.
- **Promotional / Redeem Codes:** On iOS/Android App Store/Google Play purchases, follow store-approved native redemption flows unless on web/approved promo flows (`Subscription Details p. 12`).

### 5.4 Account Deletion & User Data Rights
- Support self-serve profile view/edit, export (`Export my data`), consent management, and permanent deletion (`Part 4 pp. 11–12`, `Part 7 p. 10`).
- Account deletion requires explicit identity re-verification, warns clearly about all data categories removed, puts records into a recoverable soft-delete retention window, and runs an automated purge job (DB rows + S3 media + auth records + billing history where legally permissible) when retention expires.

---

## 6. Offline-First Synchronisation Engine & Conflict Resolution

*(Source: Backend Part 3 & MORE Page 4 – Backup & Sync)*

### 6.1 Core Sync Flow (8 Steps)
1. Save mutation immediately to encrypted local device DB.
2. Update client UI instantly (`< 16ms` perception — sync never blocks UX).
3. Enqueue mutation into local Sync Queue (`Operation ID`, `Record ID`, `Record Type`, `Action Type`, `Time Created`, `Record Version`, `Sync Status`, `Retry Count`).
4. Monitor connectivity + user preference (`Allow Sync Using Mobile Data`, default enabled -> if disabled, sync on Wi-Fi only).
5. Push pending outbox batches automatically in background (`Syncing…`).
6. Backend validates auth, ownership, schema, `Operation ID` idempotency, and `record_version`.
7. Pull incremental cloud changes (`delta` since last sync cursor — **never download entire account on every sync**; compress large JSON payloads).
8. Mark local records `Synced` (`Synced ✓`) and propagate updates to all views/cached stats.

### 6.2 Priority Order, Idempotency & Retries
- **Queue Priority (`Part 3 pp. 7–8`):**
  1. **Highest:** Sessions, Health Records, Dog Profiles, Goals
  2. **Medium:** Statistics, Timeline, Equipment, Activities
  3. **Lower:** Photos, Videos, Cached Analytics, Export History
- **Idempotency (`Part 3 p. 6`):** Every queued mutation generates a client UUID **`Operation ID`**. The backend stores/deduplicates processed operation IDs so retries, double-taps, dropped cellular packets, and long offline reconnects **never create duplicate rows**.
- **Exponential Retry Strategy (`Part 3 p. 6`):** Immediate retry -> short delay -> exponentially increasing backoff -> max retry cap -> auto-resume when network quality recovers. Failed sync **never deletes local unsynchronised records**.
- **Triggers (`Part 3 p. 3`):** App launch, connectivity restoration, background resume, login, threshold batch of local changes, manual `"Sync Now"` (which also refreshes subscription entitlements & permissions + updates connected device `last_active_at`).

### 6.3 Conflict Detection & Resolution
- **Detection Keys:** `Record Version` + `Last Modified Timestamp` + `Device Identifier`.
- **Resolution Rules (`Part 3 p. 5`, `Data Architecture p. 20`):**
  - Safely auto-merge non-conflicting field updates or independently appended notes/tags where deterministic.
  - If two devices edited the same fields destructively and auto-merge cannot safely choose a winner: transition record to `Conflict Detected` (`Conflict Requires Attention`), preserve both local and cloud snapshots on server/client, and let the user choose **`Keep Local Version`**, **`Keep Cloud Version`**, or **`Merge Manually`**. **Never silently overwrite user data.**

### 6.4 Sync Audit Telemetry
- Persist sync run metrics (`Part 3 pp. 10–11`): start timestamp, completion timestamp, records processed, failed records, retry count, conflict events.

---

## 7. API Architecture & Modular Backend Services (`/api/v1/`)

*(Source: Backend Part 5)*

### 7.1 API Conventions & Envelope Standards
- **Versioning:** Prefix all routes with `/api/v1/`. Never introduce breaking changes inside an existing version; roll breaking changes into `/api/v2/` while maintaining backward compatibility for older mobile builds (`Part 5 p. 2`, `Part 8 p. 6`).
- **HTTP Verbs:** `GET` (retrieve), `POST` (create), `PUT` (full replace), `PATCH` (partial update), `DELETE` (**soft delete by default**, permanent purge only via explicit confirmed deletion endpoints).
- **Success Response Shape (`Part 5 p. 10`):** Include `success` status, requested `data` payload, UTC `timestamp`, and `record_version` (where applicable).
- **Error Response Shape (`Part 5 p. 10`):** Include machine-readable `error_code`, safe user-friendly `message`, internal `developer_error_id` (correlation/trace ID), and `timestamp`. **Never expose stack traces, SQL errors, or secrets to clients.**
- **Pagination (`Part 5 p. 12`):** Mandatory across `Dogs`, `Sessions`, `Timeline`, `Videos`, `Photos`, `Search Results`, `Notifications`. Response metadata must include `current_page`, `total_pages`, `total_records`, `records_per_page`, `has_next_page` (or cursor equivalent).
- **Server-Side Filtering, Sorting & Search (`Part 5 pp. 12–14`):**
  - Filters: `date_range`, `dog_id`, `activity_id`, `sport_id`, `skill_id`, `goal_id`, `tags`, `is_archived`, `client_id`, `equipment_id`.
  - Sorting: `date`, `name`, `updated_at`, `created_at`, `duration`, alphabetical, custom order.
  - Search: indexed partial matching, case-insensitive, typo-tolerant (e.g. PostgreSQL `pg_trgm` / full-text `tsvector`), fast incremental results.

### 7.2 Required 16 Domain Modules + Health Service (`Part 5 pp. 2–9`)
Implement clean modular service boundaries (either modular monolith modules or isolated microservices):

1. **Authentication Service:** Register, Login, Refresh, Logout, Email Verification, Password Reset, Token Validation, Session/Device revocation, 2FA TOTP hooks.
2. **User Service:** User profile, regional/appearance/unit preferences, settings, notification preferences, account deletion workflow.
3. **Dog Service:** Dog profiles, hero photos & crop coords, dog search, archived/remembered dogs.
4. **Training Service:** Skills, Exercises, Training Sessions, History, Training Statistics.
5. **Strength & Conditioning Service:** Custom S&C Activities, S&C Sessions, Equipment links, Activity Statistics, Activity Insights.
6. **Health Service:** Weight logs, Medication, Vaccinations, Injuries, Vet Visits, Treatments, Supplements, Reminders.
7. **Timeline Service:** Unified chronological timeline events, milestones, collections, filters, search.
8. **Goals Service:** Goals CRUD, automatic/manual progress recalculation, milestones, completion tracking.
9. **Media Service:** Signed/resumable photo & video & document uploads, async compression, thumbnail generation, metadata management, private signed URL retrieval.
10. **Statistics Service:** Dashboard, Dog, Skill, Activity, and Sport summary caches (event-driven/async rebuild from source sessions).
11. **Search Service:** Global instant search indexing across all user-permitted entities.
12. **Notification Service:** Push delivery (APNs / FCM), reminder scheduler, weekly summaries, subscription alerts, per-category opt-in checks.
13. **Subscription Service:** Receipt validation (Apple/Google/Web), purchases, restores, pack entitlements, billing status/history.
14. **Export Service:** Async PDF/CSV/JSON/ZIP export worker & download history (`Export my data.pdf`).
15. **Synchronisation Service:** Idempotent `/sync/push` & `/sync/pull`, conflict detection/resolution endpoints, background sync orchestration.
16. **Administration Service:** RBAC-restricted internal portal APIs for User Management (privacy-respecting), Feature Flags, Error/Crash Monitoring, System Health, Support/Bug/Feature-Request triage, Analytics, immutable Admin Audit Logs.
17. **System Health Endpoints (`Part 8 pp. 8–9`):** Unauthenticated `/health/live` + restricted `/health/ready` probing DB connectivity, Object Storage availability, Auth, Push/Notification, Sync, and Background Workers without exposing sensitive internals.

### 7.3 Background Workers & Documentation
- Offload long tasks immediately (`202 Accepted` / async ack) to background job queues: video transcoding/compression, thumbnail generation, image resizing/EXIF orientation correction, derived statistics recalculation, PDF/CSV/ZIP export compilation, scheduled notifications/weekly digests, soft-delete purge sweeps.
- Maintain OpenAPI 3.1 / Swagger documentation synchronized strictly with deployed `/api/v1/` endpoints, schemas, auth scopes, error codes, and rate limits (`Part 5 p. 16`).

---

## 8. Private Media Storage, Retention & Export Engine

*(Source: Backend Part 6, Export my data, MORE Page 6)*

### 8.1 Object Storage & Privacy Architecture
- **Path Hierarchy (`Part 2 p. 11`, `Part 6 p. 7`):** Store objects in private cloud object storage keyed purely by opaque UUIDs following `users/{user_uuid}/dogs/{dog_uuid}/{year}/{session_uuid}/{media_uuid}.{ext}` — **never embed names, breeds, or emails in storage keys/URLs**.
- **Access Control (`Part 6 p. 10`, `Data Architecture p. 30`):**
  - Block all public bucket ACLs (`prevent direct public access`).
  - Serve media exclusively via short-lived authenticated pre-signed URLs / token-validated proxy endpoints.
  - **Permission inheritance:** Photos, videos, and documents automatically inherit parent visibility (`private training session` or `trainer private note` attachments remain inaccessible to unpermitted users).
- **Upload & Integrity Pipeline (`Part 6 pp. 5–10`):**
  - Support resumable multi-part uploads for large videos (`tus` or S3 multipart).
  - Verify checksum/SHA-256 integrity, declared MIME/magic bytes, file size, corruption, and malware scan (`Part 7 p. 7`) before finalizing upload.
  - Async worker pipeline: auto-fix image EXIF orientation, optimize photos cleanly across resolutions, transcode/compress videos without noticeable visual degradation, extract duration/dimensions, generate thumbnails (`Dog Profiles`, `Timeline`, `Video Library`, `Search Results`), support HTTP range streaming rather than full-file downloads before playback.
- **Deletion & Retention (`Part 6 p. 8, 11`):**
  - Active media stays indefinitely until deleted by user.
  - Deleting media removes app references immediately, queues cloud deletion, moves object into retention grace window while recoverable (`is_deleted`), and permanently purges cloud blobs once retention expires. Never remove cloud media when user only clears local device cache (`MORE Page 6`).

### 8.2 Async Data Export Service (`Export my data.pdf`)
- Supports **25 user-selectable categories** (Account, Dog Profiles, Training, S&C, Timeline, Goals, Stats, Health, Meds, Vaccinations, Allergies, Injuries, Weight, Vet, Competitions [Sport Pack], Trainer Data [Trainer Pack], Photos, Videos, Documents, Notes, Equipment, Rewards, Custom Skills, Custom Exercises, Calendar & Reminders).
- Supports **4 formats:** `PDF Summary`, `CSV Data`, `JSON Backup`, `ZIP Archive` + date ranges (`All Data` or `Custom Start–End`) + media quality (`Original`, `Optimised`, `Exclude`).
- **Optional Password Encryption:** User can supply an export encryption password (used to AES-encrypt the archive once during worker generation — **never store this password on backend servers**).
- Must execute asynchronously, push notify on completion if user navigates away, use expiring private download links, and record every export request in the account security audit history.

---

## 9. Security, Privacy, Compliance, Backups & Disaster Recovery

*(Source: Backend Part 7)*

### 9.1 Security Controls Checklist
- **HTTPS/TLS Everywhere:** Reject all unencrypted HTTP traffic across mobile, web, API, auth, and object storage.
- **Encryption at Rest:** Encrypt DB volumes/sensitive PII (`user profiles`, `credentials`, `refresh tokens`, `push notification tokens`, `private notes`, `health records`); store KMS keys separately from data stores (`Part 7 p. 3`).
- **Rate Limiting (`Part 4 p. 11`, `Part 7 p. 6`):** Enforce sliding-window / token-bucket limits on Login (plus progressive lockout/delays), Registration, Password Reset, Email Verification, Search, Media Upload, Export Generation.
- **Strict Input & File Validation (`Part 7 pp. 6–7`):** Validate required fields, string length bounds, numeric ranges, ISO dates, FK relationship ownership, MIME + magic-byte file headers, and max payload sizes on every request.
- **Security Telemetry & Sanitized Logging (`Part 7 pp. 8–9`):** Monitor failed login spikes, anomalous geolocations, suspicious device swaps, slow SQL queries, API 5xx error rates, sync/job queue backlogs. **Logs must never contain passwords, JWTs/refresh tokens, payment info, private trainer/user notes, or raw health PII.**

### 9.2 Privacy & Regulatory Compliance
- Built to comply with **UK GDPR**, **EU GDPR**, **Apple App Store privacy rules**, and **Google Play Data Safety** (`Part 7 pp. 9–13`): minimal data collection, consent history, transparent privacy disclosures, self-serve export/correction/deletion, documented third-party sub-processor inventory (purpose, data shared, residency region, security controls, failure fallback, exit/replacement plan).

### 9.3 Backups, Disaster Recovery & Incident Response
- **Automated Encrypted Backups:** Protect primary database, object storage media, infrastructure configuration, auth credentials, and settings; store off-site/isolated from production; **test backup restoration regularly** (`Part 7 pp. 10–11, 15`).
- **DR Runbooks (`Part 7 pp. 11–12`):** Document RTO/RPO, priority order, restoration steps, verification checks, and user communication templates covering DB failure, storage failure, outage, bad deployment, corruption, and security breach. Rehearse before production launch.
- **Incident Response Lifecycle (`Part 7 pp. 14–15`):** `Detection -> Assessment -> Containment -> Recovery -> Communication -> Post-Incident Review`.

---

## 10. Environments, CI/CD, Observability & Implementation Roadmap

*(Source: Backend Part 8 & Project Delivery Part 3)*

### 10.1 Environment Separation & Release Governance
- Maintain 3 strictly isolated environments:
  1. **Development:** Dummy users, test DBs, sandbox API keys, test subscriptions.
  2. **Staging:** Production-identical topology for QA, UAT, and beta verification — **zero live customer data**.
  3. **Production:** Protected live customer data, live billing webhooks, live notifications; deploy only via approved CI/CD pipelines.
- **CI/CD Pipeline Requirements (`Part 8 pp. 3–5`):**
  - Protected `main` branch + feature branches + PRs + code reviews + tagged semantic releases + instant rollback capability.
  - Every push triggers automated compilation, static analysis, unit tests, integration tests, and build validation before reaching staging.
- **Feature Flags (`Part 8 pp. 9–10`):** Runtime server-controlled toggles enabling gradual rollout, beta cohorts, A/B experiments, and instant kill-switching without an app store release.
- **Telemetry & Crash Reporting (`Part 8 pp. 6–8`):** Track API latency percentiles, DB query performance, sync success rates, queue lengths, push delivery rates, grouped crash traces (with OS, device model, app version, sync status — stripped of personal content).

### 10.2 Recommended Backend Build Order (To Start Immediately)
1. **Milestone 0 — Repo, Infra & Environment Bootstrap:** Set up backend project, Docker Compose local dev (`PostgreSQL` + `Redis` + S3-compatible local storage e.g. MinIO), automated migration runner, CI checks, `/health` endpoints, structured sanitized logger, `/api/v1/` error/response envelopes.
2. **Milestone 1 — Authentication, Trusted Devices & RBAC:** Implement `accounts`, `trusted_devices`, registration, Argon2id/bcrypt password policy (`8–128` chars + complexity), email verification, JWT/refresh token rotation + device revocation, Apple Sign-In token verification, rate limiters, and ownership/permission middleware.
3. **Milestone 2 — Core Relational Schema & CRUD API (`/api/v1/`):** Build migrations and validated CRUD + pagination/filtering/sorting endpoints for `dogs`, `skills`, `exercises`, `sc_activities`, `equipment`, `rewards`, `sessions`, `health_records`, `health_reminders`, `goals`, `timeline_events`, `milestones`, `notifications` — ensuring UUID primary keys, `record_version`, soft deletes, archives, and indexes.
4. **Milestone 3 — Offline-First Sync Engine (`/api/v1/sync`):** Implement idempotent `operation_id` deduplication table, batched `/sync/push` (version checks + conflict generation), cursor-based `/sync/pull` delta feed, priority ordering, and server conflict records (`Keep Local` / `Keep Cloud` / `Merge`).
5. **Milestone 4 — Private Media Storage & Background Workers:** Provision private S3 bucket (`users/{user}/dogs/{dog}/{year}/{session}/{media}`), resumable/multipart upload initiation, checksum/MIME/malware validation, background worker jobs (EXIF fix, thumbnails, video transcoding, stats aggregation, export ZIP/PDF/CSV/JSON generation, soft-delete purge cron).
6. **Milestone 5 — Subscriptions, Search, Notifications & Trainer/Sport Packs:** Wire Apple App Store / Google Play / Web receipt validation & webhook handlers, Pack entitlement gating (`Trainer Pack` client sharing + `AccessGrant` permissions; `Sport Pack` sports/competitions/results/titles), indexed full-text search, APNs/FCM push notifications, and Admin Portal APIs (`users`, `feature_flags`, `bugs`, `feature_requests`, `monitoring`, append-only `audit_logs`).
7. **Milestone 6 — Security Hardening, DR Rehearsal & Flutter Client Cutover:** Penetration testing, automated encrypted backup restore drill, multi-device conflict & prolonged-offline stress tests, and wiring the Flutter client (`lib/data/`) from local `SharedPreferences` (`Persist`) to encrypted local SQLite + Sync Engine.

### 10.3 Production Handover Requirements (`Project Delivery Part 3`)
Before final v1 acceptance, ensure **all** external accounts and artifacts reside under **client ownership** (`Apple Developer`, `Google Play Console`, Cloud Hosting, Domain/DNS, DB Hosting, Object Storage, Email Provider, Push Notification Service, Analytics, Crash Reporting), supply complete OpenAPI & environment variable docs, and conduct the architectural handover & backup recovery walkthrough.
