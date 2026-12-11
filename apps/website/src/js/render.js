// Renders every research-driven block from src/content/research.json into [data-render="name"]
// slots, then numbers footnotes in document order and builds the sources lists.
// Visuals (rings, bars, dot grids, charts) are plain SVG/CSS; motion.js animates them.
import research from '../content/research.json';
import { ICONS } from './icons.js';
import { buildFeet, buildMiniHeat } from './visuals.js';
import { setupI18nToggle } from './i18n.js';

const SRC = Object.fromEntries(research.sources.map((s) => [s.id, s]));
const STAT = Object.fromEntries(research.stats.map((s) => [s.id, s]));
const sec = research.sections;
const bm = sec.business_model;
const SVGNS = 'http://www.w3.org/2000/svg';

const esc = (s = '') =>
  String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

/** footnote markers, numbered later by numberFootnotes() */
export const fn = (ids = []) =>
  (Array.isArray(ids) ? ids : [ids])
    .filter(Boolean)
    .map((id) => `<sup class="fn" data-src="${esc(id)}"></sup>`)
    .join('');

/** wrap every number in a value string in a span that can count up */
const countable = (value) =>
  esc(value).replace(/\d[\d,]*(?:\.\d+)?/g, (m) => `<span class="count" data-to="${m}">${m}</span>`);

/** like countable(), but a trailing word ("million", "crore") is set small */
const countableUnit = (value) => {
  const m = String(value).match(/^(.*?\d[\d,.]*%?)(\s+[A-Za-z].*)?$/);
  return m ? countable(m[1]) + (m[2] ? `<small>${esc(m[2])}</small>` : '') : countable(value);
};

/** first sentence of a longer text (keeps the page short; the full text stays in research.json) */
const first = (s = '') => (String(s).match(/^.*?[.!?](?=\s|$)/) || [String(s)])[0];

const inr = (n) => `₹${Number(n).toLocaleString('en-IN')}`;

/* ------------------------------------------------------------------ visual builders */
const ring = ({ pct, label, tone = '', suffix = '%', value }) => `
  <div class="ring ${tone ? `ring--${tone}` : ''}" role="img" aria-label="${esc(label)}">
    <svg viewBox="0 0 200 200" aria-hidden="true">
      <circle class="ring__track" cx="100" cy="100" r="90" />
      <circle class="ring__arc" cx="100" cy="100" r="90" pathLength="100" stroke-dasharray="100" stroke-dashoffset="${100 - pct}" />
    </svg>
    <div class="ring__c"><b><span class="count" data-to="${value ?? pct}">${value ?? pct}</span>${suffix}</b><span class="label">${esc(label)}</span></div>
  </div>`;

/** items: [{label, value, shown, tone}], scaled against max (default: largest value) */
const bars = (items, { max } = {}) => {
  const m = max ?? Math.max(...items.map((i) => i.value));
  return `<div class="bars">${items
    .map(
      (i) => `<div class="bar ${i.tone ? `bar--${i.tone}` : ''}">
        <div class="bar__row"><span>${esc(i.label)}</span><b>${esc(i.shown ?? i.value)}</b></div>
        <div class="bar__track" aria-hidden="true"><span class="bar__fill" style="--w:${((i.value / m) * 100).toFixed(1)}%"></span></div>
      </div>`
    )
    .join('')}</div>`;
};

const dots = (solid, extra) =>
  `<div class="dots" role="img" aria-label="${solid} to ${solid + extra} in every 100 people with diabetes">${Array.from({ length: 100 }, (_, i) =>
    `<i class="${i < solid ? 'on' : i < solid + extra ? 'on2' : ''}"></i>`
  ).join('')}</div>
  <div class="legend mono"><span><i style="background:var(--alert)"></i>${solid} in 100 (low end)</span><span><i style="background:var(--warn)"></i>up to ${solid + extra} in 100 (high end)</span></div>`;

const card = (tone, { icon, label, title, body, extra = '' }) => `
  <article class="card card--${tone}">
    <div class="card__top"><span class="card__icon">${ICONS[icon] || ''}</span><span class="label">${esc(label)}</span></div>
    <h3>${esc(title)}</h3>
    <p>${body}</p>${extra}
  </article>`;

/* ------------------------------------------------------------------ home */
const TEASERS = [
  { href: 'how-it-works.html', tone: 'cobalt', icon: 'insole', n: '01', tag: 'The product', title: 'How it works', text: 'Insole, app, doctor portal and AI.' },
  { href: 'research.html', tone: 'green', icon: 'chart', n: '02', tag: 'The evidence', title: 'Research', text: 'The problem in numbers, and every source.' },
  { href: 'business.html', tone: 'red', icon: 'coins', n: '03', tag: 'The market', title: 'Business', text: 'Who pays and how it adds up.' },
  { href: 'pricing.html', tone: 'plum', icon: 'building', n: '04', tag: 'Indicative', title: 'Pricing', text: 'Four tiers, labelled as hypotheses.' },
  { href: 'roadmap.html', tone: 'cobalt', icon: 'flag', n: '05', tag: 'Proposed', title: 'Roadmap', text: 'From demo to pilot, and the regulatory path.' },
  { href: 'team.html', tone: 'green', icon: 'users', n: '06', tag: 'The project', title: 'About', text: 'Project overview, source and commit history.' },
];

const R = {};

R.teasers = () =>
  TEASERS.map(
    (t) => `<a class="card card--${t.tone} tease" href="${t.href}" data-reveal>
      <div class="card__top"><span class="label">${t.n}</span><span class="label">${t.tag}</span></div>
      <span class="card__icon" style="width:64px;height:64px">${ICONS[t.icon]}</span>
      <div><h3>${t.title}</h3><p style="margin-top:10px">${t.text}</p></div>
      <span class="link">Open <span class="arr" aria-hidden="true">→</span></span>
    </a>`
  ).join('');

