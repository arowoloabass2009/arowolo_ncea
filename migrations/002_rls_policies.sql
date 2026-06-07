-- ============================================================
-- AROWOLO NCEA MATHEMATICS — Migration 002: Row Level Security
-- Run AFTER 001_initial_schema.sql
-- ============================================================

-- ── Enable RLS on all tables ──────────────────────────────
ALTER TABLE public.profiles         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.students         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.kyc_records      ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.maths_topics     ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.contact_messages ENABLE ROW LEVEL SECURITY;

-- ── Helper: is the current user an admin or teacher? ──────
CREATE OR REPLACE FUNCTION public.is_staff()
RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id   = auth.uid()
    AND   role IN ('admin', 'teacher')
  );
$$;

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id   = auth.uid()
    AND   role = 'admin'
  );
$$;

-- ============================================================
-- POLICIES: profiles
-- ============================================================
DROP POLICY IF EXISTS "profiles_select_own"   ON public.profiles;
DROP POLICY IF EXISTS "profiles_select_staff" ON public.profiles;
DROP POLICY IF EXISTS "profiles_insert_own"   ON public.profiles;
DROP POLICY IF EXISTS "profiles_update_own"   ON public.profiles;
DROP POLICY IF EXISTS "profiles_delete_admin" ON public.profiles;

-- Any authenticated user can view their own profile
CREATE POLICY "profiles_select_own"
  ON public.profiles FOR SELECT
  USING (id = auth.uid());

-- Staff (teachers + admins) can view all profiles
CREATE POLICY "profiles_select_staff"
  ON public.profiles FOR SELECT
  USING (public.is_staff());

-- Users can insert their own profile (DB trigger also does this)
CREATE POLICY "profiles_insert_own"
  ON public.profiles FOR INSERT
  WITH CHECK (id = auth.uid());

-- Users can update their own profile
CREATE POLICY "profiles_update_own"
  ON public.profiles FOR UPDATE
  USING (id = auth.uid())
  WITH CHECK (id = auth.uid());

-- Only admins can delete profiles
CREATE POLICY "profiles_delete_admin"
  ON public.profiles FOR DELETE
  USING (public.is_admin());

-- ============================================================
-- POLICIES: students
-- ============================================================
DROP POLICY IF EXISTS "students_select_own"   ON public.students;
DROP POLICY IF EXISTS "students_select_staff" ON public.students;
DROP POLICY IF EXISTS "students_insert_own"   ON public.students;
DROP POLICY IF EXISTS "students_update_own"   ON public.students;

CREATE POLICY "students_select_own"
  ON public.students FOR SELECT
  USING (profile_id = auth.uid());

CREATE POLICY "students_select_staff"
  ON public.students FOR SELECT
  USING (public.is_staff());

CREATE POLICY "students_insert_own"
  ON public.students FOR INSERT
  WITH CHECK (profile_id = auth.uid());

CREATE POLICY "students_update_own"
  ON public.students FOR UPDATE
  USING (profile_id = auth.uid());

-- Staff can update any student record (e.g. teacher marking)
CREATE POLICY "students_update_staff"
  ON public.students FOR UPDATE
  USING (public.is_staff());

-- ============================================================
-- POLICIES: kyc_records
-- ============================================================
DROP POLICY IF EXISTS "kyc_select_own"   ON public.kyc_records;
DROP POLICY IF EXISTS "kyc_select_staff" ON public.kyc_records;
DROP POLICY IF EXISTS "kyc_upsert_own"   ON public.kyc_records;
DROP POLICY IF EXISTS "kyc_update_staff" ON public.kyc_records;

CREATE POLICY "kyc_select_own"
  ON public.kyc_records FOR SELECT
  USING (profile_id = auth.uid());

CREATE POLICY "kyc_select_staff"
  ON public.kyc_records FOR SELECT
  USING (public.is_staff());

CREATE POLICY "kyc_upsert_own"
  ON public.kyc_records FOR INSERT
  WITH CHECK (profile_id = auth.uid());

CREATE POLICY "kyc_update_own"
  ON public.kyc_records FOR UPDATE
  USING (profile_id = auth.uid());

-- Staff can update KYC status (review / approve / reject)
CREATE POLICY "kyc_update_staff"
  ON public.kyc_records FOR UPDATE
  USING (public.is_staff());

-- ============================================================
-- POLICIES: maths_topics  (public read, admin write)
-- ============================================================
DROP POLICY IF EXISTS "topics_read_all"     ON public.maths_topics;
DROP POLICY IF EXISTS "topics_write_admin"  ON public.maths_topics;

-- All authenticated users can read topics
CREATE POLICY "topics_read_all"
  ON public.maths_topics FOR SELECT
  USING (auth.role() = 'authenticated' AND is_active = true);

-- Only admins can manage topics
CREATE POLICY "topics_insert_admin"
  ON public.maths_topics FOR INSERT
  WITH CHECK (public.is_admin());

CREATE POLICY "topics_update_admin"
  ON public.maths_topics FOR UPDATE
  USING (public.is_admin());

-- ============================================================
-- POLICIES: student_progress
-- ============================================================
DROP POLICY IF EXISTS "progress_select_own"   ON public.student_progress;
DROP POLICY IF EXISTS "progress_select_staff" ON public.student_progress;
DROP POLICY IF EXISTS "progress_insert_own"   ON public.student_progress;

CREATE POLICY "progress_select_own"
  ON public.student_progress FOR SELECT
  USING (student_id = auth.uid());

-- Teachers / admins see all progress
CREATE POLICY "progress_select_staff"
  ON public.student_progress FOR SELECT
  USING (public.is_staff());

CREATE POLICY "progress_insert_own"
  ON public.student_progress FOR INSERT
  WITH CHECK (student_id = auth.uid());

CREATE POLICY "progress_update_own"
  ON public.student_progress FOR UPDATE
  USING (student_id = auth.uid());

-- ============================================================
-- POLICIES: contact_messages  (public insert, staff read)
-- ============================================================
DROP POLICY IF EXISTS "contact_insert_open"  ON public.contact_messages;
DROP POLICY IF EXISTS "contact_select_staff" ON public.contact_messages;

-- Anyone (even unauthenticated) can submit a contact message
CREATE POLICY "contact_insert_open"
  ON public.contact_messages FOR INSERT
  WITH CHECK (true);

-- Only staff can read messages
CREATE POLICY "contact_select_staff"
  ON public.contact_messages FOR SELECT
  USING (public.is_staff());

-- ============================================================
-- STORAGE: kyc-documents bucket (create if not exists)
-- ============================================================
INSERT INTO storage.buckets (id, name, public)
VALUES ('kyc-documents', 'kyc-documents', false)
ON CONFLICT (id) DO NOTHING;

-- Users can upload to their own folder (UID as prefix)
DROP POLICY IF EXISTS "kyc_storage_insert"  ON storage.objects;
DROP POLICY IF EXISTS "kyc_storage_select"  ON storage.objects;
DROP POLICY IF EXISTS "kyc_storage_admin"   ON storage.objects;

CREATE POLICY "kyc_storage_insert"
  ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id = 'kyc-documents'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "kyc_storage_select"
  ON storage.objects FOR SELECT
  USING (
    bucket_id = 'kyc-documents'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

-- Staff can access all KYC documents
CREATE POLICY "kyc_storage_staff"
  ON storage.objects FOR SELECT
  USING (
    bucket_id = 'kyc-documents'
    AND public.is_staff()
  );
