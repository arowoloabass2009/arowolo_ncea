// ============================================================
// AROWOLO NCEA MATHEMATICS — Supabase Client & Services
// New Zealand NCEA Curriculum Platform
// Project: dyrfwbraejiuzdmhgqvo.supabase.co
// ============================================================
'use strict';

const SUPABASE_URL = 'https://dyrfwbraejiuzdmhgqvo.supabase.co';
const SUPABASE_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImR5cmZ3YnJhZWppdXpkbWhncXZvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODA4NDMyNjgsImV4cCI6MjA5NjQxOTI2OH0.F0laMakRzCIEDzpb_iTomKB87hb9B3PU3v59Yex6ryE';

const _sb = window.supabase.createClient(SUPABASE_URL, SUPABASE_KEY, {
  auth: { persistSession: true, autoRefreshToken: true, storageKey: 'ncea_auth' }
});

// ============================================================
// AUTH SERVICE
// ============================================================
const SupabaseAuth = {

  async signUp({ firstName, lastName, email, password, phone,
                 role, level, school, region, yearGroup }) {
    const { data, error } = await _sb.auth.signUp({
      email, password,
      options: {
        data: {
          first_name: firstName,
          last_name:  lastName,
          role:       role || 'student'
        }
      }
    });
    if (error) throw error;
    const uid = data.user?.id;
    if (!uid) throw new Error('Sign-up failed — no user ID returned.');

    // Upsert profile
    const { error: pErr } = await _sb.from('profiles').upsert({
      id: uid, first_name: firstName, last_name: lastName,
      email, phone: phone || null, role: role || 'student',
      level: level || null, school: school || null,
      region: region || null, year_group: yearGroup || null
    }, { onConflict: 'id' });
    if (pErr) console.warn('Profile upsert:', pErr.message);

    return data;
  },

  async signIn(email, password) {
    const { data, error } = await _sb.auth.signInWithPassword({ email, password });
    if (error) throw error;
    return data;
  },

  async signOut() {
    await _sb.auth.signOut();
    window.location.href = 'login.html';
  },

  async getSession() {
    const { data: { session } } = await _sb.auth.getSession();
    return session;
  },

  async getUser() {
    const { data: { user } } = await _sb.auth.getUser();
    return user;
  },

  async getProfile() {
    const user = await this.getUser();
    if (!user) return null;
    const { data } = await _sb.from('profiles').select('*').eq('id', user.id).single();
    return data;
  },

  async isLoggedIn() {
    return !!(await this.getSession());
  },

  async requireAuth(redirectTo = 'login.html') {
    if (!(await this.isLoggedIn())) window.location.href = redirectTo;
  }
};

// ============================================================
// STUDENTS SERVICE
// ============================================================
const StudentsService = {

  async getAll({ level = null, search = null, page = 1, perPage = 12 } = {}) {
    let q = _sb.from('students').select('*', { count: 'exact' })
      .order('created_at', { ascending: false });
    if (level)  q = q.eq('level', level);
    if (search) q = q.or(`first_name.ilike.%${search}%,last_name.ilike.%${search}%`);
    const from = (page - 1) * perPage;
    q = q.range(from, from + perPage - 1);
    const { data, error, count } = await q;
    if (error) throw error;
    return { data: data || [], count: count || 0 };
  },

  async getStats() {
    const { data, error } = await _sb.from('students')
      .select('level, status, progress_score, achievement_level');
    if (error) throw error;
    const rows = data || [];
    const total   = rows.length;
    const active  = rows.filter(s => s.status === 'active').length;
    const merit   = rows.filter(s => s.achievement_level === 'merit').length;
    const excellence = rows.filter(s => s.achievement_level === 'excellence').length;
    const avgScore = total > 0
      ? Math.round(rows.reduce((s, r) => s + (r.progress_score || 0), 0) / total) : 0;
    const byLevel = {
      junior:  rows.filter(s => s.level === 'junior').length,
      ncea1:   rows.filter(s => s.level === 'ncea1').length,
      ncea2:   rows.filter(s => s.level === 'ncea2').length,
      ncea3:   rows.filter(s => s.level === 'ncea3').length,
    };
    return { total, active, merit, excellence, avgScore, byLevel };
  }
};

// ============================================================
// KYC SERVICE
// ============================================================
const KYCService = {

  async getMine() {
    const user = await SupabaseAuth.getUser();
    if (!user) return null;
    const { data } = await _sb.from('kyc_records')
      .select('*').eq('profile_id', user.id).maybeSingle();
    return data;
  },

  async save(payload) {
    const user = await SupabaseAuth.getUser();
    if (!user) throw new Error('Not authenticated');
    const { error } = await _sb.from('kyc_records').upsert(
      { profile_id: user.id, ...payload, updated_at: new Date().toISOString() },
      { onConflict: 'profile_id' }
    );
    if (error) throw error;
  },

  async submit(payload) {
    const user = await SupabaseAuth.getUser();
    if (!user) throw new Error('Not authenticated');
    const { error } = await _sb.from('kyc_records').upsert(
      {
        profile_id: user.id, ...payload,
        status: 'under_review',
        submitted_at: new Date().toISOString()
      },
      { onConflict: 'profile_id' }
    );
    if (error) throw error;
  },

  async uploadFile(file, folder) {
    const user = await SupabaseAuth.getUser();
    if (!user) throw new Error('Not authenticated');
    const ext  = file.name.split('.').pop();
    const path = `${user.id}/${folder}/${Date.now()}.${ext}`;
    const { error } = await _sb.storage
      .from('kyc-documents').upload(path, file, { upsert: true });
    if (error) throw error;
    const { data } = await _sb.storage
      .from('kyc-documents').createSignedUrl(path, 604800);
    return data?.signedUrl || path;
  }
};

// ============================================================
// PROGRESS SERVICE
// ============================================================
const ProgressService = {

  async getMyProgress() {
    const user = await SupabaseAuth.getUser();
    if (!user) return [];
    const { data } = await _sb.from('student_progress')
      .select('*').eq('student_id', user.id)
      .order('last_activity', { ascending: false });
    return data || [];
  },

  async logActivity({ topic, strand, score, timeSpentMins }) {
    const user = await SupabaseAuth.getUser();
    if (!user) throw new Error('Not authenticated');
    const { error } = await _sb.from('student_progress').insert({
      student_id: user.id, topic, strand, score,
      time_spent_mins: timeSpentMins,
      last_activity: new Date().toISOString()
    });
    if (error) throw error;
  }
};

// ============================================================
// CONTACT SERVICE
// ============================================================
const ContactService = {
  async send({ firstName, lastName, email, role, subject, message }) {
    const { error } = await _sb.from('contact_messages').insert(
      { first_name: firstName, last_name: lastName, email, role, subject, message }
    );
    if (error) throw error;
  }
};

// Expose globally
window.SupabaseAuth     = SupabaseAuth;
window.StudentsService  = StudentsService;
window.KYCService       = KYCService;
window.ProgressService  = ProgressService;
window.ContactService   = ContactService;
window._sb              = _sb;