R['home-stats'] = () =>
  ['india_diabetes', 'lifetime_dfu_risk', 'amputation_preceded']
    .map((id) => {
      const s = STAT[id];
      return `<div class="stat"><p class="stat__v">${countableUnit(s.value)}</p><p class="stat__l">${esc(s.label)}${fn(s.source_id)}</p></div>`;
    })
    .join('');

R['hero-card'] = (el) => {
  const svg = document.createElementNS(SVGNS, 'svg');
  svg.setAttribute('aria-hidden', 'true');
  el.appendChild(svg);
  buildMiniHeat(svg);
};

/* ------------------------------------------------------------------ how it works */
export const STEPS = [
  { key: 'Shoe', icon: 'insole', title: 'SoleSense insoles', body: 'Pressure and temperature, every minute.' },
  { key: 'Phone', icon: 'phone', title: 'The patient app', body: 'Bluetooth in, a daily check-in, read aloud.' },
  { key: 'Personal AI', icon: 'brain', title: 'Rules, then your baseline', body: 'Compared with your own last 28 days.' },
  { key: 'Doctor', icon: 'doctor', title: 'A clinician decides', body: 'Riskiest first. The app never diagnoses.' },
];

R.flow = () => `
  <div class="flow__line" aria-hidden="true"><svg viewBox="0 0 100 4" preserveAspectRatio="none"><line x1="0" y1="2" x2="100" y2="2" vector-effect="non-scaling-stroke" pathLength="1" /></svg></div>
  ${STEPS.map(
    (s, i) => `<div class="flow__step" data-flow="${i}">
      <span class="flow__node">${ICONS[s.icon]}</span>
      <p class="label">0${i + 1} · ${s.key}</p>
      <h3>${esc(s.title)}</h3>
      <p>${esc(s.body)}</p>
    </div>`
  ).join('')}`;

R.specs = () =>
  ['<b>6</b> pressure sites per foot', '<b>3</b> temperature sites per foot', 'Bluetooth Low Energy to the phone', 'Measures only. No current into the skin']
    .map((t) => `<li>${t}</li>`)
    .join('');

R.feet = (el) => {
  const svg = document.createElementNS(SVGNS, 'svg');
  svg.setAttribute('role', 'img');
  svg.setAttribute('aria-label', 'Left and right insole outlines seen from above with six pressure sites and three temperature sites each. The left first-metatarsal site warms from blue to amber and the left-right difference reaches 2.4 degrees Celsius. Simulated data.');
  el.appendChild(svg);
  buildFeet(svg);
};

R.chart = (el) => {
  const X0 = 70, X1 = 780, Y0 = 350, Y1 = 40, MAX = 4, N = 29;
  const x = (i) => X0 + ((X1 - X0) * i) / (N - 1);
  const y = (v) => Y0 - ((Y0 - Y1) * v) / MAX;
  // simulated ΔT series: stable near 0.31 °C, then the five-day rise seen in the demo backend
  const data = [0.28, 0.35, 0.22, 0.31, 0.4, 0.27, 0.33, 0.25, 0.36, 0.3, 0.21, 0.34, 0.29, 0.38, 0.31, 0.26, 0.33, 0.3, 0.24, 0.37, 0.32, 0.28, 0.35, 0.3, 0.62, 1.1, 1.8, 2.9, 3.31];
  let grid = '';
  for (let v = 0; v <= MAX; v++) grid += `<line x1="${X0}" x2="${X1}" y1="${y(v)}" y2="${y(v)}" /><text x="${X0 - 14}" y="${y(v) + 4}" text-anchor="end">${v}°</text>`;
  [[0, '−28 D', 'start'], [14, '−14 D', 'middle'], [28, 'TODAY', 'end']].forEach(([i, t, a]) => (grid += `<text x="${x(i)}" y="${Y0 + 30}" text-anchor="${a}">${t}</text>`));
  grid += `<text x="${X0}" y="${Y1 - 18}">LEFT–RIGHT FOREFOOT ΔT · SIMULATED</text>`;

  const hi = (i) => 0.66 + 0.05 * Math.sin(i * 0.9);
  const lo = (i) => 0.04 + 0.03 * Math.cos(i * 0.7);
  let band = `M ${x(0)} ${y(hi(0))}`;
  for (let i = 1; i < N; i++) band += ` L ${x(i)} ${y(hi(i))}`;
  for (let i = N - 1; i >= 0; i--) band += ` L ${x(i)} ${y(lo(i))}`;
  const line = data.slice(0, 25).map((v, i) => `${i ? 'L' : 'M'} ${x(i)} ${y(v)}`).join(' ');
  const spike = data.slice(24).map((v, k) => `${k ? 'L' : 'M'} ${x(24 + k)} ${y(v)}`).join(' ');
  const dx = x(28), dy = y(3.31);

  el.innerHTML = `<svg class="chart" viewBox="0 0 820 400" role="img" aria-labelledby="chart-desc">
    <desc id="chart-desc">Simulated chart of left-right forefoot temperature difference over 29 days. A personal baseline band sits around 0.3 degrees. On the last day the value spikes to 3.31 degrees, above both the band and the 2.2 degree clinical rule.</desc>
    <g class="chart__grid">${grid}</g>
    <path class="chart__band" d="${band} Z" />
    <text class="chart__band-label" x="${X0 + 8}" y="${y(hi(2)) - 10}">YOUR USUAL RANGE · 28 DAYS</text>
    <line class="chart__rule" x1="${X0}" x2="${X1}" y1="${y(2.2)}" y2="${y(2.2)}" />
    <text class="chart__rule-label" x="${X0 + 8}" y="${y(2.2) - 10}">CLINICAL RULE · ΔT &gt; 2.2 °C</text>
    <path class="chart__line draw" d="${line}" fill="none" pathLength="1" />
    <path class="chart__spike draw" d="${spike}" fill="none" pathLength="1" />
    <circle class="chart__pulse" cx="${dx}" cy="${dy}" r="7" />
    <circle class="chart__dot" cx="${dx}" cy="${dy}" r="7" />
    <text class="chart__val" x="${dx - 16}" y="${dy + 5}" text-anchor="end">3.31 °C</text>
  </svg>`;
};

