-- CreateSchema
CREATE SCHEMA IF NOT EXISTS "public";

-- CreateEnum
CREATE TYPE "AuthTokenPurpose" AS ENUM ('EMAIL_VERIFICATION', 'PASSWORD_RESET');

-- CreateEnum
CREATE TYPE "SyncStatus" AS ENUM ('SYNCED', 'WAITING_TO_SYNC', 'SYNCING', 'CONFLICT_DETECTED', 'FAILED', 'RETRY_PENDING');

-- CreateEnum
CREATE TYPE "DevicePlatform" AS ENUM ('IOS', 'ANDROID', 'WEB', 'WINDOWS', 'MACOS', 'LINUX');

-- CreateEnum
CREATE TYPE "AccountRole" AS ENUM ('USER', 'TRAINER', 'BETA_TESTER', 'MODERATOR', 'ORGANISATION', 'CLUB', 'KENNEL', 'TEAM', 'ADMIN');

-- CreateEnum
CREATE TYPE "EntitlementTier" AS ENUM ('CORE', 'TRAINER_PACK', 'SPORT_PACK', 'TRIAL_ACCESS', 'BETA_FEATURES', 'ADMIN_ACCESS');

-- CreateEnum
CREATE TYPE "SubscriptionStatus" AS ENUM ('ACTIVE', 'TRIAL', 'CANCELLED', 'EXPIRED', 'BILLING_RETRY', 'PAYMENT_FAILED', 'GRACE_PERIOD', 'PENDING', 'REFUNDED');

-- CreateEnum
CREATE TYPE "BillingPlatform" AS ENUM ('APPLE', 'GOOGLE', 'WEB', 'PROMO');

-- CreateEnum
CREATE TYPE "SessionType" AS ENUM ('TRAINING', 'SC', 'SPORT');

-- CreateEnum
CREATE TYPE "SkillExerciseKind" AS ENUM ('SKILL', 'EXERCISE');

-- CreateEnum
CREATE TYPE "LibraryItemKind" AS ENUM ('REWARD', 'EQUIPMENT');

-- CreateEnum
CREATE TYPE "HealthRecordCategory" AS ENUM ('WEIGHT', 'BCS', 'MEDICATION', 'VACCINATION', 'PARASITE', 'INJURY', 'VET_VISIT', 'TREATMENT', 'SUPPLEMENT', 'ALLERGY', 'REPRODUCTIVE', 'OTHER');

-- CreateEnum
CREATE TYPE "ReminderCategory" AS ENUM ('MEDICATION', 'SUPPLEMENT', 'VACCINATION', 'PARASITE', 'VET_APPOINTMENT', 'TRAINING', 'SC', 'GOAL', 'COMPETITION', 'OTHER');

-- CreateEnum
CREATE TYPE "GoalStatus" AS ENUM ('ACTIVE', 'COMPLETED', 'OVERDUE');

-- CreateEnum
CREATE TYPE "GoalTrackingMode" AS ENUM ('AUTOMATIC', 'MANUAL');

-- CreateEnum
CREATE TYPE "CompetitionStatus" AS ENUM ('UPCOMING', 'COMPLETED', 'WITHDRAWN', 'CANCELLED');

-- CreateEnum
CREATE TYPE "MediaFileType" AS ENUM ('PHOTO', 'VIDEO', 'DOCUMENT');

-- CreateEnum
CREATE TYPE "MediaUploadStatus" AS ENUM ('INITIATED', 'UPLOADING', 'SCANNING', 'PROCESSING', 'READY', 'FAILED');

-- CreateEnum
CREATE TYPE "ConflictStatus" AS ENUM ('OPEN', 'RESOLVED_LOCAL', 'RESOLVED_CLOUD', 'RESOLVED_MERGED');

-- CreateEnum
CREATE TYPE "ExportFormat" AS ENUM ('PDF', 'CSV', 'JSON', 'ZIP');

-- CreateEnum
CREATE TYPE "ExportMediaQuality" AS ENUM ('ORIGINAL', 'OPTIMISED', 'EXCLUDE');

-- CreateEnum
CREATE TYPE "ExportJobStatus" AS ENUM ('QUEUED', 'PROCESSING', 'READY', 'EXPIRED', 'FAILED');

