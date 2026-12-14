-- Supabase Auth is the sole password authority. Keeping password-derived data in
-- public.users unnecessarily exposes credentials to the Data API.
ALTER TABLE public.users
  DROP COLUMN IF EXISTS current_password,
  DROP COLUMN IF EXISTS hashed_password;