R.phones = (el) => {
  el.innerHTML = `
  <div class="phone"><div class="phone__screen">
    <div class="phone__ribbon mono" data-i18n="common.demo_ribbon">CONCEPT DEMO – SIMULATED DATA</div>
    <div class="phone__bar"><span class="phone__hello" data-i18n="home.hello">Hello</span>
      <button class="langtoggle mono" type="button" aria-pressed="false" aria-label="Switch app mockup language between English and Hindi"><span class="is-on">EN</span><span>हिं</span></button></div>
    <p class="phone__label mono" data-i18n="home.summary_status">Your status today</p>
    <div class="statuscard"><div class="minring" aria-hidden="true"></div><div><p class="statuscard__title" data-i18n="status.review">Doctor review requested</p><p class="statuscard__note" data-i18n="common.screening_note">This is a screening result. Your doctor decides.</p></div></div>
    <div class="msg"><header class="msg__head mono"><span data-i18n="home.from_rule">CLINICAL RULE</span><span>06:42</span></header><p class="msg__body" data-i18n="rules.hotspot_2day">One spot on one foot has been warmer than the other foot for 2 days.</p></div>
    <div class="phone__btns"><span class="pbtn pbtn--primary" data-i18n="home.checkin_btn">Daily check-in</span><span class="pbtn" data-i18n="common.call_clinic">Call my clinic</span></div>
    <div class="phone__nav mono"><span class="is-on" data-i18n="nav.home">Home</span><span data-i18n="nav.shoes">Shoes</span><span data-i18n="nav.checkin">Check-in</span><span data-i18n="nav.chat">Chat</span></div>
  </div></div>
  <div class="phone"><div class="phone__screen">
    <div class="phone__ribbon mono" data-i18n="common.demo_ribbon">CONCEPT DEMO – SIMULATED DATA</div>
    <div class="phone__bar"><span class="phone__hello" data-i18n="nav.shoes">Shoes</span><span class="tag mono" data-i18n="common.simulated">SIMULATED</span></div>
    <p class="phone__label mono" data-i18n="shoes.heatmap">Today's heat-map</p>
    <div class="phone__heat"><svg class="miniheat" aria-hidden="true"></svg></div>
    <div class="kv"><span data-i18n="shoes.delta_t">Left–right temperature difference</span><b class="mono">2.4 °C</b></div>
    <div class="kv"><span data-i18n="shoes.steps">Steps</span><b class="mono">4,812</b></div>
    <div class="kv"><span data-i18n="shoes.humidity">Humidity in shoe</span><b class="mono">61%</b></div>
    <div class="phone__nav mono"><span data-i18n="nav.home">Home</span><span class="is-on" data-i18n="nav.shoes">Shoes</span><span data-i18n="nav.checkin">Check-in</span><span data-i18n="nav.chat">Chat</span></div>
  </div></div>
  <div class="phone"><div class="phone__screen">
    <div class="phone__ribbon mono" data-i18n="common.demo_ribbon">CONCEPT DEMO – SIMULATED DATA</div>
    <div class="phone__bar"><span class="phone__hello" data-i18n="checkin.title">Daily foot check-in</span></div>
    <div class="storybars" aria-hidden="true"><i class="f"></i><i class="f"></i><i class="h"></i><i></i><i></i><i></i><i></i><i></i></div>
    <p class="phone__label mono"><span data-i18n="checkin.question">QUESTION</span> 3 / 8</p>
    <p class="phone__q" data-i18n="checkin.wound">Is there a new blister or wound?</p>
    <div class="phone__btns phone__btns--yn"><span class="pbtn" data-i18n="common.yes">Yes</span><span class="pbtn pbtn--primary" data-i18n="common.no">No</span></div>
    <p class="phone__speak mono">◉ <span data-i18n="common.read_aloud">Read aloud</span></p>
    <div class="phone__nav mono"><span data-i18n="nav.home">Home</span><span data-i18n="nav.shoes">Shoes</span><span class="is-on" data-i18n="nav.checkin">Check-in</span><span data-i18n="nav.chat">Chat</span></div>
  </div></div>`;
  el.querySelectorAll('.miniheat').forEach((svg) => buildMiniHeat(svg, { withLabel: false }));
  setupI18nToggle(el.parentElement);
};

/* doctor dashboard mock (statuses taken from the demo backend's synthetic personas) */
const STATUS_LABEL = { urgent: 'Urgent', review: 'Review', watch: 'Watch', no_change: 'No change', insufficient_data: 'Not enough data' };
const DASH = [
  { name: 'Lakshmi Iyer', status: 'urgent', top: 'Reported a wound and discharge', dt: '—' },
  { name: 'Ramesh Patil', status: 'review', top: 'Left forefoot 3.3 °C warmer, two days', dt: '3.31 °C' },
  { name: 'Sunita Deshmukh', status: 'review', top: 'High right forefoot pressure', dt: '—' },
  { name: 'Farhan Shaikh', status: 'watch', top: 'Steps ×2.6, one warm spot', dt: '—' },
  { name: 'Meena Kulkarni', status: 'insufficient_data', top: 'No readings for 4 days', dt: '—' },
  { name: 'Arjun Mehta', status: 'no_change', top: 'No unusual change', dt: '—' },
];
R.dashboard = (el) => {
  const counts = DASH.reduce((a, r) => ((a[r.status] = (a[r.status] || 0) + 1), a), {});
  el.innerHTML = `
  <div class="browser">
    <div class="browser__bar mono"><i></i><i></i><i></i><span>clinic.footguard.demo / patients</span><span class="browser__tag">CONCEPT DEMO – SIMULATED DATA</span></div>
    <div class="browser__body">
      <aside class="dash__side mono" aria-hidden="true"><b>FOOTGUARD</b><span class="is-on">Patients</span><span>Alerts</span><span>Call list</span><span>Schedule</span><span>ML lab</span></aside>
      <div class="dash__main">
        <div class="dash__head"><h3>Patients</h3><p class="mono muted">Dr. Sharma (demo)</p></div>
        <div class="dash__counts">${Object.keys(STATUS_LABEL).map((k) => `<span class="schip schip--${k}"><b>${counts[k] || 0}</b> ${STATUS_LABEL[k]}</span>`).join('')}</div>
        <table class="dash__table">
          <caption class="visually-hidden">Demo patient list sorted by status (simulated data)</caption>
          <thead class="mono"><tr><th scope="col">Patient</th><th scope="col">Status</th><th scope="col" class="hide-sm">Top finding</th><th scope="col" class="hide-sm">Max ΔT</th></tr></thead>
          <tbody>${DASH.map((r) => `<tr><th scope="row">${esc(r.name)}</th><td><span class="schip schip--${r.status}">${STATUS_LABEL[r.status]}</span></td><td class="hide-sm">${esc(r.top)}</td><td class="hide-sm mono">${r.dt}</td></tr>`).join('')}</tbody>
        </table>
      </div>
    </div>
  </div>`;
};

