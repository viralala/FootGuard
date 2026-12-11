// Shared chrome: header (nav with active state), footer, theme toggle, skip link and the
// page-transition bars. Injected on every page so no HTML is duplicated.
import { ICONS } from './icons.js';

export const PAGES = [
  { href: 'how-it-works.html', key: 'how-it-works', label: 'How it works' },
  { href: 'research.html', key: 'research', label: 'Research' },
  { href: 'business.html', key: 'business', label: 'Business' },
  { href: 'pricing.html', key: 'pricing', label: 'Pricing' },
  { href: 'roadmap.html', key: 'roadmap', label: 'Roadmap' },
  { href: 'team.html', key: 'team', label: 'About' },
];

const page = () => document.body.dataset.page || 'home';

function header() {
  const cur = page();
  const links = PAGES.map(
    (p) => `<li><a href="${p.href}"${p.key === cur ? ' aria-current="page"' : ''}>${p.label}</a></li>`
  ).join('');
  return `
  <a class="skip-link" href="#main">Skip to content</a>
  <header class="site-header">
    <div class="wrap site-header__in">
      <a class="wordmark" href="index.html" aria-label="FootGuard 360 AI, home">FootGuard <small>360 AI</small></a>
      <nav class="nav" id="site-nav" aria-label="Main">
        <ul class="nav__list">${links}</ul>
      </nav>
      <div class="header__tools">
        <span class="demo-pill mono">Concept demo · simulated data</span>
        <button class="icon-btn" type="button" data-theme-toggle aria-label="Switch to light theme">${ICONS.sun}</button>
        <button class="icon-btn nav-toggle" type="button" aria-expanded="false" aria-controls="site-nav" aria-label="Open menu">${ICONS.menu}</button>
      </div>
    </div>
  </header>
  <div class="fg-bars" aria-hidden="true"><i></i><i></i><i></i><i></i></div>`;
}

function footer() {
  const links = [{ href: 'index.html', label: 'Home' }, ...PAGES].map((p) => `<a href="${p.href}">${p.label}</a>`).join('');
  return `
  <footer class="site-footer" aria-labelledby="footer-title">
    <div class="wrap">
      <h2 id="footer-title" class="display footer__big">Catch it before it opens.</h2>
      <div class="footer__grid">
        <div class="footer__col">
          <p class="label">Pages</p>
          ${links}
        </div>
        <div class="footer__col">
          <p class="label">Contact</p>
          <p>[Team contact email]</p>
          <p>[Institution · SSETC Hackathon]</p>
        </div>
      </div>
      <p class="disclaimer mono" role="note">Concept demo. Not a medical device. Not for diagnosis. Simulated data.</p>
      <p class="footer__fine mono">© FootGuard 360 AI team · Hackathon concept</p>
    </div>
  </footer>`;
}

function applyTheme(t) {
  document.documentElement.dataset.theme = t;
  const b = document.querySelector('[data-theme-toggle]');
  if (b) {
    b.innerHTML = t === 'light' ? ICONS.moon : ICONS.sun;
    b.setAttribute('aria-label', t === 'light' ? 'Switch to dark theme' : 'Switch to light theme');
  }
  const meta = document.querySelector('meta[name="theme-color"]');
  if (meta) meta.setAttribute('content', t === 'light' ? '#fbf8f3' : '#191919');
}

export function mountLayout() {
  document.body.insertAdjacentHTML('afterbegin', header());
  document.body.insertAdjacentHTML('beforeend', footer());

  // theme
  let theme = 'dark';
  try {
    theme = localStorage.getItem('fg-theme') || 'dark';
  } catch {
    /* storage blocked */
  }
  applyTheme(theme);
  document.querySelector('[data-theme-toggle]').addEventListener('click', () => {
    theme = theme === 'dark' ? 'light' : 'dark';
    try {
      localStorage.setItem('fg-theme', theme);
    } catch {
      /* ignore */
    }
    applyTheme(theme);
  });

  // mobile nav
  const nav = document.getElementById('site-nav');
  const toggle = document.querySelector('.nav-toggle');
  const setOpen = (open) => {
    nav.classList.toggle('is-open', open);
    toggle.setAttribute('aria-expanded', String(open));
    toggle.setAttribute('aria-label', open ? 'Close menu' : 'Open menu');
    toggle.innerHTML = open ? ICONS.close : ICONS.menu;
  };
  toggle.addEventListener('click', () => setOpen(!nav.classList.contains('is-open')));
  document.addEventListener('keydown', (e) => e.key === 'Escape' && setOpen(false));
  nav.addEventListener('click', (e) => e.target.closest('a') && setOpen(false));
}
