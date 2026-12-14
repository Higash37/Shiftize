-- Prevent authenticated users from joining arbitrary stores or elevating themselves
-- to the master role through direct Data API calls.

CREATE OR REPLACE FUNCTION public.is_current_user_store_admin(target_store_id TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.stores
    WHERE store_id = target_store_id
      AND admin_uid = (SELECT auth.uid())
  )
$$;

REVOKE ALL ON FUNCTION public.is_current_user_store_admin(TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_current_user_store_admin(TEXT) TO authenticated;

DROP POLICY IF EXISTS "stores_insert" ON public.stores;
CREATE POLICY "stores_insert" ON public.stores
  FOR INSERT TO authenticated
  WITH CHECK (admin_uid = (SELECT auth.uid()));

DROP POLICY IF EXISTS "users_insert" ON public.users;
CREATE POLICY "users_insert" ON public.users
  FOR INSERT TO authenticated
  WITH CHECK (
    (
      public.current_user_is_master()
      AND store_id = public.current_user_store_id()
    )
    OR (
      uid = (SELECT auth.uid())
      AND role = 'master'
      AND public.is_current_user_store_admin(store_id)
    )
  );

DROP POLICY IF EXISTS "users_update" ON public.users;
CREATE POLICY "users_update" ON public.users
  FOR UPDATE TO authenticated
  USING (
    uid = (SELECT auth.uid())
    OR (
      public.current_user_is_master()
      AND store_id = public.current_user_store_id()
    )
  )
  WITH CHECK (store_id = public.current_user_store_id());

CREATE OR REPLACE FUNCTION public.enforce_users_protected_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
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

DROP TRIGGER IF EXISTS protect_users_authorization ON public.users;
CREATE TRIGGER protect_users_authorization
  BEFORE UPDATE ON public.users
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_users_protected_fields();