R.safety = () =>
  [
    ['alert', 'Red flags skip the AI', 'A new wound or fever is urgent, whatever the sensors say.'],
    ['rule', 'Rules beat the model', 'The model can add a finding. It can never silence one.'],
    ['heart', '"No change" is not "healthy"', 'Every calm result says so. Missing data is never shown as fine.'],
    ['doctor', 'The doctor decides', 'Every alert lands on a clinician dashboard.'],
  ]
    .map(([ic, t, b], i) => card(['cobalt', 'green', 'plum', 'red'][i], { icon: ic, label: `0${i + 1}`, title: t, body: esc(b) }))
    .join('');

/* ------------------------------------------------------------------ research */
const stat = (id) => STAT[id];
const screenHtml = ({ n, tag, title, text, viz, rev, id }) => `
  <section class="screen" ${id ? `id="${id}"` : ''} aria-labelledby="s-${n}">
    <div class="wrap split ${rev ? 'split--rev' : ''}">
      <div class="split__text" data-stagger>
        <p class="label eyebrow">${n} · ${tag}</p>
        <h2 id="s-${n}" class="display">${title}</h2>
        ${text}
      </div>
      <div class="viz panel" data-reveal>${viz}</div>
    </div>
  </section>`;

R['problem-screens'] = () => {
  const ind = stat('india_diabetes');
  const life = stat('lifetime_dfu_risk'), rec = stat('recurrence'), amp = stat('amputation_preceded');
  const cat = stat('catastrophic_spend');
  const p = sec.problem;
  return [
    screenHtml({
      n: '01', tag: 'Scale', title: 'A hundred million people in India',
      text: `<p class="lead"><b class="hl">${esc(ind.value)}</b> ${esc(ind.label.toLowerCase())}.${fn(ind.source_id)}</p>`,
      viz: `${ring({ pct: 11.4, label: 'of Indian adults', value: '11.4' })}
            ${bars([{ label: 'Adults with diabetes, 2024 (million)', value: 589, shown: '589 M' }, { label: 'Projected, 2050 (million)', value: 853, shown: '853 M', tone: 'warn' }])}`,
    }),
    screenHtml({
      n: '02', tag: 'Lifetime risk', title: 'One in five to one in three', rev: true,
      text: `<p class="lead">${esc(first(life.detail))}${fn(life.source_id)}</p>
             ${bars([{ label: 'Foot ulcers in people with diabetes, worldwide', value: 6.3, shown: '6.3%' }, { label: 'Foot ulcers in people with diabetes, Asia', value: 5.5, shown: '5.5%', tone: 'warn' }], { max: 10 })}`,
      viz: dots(19, 15),
    }),
    screenHtml({
      n: '03', tag: 'Recurrence', title: 'Ulcers come back',
      text: `<p class="lead">${esc(first(rec.detail))}${fn(rec.source_id)}</p>`,
      viz: `${bars([{ label: 'Within 1 year of healing', value: 40, shown: '~40%', tone: 'warn' }, { label: 'Within 5 years of healing', value: 65, shown: '~65%', tone: 'alert' }], { max: 100 })}<p class="viz__cap label">Share of healed ulcers that recur${fn(rec.source_id)}</p>`,
    }),
    screenHtml({
      n: '04', tag: 'Amputation', title: 'Most amputations start as an ulcer', rev: true,
      text: `<p class="lead">${esc(first(amp.detail))}${fn(amp.source_id)}</p>`,
      viz: `${ring({ pct: 80, label: 'preceded by an ulcer', tone: 'alert', value: '80' })}`,
    }),
    screenHtml({
      n: '05', tag: 'Cost', title: 'The bill lands on the family',
      text: `<p class="lead">${esc(first(p[5].detail))}${fn(p[5].source_ids)}</p>`,
      viz: `${ring({ pct: 68.8, label: 'faced catastrophic spending', tone: 'warn', value: '68.8' })}<p class="viz__cap label" style="text-align:center">154 foot-ulcer patients, South India${fn(cat.source_id)}</p>`,
    }),
  ].join('');
};

