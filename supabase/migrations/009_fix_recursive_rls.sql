-- users のRLSポリシーから users 自身を参照すると無限再帰になるため、
-- SECURITY DEFINER関数でログインユーザーの所属店舗・権限を安全に取得する。
CREATE OR REPLACE FUNCTION public.current_user_store_id()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT store_id
  FROM public.users
  WHERE uid = (SELECT auth.uid())
$$;

CREATE OR REPLACE FUNCTION public.current_user_is_master()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE((
    SELECT role = 'master'
    FROM public.users
    WHERE uid = (SELECT auth.uid())
  ), false)
$$;

REVOKE ALL ON FUNCTION public.current_user_store_id() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.current_user_is_master() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.current_user_store_id() TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.current_user_is_master() TO anon, authenticated;

DROP POLICY IF EXISTS "stores_select" ON stores;
DROP POLICY IF EXISTS "stores_update" ON stores;
CREATE POLICY "stores_select" ON stores FOR SELECT
  USING (store_id = public.current_user_store_id());
CREATE POLICY "stores_update" ON stores FOR UPDATE
  USING (
    admin_uid = (SELECT auth.uid())
    OR (public.current_user_is_master() AND store_id = public.current_user_store_id())
  )
  WITH CHECK (
    admin_uid = (SELECT auth.uid())
    OR (public.current_user_is_master() AND store_id = public.current_user_store_id())
  );

DROP POLICY IF EXISTS "users_select" ON users;
DROP POLICY IF EXISTS "users_insert" ON users;
DROP POLICY IF EXISTS "users_update" ON users;
DROP POLICY IF EXISTS "users_delete" ON users;
CREATE POLICY "users_select" ON users FOR SELECT
  USING (uid = (SELECT auth.uid()) OR store_id = public.current_user_store_id());
CREATE POLICY "users_insert" ON users FOR INSERT
  WITH CHECK (
    uid = (SELECT auth.uid())
    OR (public.current_user_is_master() AND store_id = public.current_user_store_id())
  );
CREATE POLICY "users_update" ON users FOR UPDATE
  USING (
    uid = (SELECT auth.uid())
    OR (public.current_user_is_master() AND store_id = public.current_user_store_id())
  )
  WITH CHECK (
    uid = (SELECT auth.uid())
    OR (public.current_user_is_master() AND store_id = public.current_user_store_id())
  );
CREATE POLICY "users_delete" ON users FOR DELETE
  USING (public.current_user_is_master() AND store_id = public.current_user_store_id());

DROP POLICY IF EXISTS "shifts_select" ON shifts;
DROP POLICY IF EXISTS "shifts_insert" ON shifts;
DROP POLICY IF EXISTS "shifts_update" ON shifts;
DROP POLICY IF EXISTS "shifts_delete" ON shifts;
CREATE POLICY "shifts_select" ON shifts FOR SELECT
  USING (store_id = public.current_user_store_id());
CREATE POLICY "shifts_insert" ON shifts FOR INSERT
  WITH CHECK (store_id = public.current_user_store_id());
CREATE POLICY "shifts_update" ON shifts FOR UPDATE
  USING (
    user_id = (SELECT auth.uid())::text
    OR (public.current_user_is_master() AND store_id = public.current_user_store_id())
  )
  WITH CHECK (store_id = public.current_user_store_id());
CREATE POLICY "shifts_delete" ON shifts FOR DELETE
  USING (
    user_id = (SELECT auth.uid())::text
    OR (public.current_user_is_master() AND store_id = public.current_user_store_id())
  );

DROP POLICY IF EXISTS "settings_store_access" ON settings;
CREATE POLICY "settings_store_access" ON settings FOR ALL
  USING (store_id = public.current_user_store_id())
  WITH CHECK (store_id = public.current_user_store_id());

DROP POLICY IF EXISTS "logs_store_access" ON shift_change_logs;
CREATE POLICY "logs_store_access" ON shift_change_logs FOR ALL
  USING (store_id = public.current_user_store_id())
  WITH CHECK (store_id = public.current_user_store_id());

DROP POLICY IF EXISTS "submission_periods_store_access" ON shift_submission_periods;
CREATE POLICY "submission_periods_store_access" ON shift_submission_periods FOR ALL
  USING (store_id = public.current_user_store_id())
  WITH CHECK (store_id = public.current_user_store_id());

DROP POLICY IF EXISTS "submissions_store_access" ON shift_submissions;
CREATE POLICY "submissions_store_access" ON shift_submissions FOR ALL
  USING (store_id = public.current_user_store_id())
  WITH CHECK (store_id = public.current_user_store_id());

DROP POLICY IF EXISTS "confirmations_store_access" ON shift_confirmations;
CREATE POLICY "confirmations_store_access" ON shift_confirmations FOR ALL
  USING (store_id = public.current_user_store_id())
  WITH CHECK (store_id = public.current_user_store_id());

DROP POLICY IF EXISTS "time_segment_types_access" ON time_segment_types;
CREATE POLICY "time_segment_types_access" ON time_segment_types FOR ALL
  USING (store_id = public.current_user_store_id())
  WITH CHECK (store_id = public.current_user_store_id());

DROP POLICY IF EXISTS "reports_access" ON reports;
CREATE POLICY "reports_access" ON reports FOR ALL
  USING (
    EXISTS (
      SELECT 1
      FROM shifts
      WHERE shifts.id = reports.shift_id
        AND shifts.store_id = public.current_user_store_id()
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM shifts
      WHERE shifts.id = reports.shift_id
        AND shifts.store_id = public.current_user_store_id()
    )
  );
