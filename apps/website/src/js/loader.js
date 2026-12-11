// Site loader: four full-height columns, each with a coloured rounded tail, with the footprint mark, wordmark
// and a progress line on top. The content fades, then the columns pull UP one after another to uncover the
// page. The same columns (the .fg-bars element injected by layout.js) slide back in from the bottom when you
// leave a page, so loading and page transitions are one system.
//
// Plays on every page load and lasts 1 second (timings are in main.css). Skip with click / Esc. Under
// prefers-reduced-motion it is a still frame. Lenis and page scrolling are blocked while it is up.

const TOTAL_MS = 1000;
const RELEASE_MS = 700; // the page entrance starts while the columns are still leaving
const REDUCED_MS = 450;
const COVER_MS = 450;

// heel, arch, ball, toes; --dx/--dy is where each piece flies in from
const CORE = `
  <div class="fg-bars__core" aria-hidden="true">
    <svg class="fg-bars__mark" viewBox="0 0 60 100" focusable="false">
      <path style="--dx:-1;--dy:1;--q:0" d="M17 76C25 72 38 72 43 77C47 89 41 98 30 98C19 98 13 89 17 76Z"/>
      <path style="--dx:1;--dy:1;--q:1" d="M28 54C34 52 43 53 46 55C42 61 42 67 43 71C37 68 26 68 18 71C22 66 28 60 28 54Z"/>
      <path style="--dx:-1;--dy:-1;--q:2" d="M10 35C20 26 42 27 50 33C52 39 50 45 46 49C41 47 33 46 27 48C18 48 11 43 10 35Z"/>
      <g style="--dx:1;--dy:-1;--q:3">
        <ellipse cx="15" cy="16" rx="8" ry="10"/><circle cx="29" cy="13" r="5.5"/><circle cx="40" cy="17" r="4.8"/><circle cx="49" cy="23" r="4.2"/>
      </g>
    </svg>
    <span class="fg-bars__word"><span>FootGuard</span></span>
    <span class="fg-bars__line"></span>
  </div>`;

export const bars = () => document.querySelector('.fg-bars');

/** Take the columns down at once. */
export function resetLoader() {
  const el = bars();
  if (!el) return;
  el.classList.remove('is-active', 'is-intro', 'is-cover');
  el.querySelector('.fg-bars__core')?.remove();
}

/** Cover the page with the four columns (bottom to top), then call done(). */
export function coverPage(done) {
  const el = bars();
  if (!el) return done();
  resetLoader();
  el.classList.add('is-active', 'is-cover');
  setTimeout(done, window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : COVER_MS);
}

export function mountLoader() {
  const root = document.documentElement;
  const el = bars();
  const reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  root.classList.add('fg-loading');
  root.classList.remove('is-enter');

  if (!el) {
    root.classList.remove('fg-loading');
    return Promise.resolve();
  }

  el.insertAdjacentHTML('beforeend', CORE);
  el.classList.add('is-active', 'is-intro');
  el.setAttribute('role', 'status');
  el.setAttribute('aria-label', 'Loading FootGuard 360 AI');

  return new Promise((resolve) => {
    let released = false;
    let finished = false;
    const timers = [];

    const release = () => {
      if (released) return;
      released = true;
      root.classList.remove('fg-loading');
      if (window.__lenis) window.__lenis.start();
      resolve();
    };

    const finish = () => {
      if (finished) return;
      finished = true;
      timers.forEach(clearTimeout);
      document.removeEventListener('keydown', onKey);
      el.removeEventListener('click', finish);
      el.removeAttribute('role');
      el.removeAttribute('aria-label');
      resetLoader();
      release();
    };

    const onKey = (e) => e.key === 'Escape' && finish();
    document.addEventListener('keydown', onKey);
    el.addEventListener('click', finish);
    if (reduced) timers.push(setTimeout(finish, REDUCED_MS));
    else timers.push(setTimeout(release, RELEASE_MS), setTimeout(finish, TOTAL_MS));
  });
}
