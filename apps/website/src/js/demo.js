// Hardware demo video (home). The files are optional: public/media/hardware-demo.mp4 and
// public/media/hardware-demo-poster.jpg. A tiny manifest (media/manifest.json, written by the Vite plugin in
// vite.config.js) says which of them exist, so a missing file never produces a 404 or a console error and the
// tasteful placeholder card stays in place.
//
// When the video exists: nothing is requested until the card is near the viewport (preload="none"), it then
// autoplays muted and loops while at least half visible, pauses when scrolled away, and shows native controls
// on hover or focus. Under prefers-reduced-motion it does not autoplay.

export async function initDemoVideo() {
  const root = document.querySelector('[data-demo]');
  if (!root) return;
  const video = root.querySelector('video');
  const btn = root.querySelector('.demo__play');

  let files = {};
  try {
    const res = await fetch('media/manifest.json', { cache: 'no-cache' });
    if (res.ok) files = await res.json();
  } catch {
    /* no manifest: placeholder only */
  }
  if (!files.video) return;

  const reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  let armed = false;
  const arm = () => {
    if (armed) return;
    armed = true;
    if (files.poster) video.poster = 'media/hardware-demo-poster.jpg';
    video.preload = 'metadata';
    video.src = 'media/hardware-demo.mp4';
    video.addEventListener('loadeddata', () => root.classList.add('is-ready'), { once: true });
    video.addEventListener('error', () => root.classList.remove('is-ready'), { once: true });
    video.load();
  };
  const play = () => {
    const p = video.play();
    if (p && p.catch) p.catch(() => {});
  };

  video.addEventListener('play', () => root.classList.add('is-playing'));
  video.addEventListener('pause', () => root.classList.remove('is-playing'));
  btn.addEventListener('click', () => (video.paused ? play() : video.pause()));

  const showControls = () => (video.controls = root.classList.contains('is-ready'));
  const hideControls = () => (video.controls = false);
  root.addEventListener('mouseenter', showControls);
  root.addEventListener('mouseleave', hideControls);
  root.addEventListener('focusin', showControls);
  root.addEventListener('focusout', hideControls);

  // near the viewport: start loading. Mostly visible: play. Gone: pause.
  new IntersectionObserver(
    (entries, o) => {
      if (entries.some((e) => e.isIntersecting)) {
        arm();
        o.disconnect();
      }
    },
    { rootMargin: '500px 0px' }
  ).observe(root);
  new IntersectionObserver(
    (entries) => {
      entries.forEach((e) => {
        if (!armed) return;
        if (e.isIntersecting && !reduced) play();
        else if (!e.isIntersecting) video.pause();
      });
    },
    { threshold: 0.5 }
  ).observe(root);
}
