// Entry for every page: shared layout, content rendering, page-specific wiring, motion.
import { mountLayout } from './layout.js';
import { renderAll } from './render.js';
import { initMotion, prefersReduced } from './motion.js';
import { mountLoader } from './loader.js';
import { initDemoVideo } from './demo.js';
import { initCommitHistory } from './commits.js';

// layout first (it injects the four bars), then the loader covers the page; the page entrance (initMotion) waits for it
mountLayout();
const loaded = mountLoader();
renderAll();
initDemoVideo();
initCommitHistory();

/* pricing: monthly / yearly switch (yearly = monthly x 12, plain arithmetic) */
const sw = document.querySelector('[data-billing]');
if (sw) {
  const btns = [...sw.querySelectorAll('button')];
  btns.forEach((b) =>
    b.addEventListener('click', () => {
      const yearly = b.dataset.mode === 'yearly';
      btns.forEach((x) => x.setAttribute('aria-pressed', String(x === b)));
      document.querySelectorAll('.tier__price').forEach((p) => {
        p.textContent = yearly ? p.dataset.y : p.dataset.m;
        const u = p.parentElement.querySelector('.tier__unit');
        u.textContent = yearly ? u.dataset.uy : u.dataset.um;
      });
    })
  );
}

/* reduced motion: show the SoleSense heat-map in its final state */
if (prefersReduced()) {
  document.querySelectorAll('[data-render="feet"] svg').forEach((svg) => {
    const hot = svg.querySelector('.heat--L-met1');
    if (hot) {
      hot.setAttribute('fill', '#facc15');
      hot.setAttribute('r', '36');
    }
    const v = svg.querySelector('.dt-val');
    if (v) v.textContent = '2.4';
  });
}

loaded.then(() => {
  initMotion();
  window.__fgReady = true;
});
