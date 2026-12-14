-- The authorization trigger must inspect the caller's database role.
-- SECURITY DEFINER changes current_user to the function owner and would bypass
-- the checks for every caller, so run this trigger with invoker privileges.
CREATE OR REPLACE FUNCTION public.enforce_users_protected_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
  IF current_user IN ('postgres', 'service_role', 'supabase_admin')
     OR COALESCE((SELECT auth.jwt() ->> 'role'), '') = 'service_role' THEN
    RETURN NEW;
  END IF;

  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF OLD.uid = (SELECT auth.uid()) THEN
    IF NEW.uid IS DISTINCT FROM OLD.uid
       OR NEW.role IS DISTINCT FROM OLD.role
       OR NEW.store_id IS DISTINCT FROM OLD.store_id
       OR NEW.is_active IS DISTINCT FROM OLD.is_active
       OR NEW.deleted IS DISTINCT FROM OLD.deleted THEN
      RAISE EXCEPTION 'Protected user fields cannot be changed by the account owner';
    END IF;
  ELSIF NOT public.current_user_is_master()
        OR OLD.store_id IS DISTINCT FROM public.current_user_store_id()
        OR NEW.store_id IS DISTINCT FROM public.current_user_store_id() THEN
    RAISE EXCEPTION 'Only a master in the same store can manage this user';
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.enforce_users_protected_fields() FROM PUBLIC, anon, authenticated;
