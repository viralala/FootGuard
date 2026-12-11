# FootGuard 360 AI: marketing website

A multi-page Vite site. Each page covers one idea with text and a matching visual. The look follows the team's other product, Patient-Tap (charcoal ground, bone text, condensed Anton headings, serif card titles, mono small-caps labels, solid colour cards with large radii, cream pill buttons). No text, logo or images were copied from it.

> **Concept demo.** It is not a medical device and not for diagnosis, and all data is simulated. The footer (and a header pill on wide screens) says so on every page.

## Stack

- Vite 8 multi-page build, vanilla JS (ES modules), no framework
- GSAP 3 for the loader, reveals, counters and chart draw-ins; ScrollTrigger only for the two scrubs (heat-map, roadmap rail). One-shot reveals use IntersectionObserver
- Lenis smooth scroll (lerp 0.12), synced to ScrollTrigger
- Google Fonts: Anton, Geist (400, 600), Geist Mono (400, 500), Newsreader (400), Noto Sans Devanagari (Hindi phone mockup), and Inter 800 as a tiny `text=FootGuard` subset for the loader
- No images. Every visual is SVG or CSS. No backdrop-filter, no WebGL.

## Run

```powershell
cd apps/website
npm install
npm run dev        # http://localhost:5174
npm run build      # outputs dist/ with one HTML file per page (relative paths, deployable anywhere)
npm run preview    # serves dist/ on http://localhost:5174
```

## Pages

| File | Content and visuals |
|---|---|
| `index.html` | Home: hero with a SoleSense card, the hardware demo-video section, four-step flow, three headline numbers, example alert messages, teaser cards for every page |
| `how-it-works.html` | Insole sensors (foot SVG whose left forefoot warms as you scroll), the AI baseline chart, patient app phones with an EN/Hindi toggle, doctor portal mock, seven safety cards |
| `research.html` | Eight problem screens (rings, dot grid, bar charts), evidence cards with comparison bars, proposed pilot metrics, the full numbered sources list |
| `business.html` | Who-pays diagram, TAM/SAM/SOM circles, market report bars, revenue streams, unit-economics stacked bar, go-to-market steps, competitors table, differentiators |
| `pricing.html` | Four indicative tiers (monthly/yearly switch), price comparison bars, ulcer-cost context, hardware cost vs price bars |
| `roadmap.html` | Animated vertical timeline (Now, Next, Then, Later), CDSCO device-class ladder, regulatory notes |
| `team.html` | About, GitHub repository link, live paginated commit history, team/contact placeholders |

## Where things are

| File | What |
|---|---|
| `vite.config.js` | Multi-page `build.rollupOptions.input` (one entry per HTML file) |
| `src/js/main.js` | Entry used by every page: mounts the layout, renders content, wires the pricing switch, starts motion |
| `src/js/layout.js` | Shared header (nav with `aria-current` active state, mobile menu, theme toggle, solid background), shared footer with the disclaimer, and the `.fg-bars` element (four columns) used by both the loader and the page transition. Injected, so no HTML is duplicated |
| `src/js/loader.js` | The loader. Four cobalt columns with coloured rounded tails, with a four-piece footprint mark, "FootGuard" and a progress line on top. The content fades at 0.5 s and the columns pull up one after another; 1 s in total on every page load, with the page entrance starting at 0.7 s. Esc or click skips; `prefers-reduced-motion` gives a 0.45 s still frame. An inline head script plus a cobalt `::before` cover the page before JS mounts, so there is no flash. Lenis and scrolling are stopped while it is up |
| `src/js/demo.js` | Hardware demo video (see below) |
| `src/js/render.js` | Fills every `[data-render="name"]` slot from `src/content/research.json` (rings, bars, charts, tables, tiers), then numbers footnotes and builds the sources lists |
| `src/js/motion.js` | Lenis, reveals (IntersectionObserver, batched per frame), counters, ring/bar/chart draw-ins, timeline, and the leaving-a-page transition (the same four columns slide in from the bottom, then the next page loads) |
| `src/js/visuals.js` | SVG foot outlines and sensor sites. Positions match `backend/app/sensors.py` `SITE_POSITIONS`, with x mirrored for the left foot |
| `src/js/icons.js` | Small inline stroke icons |
| `src/js/i18n.js` | EN / Hindi toggle on the phone mockups, using the app's real strings from `shared/i18n/*.json` |
| `reference/` | The original React / Tailwind / shadcn sources the user supplied. Reference only: not built, not imported |
| `src/styles/main.css` | Design tokens, components, responsive rules (360 px to 1920 px), reduced-motion overrides |
| `src/content/research.json` | Every statistic and source (see `docs/08-RESEARCH.md` for confidence and caveats) |

To add a page: create `name.html` (copy the head and `<script type="module" src="./src/js/main.js">` from any page, set `<body data-page="name">`), add it to `input` in `vite.config.js` and to `PAGES` in `src/js/layout.js`.

## Pricing cards

The four tiers are standard solid-colour cards (cobalt, red, green, plum) with a serif title, mono label, display-font price, two bullets and a cream pill button. Monthly/Yearly (monthly x 12) switch updates the price text in place. All tiers carry an Indicative badge.

## Hardware demo video (home)

The section below the hero is a 16:9 rounded player with browser-style chrome. Drop the files in `public/media/`:

- `hardware-demo.mp4`
- `hardware-demo-poster.jpg` (optional)

A small Vite plugin (`vite.config.js`) publishes `media/manifest.json` saying which exist, so a missing file is never requested: the card shows a placeholder ("Demo video coming soon") with no console error. When the video exists nothing loads until the card is within 500 px of the viewport (`preload="none"` until then), it plays muted and looped while at least half visible, pauses when scrolled away, shows native controls on hover, and does not autoplay under reduced motion. Restart `npm run dev` after adding the first file in dev; in a build the manifest is written at build time.

## Performance notes

- No `backdrop-filter` anywhere (the header is solid), no blurred or filtered animations, no animated box-shadow.
- Only transform and opacity are animated, apart from SVG draw-ins and two small custom properties.
- Two ScrollTriggers per page at most (scrubs). Everything else is a one-shot IntersectionObserver reveal.
- Fonts: only the weights in use, `display=swap`, Inter as a 9-letter subset.

## Content rules

- Copy is kept short: one headline and one or two sentences per section. Longer `research.json` details are cut to their first sentence in `render.js`; the data file itself is unchanged.
- Use only numbers that are in `research.json`. Each carries a footnote linking to the page's sources list, and each source links out.
- Pricing, unit economics, TAM/SAM/SOM shares, roadmap and pilot metrics are labelled HYPOTHESIS, INDICATIVE or PROPOSED. Yearly prices on the pricing page are the monthly price times 12, nothing else.
- Team names stay as `TEAM MEMBER · ROLE` until the team supplies them.
- The dashboard mockup's patients and statuses match the demo backend's synthetic personas.

## Accessibility and motion

- Semantic landmarks, a skip link, visible focus rings, decorative SVGs marked `aria-hidden`, data visuals with `role="img"` and a label.
- With `prefers-reduced-motion: reduce`, Lenis, reveals, counters, draw-ins and the page transition are all skipped, and the loader is a short fade. Every visual is shown in its final state.
- Under 900 px the nav collapses into a menu; tables stack into cards; nothing pins or scrolls sideways.
- A dark (default) and a light theme are available from the header button and remembered in `localStorage`.
