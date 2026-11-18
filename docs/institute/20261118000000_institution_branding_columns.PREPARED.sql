-- INSTITUTION BRANDING COLUMNS — PREPARED, NOT APPLIED
-- Copied out of supabase/migrations so CI/staging cannot auto-apply it.
-- Runtime branding uses agent_profiles.regulatory_metadata.branding.
-- Apply only with explicit database authorization.

BEGIN;

ALTER TABLE public.agent_profiles
  ADD COLUMN IF NOT EXISTS primary_color text,
  ADD COLUMN IF NOT EXISTS secondary_color text,
  ADD COLUMN IF NOT EXISTS accent_color text,
  ADD COLUMN IF NOT EXISTS branding_enabled boolean DEFAULT false;

ALTER TABLE public.agents
  ADD COLUMN IF NOT EXISTS primary_color text,
  ADD COLUMN IF NOT EXISTS branding_enabled boolean DEFAULT false;

COMMIT;
