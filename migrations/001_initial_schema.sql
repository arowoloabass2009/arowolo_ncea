-- ============================================================
-- AROWOLO NCEA MATHEMATICS — Migration 001: Full Schema
-- New Zealand NCEA Curriculum Platform
--
-- HOW TO RUN:
--   1. Go to https://supabase.com/dashboard → your project
--   2. Click "SQL Editor" in the left sidebar
--   3. Paste this entire file and click "Run"
-- ============================================================

-- Extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";   -- enables fast full-text search

-- ============================================================
-- TABLE: profiles  (student / parent / teacher accounts)
-- ============================================================
CREATE TABLE IF NOT EXISTS public.profiles (
  id            UUID        PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  first_name    TEXT        NOT NULL DEFAULT '',
  last_name     TEXT        NOT NULL DEFAULT '',
  email         TEXT        NOT NULL,
  phone         TEXT,
  role          TEXT        NOT NULL DEFAULT 'student'
                            CHECK (role IN ('student','parent','teacher','admin')),
  level         TEXT        CHECK (level IN ('junior','ncea1','ncea2','ncea3','scholarship')),
  school        TEXT,
  region        TEXT,
  year_group    TEXT,
  avatar_url    TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(email)
);

CREATE INDEX IF NOT EXISTS idx_profiles_email     ON public.profiles (email);
CREATE INDEX IF NOT EXISTS idx_profiles_role      ON public.profiles (role);
CREATE INDEX IF NOT EXISTS idx_profiles_level     ON public.profiles (level);
CREATE INDEX IF NOT EXISTS idx_profiles_region    ON public.profiles (region);
CREATE INDEX IF NOT EXISTS idx_profiles_created   ON public.profiles (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_profiles_name_trgm ON public.profiles
  USING gin ((first_name || ' ' || last_name) gin_trgm_ops);

-- ============================================================
-- TABLE: students  (extended academic profile)
-- ============================================================
CREATE TABLE IF NOT EXISTS public.students (
  id               UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
  profile_id       UUID        NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  level            TEXT        NOT NULL
                               CHECK (level IN ('junior','ncea1','ncea2','ncea3','scholarship')),
  school           TEXT,
  teacher_name     TEXT,
  previous_result  TEXT        CHECK (previous_result IN ('not_achieved','achieved','merit','excellence','none')),
  target_level     TEXT        CHECK (target_level IN ('achieved','merit','excellence','scholarship')),
  achievement_level TEXT       CHECK (achievement_level IN ('not_achieved','achieved','merit','excellence')),
  progress_score   INTEGER     NOT NULL DEFAULT 0
                               CHECK (progress_score BETWEEN 0 AND 100),
  streak_days      INTEGER     NOT NULL DEFAULT 0,
  questions_answered INTEGER   NOT NULL DEFAULT 0,
  accuracy_pct     NUMERIC(5,2) NOT NULL DEFAULT 0,
  status           TEXT        NOT NULL DEFAULT 'active'
                               CHECK (status IN ('active','inactive','pending')),
  enrolled_at      DATE        NOT NULL DEFAULT CURRENT_DATE,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(profile_id)
);

CREATE INDEX IF NOT EXISTS idx_students_profile   ON public.students (profile_id);
CREATE INDEX IF NOT EXISTS idx_students_level     ON public.students (level);
CREATE INDEX IF NOT EXISTS idx_students_status    ON public.students (status);
CREATE INDEX IF NOT EXISTS idx_students_score     ON public.students (progress_score);
CREATE INDEX IF NOT EXISTS idx_students_achieve   ON public.students (achievement_level);
CREATE INDEX IF NOT EXISTS idx_students_created   ON public.students (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_students_lvl_stat  ON public.students (level, status);

-- ============================================================
-- TABLE: kyc_records  (learning profile / identity verification)
-- ============================================================
CREATE TABLE IF NOT EXISTS public.kyc_records (
  id                UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
  profile_id        UUID        NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  -- Section 1: Personal Details
  first_name        TEXT,
  last_name         TEXT,
  date_of_birth     DATE,
  region            TEXT,
  gender            TEXT,
  ethnicity         TEXT,
  -- Section 2: Academic Profile
  ncea_level        TEXT        CHECK (ncea_level IN ('junior_y9','junior_y10','ncea1','ncea2','ncea3','scholarship')),
  school_name       TEXT,
  teacher_name      TEXT,
  previous_result   TEXT,
  study_hours       TEXT,
  strands           TEXT[],       -- array of selected maths strands
  -- Section 3: Identity Document
  id_type           TEXT        CHECK (id_type IN ('passport','drivers','birth_cert','kiwiaccess')),
  id_number         TEXT,
  id_front_url      TEXT,
  id_back_url       TEXT,
  -- Section 4: Learning Goals
  target_level      TEXT        CHECK (target_level IN ('achieved','merit','excellence','scholarship')),
  goal_score        INTEGER,
  goal_challenge    TEXT,
  goal_referral     TEXT,
  goal_notes        TEXT,
  -- Status tracking
  status            TEXT        NOT NULL DEFAULT 'pending'
                                CHECK (status IN ('pending','under_review','verified','rejected')),
  submitted_at      TIMESTAMPTZ,
  reviewed_at       TIMESTAMPTZ,
  reviewer_notes    TEXT,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(profile_id)
);

CREATE INDEX IF NOT EXISTS idx_kyc_profile    ON public.kyc_records (profile_id);
CREATE INDEX IF NOT EXISTS idx_kyc_status     ON public.kyc_records (status);
CREATE INDEX IF NOT EXISTS idx_kyc_submitted  ON public.kyc_records (submitted_at DESC NULLS LAST);
CREATE INDEX IF NOT EXISTS idx_kyc_level      ON public.kyc_records (ncea_level);

-- ============================================================
-- TABLE: maths_topics
-- ============================================================
CREATE TABLE IF NOT EXISTS public.maths_topics (
  id              UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
  title           TEXT        NOT NULL,
  strand          TEXT        NOT NULL
                              CHECK (strand IN ('algebra','statistics','geometry','calculus','number','trigonometry')),
  level           TEXT        NOT NULL
                              CHECK (level IN ('junior','ncea1','ncea2','ncea3','scholarship')),
  standard_code   TEXT,         -- e.g. AS91261
  standard_title  TEXT,
  credits         INTEGER,
  assessment_type TEXT        CHECK (assessment_type IN ('internal','external')),
  question_count  INTEGER     NOT NULL DEFAULT 0,
  difficulty      TEXT        NOT NULL DEFAULT 'medium'
                              CHECK (difficulty IN ('easy','medium','hard','excellence')),
  is_active       BOOLEAN     NOT NULL DEFAULT true,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_topics_strand  ON public.maths_topics (strand);
CREATE INDEX IF NOT EXISTS idx_topics_level   ON public.maths_topics (level);
CREATE INDEX IF NOT EXISTS idx_topics_active  ON public.maths_topics (is_active);
CREATE INDEX IF NOT EXISTS idx_topics_std     ON public.maths_topics (standard_code);

-- ============================================================
-- TABLE: student_progress  (per-topic progress per student)
-- ============================================================
CREATE TABLE IF NOT EXISTS public.student_progress (
  id               UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
  student_id       UUID        NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  topic_id         UUID        REFERENCES public.maths_topics(id) ON DELETE SET NULL,
  topic            TEXT        NOT NULL,
  strand           TEXT        NOT NULL,
  score            NUMERIC(5,2) NOT NULL DEFAULT 0 CHECK (score BETWEEN 0 AND 100),
  questions_done   INTEGER     NOT NULL DEFAULT 0,
  correct_answers  INTEGER     NOT NULL DEFAULT 0,
  time_spent_mins  INTEGER     NOT NULL DEFAULT 0,
  achievement      TEXT        CHECK (achievement IN ('not_achieved','achieved','merit','excellence')),
  last_activity    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_progress_student   ON public.student_progress (student_id);
CREATE INDEX IF NOT EXISTS idx_progress_topic     ON public.student_progress (topic_id);
CREATE INDEX IF NOT EXISTS idx_progress_strand    ON public.student_progress (strand);
CREATE INDEX IF NOT EXISTS idx_progress_activity  ON public.student_progress (last_activity DESC);
CREATE INDEX IF NOT EXISTS idx_progress_achieve   ON public.student_progress (achievement);

-- ============================================================
-- TABLE: contact_messages
-- ============================================================
CREATE TABLE IF NOT EXISTS public.contact_messages (
  id          UUID        PRIMARY KEY DEFAULT uuid_generate_v4(),
  first_name  TEXT        NOT NULL,
  last_name   TEXT        NOT NULL,
  email       TEXT        NOT NULL,
  role        TEXT,
  subject     TEXT        NOT NULL,
  message     TEXT        NOT NULL,
  status      TEXT        NOT NULL DEFAULT 'unread'
                          CHECK (status IN ('unread','read','replied')),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_contact_email   ON public.contact_messages (email);
CREATE INDEX IF NOT EXISTS idx_contact_status  ON public.contact_messages (status);
CREATE INDEX IF NOT EXISTS idx_contact_created ON public.contact_messages (created_at DESC);

-- ============================================================
-- SEED: maths_topics (key NCEA Level 2 topics)
-- ============================================================
INSERT INTO public.maths_topics
  (title, strand, level, standard_code, standard_title, credits, assessment_type, question_count, difficulty)
VALUES
  ('Quadratic Functions',        'algebra',    'ncea2', 'AS91261', 'Apply algebraic methods',        4, 'external', 45, 'medium'),
  ('Simultaneous Equations',     'algebra',    'ncea2', 'AS91261', 'Apply algebraic methods',        4, 'external', 30, 'medium'),
  ('Exponential Functions',      'algebra',    'ncea2', 'AS91261', 'Apply algebraic methods',        4, 'external', 28, 'hard'),
  ('Bivariate Data Analysis',    'statistics', 'ncea2', 'AS91264', 'Statistical inference',          4, 'internal', 35, 'hard'),
  ('Probability Methods',        'statistics', 'ncea2', 'AS91267', 'Apply probability methods',      4, 'external', 40, 'medium'),
  ('Normal Distribution',        'statistics', 'ncea3', 'AS91580', 'Investigate chance situations',  4, 'external', 32, 'hard'),
  ('Sine & Cosine Rules',        'trigonometry','ncea2','AS91259', 'Apply trigonometric methods',    3, 'internal', 38, 'medium'),
  ('Right-Angled Triangles',     'trigonometry','ncea1','AS91032', 'Apply right-angled triangles',   3, 'external', 30, 'easy'),
  ('Differentiation',            'calculus',   'ncea2', 'AS91262', 'Apply calculus methods',         5, 'external', 50, 'hard'),
  ('Integration',                'calculus',   'ncea3', 'AS91579', 'Apply integration methods',      6, 'external', 44, 'excellence'),
  ('Rates of Change',            'calculus',   'ncea2', 'AS91262', 'Apply calculus methods',         5, 'external', 28, 'hard'),
  ('Linear Equations',           'algebra',    'ncea1', 'AS91027', 'Apply algebraic procedures',     4, 'external', 40, 'easy'),
  ('Fractions & Percentages',    'number',     'junior','',        'Junior number',                  0, 'internal', 50, 'easy'),
  ('Geometric Reasoning',        'geometry',   'ncea1', 'AS91031', 'Apply geometric reasoning',      4, 'external', 35, 'medium'),
  ('Volume & Surface Area',      'geometry',   'junior','',        'Junior measurement',             0, 'internal', 30, 'easy'),
  ('Scholarship Calculus',       'calculus',   'scholarship','',   'NZ Scholarship Mathematics',     0, 'external', 20, 'excellence')
ON CONFLICT DO NOTHING;

-- ============================================================
-- SEED: sample student data
-- ============================================================
-- NOTE: Profile IDs must match real auth.users after sign-up.
-- This seed is for development reference only.

-- ============================================================
-- FUNCTION: auto-update updated_at
-- ============================================================
CREATE OR REPLACE FUNCTION public.handle_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END; $$;

DROP TRIGGER IF EXISTS trg_profiles_upd    ON public.profiles;
CREATE TRIGGER trg_profiles_upd
  BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

DROP TRIGGER IF EXISTS trg_students_upd   ON public.students;
CREATE TRIGGER trg_students_upd
  BEFORE UPDATE ON public.students FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

DROP TRIGGER IF EXISTS trg_kyc_upd        ON public.kyc_records;
CREATE TRIGGER trg_kyc_upd
  BEFORE UPDATE ON public.kyc_records FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();

-- ============================================================
-- FUNCTION: auto-create profile on new auth user sign-up
-- ============================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public AS $$
BEGIN
  INSERT INTO public.profiles (id, first_name, last_name, email, role)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'first_name', ''),
    COALESCE(NEW.raw_user_meta_data->>'last_name',  ''),
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'role', 'student')
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END; $$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