const EVIDENCE_VIZ = {
  temp_lavery: () => bars([{ label: 'Standard care', value: 29.3, shown: '29.3%', tone: 'mute' }, { label: 'Daily temperature checks', value: 8.5, shown: '8.5%', tone: 'ok' }]),
  temp_meta: () => bars([{ label: 'Usual care (relative risk)', value: 1, shown: '1.00', tone: 'mute' }, { label: 'Daily temperature checks', value: 0.51, shown: '0.51', tone: 'ok' }]),
  temp_guideline: () => `<ul class="tags mono"><li>Once a day</li><li>Compare both feet</li><li>Rest if a foot is hot</li></ul>`,
  temp_mat: () => `${bars([{ label: 'Plantar ulcers flagged', value: 97, shown: '97%', tone: 'ok' }, { label: 'False-positive rate', value: 57, shown: '57%', tone: 'warn' }], { max: 100 })}<p class="mono label">Average lead time · 37 days</p>`,
  pressure_insole: () => bars([{ label: 'Usual care (rate ratio)', value: 1, shown: '1.00', tone: 'mute' }, { label: 'Pressure-alert insole', value: 0.29, shown: '0.29', tone: 'ok' }]),
  footwear_adherence: () => bars([{ label: 'Recurrence, comparison', value: 47.8, shown: '47.8%', tone: 'mute' }, { label: 'Recurrence, wore it ≥ 80% of steps', value: 25.7, shown: '25.7%', tone: 'ok' }]),
  multidisciplinary: () => bars([{ label: 'Reference', value: 1, shown: '1.00', tone: 'mute' }, { label: 'Ulcers, pressure-relieving footwear (RR)', value: 0.49, shown: '0.49', tone: 'ok' }, { label: 'Major amputation, team care (OR)', value: 0.4, shown: '0.40', tone: 'ok' }]),
};

const EVIDENCE_SHOW = ['temp_lavery', 'temp_meta', 'pressure_insole', 'honest_note'];
R.evidence = () =>
  sec.evidence
    .filter((e) => EVIDENCE_SHOW.includes(e.id))
    .map((e) => {
      const honest = e.id === 'honest_note';
      const viz = EVIDENCE_VIZ[e.id] ? EVIDENCE_VIZ[e.id]() : '';
      return `<article class="card ${honest ? 'card--plum' : ''}" data-reveal>
        <div class="card__top"><span class="label">${esc(e.strength)}</span>${honest ? `<span class="card__icon">${ICONS.shield}</span>` : ''}</div>
        <h3>${esc(e.headline)}</h3>
        <p>${esc(first(e.detail))}${fn(e.source_ids)}</p>
        ${viz}
      </article>`;
    })
    .join('');

R.metrics = () =>
  sec.impact_metrics
    .slice(0, 3)
    .map(
      (m, i) => `<article class="card" data-reveal>
        <div class="card__top"><span class="card__icon">${ICONS[['heart', 'alert', 'rule'][i]]}</span><span class="badge mono">${esc(m.status)}</span></div>
        <h4>${esc(m.metric)}</h4>
        <p class="mono" style="font-size:13px;color:var(--fg)">${esc(m.target)}</p>
      </article>`
    )
    .join('');

/* ------------------------------------------------------------------ business */
const SHORT = [['Clinic', 'subscription'], ['Insole', 'hardware'], ['Footwear', 'bundle'], ['Public &', 'insurer programmes'], ['Pharma', '& CSR']];
R.orbit = (el) => {
  const cx = 260, cy = 215, rx = 190, ry = 140;
  const nodes = bm.streams.map((s, i) => {
    const a = (-90 + i * 72) * (Math.PI / 180);
    return { i, x: cx + rx * Math.cos(a), y: cy + ry * Math.sin(a), s, top: i === 0 };
  });
  el.innerHTML = `<svg class="orbit" viewBox="0 0 520 430" role="img" aria-label="Five revenue streams around one monitored patient: ${bm.streams.map((s) => esc(s.name)).join(', ')}.">
    ${nodes.map((n) => `<line class="orbit__line draw" x1="${cx}" y1="${cy}" x2="${n.x.toFixed(1)}" y2="${n.y.toFixed(1)}" pathLength="1" />`).join('')}
    <circle class="orbit__core" cx="${cx}" cy="${cy}" r="52" />
    <text class="orbit__core-t" x="${cx}" y="${cy - 3}" text-anchor="middle">MONITORED</text>
    <text class="orbit__core-t" x="${cx}" y="${cy + 13}" text-anchor="middle">PATIENT</text>
    ${nodes.map((n) => {
      const [a, b] = SHORT[n.i] || [n.s.name, ''];
      const ty = n.top ? n.y - 38 : n.y + 42;
      return `<g class="orbit__g"><circle class="orbit__node" cx="${n.x.toFixed(1)}" cy="${n.y.toFixed(1)}" r="24" />
        <text class="orbit__n" x="${n.x.toFixed(1)}" y="${(n.y + 4).toFixed(1)}" text-anchor="middle">0${n.i + 1}</text>
        <text x="${n.x.toFixed(1)}" y="${ty.toFixed(1)}" text-anchor="middle">${esc(a)}</text><text x="${n.x.toFixed(1)}" y="${(ty + 14).toFixed(1)}" text-anchor="middle">${esc(b)}</text></g>`;
    }).join('')}
  </svg>`;
};

R.sizing = () => {
  const m = sec.market;
  const fmt = (n) => (n >= 1e6 ? `${(n / 1e6).toFixed(n >= 1e7 ? 1 : 2)}` : n.toLocaleString('en-IN'));
  const unit = (n) => (n >= 1e6 ? ' M' : '');
  const rows = [['TAM', m.tam, ''], ['SAM', m.sam, ''], ['SOM', m.som, ' · team target']];
  return `<div class="split">
    <div data-reveal><div class="tam" role="img" aria-label="Nested circles, not to scale: TAM contains SAM, which contains SOM">
      <div class="tam__c tam__c--tam"><span>TAM</span></div><div class="tam__c tam__c--sam"><span>SAM</span></div><div class="tam__c tam__c--som"><span>SOM</span></div></div>
      <p class="tam__note label">Illustrative, not to scale</p></div>
    <div class="tier-list" data-stagger>
      ${rows.map(([k, t, x]) => `<article class="tier-row">
        <p class="label">${k}${x}</p>
        <p class="stat__v"><span class="count" data-to="${fmt(t.patients)}">${fmt(t.patients)}</span>${unit(t.patients)} <small>people</small></p>
        <p class="mono" style="font-size:13px">${inr(t.annual_value_inr_crore)} crore / yr</p>
        <h4>${esc(t.headline)}${fn(t.source_ids)}</h4>
      </article>`).join('')}
      <p class="note">SAM and SOM rest on team assumptions. Values use the ₹299 a month hypothesis.</p>
    </div></div>`;
};

