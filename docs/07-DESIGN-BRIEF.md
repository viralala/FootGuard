# 07 · Design brief (website + Flutter app)

Reference: https://blink.capital (Awwwards SOTD). We borrow its **language**, not its content or assets.
Everything here is our own copy, our own SVG/CSS visuals, and free fonts.

## What the reference does (observed)

- Pure black canvas. Hero: a huge glowing iridescent ring (violet → pink → orange rim light, dark centre) and a letter-spaced mono wordmark `B L / * N K` top-left.
- "Message cards": small rounded rectangles that pop in like chat notifications. Header row in tiny mono caps (`FROM: BLINK TEAM` … `6:39:48 AM`), body in mono caps. One dark card (#141414), one saturated violet card.
- Statements: large serif, Capitalised Each Word, centred on black ("Blink Didn't Begin With A Launch Or A Bold Idea.").
- Story section: tall rounded cards (~ 9:16) side by side, like Instagram stories, with segmented progress bars at the top and a `OUR STORY` chip. Saturated fills: electric blue, acid green with diagonal hatching, a dusky photo card. Serif headline top, mono caps paragraph bottom.
- "System Architecture": a giant thin white arc (part of a huge circle) with a small square node riding on it and a dashed vertical tick; mono caps paragraphs centred below. Nodes change colour (orange → blue) as you scroll.
- Chat exchange: "SOMEBODY FROM INTERNET: It doesn't look like a fund." → orange card "FROM BLINK TEAM: Because it isn't." → "BLINK TEAM IS TYPING…" → bigger orange card with an image.
- Team: dark cards with blurred gradient orbs.
- Bottom-centre pill nav (mono caps tabs: HOME · ORIGIN · HOW BLINK WORKS · STRATEGY · …), active tab inverted (white bg). `SKIP` bottom-right.
- Motion: Lenis smooth scroll; ease `cubic-bezier(0.5, 0, 0, 1)` (strong ease-in-out), secondary `cubic-bezier(0.33, 1, 0.68, 1)`; short UI transitions ~200 ms, reveals ~1200 ms.
- Type: serif display (Nib Pro) + mono (Guida Mono Pro).

## Our adaptation: "clinical night" + thermal

The ring becomes a **thermal ring**: the colours of a foot heat-map (cool blue → violet → pink → orange → amber). That is literally what the insole sees, so the hero visual carries the product idea. Medico accents: a thin "+" cross in the wordmark, a mint "all clear" colour, ECG-like hairlines, clinical mono labels (`SITE: L-MET1`, `ΔT +2.4 °C`).

### Tokens

| Token | Value | Use |
|---|---|---|
| `ink` | `#050506` | page background |
| `surface` | `#111114` | dark cards |
| `surface-2` | `#1A1A1F` | raised cards, inputs |
| `line` | `#26262C` | hairlines, borders |
| `text` | `#F4F1EA` | primary text (warm white) |
| `muted` | `#8E8C93` | secondary text |
| `thermal-1..5` | `#2B3BFF`, `#7A2CFF`, `#FF3D7F`, `#FF6A2B`, `#FFC94A` | ring, heat-maps, gradients |
| `mint` | `#6CFFB0` | medico accent, "no change", positive |
| `alert` | `#FF4A1C` | alert cards (the reference's orange card) |
| `violet` | `#6B2BF2` | brand card (the reference's violet card) |
| `blue` | `#2B3BE0` | story card |
| status: urgent / review / watch / no_change / insufficient_data | `#FF4A1C` / `#FF9F1C` / `#FFD23F` / `#6CFFB0` / `#8E8C93` | app + dashboard status chips |

Radii: cards 14 px, chips/pills 999 px, phone mockups 36 px. Hatching: `repeating-linear-gradient(-45deg, rgba(0,0,0,.18) 0 2px, transparent 2px 14px)`.

### Type

| Role | Font (free) | Notes |
|---|---|---|
| Display / statements | **Instrument Serif** (Google Fonts) | Capitalised Each Word, tight leading 1.05, sizes 44–120 px web |
| Labels, chips, card headers, data | **JetBrains Mono** | UPPERCASE, letter-spacing .04–.08em, 11–14 px |
| Long body + the patient app body | **Atkinson Hyperlegible** | designed for low vision — fits elderly patients (PRD) |
| Hindi fallback | **Noto Sans Devanagari** (body/mono fallback), **Tiro Devanagari Hindi** (serif fallback) | always in the fallback chain |

Wordmark: `F O O T / + G U A R D` in JetBrains Mono, wide tracking (0.5em). Product names: **FootGuard 360 AI** (platform), **SoleSense** (insole).

### Motion

- Smooth scroll: Lenis (`lerp ≈ 0.1`), synced to GSAP ScrollTrigger via `lenis.on('scroll', ScrollTrigger.update)` + `gsap.ticker`.
- Ease `cubic-bezier(0.5,0,0,1)` → GSAP `CustomEase` or approximate with `"expo.inOut"`; reveals 0.9–1.2 s; UI 0.2 s.
- Respect `prefers-reduced-motion`: no scrub/pin, plain fades.

## Website section plan (our content in the reference's beats)

Bottom pill nav: `HOME · PROBLEM · HOW IT WORKS · SOLESENSE · THE AI · IMPACT · MARKET · ROADMAP · TEAM` + `SKIP` (skips to contact). Active tab follows scroll.

1. **Hero** — wordmark top-left, thermal ring (CSS/canvas, slow rotation, subtle mouse parallax, breathing glow), `CONCEPT DEMO` tag top-right. Message cards pop in sequence:
   - dark card `FROM: LEFT INSOLE · 06:42 AM` — "YOUR LEFT FOREFOOT IS 2.4 °C WARMER THAN YOUR RIGHT. SECOND DAY IN A ROW."
   - violet card `FROM: FOOTGUARD · NOW` — "DR. SHARMA HAS BEEN ALERTED. A FOOT CHECK IS BOOKED FOR TOMORROW, 10:00."
2. **Statement** — "Diabetic Foot Ulcers Don't Begin With Pain." Word-by-word scrubbed reveal. Sub: "They begin with a feeling that quietly disappears."
3. **Problem stories** — pinned horizontal stories with progress bars (`THE PROBLEM` chip): neuropathy (blue) · the unseen hot spot (green hatched) · ulcers come back (alert orange, big stat) · India scale (dusky gradient card). Stats must be sourced (see research file).
4. **How it works** — "System Architecture: FootGuard 360" giant arc; a node travels Shoe → Phone → Personal AI → Doctor as you scroll; mono caps paragraph per step; node turns from thermal-orange to mint when the doctor acts.
5. **SoleSense insole** — SVG pair of foot outlines with 6 pressure sites + 3 temperature sites; scroll scrubs a day: sites pulse, the left met1 warms through the thermal palette, a `ΔT +2.4 °C` label appears. Spec list (6 FSR · 3 temp · humidity · heel-strike steps · BLE · washable cover · measures only, no current).
6. **The AI** — "Not The Average Patient. Your Average." Animated chart: a personal baseline band draws, then a spike crosses it; explanation card: `FOREFOOT ΔT 3.31 °C · USUAL 0.31 °C · Z 8.6`. Tags: Isolation Forest · Random Forest · XGBoost · patient-separated testing · rules always win.
7. **Chat exchange** — "SOMEBODY ON THE INTERNET: It looks like a shoe." → alert card "FROM FOOTGUARD TEAM: Because it isn't." → typing… → "It's an early-warning system your doctor can see." with a mini heat-map.
8. **App showcase** — HTML/CSS phone mockups of the real app screens (status card, heat-map, Hindi toggle, check-in) + a laptop/browser frame of the doctor dashboard; horizontal drift on scroll.
9. **Safety & trust** — "Screens. Never Diagnoses." grid: red flags skip the AI · rules beat the model · "no change" is never "healthy" · doctor decides · DPDP Act 2023 · CDSCO pathway · data stays in India.
10. **Impact & research** — counters + cited evidence, sources as footnotes.
11. **Market & business model** — market sizing, customers, revenue streams, pricing hypotheses (labelled hypothesis), go-to-market.
12. **Roadmap** — Hackathon → Pilot → v2 → Later; line draws on scroll.
13. **Team** — orb cards with placeholders (`TEAM MEMBER · ROLE`) — never invent names.
14. **Footer / contact** — huge serif "Catch It Before It Opens." + contact placeholder + disclaimer: "Concept demo. Not a medical device. Not for diagnosis. Simulated data."

## Flutter app: same language, made readable

- Dark theme by default (ink background, warm-white text); **light "day" theme** toggle for sunlight / low vision.
- Body text Atkinson Hyperlegible ≥ 18 sp; serif only for screen titles and big numbers; mono only for chips, timestamps, sensor labels.
- Buttons ≥ 56 px tall, one primary action per screen, icons always with words (PRD).
- Signature components: thermal ring (home status), message cards for alerts/recommendations (`FROM: YOUR INSOLE · 06:42`), story-style progress bars for multi-step flows (check-in, touch test), pill bottom nav, status chips in the status colours.
- `CONCEPT DEMO – SIMULATED DATA` ribbon always visible; `LIVE` / `SIMULATED` tag on every reading.
- Speaker button on every screen (read aloud, en-IN / hi-IN). EN / हिं toggle in the app bar.