-- CreateTable
CREATE TABLE "accounts" (
    "id" UUID NOT NULL,
    "email" VARCHAR(255) NOT NULL,
    "password_hash" TEXT,
    "email_verified" BOOLEAN NOT NULL DEFAULT false,
    "email_verified_at" TIMESTAMPTZ(6),
    "apple_subject_id" VARCHAR(255),
    "auth_providers" JSONB NOT NULL DEFAULT '[]',
    "first_name" VARCHAR(120) NOT NULL DEFAULT '',
    "last_name" VARCHAR(120) NOT NULL DEFAULT '',
    "display_name" VARCHAR(160) NOT NULL DEFAULT '',
    "avatar_media_id" UUID,
    "role" "AccountRole" NOT NULL DEFAULT 'USER',
    "preferences" JSONB NOT NULL DEFAULT '{}',
    "notification_prefs" JSONB NOT NULL DEFAULT '{}',
    "consent_history" JSONB NOT NULL DEFAULT '[]',
    "totp_enabled" BOOLEAN NOT NULL DEFAULT false,
    "totp_secret_enc" TEXT,
    "recovery_codes_enc" JSONB,
    "password_changed_at" TIMESTAMPTZ(6),
    "failed_login_attempts" INTEGER NOT NULL DEFAULT 0,
    "locked_until" TIMESTAMPTZ(6),
    "last_login_at" TIMESTAMPTZ(6),
    "deletion_requested_at" TIMESTAMPTZ(6),
    "purge_scheduled_at" TIMESTAMPTZ(6),
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "accounts_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "trusted_devices" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "device_name" VARCHAR(160) NOT NULL,
    "platform" "DevicePlatform" NOT NULL,
    "app_version" VARCHAR(40) NOT NULL DEFAULT '',
    "push_token" TEXT,
    "refresh_token_hash" TEXT,
    "is_trusted_for_2fa" BOOLEAN NOT NULL DEFAULT false,
    "is_revoked" BOOLEAN NOT NULL DEFAULT false,
    "revoked_at" TIMESTAMPTZ(6),
    "last_active_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "trusted_devices_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "auth_tokens" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "purpose" "AuthTokenPurpose" NOT NULL,
    "token_hash" VARCHAR(128) NOT NULL,
    "expires_at" TIMESTAMPTZ(6) NOT NULL,
    "used_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "auth_tokens_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "dogs" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "name" VARCHAR(160) NOT NULL,
    "breed" VARCHAR(160) NOT NULL DEFAULT '',
    "date_of_birth" DATE,
    "age_label" VARCHAR(60) NOT NULL DEFAULT '',
    "sex" VARCHAR(40) NOT NULL DEFAULT '',
    "hero_media_id" UUID,
    "cover_crop" JSONB,
    "health_summary" JSONB,
    "is_client_dog" BOOLEAN NOT NULL DEFAULT false,
    "external_owner_name" VARCHAR(160),
    "last_active_at" TIMESTAMPTZ(6),
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "dogs_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "trainer_profiles" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "business_name" VARCHAR(200) NOT NULL DEFAULT '',
    "trainer_name" VARCHAR(160) NOT NULL DEFAULT '',
    "bio" TEXT NOT NULL DEFAULT '',
    "contact_email" VARCHAR(255) NOT NULL DEFAULT '',
    "instagram" VARCHAR(255) NOT NULL DEFAULT '',
    "website" VARCHAR(255) NOT NULL DEFAULT '',
    "avatar_media_id" UUID,
    "cover_media_id" UUID,
    "expertise" JSONB NOT NULL DEFAULT '[]',
    "qualifications" JSONB NOT NULL DEFAULT '[]',
    "services" JSONB NOT NULL DEFAULT '[]',
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "trainer_profiles_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "trainer_clients" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "linked_client_account_id" UUID,
    "name" VARCHAR(160) NOT NULL,
    "email" VARCHAR(255) NOT NULL DEFAULT '',
    "phone" VARCHAR(60) NOT NULL DEFAULT '',
    "client_since" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "is_pinned" BOOLEAN NOT NULL DEFAULT false,
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "trainer_clients_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "client_dog_access" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "trainer_client_id" UUID NOT NULL,
    "dog_id" UUID NOT NULL,
    "preset" VARCHAR(80) NOT NULL DEFAULT 'Read Only',
    "grants" JSONB NOT NULL DEFAULT '[]',
    "change_history" JSONB NOT NULL DEFAULT '[]',
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "client_dog_access_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "homeworks" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "trainer_client_id" UUID NOT NULL,
    "dog_id" UUID,
    "title" VARCHAR(200) NOT NULL,
    "instructions" TEXT NOT NULL DEFAULT '',
    "due_date" TIMESTAMPTZ(6),
    "progress" VARCHAR(40) NOT NULL DEFAULT 'Not started',
    "is_assigned" BOOLEAN NOT NULL DEFAULT true,
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "homeworks_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "trainer_notes" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "trainer_client_id" UUID NOT NULL,
    "body" TEXT NOT NULL,
    "recorded_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "trainer_notes_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "sports" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "name" VARCHAR(160) NOT NULL,
    "description" TEXT NOT NULL DEFAULT '',
    "notes" TEXT NOT NULL DEFAULT '',
    "settings" JSONB NOT NULL DEFAULT '{}',
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "sports_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "skills_exercises" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "dog_id" UUID,
    "kind" "SkillExerciseKind" NOT NULL DEFAULT 'SKILL',
    "name" VARCHAR(160) NOT NULL,
    "description" TEXT NOT NULL DEFAULT '',
    "notes" TEXT NOT NULL DEFAULT '',
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "skills_exercises_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "sc_activities" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "dog_id" UUID,
    "name" VARCHAR(160) NOT NULL,
    "description" TEXT NOT NULL DEFAULT '',
    "measures" JSONB NOT NULL DEFAULT '[]',
    "measure_units" JSONB NOT NULL DEFAULT '{}',
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "sc_activities_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "library_items" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "kind" "LibraryItemKind" NOT NULL,
    "name" VARCHAR(160) NOT NULL,
    "category" VARCHAR(100) NOT NULL DEFAULT '',
    "icon" VARCHAR(80) NOT NULL DEFAULT '',
    "colour" VARCHAR(32) NOT NULL DEFAULT '',
    "notes" TEXT NOT NULL DEFAULT '',
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "library_items_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "sessions" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "dog_id" UUID NOT NULL,
    "sport_id" UUID,
    "session_type" "SessionType" NOT NULL,
    "name" VARCHAR(200) NOT NULL,
    "session_date" TIMESTAMPTZ(6) NOT NULL,
    "duration_minutes" INTEGER,
    "rating" JSONB,
    "weather" VARCHAR(120),
    "location" VARCHAR(200),
    "notes" TEXT NOT NULL DEFAULT '',
    "structured_entries" JSONB NOT NULL DEFAULT '[]',
    "is_draft" BOOLEAN NOT NULL DEFAULT false,
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "sessions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "dog_sports" (
    "dog_id" UUID NOT NULL,
    "sport_id" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "dog_sports_pkey" PRIMARY KEY ("dog_id","sport_id")
);