/* global scenario: one-time pair sales; every share is an assumption */
R['sizing-global'] = () => {
  const rows = [
    ['TAM', 'US$3.8–7.6 billion', '59–118 million pairs', '10–20% of 589 million adults with diabetes (assumed high-risk share)'],
    ['SAM', 'US$380–760 million', '5.9–11.8 million pairs', '10% of TAM within reach (assumption)'],
    ['SOM', 'US$3.8–7.6 million', '59,000–118,000 pairs', '1% of SAM as early share (assumption)'],
  ];
  return `<div class="grid grid--3">${rows
    .map(([k, value, pairs, how], i) =>
      card(['cobalt', 'plum', 'green'][i], { icon: 'chart', label: k, title: value, body: `${esc(pairs)}. ${esc(how)}${k === 'TAM' ? fn('idf_atlas_2025') : ''}.` })
    )
    .join('')}</div>
  <p class="note" style="margin-top:20px">One-time hardware sales at US$65 a pair (about ₹5,999). A planning scenario, not observed market data.</p>`;
};

R.cagr = () =>
  `<div class="stats stats--4">${[
    ['7.7%', 'Diabetic footwear, global', 'US$13.98bn by 2030 (2025–2030)', 'gvr_footwear'],
    ['11.9%', 'In-shoe sensors, global', 'US$186M in 2025 to US$570.5M by 2035', 'emergen_inshoe'],
    ['18.7%', 'Smart insoles, global', 'US$202.1M in 2025 to US$798.2M by 2033; rate worked out from these two values', 'vmr_smart_insole'],
    ['9.36%', 'Diabetic footwear, India', 'US$40.3M in 2025 to US$90.2M by 2034', 'dmi_india_footwear'],
  ]
    .map(([v, l, d, id]) => `<div class="stat"><p class="stat__v">${countable(v)}</p><p class="stat__l">${esc(l)}${fn(id)}</p><p class="stat__src mono">${esc(d)}</p></div>`)
    .join('')}</div>
  <p class="note" style="margin-top:20px">Commercial estimates for neighbouring markets, not for FootGuard. Publishers disagree widely on size.</p>`;

R.streams = () =>
  bm.streams
    .map((s, i) =>
      card(['cobalt', 'green', 'red', 'plum', 'cobalt'][i], {
        icon: ['building', 'insole', 'boot', 'handshake', 'heart'][i],
        label: `0${i + 1}`,
        title: s.name,
        body: esc(first(s.what)),
      })
    )
    .join('');

R.unit = () => {
  const u = bm.unit_economics;
  const pm = u.per_patient_month_inr;
  const costs = [
    ['Hardware (24-month amortisation)', pm.costs.hardware_amortisation_24m, 'c1'],
    ['Cloud, SMS, IVR', pm.costs.cloud_sms_ivr, 'c2'],
    ['Care coordination & support', pm.costs.care_coordination_support, 'c3'],
    ['Channel commission (15%)', pm.costs.channel_commission_15pct, 'c4'],
    ['Contribution', pm.contribution, 'c5'],
  ];
  return `<div class="split">
    <div class="split__text" data-stagger>
      <p class="label">Revenue per patient per month</p>
      <p class="big"><span class="count" data-to="${pm.revenue.total}">${pm.revenue.total}</span><small> ₹</small></p>
      <p class="lead">${inr(pm.revenue.subscription)} subscription + ${inr(pm.revenue.insole_lease)} insole lease.</p>
      <div class="grid grid--2">
        <div class="stat" style="padding:0"><p class="stat__v"><span class="count" data-to="${pm.contribution_margin_pct}">${pm.contribution_margin_pct}</span>%</p><p class="stat__l">contribution margin</p></div>
        <div class="stat" style="padding:0;border:0"><p class="stat__v"><span class="count" data-to="${u.payback_months}">${u.payback_months}</span></p><p class="stat__l">months to pay back the insole</p></div>
      </div>
    </div>
    <div class="viz panel" data-reveal>
      <div class="stack" role="img" aria-label="Breakdown of ${inr(pm.revenue.total)} monthly revenue per patient: ${costs.map((c) => `${c[0]} ${inr(c[1])}`).join(', ')}">
        ${costs.map((c) => `<span class="${c[2]}" style="--w:${((c[1] / pm.revenue.total) * 100).toFixed(2)}%"></span>`).join('')}
      </div>
      <ul class="legend--col">${costs.map((c) => `<li><i class="${c[2]}"></i>${esc(c[0])}<b>${inr(c[1])}</b></li>`).join('')}</ul>
      <p><span class="badge badge--warn mono">${esc(u.status)}</span></p>
    </div>
  </div>`;
};

R.gtm = () =>
  `<ol class="steps" data-stagger>${bm.go_to_market
    .map((g) => `<li><h4>${esc(g.step)}</h4><p>${esc(g.detail.split(/[;,]/)[0])}</p></li>`)
    .join('')}</ol>`;

R.scale = () =>
  bm.scale_context
    .filter((_, i) => i !== 1)
    .map((s) => {
      const v = (s.fact.match(/\d[\d.,]*\s(?:crore|lakh)/) || [''])[0];
      return `<div class="stat"><p class="stat__v">${countableUnit(v)}</p><p class="stat__l">${esc(s.fact)}${fn(s.source_id)}</p></div>`;
    })
    .join('');

const COMP_ICONS = ['mat', 'sock', 'insole', 'screen', 'boot', 'thermo'];
R.competitors = () =>
  `<div class="table-wrap" data-reveal><table class="table table--stack">
    <caption class="visually-hidden">Competitors and how FootGuard differs</caption>
    <thead><tr><th scope="col">Who</th><th scope="col">What it is</th><th scope="col">What FootGuard does differently</th></tr></thead>
    <tbody>${sec.competitors
      .slice(0, 4)
      .map(
        (c, i) => `<tr>
        <th scope="row"><span class="card__icon" style="width:40px;height:40px;margin-bottom:10px;display:grid;color:var(--accent)">${ICONS[COMP_ICONS[i]]}</span>${esc(c.name)}${fn(c.source_ids)}<br><span class="mono muted" style="font-weight:400">${esc(c.region)}</span></th>
        <td data-label="What it is">${esc(first(c.what))}</td>
        <td data-label="FootGuard"><b>${esc(first(c.difference))}</b></td>
      </tr>`
      )
      .join('')}</tbody>
  </table></div>`;

