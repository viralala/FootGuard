// All motion: Lenis smooth scroll synced to ScrollTrigger, scroll reveals, counters, chart draw-ins,
// page-enter / page-leave transition. Everything is skipped under prefers-reduced-motion
// (content is then shown in its final state with no animation).
import gsap from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import Lenis from 'lenis';
import { coverPage, resetLoader } from './loader.js';

gsap.registerPlugin(ScrollTrigger);

const $$ = (s, r = document) => [...r.querySelectorAll(s)];
const THERMAL = ['#3b63e8', '#7a5cff', '#ff5c8a', '#ff8a3d', '#facc15'];

export const prefersReduced = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches;

/* One IntersectionObserver per margin instead of one ScrollTrigger per element: no per-scroll work.
   start strings like 'top 85%' map to a bottom rootMargin of -15%. Elements already above the viewport fire at once. */
const observers = new Map();
function viewObserver(margin) {
  let o = observers.get(margin);
  if (!o) {
    o = new IntersectionObserver(
      (entries) => {
        entries.forEach((e) => {
          if (!(e.isIntersecting || (e.rootBounds && e.boundingClientRect.top < e.rootBounds.top))) return;
          o.unobserve(e.target);
          const fn = o.cbs.get(e.target);
          o.cbs.delete(e.target);
          fn && fn(e.target);
        });
      },
      { rootMargin: margin }
    );
    o.cbs = new WeakMap();
    observers.set(margin, o);
  }
  return o;
}
const once = (el, fn, start = 'top 85%') => {
  const pct = 100 - (parseFloat(start.split(' ')[1]) || 85);
  const o = viewObserver(`0px 0px -${pct}% 0px`);
  o.cbs.set(el, fn);
  o.observe(el);
};

function counters() {
  $$('.count').forEach((el) => {
    const raw = el.dataset.to || el.textContent;
    const target = parseFloat(String(raw).replace(/,/g, ''));
    if (Number.isNaN(target)) return;
    const dec = (String(raw).split('.')[1] || '').length;
    const comma = String(raw).includes(',');
    const fmt = (v) => (comma ? v.toLocaleString('en-US', { minimumFractionDigits: dec, maximumFractionDigits: dec }) : v.toFixed(dec));
    el.textContent = fmt(0);
    const o = { v: 0 };
    once(el, () =>
      gsap.to(o, { v: target, duration: 1.6, ease: 'power2.out', onUpdate: () => (el.textContent = fmt(o.v)), onComplete: () => (el.textContent = String(raw)) }),
      'top 92%'
    );
  });
}

function reveals() {
  // batch everything that enters in the same frame so the stagger runs once, not per element
  let queue = [];
  let raf = 0;
  const flush = () => {
    raf = 0;
    const batch = queue;
    queue = [];
    gsap.to(batch, { opacity: 1, y: 0, duration: 0.8, ease: 'power3.out', stagger: 0.08, overwrite: true, clearProps: 'transform' });
  };
  $$('[data-reveal]').forEach((el) =>
    once(el, () => {
      queue.push(el);
      if (!raf) raf = requestAnimationFrame(flush);
    }, 'top 92%')
  );
  $$('[data-stagger]').forEach((box) => {
    once(box, () => gsap.to(box.children, { opacity: 1, y: 0, duration: 0.8, ease: 'power3.out', stagger: 0.08, clearProps: 'transform' }), 'top 90%');
  });
}