-- CreateTable
CREATE TABLE "sport_skills" (
    "sport_id" UUID NOT NULL,
    "skill_exercise_id" UUID NOT NULL,
    "is_linked_core" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "sport_skills_pkey" PRIMARY KEY ("sport_id","skill_exercise_id")
);

-- CreateTable
CREATE TABLE "session_equipment" (
    "session_id" UUID NOT NULL,
    "equipment_id" UUID NOT NULL,

    CONSTRAINT "session_equipment_pkey" PRIMARY KEY ("session_id","equipment_id")
);

-- CreateTable
CREATE TABLE "session_rewards" (
    "session_id" UUID NOT NULL,
    "reward_id" UUID NOT NULL,

    CONSTRAINT "session_rewards_pkey" PRIMARY KEY ("session_id","reward_id")
);

-- CreateTable
CREATE TABLE "session_skills" (
    "session_id" UUID NOT NULL,
    "skill_exercise_id" UUID NOT NULL,

    CONSTRAINT "session_skills_pkey" PRIMARY KEY ("session_id","skill_exercise_id")
);

-- CreateTable
CREATE TABLE "session_activities" (
    "session_id" UUID NOT NULL,
    "activity_id" UUID NOT NULL,
    "values" JSONB NOT NULL DEFAULT '{}',

    CONSTRAINT "session_activities_pkey" PRIMARY KEY ("session_id","activity_id")
);

-- CreateTable
CREATE TABLE "session_tags" (
    "session_id" UUID NOT NULL,
    "tag" VARCHAR(80) NOT NULL,

    CONSTRAINT "session_tags_pkey" PRIMARY KEY ("session_id","tag")
);