/* ------------------------------------------------------------------ pricing */
const range = (str) => {
  const m = str.match(/₹(\d[\d,]*)\s*[–-]\s*₹?(\d[\d,]*)/);
  return m ? [parseInt(m[1].replace(/,/g, ''), 10), parseInt(m[2].replace(/,/g, ''), 10)] : null;
};
const clinicRange = range(bm.pricing_hypotheses[0].price);
const publicRange = range(bm.pricing_hypotheses[3].price);
const rev = bm.unit_economics.per_patient_month_inr.revenue;

const TIERS = [
  {
    key: 'clinic', name: 'Clinic subscription', who: 'Diabetology and podiatry clinics',
    m: [rev.subscription], note: `Range ${inr(clinicRange[0])}–${inr(clinicRange[1])}`,
    list: ['Clinic dashboard, riskiest first', `Range ${inr(clinicRange[0])}–${inr(clinicRange[1])}`],
    src: bm.pricing_hypotheses[0].source_ids,
  },
  {
    key: 'bundle', name: 'Clinic + insole lease', who: 'Subscription plus a leased insole', feat: true,
    m: [rev.total], note: `${inr(rev.subscription)} subscription + ${inr(rev.insole_lease)} lease`,
    list: ['Everything in Clinic subscription', `${inr(rev.subscription)} + ${inr(rev.insole_lease)} lease`],
    src: [],
  },
  {
    key: 'public', name: 'Public programme', who: 'State programmes and insurers',
    m: publicRange, note: 'Per enrolled high-risk patient',
    list: ['High-risk patients only', 'IVR instead of a smartphone app'],
    src: [],
  },
  {
    key: 'partner', name: 'Partners', who: 'Footwear, pharma and CSR',
    m: null, note: 'Revenue share or sponsored devices',
    list: ['Insole inside offloading footwear', 'Revenue share or sponsored devices'],
    src: [],
  },
];

const TIER_TONE = ['cobalt', 'red', 'green', 'plum'];
const TIER_ICON = ['building', 'insole', 'flag', 'handshake'];

R.tiers = () =>
  TIERS.map((t, i) => {
    const mo = t.m ? (t.m.length === 1 ? inr(t.m[0]) : `${inr(t.m[0])}–${t.m[1]}`) : 'Custom';
    const yr = t.m ? (t.m.length === 1 ? inr(t.m[0] * 12) : `${inr(t.m[0] * 12)}–${(t.m[1] * 12).toLocaleString('en-IN')}`) : 'Custom';
    return `<article class="card card--${TIER_TONE[i]} tier tier--${t.key} ${t.feat ? 'tier--feat' : ''}" data-reveal>
      <div class="card__top"><span class="card__icon">${ICONS[TIER_ICON[i]]}</span><span class="badge mono">${t.feat ? 'Base case · ' : ''}Indicative</span></div>
      <h3>${esc(t.name)}</h3>
      <p class="tier__who">${esc(t.who)}${fn(t.src)}</p>
      <div>
        <p class="tier__price" data-m="${mo}" data-y="${yr}">${mo}</p>
        <p class="tier__unit" data-um="${t.m ? 'per patient / month' : 'by agreement'}" data-uy="${t.m ? 'per patient / year' : 'by agreement'}">${t.m ? 'per patient / month' : 'by agreement'}</p>
      </div>
      <ul class="tier__list">${t.list.map((l) => `<li>${esc(l)}</li>`).join('')}</ul>
      <a class="btn" href="#context">Why this price <span class="arr" aria-hidden="true">→</span></a>
    </article>`;
  }).join('');

R['price-compare'] = () =>
  bars(
    [
      { label: 'Clinic subscription', value: rev.subscription, shown: inr(rev.subscription) },
      { label: 'Clinic + insole lease', value: rev.total, shown: inr(rev.total), tone: 'warn' },
      { label: 'Public programme (upper end)', value: publicRange[1], shown: `${inr(publicRange[0])}–${publicRange[1]}`, tone: 'ok' },
    ],
    { max: rev.total }
  ) + `<p class="viz__cap label">Price per patient per month, indicative</p>`;

R['price-context'] = () => {
  const ph = bm.pricing_hypotheses[0];
  const yearly = rev.subscription * 12;
  return `${ring({ pct: 12, label: 'of one ulcer\'s yearly cost', value: '12' })}
    ${bars([{ label: `A year of subscription at ${inr(rev.subscription)} a month`, value: yearly, shown: inr(yearly) }, { label: 'Median annual out-of-pocket cost of one foot ulcer', value: 29775, shown: inr(29775), tone: 'alert' }])}
    <p class="viz__cap label">${esc(ph.status)}${fn(ph.source_ids)}</p>`;
};

R['hardware-bars'] = () =>
  bars([
    { label: 'Prototype bill of materials (cost)', value: 7600, shown: '≈ ₹7,600', tone: 'alert' },
    { label: 'Volume sale price (price)', value: 3999, shown: '₹3,999', tone: 'warn' },
    { label: 'Volume bill of materials, upper target (cost)', value: 2500, shown: '≤ ₹2,500' },
    { label: 'Volume bill of materials, lower target (cost)', value: 1500, shown: '₹1,500', tone: 'ok' },
  ]) + `<p class="viz__cap label">Per insole pair · lease at volume ₹149 / month</p>`;

