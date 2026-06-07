-- ============================================================
-- AROWOLO NCEA MATHEMATICS — Migration 003: Views & Functions
-- Run AFTER 001 and 002
-- ============================================================

-- ============================================================
-- VIEW: student_summary  (joined student + profile + kyc)
-- ============================================================
CREATE OR REPLACE VIEW public.student_summary AS
SELECT
  s.id,
  s.profile_id,
  p.first_name,
  p.last_name,
  p.first_name || ' ' || p.last_name      AS full_name,
  p.email,
  p.region,
  p.school,
  s.level,
  s.target_level,
  s.achievement_level,
  s.progress_score,
  s.streak_days,
  s.questions_answered,
  s.accuracy_pct,
  s.status,
  s.enrolled_at,
  k.status                                AS kyc_status,
  k.ncea_level                            AS kyc_level,
  k.strands                               AS selected_strands,
  -- Computed risk level
  CASE
    WHEN s.progress_score < 40 THEN 'high'
    WHEN s.progress_score < 65 THEN 'medium'
    ELSE 'low'
  END                                     AS risk_level,
  -- Achievement emoji
  CASE s.achievement_level
    WHEN 'excellence'   THEN '🥇 Excellence'
    WHEN 'merit'        THEN '🥈 Merit'
    WHEN 'achieved'     THEN '✅ Achieved'
    WHEN 'not_achieved' THEN '❌ Not Achieved'
    ELSE '⏳ In Progress'
  END                                     AS achievement_display
FROM  public.students      s
JOIN  public.profiles      p ON p.id = s.profile_id
LEFT  JOIN public.kyc_records k ON k.profile_id = s.profile_id;

-- ============================================================
-- VIEW: dashboard_kpis  (single-row aggregate for admin panel)
-- ============================================================
CREATE OR REPLACE VIEW public.dashboard_kpis AS
SELECT
  COUNT(*)                                              AS total_students,
  COUNT(*) FILTER (WHERE status = 'active')             AS active_students,
  COUNT(*) FILTER (WHERE achievement_level = 'excellence') AS excellence_students,
  COUNT(*) FILTER (WHERE achievement_level = 'merit')   AS merit_students,
  COUNT(*) FILTER (WHERE risk_level = 'high')           AS at_risk_students,
  ROUND(AVG(progress_score), 1)                         AS avg_progress_score,
  ROUND(AVG(accuracy_pct), 1)                           AS avg_accuracy,
  ROUND(COUNT(*) FILTER (WHERE status = 'active') * 100.0
        / NULLIF(COUNT(*), 0), 1)                       AS active_rate_pct,
  COUNT(*) FILTER (WHERE level = 'junior')              AS junior_count,
  COUNT(*) FILTER (WHERE level = 'ncea1')               AS ncea1_count,
  COUNT(*) FILTER (WHERE level = 'ncea2')               AS ncea2_count,
  COUNT(*) FILTER (WHERE level = 'ncea3')               AS ncea3_count,
  COUNT(*) FILTER (WHERE level = 'scholarship')         AS scholarship_count
FROM  public.student_summary;

-- ============================================================
-- VIEW: kyc_overview  (admin — all KYC submissions)
-- ============================================================
CREATE OR REPLACE VIEW public.kyc_overview AS
SELECT
  k.id,
  k.profile_id,
  p.first_name || ' ' || p.last_name  AS full_name,
  p.email,
  p.region,
  k.ncea_level,
  k.school_name,
  k.target_level,
  k.id_type,
  k.status,
  k.submitted_at,
  k.reviewed_at,
  k.reviewer_notes,
  k.created_at
FROM  public.kyc_records   k
JOIN  public.profiles      p ON p.id = k.profile_id
ORDER BY k.created_at DESC;

-- ============================================================
-- VIEW: topic_performance  (how all students are doing per topic)
-- ============================================================
CREATE OR REPLACE VIEW public.topic_performance AS
SELECT
  sp.topic,
  sp.strand,
  mt.level,
  mt.standard_code,
  COUNT(DISTINCT sp.student_id)             AS student_count,
  ROUND(AVG(sp.score), 1)                   AS avg_score,
  ROUND(AVG(sp.accuracy_pct), 1)            AS avg_accuracy,
  COUNT(*) FILTER (WHERE sp.achievement = 'excellence') AS excellence_count,
  COUNT(*) FILTER (WHERE sp.achievement = 'merit')      AS merit_count,
  COUNT(*) FILTER (WHERE sp.achievement = 'achieved')   AS achieved_count,
  COUNT(*) FILTER (WHERE sp.achievement = 'not_achieved') AS not_achieved_count