-- CreateTable
CREATE TABLE "health_records" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "dog_id" UUID NOT NULL,
    "category" "HealthRecordCategory" NOT NULL,
    "area" VARCHAR(100) NOT NULL DEFAULT '',
    "title" VARCHAR(200) NOT NULL DEFAULT '',
    "recorded_at" TIMESTAMPTZ(6) NOT NULL,
    "recorded_time_label" VARCHAR(20),
    "numeric_value" DECIMAL(10,3),
    "unit" VARCHAR(20),
    "fields" JSONB NOT NULL DEFAULT '{}',
    "notes" TEXT NOT NULL DEFAULT '',
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "health_records_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "health_reminders" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "dog_id" UUID NOT NULL,
    "title" VARCHAR(200) NOT NULL,
    "category" "ReminderCategory" NOT NULL DEFAULT 'OTHER',
    "due_at" TIMESTAMPTZ(6) NOT NULL,
    "has_time" BOOLEAN NOT NULL DEFAULT false,
    "repeat_rule" VARCHAR(60) NOT NULL DEFAULT 'None',
    "linked_record_id" UUID,
    "notify_offset" VARCHAR(60),
    "notes" TEXT NOT NULL DEFAULT '',
    "is_completed" BOOLEAN NOT NULL DEFAULT false,
    "completed_at" TIMESTAMPTZ(6),
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "health_reminders_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "goals" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "dog_id" UUID NOT NULL,
    "skill_exercise_id" UUID,
    "sc_activity_id" UUID,
    "title" VARCHAR(200) NOT NULL,
    "category" VARCHAR(60) NOT NULL,
    "tracking_mode" "GoalTrackingMode" NOT NULL DEFAULT 'MANUAL',
    "target_unit" VARCHAR(60),
    "target_value" DECIMAL(12,3),
    "current_value" DECIMAL(12,3) NOT NULL DEFAULT 0,
    "status" "GoalStatus" NOT NULL DEFAULT 'ACTIVE',
    "priority" VARCHAR(20),
    "due_date" TIMESTAMPTZ(6),
    "description" TEXT,
    "notes" TEXT,
    "linked_record_ids" JSONB NOT NULL DEFAULT '[]',
    "completed_at" TIMESTAMPTZ(6),
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "goals_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "milestones" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "dog_id" UUID NOT NULL,
    "title" VARCHAR(200) NOT NULL,
    "milestone_date" TIMESTAMPTZ(6) NOT NULL,
    "time_label" VARCHAR(20),
    "notes" TEXT NOT NULL DEFAULT '',
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "milestones_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "smart_collections" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "name" VARCHAR(160) NOT NULL,
    "category_filter" VARCHAR(60) NOT NULL DEFAULT 'All Record Types',
    "media_only" BOOLEAN NOT NULL DEFAULT false,
    "min_minutes" INTEGER,
    "is_pinned" BOOLEAN NOT NULL DEFAULT false,
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "smart_collections_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "timeline_events" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "dog_id" UUID NOT NULL,
    "source_type" VARCHAR(40) NOT NULL,
    "source_id" UUID NOT NULL,
    "category" VARCHAR(40) NOT NULL,
    "title" VARCHAR(200) NOT NULL,
    "timeline_date" TIMESTAMPTZ(6) NOT NULL,
    "has_time" BOOLEAN NOT NULL DEFAULT false,
    "is_favourite" BOOLEAN NOT NULL DEFAULT false,
    "duration_minutes" INTEGER,
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "timeline_events_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "competitions" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "dog_id" UUID NOT NULL,
    "sport_id" UUID,
    "name" VARCHAR(200) NOT NULL,
    "competition_date" TIMESTAMPTZ(6) NOT NULL,
    "location" VARCHAR(200) NOT NULL DEFAULT '',
    "organisation" VARCHAR(160) NOT NULL DEFAULT '',
    "level" VARCHAR(100) NOT NULL DEFAULT '',
    "result" VARCHAR(160) NOT NULL DEFAULT '',
    "placement" VARCHAR(80) NOT NULL DEFAULT '',
    "judge" VARCHAR(160) NOT NULL DEFAULT '',
    "notes" TEXT NOT NULL DEFAULT '',
    "custom_results" JSONB NOT NULL DEFAULT '[]',
    "reminder_offset" VARCHAR(60),
    "status" "CompetitionStatus" NOT NULL DEFAULT 'UPCOMING',
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "competitions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "competition_awards" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "dog_id" UUID NOT NULL,
    "competition_id" UUID,
    "award_kind" VARCHAR(40) NOT NULL,
    "title" VARCHAR(200) NOT NULL,
    "organisation" VARCHAR(160) NOT NULL DEFAULT '',
    "awarded_at" TIMESTAMPTZ(6) NOT NULL,
    "notes" TEXT NOT NULL DEFAULT '',
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "competition_awards_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "media" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "dog_id" UUID,
    "file_type" "MediaFileType" NOT NULL,
    "upload_status" "MediaUploadStatus" NOT NULL DEFAULT 'INITIATED',
    "original_file_name" VARCHAR(255) NOT NULL,
    "mime_type" VARCHAR(120) NOT NULL,
    "file_size_bytes" BIGINT NOT NULL,
    "duration_seconds" INTEGER,
    "width_px" INTEGER,
    "height_px" INTEGER,
    "cloud_storage_key" VARCHAR(512) NOT NULL,
    "thumbnail_storage_key" VARCHAR(512),
    "checksum_sha256" VARCHAR(64),
    "title" VARCHAR(200) NOT NULL DEFAULT '',
    "description" TEXT NOT NULL DEFAULT '',
    "media_date" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "is_favourite" BOOLEAN NOT NULL DEFAULT false,
    "is_private_trainer_only" BOOLEAN NOT NULL DEFAULT false,
    "purge_scheduled_at" TIMESTAMPTZ(6),
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "media_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "media_collections" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "dog_id" UUID NOT NULL,
    "name" VARCHAR(160) NOT NULL,
    "created_by_device_id" UUID,
    "last_modified_by_device_id" UUID,
    "sync_status" "SyncStatus" NOT NULL DEFAULT 'SYNCED',
    "record_version" INTEGER NOT NULL DEFAULT 1,
    "is_archived" BOOLEAN NOT NULL DEFAULT false,
    "is_deleted" BOOLEAN NOT NULL DEFAULT false,
    "deleted_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "media_collections_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "media_links" (
    "id" UUID NOT NULL,
    "media_id" UUID NOT NULL,
    "target_type" VARCHAR(40) NOT NULL,
    "target_id" UUID NOT NULL,
    "section" VARCHAR(40) NOT NULL DEFAULT '',
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "media_links_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "notifications" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "category" VARCHAR(60) NOT NULL,
    "title" VARCHAR(200) NOT NULL,
    "body" TEXT NOT NULL,
    "payload" JSONB NOT NULL DEFAULT '{}',
    "scheduled_for" TIMESTAMPTZ(6),
    "delivered_at" TIMESTAMPTZ(6),
    "read_at" TIMESTAMPTZ(6),
    "delivery_state" VARCHAR(30) NOT NULL DEFAULT 'PENDING',
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "notifications_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "statistics_cache" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "scope_type" VARCHAR(40) NOT NULL,
    "scope_id" UUID,
    "metrics" JSONB NOT NULL DEFAULT '{}',
    "calculated_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "statistics_cache_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "subscriptions" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "platform" "BillingPlatform" NOT NULL,
    "product_id" VARCHAR(120) NOT NULL,
    "tier" "EntitlementTier" NOT NULL,
    "status" "SubscriptionStatus" NOT NULL DEFAULT 'PENDING',
    "original_transaction_id" VARCHAR(255),
    "latest_receipt_metadata" JSONB,
    "current_period_start" TIMESTAMPTZ(6),
    "current_period_end" TIMESTAMPTZ(6),
    "trial_ends_at" TIMESTAMPTZ(6),
    "cancelled_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "subscriptions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "entitlements" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "tier" "EntitlementTier" NOT NULL,
    "is_active" BOOLEAN NOT NULL DEFAULT false,
    "expires_at" TIMESTAMPTZ(6),
    "source" VARCHAR(40) NOT NULL DEFAULT 'subscription',
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "entitlements_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "billing_history" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "platform" "BillingPlatform" NOT NULL,
    "event_type" VARCHAR(80) NOT NULL,
    "amount_minor" INTEGER,
    "currency" VARCHAR(10),
    "external_event_id" VARCHAR(255),
    "occurred_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "billing_history_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "redeem_codes" (
    "id" UUID NOT NULL,
    "code_hash" VARCHAR(128) NOT NULL,
    "tier" "EntitlementTier" NOT NULL,
    "duration_days" INTEGER NOT NULL,
    "max_uses" INTEGER NOT NULL DEFAULT 1,
    "used_count" INTEGER NOT NULL DEFAULT 0,
    "expires_at" TIMESTAMPTZ(6),
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "redeem_codes_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "sync_operations" (
    "operation_id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "device_id" UUID,
    "entity_type" VARCHAR(60) NOT NULL,
    "record_id" UUID NOT NULL,
    "action_type" VARCHAR(20) NOT NULL,
    "status" VARCHAR(30) NOT NULL,
    "processed_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "sync_operations_pkey" PRIMARY KEY ("operation_id")
);

-- CreateTable
CREATE TABLE "sync_conflicts" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "entity_type" VARCHAR(60) NOT NULL,
    "record_id" UUID NOT NULL,
    "device_id" UUID,
    "base_version" INTEGER NOT NULL,
    "server_version" INTEGER NOT NULL,
    "local_snapshot" JSONB NOT NULL,
    "cloud_snapshot" JSONB NOT NULL,
    "status" "ConflictStatus" NOT NULL DEFAULT 'OPEN',
    "resolved_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "sync_conflicts_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "sync_audit_runs" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "device_id" UUID,
    "started_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "completed_at" TIMESTAMPTZ(6),
    "records_processed" INTEGER NOT NULL DEFAULT 0,
    "records_failed" INTEGER NOT NULL DEFAULT 0,
    "retry_count" INTEGER NOT NULL DEFAULT 0,
    "conflict_count" INTEGER NOT NULL DEFAULT 0,

    CONSTRAINT "sync_audit_runs_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "audit_logs" (
    "id" UUID NOT NULL,
    "actor_user_id" UUID,
    "actor_role" VARCHAR(40),
    "action" VARCHAR(120) NOT NULL,
    "resource_type" VARCHAR(80) NOT NULL,
    "resource_id" UUID,
    "ip_address" VARCHAR(64),
    "device_id" UUID,
    "metadata" JSONB NOT NULL DEFAULT '{}',
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "audit_logs_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "feature_flags" (
    "key" VARCHAR(120) NOT NULL,
    "description" TEXT NOT NULL DEFAULT '',
    "enabled" BOOLEAN NOT NULL DEFAULT false,
    "rules" JSONB NOT NULL DEFAULT '{}',
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "feature_flags_pkey" PRIMARY KEY ("key")
);