/* ------------------------------------------------------------------ roadmap + regulatory */
const ROADMAP_SHORT = [
  ['Working demo on simulated data', 'One shoe wired live'],
  ['Insole pair, calibrated', '2–3 partner clinics, ethics approval'],
  ['Cheaper printed pressure sheet', 'Hindi IVR, models validated on pilot data'],
  ['Public programmes and insurers', 'A prospective ulcer-outcome study'],
];
R.roadmap = () =>
  sec.roadmap
    .map(
      (r, i) => `<li class="phase" data-phase="${i}">
        <span class="phase__dot" aria-hidden="true"></span>
        <div><p class="label phase__k">Step 0${i + 1}${i === 0 ? ' · in progress' : ''}</p><h3>${esc(r.phase)}</h3></div>
        <ul class="checks">${ROADMAP_SHORT[i].map((it) => `<li>${esc(it)}</li>`).join('')}</ul>
      </li>`
    )
    .join('');

R.ladder = () =>
  `<div class="ladder" role="img" aria-label="Medical device classes A to D under the Medical Devices Rules 2017. Likely Class B, unconfirmed.">
    ${[['A', 'Low'], ['B', 'Low-moderate'], ['C', 'Moderate-high'], ['D', 'High']]
      .map(([k, d]) => `<div class="ladder__step ${k === 'B' ? 'is-hit' : ''}"><b>${k}</b><span class="mono">${d}</span>${k === 'B' ? '<span class="mono">Likely · unconfirmed</span>' : ''}</div>`)
      .join('')}
  </div>`;

R.regulatory = () =>
  sec.regulatory
    .filter((r) => /CDSCO: Medical|DPDP|Clinical safety/.test(r.headline))
    .map(
      (r) => `<article class="regitem" data-reveal>
        <header><h4>${esc(r.headline)}</h4><span class="badge mono">${esc(r.status)}</span></header>
        <p>${esc(first(r.detail))}${fn(r.source_ids)}</p>
      </article>`
    )
    .join('');

/* ------------------------------------------------------------------ team */
R.team = () =>
  [1, 2, 3, 4]
    .map(
      (n) => `<li class="card card--${['cobalt', 'green', 'red', 'plum'][n - 1]}"><div class="avatar" aria-hidden="true">${ICONS.user}</div><p class="label">Team member · role</p></li>`
    )
    .join('');

/* ------------------------------------------------------------------ footnotes + sources */
export function numberFootnotes() {
  const order = [];
  document.querySelectorAll('sup.fn[data-src]').forEach((el) => {
    const id = el.dataset.src;
    const s = SRC[id];
    if (!s) {
      console.warn('[footnotes] unknown source', id);
      el.remove();
      return;
    }
    let n = order.indexOf(id);
    if (n < 0) n = order.push(id) - 1;
    el.innerHTML = `<a href="#src-${id}" aria-label="Source ${n + 1}: ${esc(s.title)}">${n + 1}</a>`;
  });
  const row = (id, i) => {
    const s = SRC[id];
    return `<li id="src-${id}" value="${i + 1}"><a href="${esc(s.url)}" target="_blank" rel="noopener noreferrer">${esc(s.title)}</a> <span>${esc(s.publisher)}, ${esc(s.year)}.</span></li>`;
  };
  document.querySelectorAll('[data-render="sources"]').forEach((el) => {
    el.innerHTML = order.map(row).join('');
  });
  document.querySelectorAll('[data-render="sources-all"]').forEach((el) => {
    el.innerHTML = order.map(row).join('');
  });
}

/* ------------------------------------------------------------------ global figures, on every page */
/* Sources are linked inline because most pages have no footnote list. */
function mountGlobalData() {
  const main = document.getElementById('main');
  if (!main) return;
  const link = (id, text) => `<a href="${esc(SRC[id].url)}" target="_blank" rel="noopener noreferrer">${esc(text)}</a>`;
  const items = [
    ['589 million', 'adults live with diabetes worldwide, projected to reach 853 million by 2050', 'idf_atlas_2025', 'IDF Atlas, 2024 figures'],
    ['18.6 million', 'people develop a diabetic foot ulcer each year', 'armstrong_jama_2023', 'JAMA, 2023'],
    ['6.3%', 'of people with diabetes have a foot ulcer (5.5% in Asia)', 'zhang_2017', 'Annals of Medicine, 2017'],
    ['80%', 'of diabetes-related lower-limb amputations follow a foot ulcer', 'armstrong_jama_2023', 'JAMA, 2023'],
  ];
  const html = `<section class="screen screen--tight" aria-labelledby="global-title">
    <div class="wrap">
      <h2 id="global-title" class="label" style="margin-bottom:20px">The global picture</h2>
      <div class="stats stats--4">${items
        .map(([v, l, id, src]) => `<div class="stat"><p class="stat__v">${countableUnit(v)}</p><p class="stat__l">${esc(l)}</p><p class="stat__src mono">${link(id, src)}</p></div>`)
        .join('')}</div>
      <p class="stat__note">Global market, commercial estimates: smart insoles ${link('vmr_smart_insole', 'US$202.1M in 2025, US$798.2M by 2033')}; diabetic foot ulcer treatment ${link('fbi_dfu', 'US$7.14B in 2025, US$12.46B by 2034')}.</p>
    </div>
  </section>`;
  const sources = main.querySelector('[data-render^="sources"]')?.closest('section');
  if (sources) sources.insertAdjacentHTML('beforebegin', html);
  else main.insertAdjacentHTML('beforeend', html);
}

/** Render every [data-render] slot on the page, then number footnotes. */
export function renderAll() {
  mountGlobalData();
  document.querySelectorAll('[data-render]').forEach((el) => {
    const name = el.dataset.render;
    if (name === 'sources' || name === 'sources-all') return;
    const fnr = R[name];
    if (!fnr) return console.warn('[render] no renderer for', name);
    const out = fnr(el);
    if (typeof out === 'string') el.innerHTML = out;
  });
  document.querySelectorAll('[data-icon]').forEach((el) => (el.innerHTML = ICONS[el.dataset.icon] || ''));
  numberFootnotes();
}