FROM  public.student_progress sp
LEFT  JOIN public.maths_topics mt ON mt.id = sp.topic_id
GROUP BY sp.topic, sp.strand, mt.level, mt.standard_code
ORDER BY avg_score ASC;

-- ============================================================
-- FUNCTION: get_student_progress(profile_id)
-- Returns all progress records for a given student
-- ============================================================
CREATE OR REPLACE FUNCTION public.get_student_progress(p_profile_id UUID)
RETURNS TABLE (
  topic          TEXT,
  strand         TEXT,
  score          NUMERIC,
  questions_done INTEGER,
  correct_answers INTEGER,
  time_spent_mins INTEGER,
  achievement    TEXT,
  last_activity  TIMESTAMPTZ
) LANGUAGE sql SECURITY DEFINER AS $$
  SELECT topic, strand, score, questions_done, correct_answers,
         time_spent_mins, achievement, last_activity
  FROM   public.student_progress
  WHERE  student_id = p_profile_id
  ORDER  BY last_activity DESC;
$$;

-- ============================================================
-- FUNCTION: get_level_stats()
-- Returns per-level student counts and avg scores
-- ============================================================
CREATE OR REPLACE FUNCTION public.get_level_stats()
RETURNS TABLE (
  level          TEXT,
  student_count  BIGINT,
  avg_score      NUMERIC,
  excellence_pct NUMERIC
) LANGUAGE sql SECURITY DEFINER AS $$
  SELECT
    level,
    COUNT(*)                                              AS student_count,
    ROUND(AVG(progress_score), 1)                         AS avg_score,
    ROUND(COUNT(*) FILTER (WHERE achievement_level = 'excellence') * 100.0
          / NULLIF(COUNT(*), 0), 1)                       AS excellence_pct
  FROM  public.students
  WHERE status = 'active'
  GROUP BY level
  ORDER BY level;
$$;

-- ============================================================
-- FUNCTION: search_students(query TEXT)
-- Fast trigram search across student names
-- ============================================================
CREATE OR REPLACE FUNCTION public.search_students(p_query TEXT)
RETURNS TABLE (
  profile_id    UUID,
  full_name     TEXT,
  email         TEXT,
  level         TEXT,
  progress_score INTEGER,
  achievement_level TEXT,
  similarity    REAL
) LANGUAGE sql SECURITY DEFINER AS $$
  SELECT
    s.profile_id,
    p.first_name || ' ' || p.last_name   AS full_name,
    p.email,
    s.level,
    s.progress_score,
    s.achievement_level,
    similarity(p.first_name || ' ' || p.last_name, p_query) AS similarity
  FROM  public.students  s
  JOIN  public.profiles  p ON p.id = s.profile_id
  WHERE (p.first_name || ' ' || p.last_name) ILIKE '%' || p_query || '%'
     OR p.email ILIKE '%' || p_query || '%'
  ORDER BY similarity DESC, s.progress_score DESC
  LIMIT 20;
$$;

-- ============================================================
-- FUNCTION: get_at_risk_students()
-- Students with progress_score < 60 — needs teacher attention
-- ============================================================
CREATE OR REPLACE FUNCTION public.get_at_risk_students()
RETURNS TABLE (
  profile_id     UUID,
  full_name      TEXT,
  email          TEXT,
  level          TEXT,
  progress_score INTEGER,
  streak_days    INTEGER,
  risk_level     TEXT
) LANGUAGE sql SECURITY DEFINER AS $$
  SELECT profile_id, full_name, email, level,
         progress_score, streak_days, risk_level
  FROM   public.student_summary
  WHERE  risk_level IN ('high','medium')
  ORDER  BY progress_score ASC;
$$;

-- ============================================================
-- FUNCTION: update_kyc_status(profile_id, new_status, notes)
-- Admin / teacher tool for reviewing KYC submissions
-- ============================================================
CREATE OR REPLACE FUNCTION public.update_kyc_status(
  p_profile_id UUID,
  p_status     TEXT,
  p_notes      TEXT DEFAULT NULL
)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER AS $$
BEGIN
  IF NOT public.is_staff() THEN
    RAISE EXCEPTION 'Only staff members can update KYC status.';
  END IF;
  UPDATE public.kyc_records
  SET    status         = p_status,
         reviewer_notes = p_notes,
         reviewed_at    = NOW(),
         updated_at     = NOW()
  WHERE  profile_id     = p_profile_id;
END; $$;