-- CreateTable
CREATE TABLE "data_export_jobs" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "format" "ExportFormat" NOT NULL,
    "categories" JSONB NOT NULL DEFAULT '[]',
    "date_from" TIMESTAMPTZ(6),
    "date_to" TIMESTAMPTZ(6),
    "media_quality" "ExportMediaQuality" NOT NULL DEFAULT 'OPTIMISED',
    "is_password_encrypted" BOOLEAN NOT NULL DEFAULT false,
    "status" "ExportJobStatus" NOT NULL DEFAULT 'QUEUED',
    "output_storage_key" VARCHAR(512),
    "file_size_bytes" BIGINT,
    "expires_at" TIMESTAMPTZ(6),
    "completed_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "data_export_jobs_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "accounts_email_key" ON "accounts"("email");

-- CreateIndex
CREATE UNIQUE INDEX "accounts_apple_subject_id_key" ON "accounts"("apple_subject_id");

-- CreateIndex
CREATE INDEX "accounts_is_deleted_purge_scheduled_at_idx" ON "accounts"("is_deleted", "purge_scheduled_at");

-- CreateIndex
CREATE INDEX "trusted_devices_user_id_is_revoked_idx" ON "trusted_devices"("user_id", "is_revoked");

-- CreateIndex
CREATE UNIQUE INDEX "auth_tokens_token_hash_key" ON "auth_tokens"("token_hash");

-- CreateIndex
CREATE INDEX "auth_tokens_user_id_purpose_used_at_idx" ON "auth_tokens"("user_id", "purpose", "used_at");

-- CreateIndex
CREATE INDEX "dogs_owner_user_id_idx" ON "dogs"("owner_user_id");

-- CreateIndex
CREATE INDEX "dogs_owner_user_id_updated_at_idx" ON "dogs"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "dogs_owner_user_id_is_archived_is_deleted_idx" ON "dogs"("owner_user_id", "is_archived", "is_deleted");

-- CreateIndex
CREATE UNIQUE INDEX "trainer_profiles_owner_user_id_key" ON "trainer_profiles"("owner_user_id");

-- CreateIndex
CREATE INDEX "trainer_profiles_owner_user_id_updated_at_idx" ON "trainer_profiles"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "trainer_clients_owner_user_id_idx" ON "trainer_clients"("owner_user_id");

