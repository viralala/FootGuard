// SVG foot outlines + sensor sites.
// Positions come from backend/app/sensors.py SITE_POSITIONS: x, y in a 0..1 box of a
// RIGHT foot seen from above (toes at y = 0). The left foot mirrors x.

export const SITE_POSITIONS = {
  hallux: [0.3, 0.1],
  met1: [0.28, 0.3],
  met3: [0.5, 0.3],
  met5: [0.72, 0.36],
  midfoot: [0.62, 0.6],
  heel: [0.48, 0.88],
};
export const PRESSURE_SITES = ['hallux', 'met1', 'met3', 'met5', 'midfoot', 'heel'];
export const TEMP_SITES = ['hallux', 'met1', 'heel'];

const NS = 'http://www.w3.org/2000/svg';
const W = 200;
const H = 400;

// right foot, 200 x 400 box, sole outline (toes drawn separately)
const SOLE =
  'M 38 96 C 26 132 30 172 58 214 C 74 240 66 286 58 326 C 50 372 76 396 104 396 ' +
  'C 136 396 154 372 150 334 C 147 292 158 252 168 204 C 177 162 184 122 174 94 ' +
  'C 162 66 124 74 104 76 C 80 78 50 70 38 96 Z';
const TOES = [
  [62, 42, 25, 30],
  [108, 50, 12, 14],
  [134, 58, 11, 13],
  [155, 71, 10, 12],
  [171, 88, 8.5, 10],
];

const el = (tag, attrs = {}, parent) => {
  const n = document.createElementNS(NS, tag);
  for (const [k, v] of Object.entries(attrs)) n.setAttribute(k, v);
  if (parent) parent.appendChild(n);
  return n;
};

const BASE_HEAT = {
  hallux: '#3b63e8',
  met1: '#3b63e8',
  met3: '#4a5cf0',
  met5: '#3b63e8',
  midfoot: '#3b63e8',
  heel: '#5a54f5',
};

/**
 * Draw one foot into group g.
 * @param {SVGGElement} g
 * @param {'L'|'R'} side
 * @param {{labels?: boolean, hot?: Record<string,string>}} opts
 */
export function drawFoot(g, side, opts = {}) {
  const mirror = side === 'L';
  const outline = el('g', mirror ? { transform: `translate(${W},0) scale(-1,1)` } : {}, g);
  el('path', { d: SOLE, class: 'foot__outline' }, outline);
  TOES.forEach(([cx, cy, rx, ry]) => el('ellipse', { cx, cy, rx, ry, class: 'foot__toe' }, outline));
  // ECG-like hairline across the arch: medico accent
  el('path', { d: 'M 70 262 L 92 262 L 98 248 L 106 280 L 112 262 L 140 262', class: 'foot__ecg' }, outline);

  const heatLayer = el('g', { class: 'heat-layer', filter: 'url(#heatblur)' }, g);
  const siteLayer = el('g', { class: 'site-layer' }, g);

  PRESSURE_SITES.forEach((site) => {
    const [fx, fy] = SITE_POSITIONS[site];
    const x = (mirror ? 1 - fx : fx) * W;
    const y = fy * H;
    const hot = opts.hot && opts.hot[site];
    el(
      'circle',
      {
        cx: x,
        cy: y,
        r: hot ? 30 : 24,
        fill: hot || BASE_HEAT[site],
        'fill-opacity': hot ? 0.95 : 0.55,
        class: `heat heat--${side}-${site}`,
      },
      heatLayer
    );
    el('circle', { cx: x, cy: y, r: 9, class: 'pring' }, siteLayer);
    el('circle', { cx: x, cy: y, r: 3.6, class: `pdot pdot--${side}-${site}`, 'data-site': site }, siteLayer);
    if (TEMP_SITES.includes(site)) el('circle', { cx: x, cy: y, r: 15, class: 'tmark' }, siteLayer);
    if (opts.labels) {
      const t = el('text', { x, y: y - 21, class: 'site-label', 'text-anchor': 'middle' }, siteLayer);
      t.textContent = site === 'midfoot' ? 'MID' : site.toUpperCase();
    }
  });
}

/** Full-size pair with per-site labels and a live delta-T chip (SoleSense visual). */
export function buildFeet(svg) {
  svg.setAttribute('viewBox', '0 0 460 500');
  const defs = el('defs', {}, svg);
  const fid = `hf-${Math.random().toString(36).slice(2, 7)}`;
  const f = el('filter', { id: fid, x: '-80%', y: '-80%', width: '260%', height: '260%' }, defs);
  el('feGaussianBlur', { stdDeviation: 9 }, f);
  const gL = el('g', { transform: 'translate(20,60)', class: 'foot foot--L' }, svg);
  const gR = el('g', { transform: 'translate(240,60)', class: 'foot foot--R' }, svg);
  drawFoot(gL, 'L', { labels: true });
  drawFoot(gR, 'R', { labels: true });
  svg.querySelectorAll('.heat-layer').forEach((h) => h.setAttribute('filter', `url(#${fid})`));
  [['LEFT', 120], ['RIGHT', 340]].forEach(([s, x]) => {
    const lt = el('text', { x, y: 484, class: 'site-label side-label', 'text-anchor': 'middle' }, svg);
    lt.textContent = s;
  });
  el('line', { class: 'dt-lead', x1: 230, y1: 40, x2: 164, y2: 180 }, svg);
  const g = el('g', { class: 'dt-label', transform: 'translate(166,26)' }, svg);
  el('rect', { x: 0, y: -16, width: 128, height: 30, rx: 15 }, g);
  const t = el('text', { x: 64, y: 4, 'text-anchor': 'middle', class: 'mono' }, g);
  t.innerHTML = 'ΔT +<tspan class="dt-val">0.0</tspan> °C';
}
/** Small static heat-map (chat card, phone). Left met1 is the hot spot. */
export function buildMiniHeat(svg, { withLabel = true } = {}) {
  svg.setAttribute('viewBox', '0 0 460 480');
  let defs = el('defs', {}, svg);
  const fid = `hb-${Math.random().toString(36).slice(2, 7)}`;
  const f = el('filter', { id: fid, x: '-80%', y: '-80%', width: '260%', height: '260%' }, defs);
  el('feGaussianBlur', { stdDeviation: 10 }, f);
  const gL = el('g', { transform: 'translate(20,60)' }, svg);
  const gR = el('g', { transform: 'translate(240,60)' }, svg);
  drawFoot(gL, 'L', { hot: { met1: '#facc15', hallux: '#ff5c8a' } });
  drawFoot(gR, 'R', {});
  svg.querySelectorAll('.heat-layer').forEach((h) => h.setAttribute('filter', `url(#${fid})`));
  if (withLabel) {
    const g = el('g', { class: 'dt-label', transform: 'translate(166,14)' }, svg);
    el('rect', { x: 0, y: -16, width: 128, height: 30, rx: 15 }, g);
    const t = el('text', { x: 64, y: 4, 'text-anchor': 'middle', class: 'mono' }, g);
    t.textContent = 'ΔT +2.4 °C';
    el('line', { class: 'dt-lead', x1: 230, y1: 28, x2: 164, y2: 180 }, svg);
  }
}

