// Small stroke icons (24 x 24). Decorative: always rendered inside aria-hidden wrappers.
const svg = (body) =>
  `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">${body}</svg>`;

export const ICONS = {
  insole: svg('<path d="M9 3c-2.5 1-3.5 4-2.8 7 .5 2.4.2 4.4-.4 6.4-.7 2.6.7 4.6 3.2 4.6s4-1.8 3.6-4.5c-.4-2.4.5-4.4 1-6.5C14.2 6.4 13 3 9 3z"/><circle cx="9.5" cy="8" r="1"/><circle cx="9" cy="13" r="1"/><circle cx="10" cy="18" r="1"/>'),
  phone: svg('<rect x="7" y="2.5" width="10" height="19" rx="2.5"/><path d="M11 18.5h2"/><path d="M9.5 8h5M9.5 11h5"/>'),
  brain: svg('<path d="M3 12h3l2-5 3 10 2.5-7 1.5 2H21"/>'),
  doctor: svg('<rect x="3.5" y="4" width="17" height="16" rx="3"/><path d="M12 8.5v7M8.5 12h7"/>'),
  shield: svg('<path d="M12 3l7 3v5c0 4.5-3 8-7 10-4-2-7-5.5-7-10V6l7-3z"/><path d="M9 12l2 2 4-4"/>'),
  alert: svg('<path d="M12 3.5l9 16H3l9-16z"/><path d="M12 10v4M12 17v.01"/>'),
  rule: svg('<path d="M4 7h16M4 12h10M4 17h6"/><circle cx="18" cy="16" r="3"/>'),
  heart: svg('<path d="M12 20s-7-4.3-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.7-7 10-7 10z"/>'),
  lock: svg('<rect x="5" y="10.5" width="14" height="10" rx="2.5"/><path d="M8 10.5V8a4 4 0 0 1 8 0v2.5"/>'),
  globe: svg('<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18"/>'),
  chart: svg('<path d="M4 20V4M4 20h16"/><path d="M8 16l4-5 3 3 5-7"/>'),
  coins: svg('<ellipse cx="12" cy="7" rx="7" ry="3"/><path d="M5 7v5c0 1.7 3.1 3 7 3s7-1.3 7-3V7"/><path d="M5 12v5c0 1.7 3.1 3 7 3s7-1.3 7-3v-5"/>'),
  building: svg('<path d="M4 21V5l8-2 8 2v16"/><path d="M9 9h1M14 9h1M9 13h1M14 13h1M10 21v-4h4v4"/>'),
  users: svg('<circle cx="9" cy="8" r="3.2"/><path d="M3 20c.5-3.5 3-5.5 6-5.5s5.5 2 6 5.5"/><path d="M16 5.2a3 3 0 0 1 0 5.6M18 14.8c1.7.7 2.7 2.4 3 5.2"/>'),
  boot: svg('<path d="M8 3h6v8l5 3v5H5v-4l3-2V3z"/>'),
  handshake: svg('<path d="M3 11l4-4 4 2 4-2 6 5-6 6-3-2-3 2-6-5z"/>'),
  seed: svg('<path d="M12 21v-9"/><path d="M12 12c0-4 2.5-7 7-7 0 4-2.5 7-7 7z"/><path d="M12 15c0-3-2-5-6-5 0 3 2 5 6 5z"/>'),
  flag: svg('<path d="M5 21V4M5 4h12l-2 4 2 4H5"/>'),
  sun: svg('<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.5 1.5M17.5 17.5L19 19M5 19l1.5-1.5M17.5 6.5L19 5"/>'),
  moon: svg('<path d="M20 14.5A8 8 0 0 1 9.5 4 8 8 0 1 0 20 14.5z"/>'),
  menu: svg('<path d="M4 7h16M4 12h16M4 17h16"/>'),
  close: svg('<path d="M6 6l12 12M18 6L6 18"/>'),
  thermo: svg('<path d="M10 14.5V5a2 2 0 1 1 4 0v9.5a4 4 0 1 1-4 0z"/><path d="M12 9v7"/>'),
  mat: svg('<rect x="3" y="7" width="18" height="10" rx="3"/><path d="M8 11h8M8 14h5"/>'),
  sock: svg('<path d="M8 3h7v9l4 3v4a2 2 0 0 1-2 2H9a4 4 0 0 1-4-4v-3l3-2V3z"/>'),
  screen: svg('<rect x="4" y="4" width="16" height="12" rx="2"/><path d="M9 20h6M12 16v4"/>'),
  user: svg('<circle cx="12" cy="8" r="4"/><path d="M4 21c.7-4 4-6.5 8-6.5s7.3 2.5 8 6.5"/>'),
  mail: svg('<rect x="3" y="5" width="18" height="14" rx="2.5"/><path d="M3.5 7l8.5 6 8.5-6"/>'),
};