-- CreateIndex
CREATE INDEX "trainer_clients_owner_user_id_updated_at_idx" ON "trainer_clients"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "client_dog_access_owner_user_id_updated_at_idx" ON "client_dog_access"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "client_dog_access_dog_id_idx" ON "client_dog_access"("dog_id");

-- CreateIndex
CREATE UNIQUE INDEX "client_dog_access_trainer_client_id_dog_id_key" ON "client_dog_access"("trainer_client_id", "dog_id");

-- CreateIndex
CREATE INDEX "homeworks_owner_user_id_updated_at_idx" ON "homeworks"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "homeworks_trainer_client_id_idx" ON "homeworks"("trainer_client_id");

-- CreateIndex
CREATE INDEX "homeworks_dog_id_idx" ON "homeworks"("dog_id");

-- CreateIndex
CREATE INDEX "trainer_notes_owner_user_id_updated_at_idx" ON "trainer_notes"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "trainer_notes_trainer_client_id_idx" ON "trainer_notes"("trainer_client_id");

-- CreateIndex
CREATE INDEX "sports_owner_user_id_idx" ON "sports"("owner_user_id");

-- CreateIndex
CREATE INDEX "sports_owner_user_id_updated_at_idx" ON "sports"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "skills_exercises_owner_user_id_idx" ON "skills_exercises"("owner_user_id");

-- CreateIndex
CREATE INDEX "skills_exercises_owner_user_id_updated_at_idx" ON "skills_exercises"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "skills_exercises_dog_id_idx" ON "skills_exercises"("dog_id");

-- CreateIndex
CREATE INDEX "sc_activities_owner_user_id_idx" ON "sc_activities"("owner_user_id");

-- CreateIndex
CREATE INDEX "sc_activities_owner_user_id_updated_at_idx" ON "sc_activities"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "sc_activities_dog_id_idx" ON "sc_activities"("dog_id");

-- CreateIndex
CREATE INDEX "library_items_owner_user_id_kind_idx" ON "library_items"("owner_user_id", "kind");

-- CreateIndex
CREATE INDEX "library_items_owner_user_id_updated_at_idx" ON "library_items"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "sessions_owner_user_id_idx" ON "sessions"("owner_user_id");

-- CreateIndex
CREATE INDEX "sessions_owner_user_id_updated_at_idx" ON "sessions"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "sessions_dog_id_session_date_idx" ON "sessions"("dog_id", "session_date");

-- CreateIndex
CREATE INDEX "sessions_session_date_idx" ON "sessions"("session_date");

-- CreateIndex
CREATE INDEX "sessions_sport_id_idx" ON "sessions"("sport_id");

-- CreateIndex
CREATE INDEX "session_equipment_equipment_id_idx" ON "session_equipment"("equipment_id");

-- CreateIndex
CREATE INDEX "session_rewards_reward_id_idx" ON "session_rewards"("reward_id");

-- CreateIndex
CREATE INDEX "session_skills_skill_exercise_id_idx" ON "session_skills"("skill_exercise_id");

-- CreateIndex
CREATE INDEX "session_activities_activity_id_idx" ON "session_activities"("activity_id");

-- CreateIndex
CREATE INDEX "session_tags_tag_idx" ON "session_tags"("tag");

-- CreateIndex
CREATE INDEX "health_records_owner_user_id_idx" ON "health_records"("owner_user_id");

-- CreateIndex
CREATE INDEX "health_records_owner_user_id_updated_at_idx" ON "health_records"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "health_records_dog_id_category_recorded_at_idx" ON "health_records"("dog_id", "category", "recorded_at");

-- CreateIndex
CREATE INDEX "health_reminders_owner_user_id_updated_at_idx" ON "health_reminders"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "health_reminders_dog_id_due_at_is_completed_idx" ON "health_reminders"("dog_id", "due_at", "is_completed");

-- CreateIndex
CREATE INDEX "goals_owner_user_id_updated_at_idx" ON "goals"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "goals_dog_id_idx" ON "goals"("dog_id");

-- CreateIndex
CREATE INDEX "goals_status_idx" ON "goals"("status");

-- CreateIndex
CREATE INDEX "goals_skill_exercise_id_idx" ON "goals"("skill_exercise_id");

-- CreateIndex
CREATE INDEX "goals_sc_activity_id_idx" ON "goals"("sc_activity_id");

-- CreateIndex
CREATE INDEX "milestones_owner_user_id_updated_at_idx" ON "milestones"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "milestones_dog_id_milestone_date_idx" ON "milestones"("dog_id", "milestone_date");

-- CreateIndex
CREATE INDEX "smart_collections_owner_user_id_updated_at_idx" ON "smart_collections"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "timeline_events_owner_user_id_updated_at_idx" ON "timeline_events"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "timeline_events_dog_id_timeline_date_idx" ON "timeline_events"("dog_id", "timeline_date");

-- CreateIndex
CREATE INDEX "timeline_events_timeline_date_idx" ON "timeline_events"("timeline_date");

-- CreateIndex
CREATE UNIQUE INDEX "timeline_events_source_type_source_id_key" ON "timeline_events"("source_type", "source_id");

-- CreateIndex
CREATE INDEX "competitions_owner_user_id_updated_at_idx" ON "competitions"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "competitions_dog_id_competition_date_idx" ON "competitions"("dog_id", "competition_date");