function visuals() {
  // rings
  $$('.ring').forEach((r) => {
    const arc = r.querySelector('.ring__arc');
    const end = parseFloat(arc.getAttribute('stroke-dashoffset'));
    gsap.set(arc, { strokeDashoffset: 100 });
    once(r, () => gsap.to(arc, { strokeDashoffset: end, duration: 1.6, ease: 'power3.out' }), 'top 85%');
  });
  // bars (horizontal) and stacked bar
  $$('.bars, .stack').forEach((g) => {
    const fills = $$('.bar__fill, .stack > span', g);
    gsap.set(fills, { scaleX: 0 });
    once(g, () => gsap.to(fills, { scaleX: 1, duration: 1.2, ease: 'power3.out', stagger: 0.12 }), 'top 88%');
  });
  // dot grid
  $$('.dots').forEach((d) => {
    const items = $$('i', d);
    gsap.set(items, { scale: 0 });
    once(d, () => gsap.to(items, { scale: 1, duration: 0.5, ease: 'back.out(2)', stagger: { each: 0.012, from: 'start' } }), 'top 85%');
  });
  // nested market circles
  $$('.tam').forEach((t) => {
    const cs = $$('.tam__c', t);
    gsap.set(cs, { scale: 0, xPercent: -50, left: '50%', transformOrigin: '50% 100%' });
    once(t, () => gsap.to(cs, { scale: 1, duration: 0.9, ease: 'power3.out', stagger: 0.18 }), 'top 85%');
  });
  // orbit lines + nodes
  $$('.orbit').forEach((o) => {
    const lines = $$('.orbit__line', o);
    const nodes = $$('.orbit__g', o);
    gsap.set(lines, { strokeDasharray: 1, strokeDashoffset: 1 });
    gsap.set(nodes, { opacity: 0 });
    once(o, () => {
      gsap.to(lines, { strokeDashoffset: 0, duration: 0.9, stagger: 0.1, ease: 'power2.out' });
      gsap.to(nodes, { opacity: 1, duration: 0.6, stagger: 0.12, delay: 0.4 });
    });
  });
  // flow diagram
  $$('.flow').forEach((f) => {
    const line = f.querySelector('.flow__line line');
    const nodes = $$('.flow__node', f);
    if (line) {
      gsap.set(line, { strokeDasharray: '6 8' });
      const fl = f.querySelector('.flow__line');
      gsap.set(fl, { clipPath: 'inset(0 100% 0 0)' });
      once(f, () => gsap.to(fl, { clipPath: 'inset(0 0% 0 0)', duration: 1.4, ease: 'power2.inOut' }), 'top 80%');
    }
    gsap.set(nodes, { scale: 0.6, opacity: 0 });
    once(f, () => gsap.to(nodes, { scale: 1, opacity: 1, duration: 0.7, ease: 'back.out(2)', stagger: 0.25 }), 'top 82%');
  });
  // step progress lines
  $$('.steps').forEach((s) => {
    const items = $$('li', s);
    gsap.set(items, { '--p': 0 });
    once(s, () => gsap.to(items, { '--p': 1, duration: 0.9, stagger: 0.18, ease: 'power2.out' }), 'top 85%');
  });
  // roadmap rail
  $$('.timeline').forEach((t) => {
    const rail = t.querySelector('.timeline__rail i');
    gsap.fromTo(rail, { scaleY: 0 }, { scaleY: 1, ease: 'none', scrollTrigger: { trigger: t, start: 'top 70%', end: 'bottom 70%', scrub: true } });
    $$('.phase', t).forEach((p) => {
      const dot = p.querySelector('.phase__dot');
      const lis = $$('.checks li', p);
      gsap.set(dot, { scale: 0 });
      gsap.set(lis, { opacity: 0, x: 18 });
      once(p, () => {
        gsap.to(dot, { scale: 1, duration: 0.5, ease: 'back.out(3)' });
        gsap.to(lis, { opacity: 1, x: 0, duration: 0.6, stagger: 0.1, ease: 'power2.out' });
      }, 'top 80%');
    });
  });
  // ladder
  $$('.ladder').forEach((l) => {
    const steps = $$('.ladder__step', l);
    gsap.set(steps, { scaleY: 0, transformOrigin: '50% 100%' });
    once(l, () => gsap.to(steps, { scaleY: 1, duration: 0.8, ease: 'power3.out', stagger: 0.12 }), 'top 85%');
  });
}

