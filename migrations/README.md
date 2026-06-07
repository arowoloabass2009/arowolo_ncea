# Arowolo NCEA Mathematics — Database Migrations

## Overview

Three SQL migration files set up the full Supabase database for the platform.

| File | Purpose |
|---|---|
| `001_initial_schema.sql` | All tables, indexes, seed data, and auto-triggers |
| `002_rls_policies.sql` | Row Level Security (RLS) policies + storage rules |
| `003_views_and_functions.sql` | Views, SQL functions, and stored procedures |

---

## How to Apply

1. Go to **https://supabase.com/dashboard** → select your project
2. Click **SQL Editor** in the left sidebar
3. Paste each file **in order** (001 → 002 → 003) and click **Run**

---

## Tables Created

| Table | Description |
|---|---|
| `profiles` | All user accounts (students, parents, teachers, admins) — mirrors `auth.users` |
| `students` | Extended academic profile per student |
| `kyc_records` | Learning profile & identity verification (5-step KYC) |
| `maths_topics` | All NCEA-aligned mathematics topics with standard codes |
| `student_progress` | Per-topic progress tracking for each student |
| `contact_messages` | Contact form submissions |

## Key Views

| View | Description |
|---|---|
| `student_summary` | Joined student + profile + KYC, with computed risk level |
| `dashboard_kpis` | Single-row aggregated KPIs for admin dashboard |
| `kyc_overview` | Admin view of all KYC submissions |
| `topic_performance` | How all students are performing per topic |

## Key Functions

| Function | Description |
|---|---|
| `get_student_progress(uuid)` | All progress records for one student |
| `get_level_stats()` | Per-NCEA-level counts and avg scores |
| `search_students(text)` | Fast trigram name/email search |
| `get_at_risk_students()` | Students scoring below 60% |
| `update_kyc_status(uuid, text, text)` | Admin: review & update KYC status |

---

## Supabase Configuration

After running migrations, configure in Supabase dashboard:

1. **Authentication** → Email provider: enable "Confirm email" (optional for dev)
2. **Storage** → Create bucket: `kyc-documents` (private) — or the SQL in 002 does this
3. **API** → Copy `Project URL` and `anon/public key` → paste into `js/supabase.js`

```js
// js/supabase.js — credentials are already configured:
const SUPABASE_URL = 'https://dyrfwbraejiuzdmhgqvo.supabase.co';
const SUPABASE_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...'; // anon key
```

---

## NCEA Levels

| Value | Description |
|---|---|
| `junior` | Year 9–10 Junior Mathematics |
| `ncea1` | Year 11 NCEA Level 1 |
| `ncea2` | Year 12 NCEA Level 2 |
| `ncea3` | Year 13 NCEA Level 3 |
| `scholarship` | Year 13 NZ Scholarship Mathematics |

## Achievement Levels (per NCEA convention)

`not_achieved` → `achieved` → `merit` → `excellence`