-- CreateIndex
CREATE INDEX "competitions_sport_id_idx" ON "competitions"("sport_id");

-- CreateIndex
CREATE INDEX "competition_awards_owner_user_id_updated_at_idx" ON "competition_awards"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "competition_awards_dog_id_idx" ON "competition_awards"("dog_id");

-- CreateIndex
CREATE UNIQUE INDEX "media_cloud_storage_key_key" ON "media"("cloud_storage_key");

-- CreateIndex
CREATE INDEX "media_owner_user_id_updated_at_idx" ON "media"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "media_dog_id_idx" ON "media"("dog_id");

-- CreateIndex
CREATE INDEX "media_is_deleted_purge_scheduled_at_idx" ON "media"("is_deleted", "purge_scheduled_at");

-- CreateIndex
CREATE INDEX "media_collections_owner_user_id_updated_at_idx" ON "media_collections"("owner_user_id", "updated_at");

-- CreateIndex
CREATE INDEX "media_collections_dog_id_idx" ON "media_collections"("dog_id");

-- CreateIndex
CREATE INDEX "media_links_target_type_target_id_idx" ON "media_links"("target_type", "target_id");

-- CreateIndex
CREATE UNIQUE INDEX "media_links_media_id_target_type_target_id_key" ON "media_links"("media_id", "target_type", "target_id");

-- CreateIndex
CREATE INDEX "notifications_owner_user_id_read_at_idx" ON "notifications"("owner_user_id", "read_at");

-- CreateIndex
CREATE INDEX "notifications_delivery_state_scheduled_for_idx" ON "notifications"("delivery_state", "scheduled_for");

-- CreateIndex
CREATE INDEX "statistics_cache_owner_user_id_idx" ON "statistics_cache"("owner_user_id");

-- CreateIndex
CREATE UNIQUE INDEX "statistics_cache_owner_user_id_scope_type_scope_id_key" ON "statistics_cache"("owner_user_id", "scope_type", "scope_id");

-- CreateIndex
CREATE UNIQUE INDEX "subscriptions_original_transaction_id_key" ON "subscriptions"("original_transaction_id");

-- CreateIndex
CREATE INDEX "subscriptions_owner_user_id_status_idx" ON "subscriptions"("owner_user_id", "status");

-- CreateIndex
CREATE INDEX "entitlements_owner_user_id_is_active_idx" ON "entitlements"("owner_user_id", "is_active");

-- CreateIndex
CREATE UNIQUE INDEX "entitlements_owner_user_id_tier_key" ON "entitlements"("owner_user_id", "tier");

-- CreateIndex
CREATE UNIQUE INDEX "billing_history_external_event_id_key" ON "billing_history"("external_event_id");

-- CreateIndex
CREATE INDEX "billing_history_owner_user_id_occurred_at_idx" ON "billing_history"("owner_user_id", "occurred_at");

-- CreateIndex
CREATE UNIQUE INDEX "redeem_codes_code_hash_key" ON "redeem_codes"("code_hash");

-- CreateIndex
CREATE INDEX "sync_operations_owner_user_id_processed_at_idx" ON "sync_operations"("owner_user_id", "processed_at");

-- CreateIndex
CREATE INDEX "sync_conflicts_owner_user_id_status_idx" ON "sync_conflicts"("owner_user_id", "status");

-- CreateIndex
CREATE INDEX "sync_audit_runs_owner_user_id_started_at_idx" ON "sync_audit_runs"("owner_user_id", "started_at");

-- CreateIndex
CREATE INDEX "audit_logs_actor_user_id_created_at_idx" ON "audit_logs"("actor_user_id", "created_at");

-- CreateIndex
CREATE INDEX "audit_logs_resource_type_resource_id_idx" ON "audit_logs"("resource_type", "resource_id");

-- CreateIndex
CREATE INDEX "audit_logs_action_created_at_idx" ON "audit_logs"("action", "created_at");

-- CreateIndex
CREATE INDEX "data_export_jobs_owner_user_id_created_at_idx" ON "data_export_jobs"("owner_user_id", "created_at");

-- CreateIndex
CREATE INDEX "data_export_jobs_status_expires_at_idx" ON "data_export_jobs"("status", "expires_at");