function chartAndFeet() {
  // delta-T chart
  const chart = document.querySelector('.chart');
  if (chart) {
    const draws = $$('.draw', chart);
    gsap.set(draws, { strokeDasharray: 1, strokeDashoffset: 1 });
    const hidden = $$('.chart__band, .chart__band-label, .chart__rule, .chart__rule-label', chart);
    gsap.set(hidden, { opacity: 0 });
    gsap.set($$('.chart__dot, .chart__val', chart), { opacity: 0, transformOrigin: '50% 50%' });
    gsap.set($$('.chart__pulse', chart), { opacity: 0, transformOrigin: '50% 50%' });
    const line = chart.querySelector('.chart__line');
    const spike = chart.querySelector('.chart__spike');
    const tl = gsap
      .timeline({ paused: true })
      .to($$('.chart__band, .chart__band-label', chart), { opacity: 1, duration: 0.8 }, 0)
      .to(line, { strokeDashoffset: 0, duration: 2.4, ease: 'power1.inOut' }, 0.3)
      .to($$('.chart__rule, .chart__rule-label', chart), { opacity: 1, duration: 0.6 }, 1)
      .to(spike, { strokeDashoffset: 0, duration: 1.2, ease: 'power2.inOut' }, 2.7)
      .to($$('.chart__dot, .chart__val', chart), { opacity: 1, duration: 0.4 }, 3.8)
      .fromTo($$('.chart__pulse', chart), { attr: { r: 7 }, opacity: 0.9 }, { attr: { r: 26 }, opacity: 0, duration: 1.4, repeat: 2, ease: 'power2.out' }, 3.8);
    once(chart, () => tl.play(), 'top 75%');
  }
  // other draw-in paths (orbit handled above)
  // SoleSense heat-map scrub
  const feet = document.querySelector('[data-render="feet"] svg');
  if (feet) {
    const hot = feet.querySelector('.heat--L-met1');
    const hal = feet.querySelector('.heat--L-hallux');
    const val = feet.querySelector('.dt-val');
    const o = { v: 0 };
    const tl = gsap.timeline({ scrollTrigger: { trigger: feet, start: 'top 75%', end: 'bottom 45%', scrub: true } });
    THERMAL.slice(1).forEach((c, i) => tl.to(hot, { attr: { fill: c }, duration: 2 }, i * 2));
    tl.to(hot, { attr: { r: 36, 'fill-opacity': 0.95 }, duration: 8 }, 0)
      .to(hal, { attr: { fill: THERMAL[1], 'fill-opacity': 0.7 }, duration: 5 }, 3)
      .to(o, { v: 2.4, duration: 8, ease: 'none', onUpdate: () => (val.textContent = o.v.toFixed(1)) }, 0);
  } else {
    // reduced motion fallback keeps the label meaningful
  }
}

function hero() {
  $$('[data-hero]').forEach((box) => {
    gsap.from(box.children, { opacity: 0, y: 34, duration: 0.9, ease: 'power3.out', stagger: 0.09, delay: 0.1 });
  });
  if (document.querySelector('.cardstack')) {
    gsap.from('.cardstack__back', { opacity: 0, x: 40, rotate: 12, duration: 1, ease: 'power3.out', delay: 0.25 });
    gsap.from('.cardstack__front', { opacity: 0, y: 40, duration: 1, ease: 'power3.out', delay: 0.12 });
  }
}

/* leaving a page: the four loader bars slide in from the bottom, then the next page loads */
function transitions() {
  const root = document.documentElement;
  document.addEventListener('click', (e) => {
    const a = e.target.closest('a[href]');
    if (!a || e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
    if (a.target && a.target !== '_self') return;
    const url = new URL(a.href, location.href);
    if (url.origin !== location.origin || !/\.html$|\/$/.test(url.pathname)) return;
    if (url.pathname === location.pathname) return; // same page: hash jumps are handled natively
    e.preventDefault();
    try {
      sessionStorage.setItem('fg-nav', '1');
    } catch {
      /* ignore */
    }
    coverPage(() => (location.href = a.href));
  });
  // back/forward cache: make sure the bars are out of the way
  window.addEventListener('pageshow', (ev) => {
    if (!ev.persisted) return;
    resetLoader();
    root.classList.remove('is-enter', 'fg-loading');
  });
}

export function initMotion() {
  const root = document.documentElement;
  if (prefersReduced()) {
    root.classList.remove('js-motion');
    return;
  }
  const lenis = new Lenis({ lerp: 0.12, wheelMultiplier: 1, anchors: { offset: -80 } });
  window.__lenis = lenis;
  if (root.classList.contains('fg-loading')) lenis.stop(); // the loader starts it again when it leaves
  lenis.on('scroll', ScrollTrigger.update);
  gsap.ticker.add((t) => lenis.raf(t * 1000));
  gsap.ticker.lagSmoothing(0);

  transitions();
  hero();
  reveals();
  counters();
  visuals();
  chartAndFeet();

  // layout can shift as fonts load: one refresh (the only ScrollTriggers left are the two scrubs)
  if (document.fonts && document.fonts.ready) document.fonts.ready.then(() => ScrollTrigger.refresh());
}
