-- Production completion migration: Google Sign-In, Change Email tokens, and pg_trgm typo-tolerant search indexes.
CREATE EXTENSION IF NOT EXISTS pg_trgm;

ALTER TYPE "AuthTokenPurpose" ADD VALUE IF NOT EXISTS 'EMAIL_CHANGE';
ALTER TYPE "ExportJobStatus" ADD VALUE IF NOT EXISTS 'CANCELLED';

ALTER TABLE "auth_tokens" ADD COLUMN IF NOT EXISTS "pending_email" VARCHAR(255);

ALTER TABLE "accounts" ADD COLUMN IF NOT EXISTS "google_subject_id" VARCHAR(255);
CREATE UNIQUE INDEX IF NOT EXISTS "accounts_google_subject_id_key" ON "accounts"("google_subject_id");

CREATE INDEX IF NOT EXISTS "dogs_name_trgm_idx" ON "dogs" USING GIN ("name" gin_trgm_ops);
CREATE INDEX IF NOT EXISTS "dogs_breed_trgm_idx" ON "dogs" USING GIN ("breed" gin_trgm_ops);
CREATE INDEX IF NOT EXISTS "sessions_name_trgm_idx" ON "sessions" USING GIN ("name" gin_trgm_ops);
CREATE INDEX IF NOT EXISTS "sessions_notes_trgm_idx" ON "sessions" USING GIN ("notes" gin_trgm_ops);
CREATE INDEX IF NOT EXISTS "skills_exercises_name_trgm_idx" ON "skills_exercises" USING GIN ("name" gin_trgm_ops);
CREATE INDEX IF NOT EXISTS "skills_exercises_desc_trgm_idx" ON "skills_exercises" USING GIN ("description" gin_trgm_ops);
CREATE INDEX IF NOT EXISTS "sc_activities_name_trgm_idx" ON "sc_activities" USING GIN ("name" gin_trgm_ops);
CREATE INDEX IF NOT EXISTS "goals_title_trgm_idx" ON "goals" USING GIN ("title" gin_trgm_ops);
CREATE INDEX IF NOT EXISTS "health_records_title_trgm_idx" ON "health_records" USING GIN ("title" gin_trgm_ops);
CREATE INDEX IF NOT EXISTS "health_records_notes_trgm_idx" ON "health_records" USING GIN ("notes" gin_trgm_ops);
CREATE INDEX IF NOT EXISTS "trainer_clients_name_trgm_idx" ON "trainer_clients" USING GIN ("name" gin_trgm_ops);
