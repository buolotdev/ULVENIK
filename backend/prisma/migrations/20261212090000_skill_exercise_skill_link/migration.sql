-- Link an exercise to its parent skill so web and mobile show the same hierarchy.
ALTER TABLE "skills_exercises" ADD COLUMN "skill_id" UUID;
