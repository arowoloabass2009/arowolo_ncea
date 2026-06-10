"use strict";
// ============================================================
// AROWOLO NCEA MATHEMATICS — TypeScript Application Core
// New Zealand NCEA Curriculum · Junior & Senior Maths
// ============================================================
// ─────────────── Utilities ───────────────────────────────
const generateId = () => Math.random().toString(36).substring(2, 10).toUpperCase();
const formatDate = (date) => date.toLocaleDateString('en-NZ', { year: 'numeric', month: 'long', day: 'numeric' });
const clamp = (n, lo, hi) => Math.min(hi, Math.max(lo, n));
const debounce = (fn, delay) => {
    let timer;
    return ((...args) => {
        clearTimeout(timer);
        timer = setTimeout(() => fn(...args), delay);
    });
};
// ─────────────── Navbar ──────────────────────────────────
class Navbar {
    constructor() {
        this.nav = document.querySelector('.navbar');
        this.hamburger = document.querySelector('.hamburger');
        this.navLinks = document.querySelector('.navbar-nav');
        this.navActions = document.querySelector('.navbar-actions');
        this.init();
    }
    init() {
        var _a;
        window.addEventListener('scroll', this.handleScroll.bind(this), { passive: true });
        (_a = this.hamburger) === null || _a === void 0 ? void 0 : _a.addEventListener('click', this.toggleMenu.bind(this));
        this.setActiveLink();
        document.addEventListener('click', (e) => {
            if (!e.target.closest('.navbar'))
                this.closeMenu();
        });
    }
    handleScroll() {
        var _a;
        (_a = this.nav) === null || _a === void 0 ? void 0 : _a.classList.toggle('scrolled', window.scrollY > 20);
    }
    toggleMenu() {
        var _a, _b;
        (_a = this.navLinks) === null || _a === void 0 ? void 0 : _a.classList.toggle('open');
        (_b = this.navActions) === null || _b === void 0 ? void 0 : _b.classList.toggle('open');
    }
    closeMenu() {
        var _a, _b;
        (_a = this.navLinks) === null || _a === void 0 ? void 0 : _a.classList.remove('open');
        (_b = this.navActions) === null || _b === void 0 ? void 0 : _b.classList.remove('open');
    }
    setActiveLink() {
        const current = window.location.pathname.split('/').pop() || 'index.html';
        document.querySelectorAll('.nav-link').forEach(link => {
            const href = link.getAttribute('href') || '';
            if (href === current || (current === '' && href === 'index.html')) {
                link.classList.add('active');
            }
        });
    }
}
// ─────────────── Form Validator ──────────────────────────
class FormValidator {
    static validateEmail(v) {
        return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v);
    }
    // NZ phone formats: 02x xxx xxxx, +64 2x ...
    static validateNZPhone(v) {
        const clean = v.replace(/[\s\-()]/g, '');
        return /^((\+64|0)2[0-9]{7,9}|(\+64|0)[3-9]\d{7,8})$/.test(clean);
    }
    static validatePassword(v) {
        return v.length >= 8;
    }
    static validateRequired(v) {
        return v.trim().length > 0;
    }
    static getPasswordStrength(password) {
        let score = 0;
        if (password.length >= 8)
            score++;
        if (password.length >= 12)
            score++;
        if (/[A-Z]/.test(password))
            score++;
        if (/[0-9]/.test(password))
            score++;
        if (/[^A-Za-z0-9]/.test(password))
            score++;
        const levels = [
            { label: 'Very Weak', color: '#ff6b6b' },
            { label: 'Weak', color: '#f59e0b' },
            { label: 'Fair', color: '#ffd166' },
            { label: 'Good', color: '#00c9a7' },
            { label: 'Strong', color: '#10b981' },
        ];
        return Object.assign({ score }, levels[clamp(score, 0, 4)]);
    }
    static validate(form) {
        const errors = {};
        form.querySelectorAll('[data-validate]').forEach(el => {
            const rules = (el.dataset.validate || '').split('|');
            const label = el.dataset.label || el.name || 'Field';
            const value = el.value;
            rules.forEach(rule => {
                if (rule === 'required' && !this.validateRequired(value))
                    errors[el.name] = `${label} is required`;
                if (rule === 'email' && value && !this.validateEmail(value))
                    errors[el.name] = 'Enter a valid email address';
                if ((rule === 'phone' || rule === 'nz_phone') && value && !this.validateNZPhone(value))
                    errors[el.name] = 'Enter a valid NZ phone number (e.g. 021 234 5678)';
                if ((rule === 'password' || rule === 'min8') && value && !this.validatePassword(value))
                    errors[el.name] = 'Password must be at least 8 characters';
            });
        });
        return { isValid: Object.keys(errors).length === 0, errors };
    }
    static showErrors(form, errors) {
        var _a;
        form.querySelectorAll('.field-error').forEach(el => el.remove());
        form.querySelectorAll('.form-control').forEach(el => el.classList.remove('error'));
        Object.entries(errors).forEach(([name, message]) => {
            var _a;
            const inp = form.querySelector(`[name="${name}"]`);
            if (!inp)
                return;
            inp.classList.add('error');
            const span = document.createElement('span');
            span.className = 'field-error';
            span.textContent = message;
            (_a = inp.parentElement) === null || _a === void 0 ? void 0 : _a.appendChild(span);
            inp.addEventListener('input', () => {
                inp.classList.remove('error');
                span.remove();
            }, { once: true });
        });
        (_a = (form.querySelector('.form-control.error'))) === null || _a === void 0 ? void 0 : _a.focus();
    }
    static clearErrors(form) {
        form.querySelectorAll('.field-error').forEach(el => el.remove());
        form.querySelectorAll('.form-control').forEach(el => el.classList.remove('error'));
    }
}
// ─────────────── Toast ───────────────────────────────────
class Toast {
    constructor() {
        this.container = document.createElement('div');
        this.container.className = 'toast-container';
        document.body.appendChild(this.container);
    }
    show(message, type = 'info', duration = 4500) {
        var _a;
        const icons = { success: '✓', error: '✕', info: 'ℹ', warning: '⚠' };
        const toast = document.createElement('div');
        toast.className = `toast toast-${type}`;
        toast.innerHTML =
            `<span class="toast-icon">${icons[type]}</span>` +
                `<span class="toast-msg">${message}</span>` +
                `<button class="toast-close" aria-label="Close">✕</button>`;
        this.container.appendChild(toast);
        requestAnimationFrame(() => toast.classList.add('toast-enter'));
        const close = () => {
            toast.classList.add('toast-exit');
            toast.addEventListener('transitionend', () => toast.remove(), { once: true });
        };
        (_a = toast.querySelector('.toast-close')) === null || _a === void 0 ? void 0 : _a.addEventListener('click', close);
        setTimeout(close, duration);
    }
}
// ─────────────── Scroll Animator ─────────────────────────
class ScrollAnimator {
    constructor() {
        this.observer = new IntersectionObserver(entries => {
            entries.forEach(entry => {
                if (entry.isIntersecting) {
                    entry.target.classList.add('visible');
                    this.observer.unobserve(entry.target);
                }
            });
        }, { threshold: 0.12 });
        document.querySelectorAll('.reveal, .reveal-left, .reveal-right')
            .forEach(el => this.observer.observe(el));
    }
    refresh() {
        document.querySelectorAll('.reveal:not(.visible),.reveal-left:not(.visible),.reveal-right:not(.visible)')
            .forEach(el => this.observer.observe(el));
    }
}
// ─────────────── Counter Animation ───────────────────────
const animateCounter = (el, target, duration = 2200) => {
    const t0 = performance.now();
    const prefix = el.dataset.prefix || '';
    const suffix = el.dataset.suffix || '';
    const useSep = el.dataset.nosep === undefined;
    const fmt = (n) => (useSep ? n.toLocaleString() : String(n));
    const tick = (now) => {
        const p = Math.min((now - t0) / duration, 1);
        const v = Math.floor((1 - Math.pow(1 - p, 3)) * target);
        el.textContent = prefix + fmt(v) + suffix;
        if (p < 1)
            requestAnimationFrame(tick);
        else
            el.textContent = prefix + fmt(target) + suffix;
    };
    requestAnimationFrame(tick);
};
// ─────────────── DOM Ready ───────────────────────────────
document.addEventListener('DOMContentLoaded', () => {
    new Navbar();
    new ScrollAnimator();
    // Inject shared styles (toast, form errors, password strength)
    const style = document.createElement('style');
    style.textContent = [
        '.toast-container{position:fixed;bottom:28px;right:28px;z-index:9999;display:flex;flex-direction:column;gap:10px;pointer-events:none;}',
        '.toast{display:flex;align-items:center;gap:10px;padding:14px 18px;border-radius:12px;background:#fff;',
        'box-shadow:0 10px 40px rgba(10,37,64,.18);font-size:.9rem;font-weight:500;min-width:290px;max-width:380px;',
        'pointer-events:all;opacity:0;transform:translateX(40px);transition:opacity .35s,transform .35s;}',
        '.toast.toast-enter{opacity:1;transform:none;}',
        '.toast.toast-exit{opacity:0;transform:translateX(40px);}',
        '.toast-success{border-left:4px solid #00c9a7;}',
        '.toast-error{border-left:4px solid #ff6b6b;}',
        '.toast-info{border-left:4px solid #0a2540;}',
        '.toast-warning{border-left:4px solid #f5b731;}',
        '.toast-icon{font-size:1rem;font-weight:800;flex-shrink:0;}',
        '.toast-success .toast-icon{color:#00c9a7;}.toast-error .toast-icon{color:#ff6b6b;}',
        '.toast-info .toast-icon{color:#0a2540;}.toast-warning .toast-icon{color:#f5b731;}',
        '.toast-msg{flex:1;}.toast-close{background:none;border:none;color:#7b93b0;font-size:.85rem;cursor:pointer;padding:2px;margin-left:4px;}',
        '.toast-close:hover{color:#0d1b2e;}',
        '.form-control.error{border-color:#ff6b6b!important;box-shadow:0 0 0 4px rgba(255,107,107,.12)!important;}',
        '.field-error{display:block;color:#ff6b6b;font-size:.78rem;margin-top:4px;font-weight:600;}',
        '.btn-loading::after{content:"";position:absolute;right:18px;top:50%;transform:translateY(-50%);',
        'width:16px;height:16px;border:2.5px solid rgba(255,255,255,.4);border-top-color:#fff;',
        'border-radius:50%;animation:spin .7s linear infinite;}',
        '@keyframes spin{to{transform:rotate(360deg);}}',
    ].join('');
    document.head.appendChild(style);
    // Animate counters on scroll
    const counters = document.querySelectorAll('[data-counter]');
    if (counters.length) {
        const co = new IntersectionObserver(entries => {
            entries.forEach(e => {
                if (e.isIntersecting) {
                    const el = e.target;
                    animateCounter(el, parseInt(el.dataset.counter || '0', 10));
                    co.unobserve(el);
                }
            });
        }, { threshold: 0.4 });
        counters.forEach(el => co.observe(el));
    }
    // Password strength meter (works on any page with #password)
    const pwInput = document.querySelector('#password');
    const pwSegs = document.querySelectorAll('.pw-strength-seg');
    const pwLabel = document.querySelector('.pw-strength-label');
    if (pwInput) {
        pwInput.addEventListener('input', () => {
            const { score, label, color } = FormValidator.getPasswordStrength(pwInput.value);
            pwSegs.forEach((seg, i) => { seg.style.background = i < score ? color : 'var(--border)'; });
            if (pwLabel) {
                pwLabel.textContent = label;
                pwLabel.style.color = color;
            }
        });
    }
    // Password toggle visibility
    document.querySelectorAll('[data-toggle-pw]').forEach(btn => {
        btn.addEventListener('click', () => {
            const targetId = btn.dataset.togglePw || '';
            const input = document.getElementById(targetId);
            if (!input)
                return;
            const isText = input.type === 'text';
            input.type = isText ? 'password' : 'text';
            btn.textContent = isText ? '👁' : '🙈';
        });
    });
    // Expose globals for inline scripts
    const g = window;
    g._toast = new Toast();
    g.FormValidator = FormValidator;
    g.debounce = debounce;
    g.generateId = generateId;
    g.formatDate = formatDate;
    g.animateCounter = animateCounter;
});
//# sourceMappingURL=app.js.map