-- AddForeignKey
ALTER TABLE "trusted_devices" ADD CONSTRAINT "trusted_devices_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "auth_tokens" ADD CONSTRAINT "auth_tokens_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "dogs" ADD CONSTRAINT "dogs_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "trainer_profiles" ADD CONSTRAINT "trainer_profiles_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "trainer_clients" ADD CONSTRAINT "trainer_clients_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "client_dog_access" ADD CONSTRAINT "client_dog_access_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "client_dog_access" ADD CONSTRAINT "client_dog_access_trainer_client_id_fkey" FOREIGN KEY ("trainer_client_id") REFERENCES "trainer_clients"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "client_dog_access" ADD CONSTRAINT "client_dog_access_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "homeworks" ADD CONSTRAINT "homeworks_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "homeworks" ADD CONSTRAINT "homeworks_trainer_client_id_fkey" FOREIGN KEY ("trainer_client_id") REFERENCES "trainer_clients"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "trainer_notes" ADD CONSTRAINT "trainer_notes_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "trainer_notes" ADD CONSTRAINT "trainer_notes_trainer_client_id_fkey" FOREIGN KEY ("trainer_client_id") REFERENCES "trainer_clients"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sports" ADD CONSTRAINT "sports_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "skills_exercises" ADD CONSTRAINT "skills_exercises_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "skills_exercises" ADD CONSTRAINT "skills_exercises_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sc_activities" ADD CONSTRAINT "sc_activities_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sc_activities" ADD CONSTRAINT "sc_activities_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "library_items" ADD CONSTRAINT "library_items_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sessions" ADD CONSTRAINT "sessions_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sessions" ADD CONSTRAINT "sessions_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sessions" ADD CONSTRAINT "sessions_sport_id_fkey" FOREIGN KEY ("sport_id") REFERENCES "sports"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "dog_sports" ADD CONSTRAINT "dog_sports_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "dog_sports" ADD CONSTRAINT "dog_sports_sport_id_fkey" FOREIGN KEY ("sport_id") REFERENCES "sports"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sport_skills" ADD CONSTRAINT "sport_skills_sport_id_fkey" FOREIGN KEY ("sport_id") REFERENCES "sports"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sport_skills" ADD CONSTRAINT "sport_skills_skill_exercise_id_fkey" FOREIGN KEY ("skill_exercise_id") REFERENCES "skills_exercises"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "session_equipment" ADD CONSTRAINT "session_equipment_session_id_fkey" FOREIGN KEY ("session_id") REFERENCES "sessions"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "session_equipment" ADD CONSTRAINT "session_equipment_equipment_id_fkey" FOREIGN KEY ("equipment_id") REFERENCES "library_items"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "session_rewards" ADD CONSTRAINT "session_rewards_session_id_fkey" FOREIGN KEY ("session_id") REFERENCES "sessions"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "session_rewards" ADD CONSTRAINT "session_rewards_reward_id_fkey" FOREIGN KEY ("reward_id") REFERENCES "library_items"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "session_skills" ADD CONSTRAINT "session_skills_session_id_fkey" FOREIGN KEY ("session_id") REFERENCES "sessions"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "session_skills" ADD CONSTRAINT "session_skills_skill_exercise_id_fkey" FOREIGN KEY ("skill_exercise_id") REFERENCES "skills_exercises"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "session_activities" ADD CONSTRAINT "session_activities_session_id_fkey" FOREIGN KEY ("session_id") REFERENCES "sessions"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "session_activities" ADD CONSTRAINT "session_activities_activity_id_fkey" FOREIGN KEY ("activity_id") REFERENCES "sc_activities"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "session_tags" ADD CONSTRAINT "session_tags_session_id_fkey" FOREIGN KEY ("session_id") REFERENCES "sessions"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "health_records" ADD CONSTRAINT "health_records_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "health_records" ADD CONSTRAINT "health_records_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "health_reminders" ADD CONSTRAINT "health_reminders_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "health_reminders" ADD CONSTRAINT "health_reminders_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "goals" ADD CONSTRAINT "goals_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "goals" ADD CONSTRAINT "goals_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "goals" ADD CONSTRAINT "goals_skill_exercise_id_fkey" FOREIGN KEY ("skill_exercise_id") REFERENCES "skills_exercises"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "goals" ADD CONSTRAINT "goals_sc_activity_id_fkey" FOREIGN KEY ("sc_activity_id") REFERENCES "sc_activities"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "milestones" ADD CONSTRAINT "milestones_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "milestones" ADD CONSTRAINT "milestones_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "smart_collections" ADD CONSTRAINT "smart_collections_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "timeline_events" ADD CONSTRAINT "timeline_events_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "timeline_events" ADD CONSTRAINT "timeline_events_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "competitions" ADD CONSTRAINT "competitions_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "competitions" ADD CONSTRAINT "competitions_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "competitions" ADD CONSTRAINT "competitions_sport_id_fkey" FOREIGN KEY ("sport_id") REFERENCES "sports"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "competition_awards" ADD CONSTRAINT "competition_awards_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "competition_awards" ADD CONSTRAINT "competition_awards_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "competition_awards" ADD CONSTRAINT "competition_awards_competition_id_fkey" FOREIGN KEY ("competition_id") REFERENCES "competitions"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "media" ADD CONSTRAINT "media_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "media" ADD CONSTRAINT "media_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "media_collections" ADD CONSTRAINT "media_collections_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "media_collections" ADD CONSTRAINT "media_collections_dog_id_fkey" FOREIGN KEY ("dog_id") REFERENCES "dogs"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "media_links" ADD CONSTRAINT "media_links_media_id_fkey" FOREIGN KEY ("media_id") REFERENCES "media"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "notifications" ADD CONSTRAINT "notifications_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "statistics_cache" ADD CONSTRAINT "statistics_cache_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "subscriptions" ADD CONSTRAINT "subscriptions_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "entitlements" ADD CONSTRAINT "entitlements_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "billing_history" ADD CONSTRAINT "billing_history_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sync_operations" ADD CONSTRAINT "sync_operations_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sync_conflicts" ADD CONSTRAINT "sync_conflicts_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sync_audit_runs" ADD CONSTRAINT "sync_audit_runs_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "data_export_jobs" ADD CONSTRAINT "data_export_jobs_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "accounts"("id") ON DELETE CASCADE ON UPDATE CASCADE;

