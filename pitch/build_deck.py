"""Builds FootGuard360-pitch.pptx, the 5 minute pitch, in the website's design language.

Run: python build_deck.py   (needs python-pptx and playwright with Google Chrome)

Layout is in 1920x1080 pixels. Fonts: Anton and Geist (both free, on Google Fonts).
Survey figures are totals from our Google Form (14 responses, 11 Dec 2026). No names or contacts are used.
"""
import asyncio
import json
import pathlib

import segno
from playwright.async_api import async_playwright
from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.oxml.ns import qn
from pptx.util import Emu, Pt

HERE = pathlib.Path(__file__).parent
ROOT = HERE.parent
COMP = ROOT / 'video' / 'hardware-demo' / 'comp.html'
VIDEO = ROOT / 'apps' / 'website' / 'public' / 'media' / 'hardware-demo.mp4'
ASSETS = HERE / 'assets'

BG, BG2, BONE, MUTED = '191919', '222222', 'FBF8F3', 'B9B6B0'
COBALT, RED, GREEN, PLUM, ACCENT, CREAM_INK = '1D4ED8', 'A11D1D', '0F5F4B', '3E2150', '8AA9FF', '191919'
DISPLAY, SANS = 'Anton', 'Geist'


SITE = 'https://website-rose-zeta-92.vercel.app'
REPO = 'https://github.com/viralala/FootGuard'
REFERENCES = [
    'Carollo M, et al. Global epidemiology of diabetic foot: systematic review and meta-analysis. Diabetes Metab Res Rev, 2026. doi:10.1002/dmrr.70223',
    'Li S, et al. Temperature-guided preventive care and foot ulcer recurrence: meta-analysis of RCTs. Front Med, 2026. doi:10.3389/fmed.2026.1830535',
    'ICMR-INDIAB-17. Diabetes and metabolic disease in India. Lancet Diabetes Endocrinol, 2023.',
    'Armstrong DG, et al. Diabetic foot ulcers: a review. JAMA, 2023.',
    'IWGDF Guidelines on the prevention of foot ulcers in persons with diabetes, 2023.',
    'Abbott CA, et al. Pressure-sensing smart insoles and ulcer recurrence: RCT. Lancet Digit Health, 2019.',
    'CURES-55. Prevalence of diabetic neuropathy in urban South India. Diabet Med, 2008.',
    'Lavery LA, et al. Home temperature monitoring to prevent foot ulcers: RCT. Diabetes Care, 2007.',
    'Golledge J, et al. At-home foot temperature monitoring: meta-analysis. Diabetes Metab Res Rev, 2022.',
    'Frykberg RG, et al. Remote temperature monitoring predicts foot ulcers. Diabetes Care, 2017.',
]


# ---------------- spoken script: (slide title, seconds, words); 300 s in total ----------------
SCRIPT = json.loads((HERE / 'script.json').read_text('utf-8'))


def write_script():
    rows = [f'## Slide {n}: {t} ({s} s)\n\n{w}\n' for n, (t, s, w) in enumerate(SCRIPT, 1)]
    (HERE / 'SCRIPT.md').write_text('# Pitch script (5 minutes)\n\n' + '\n'.join(rows), 'utf-8')


# ---------------- layout: each slide is a list of primitives ----------------
def rect(x, y, w, h, fill, r=28):
    return ('rect', x, y, w, h, fill, r)


def text(x, y, w, h, s, size, color=BONE, font=SANS, align='l', line=1.25, space=0, anchor='t'):
    return ('text', x, y, w, h, s, size, color, font, align, line, space, anchor)


def image(x, y, w, h, path):
    return ('image', x, y, w, h, path)


def movie(x, y, w, h, path, poster):
    return ('movie', x, y, w, h, path, poster)


def label(x, y, s, color=MUTED, w=1400):
    return text(x, y, w, 40, s.upper(), 22, color, space=3)


def title(s, y=150, size=92, w=1700, h=260):
    return text(110, y, w, h, s.upper(), size, BONE, DISPLAY, line=1.08)


def frame(n, kicker, heading, *items):
    return [text(110, 52, 600, 50, 'FOOTGUARD 360 AI', 30, BONE, DISPLAY),
            text(1610, 56, 200, 40, f'{n:02d} / 09', 20, MUTED, align='r', space=2),
            label(110, 150, kicker, ACCENT), title(heading, 208, 84, h=110), *items]


def card(x, y, w, h, fill, big, body, foot, big_size=150):
    return [rect(x, y, w, h, fill),
            text(x + 40, y + 36, w - 60, big_size + 30, big, big_size, BONE, DISPLAY, line=1.05),
            text(x + 40, y + 36 + big_size + 40, w - 76, 180, body, 32),
            text(x + 40, y + h - 66, w - 76, 36, foot.upper(), 18, BONE, space=2)]


def slides():
    shoe, vid_poster = ASSETS / 'shoe.png', ASSETS / 'poster.png'
    out = []

    out.append(([
        text(110, 52, 600, 50, 'FOOTGUARD 360 AI', 30, BONE, DISPLAY),
        text(110, 300, 900, 440, 'PREVENTING\nDIABETIC FOOT\nULCERS', 130, BONE, DISPLAY, line=1.06),
        text(110, 790, 820, 130, 'A sensor insole for remote plantar monitoring in diabetic peripheral neuropathy.', 38, MUTED),
        image(960, 320, 860, 430, shoe),
        label(110, 980, 'SSETC Symbiosis Hackathon · concept prototype'),
    ],))

    out.append((frame(2, 'Clinical problem', 'Neuropathy masks foot injury',
        *card(110, 380, 540, 520, RED, '101M', 'adults in India have diabetes', 'ICMR-INDIAB, 2023', 130),
        *card(690, 380, 540, 520, PLUM, '3.8–7.9%', 'of people with diabetes have an active foot ulcer (pooled 5.5%)', 'Carollo et al., 2026 · 95% CI', 106),
        *card(1270, 380, 540, 520, COBALT, '80%', 'of diabetes-related lower-limb amputations are preceded by a DFU', 'JAMA, 2023', 130),
        text(110, 950, 1700, 50, 'Loss of protective sensation delays presentation.', 36, MUTED),
    ),))

    out.append((frame(3, 'Solution', 'Drop-in sensor insole',
        image(80, 360, 1000, 500, shoe),
        rect(1130, 370, 680, 170, BG2), text(1170, 398, 600, 50, 'RETROFIT', 40, BONE, DISPLAY),
        text(1170, 458, 620, 70, 'Replaces the existing insole in current footwear.', 28, MUTED),
        rect(1130, 560, 680, 170, BG2), text(1170, 588, 600, 50, 'PRESSURE-ACTIVATED', 40, BONE, DISPLAY),
        text(1170, 648, 620, 70, 'Samples under load, sleeps when unworn.', 28, MUTED),
        rect(1130, 750, 680, 170, BG2), text(1170, 778, 600, 50, 'CONNECTED CARE', 40, BONE, DISPLAY),
        text(1170, 838, 620, 70, 'Alerts patient, caregiver and clinician.', 28, MUTED),
    ),))

    out.append((frame(4, 'System design', 'Sensing and screening',
        *card(110, 380, 400, 520, COBALT, '6', 'force-sensing resistors map plantar pressure per foot', 'Pressure', 170),
        *card(543, 380, 400, 520, RED, '3', 'temperature sensors per foot; flag contralateral ΔT > 2.2 °C', 'Thermometry', 170),
        *card(976, 380, 400, 520, PLUM, 'VPS', 'vibration perception screening of large-fibre, dorsal column function', 'Neuropathy', 150),
        *card(1409, 380, 400, 520, GREEN, 'WAKE', 'pressure-triggered switch powers the system only when worn', 'Power', 130),
        text(110, 950, 1700, 50, 'Sensors  →  ESP32  →  Bluetooth LE  →  mobile app  →  caregiver and clinician', 34, MUTED),
    ),))

    out.append(([
        movie(240, 90, 1440, 810, VIDEO, vid_poster),
        label(240, 940, 'Product demonstration · 58 s · simulated data'),
        text(1480, 936, 200, 40, '05 / 09', 20, MUTED, align='r', space=2),
    ],))

    out.append((frame(6, 'Primary survey · n = 14', 'Clinician and patient findings',
        *card(110, 380, 400, 470, RED, '8/11', 'doctors report that patients miss symptoms', 'Screening barrier', 140),
        *card(543, 380, 400, 470, COBALT, '9/11', 'doctors say early alerts could allow earlier intervention', 'Early warning', 140),
        *card(976, 380, 400, 470, GREEN, '10/11', 'doctors say longitudinal records aid follow-up', 'Monitoring', 140),
        *card(1409, 380, 400, 470, PLUM, '3/3', 'patients and family want alerts sent to family', 'Caregivers', 140),
        text(110, 900, 1700, 50, '7 of 11 doctors would use a clinician dashboard; 7 would join a pilot, 3 maybe.', 34),
        text(110, 960, 1700, 40, 'Small convenience sample (11 doctors, 3 patients or family). Indicates acceptability, not clinical efficacy.', 24, MUTED),
    ),))

    out.append((frame(7, 'Business model · projections', 'Clinic subscription model',
        rect(110, 380, 820, 560, BG2),
        label(160, 420, 'Unit economics'),
        text(160, 475, 420, 110, '₹299', 96, BONE, DISPLAY), text(530, 505, 380, 80, 'per patient per month, billed to the clinic', 28, MUTED),
        text(160, 625, 420, 110, '₹149', 96, BONE, DISPLAY), text(530, 655, 380, 80, 'monthly insole lease (or ₹3,999 purchase)', 28, MUTED),
        text(160, 775, 420, 110, '≈37%', 96, ACCENT, DISPLAY), text(530, 805, 380, 80, 'contribution margin; hardware payback about 10 months', 28, MUTED),
        rect(990, 380, 820, 150, COBALT), text(1030, 405, 340, 100, '26.4M', 76, BONE, DISPLAY),
        text(1390, 418, 390, 90, 'TAM: diabetes with neuropathy, India', 28),
        rect(990, 550, 820, 150, PLUM), text(1030, 575, 340, 100, '4.5M', 76, BONE, DISPLAY),
        text(1390, 588, 390, 90, 'SAM: diagnosed, within clinic reach', 28),
        rect(990, 720, 820, 220, GREEN), text(1030, 748, 340, 100, '45K', 76, BONE, DISPLAY),
        text(1390, 760, 390, 90, 'SOM: patients in five years', 28),
        text(1030, 868, 750, 50, '≈ ₹16 crore annual recurring revenue', 32),
        text(110, 975, 1700, 40, 'Team estimates. Surveyed patients preferred ≤ ₹2,000 per pair, which favours leasing.', 24, MUTED),
    ),))

    out.append((frame(8, 'Next phase', 'Pilot and validation',
        *card(110, 380, 540, 460, COBALT, '1', 'Ethics-approved pilot at two or three diabetic foot clinics', 'Clinical', 130),
        *card(690, 380, 540, 460, GREEN, '2', 'Low-profile insole engineering with a footwear manufacturer', 'Hardware', 130),
        *card(1270, 380, 540, 460, PLUM, '3', 'Validation against biothesiometry and infrared thermometry', 'Validation', 130),
        text(110, 890, 1700, 80, 'EARLIER DETECTION. TIMELY OFFLOADING.', 60, BONE, DISPLAY),
        text(110, 980, 1700, 40, 'Concept prototype. Screening aid, not a diagnostic device.', 24, MUTED),
    ),))
    qr_site, qr_repo = ASSETS / 'qr_site.png', ASSETS / 'qr_repo.png'
    refs = '\n'.join(f'{i}.  {x}' for i, x in enumerate(REFERENCES, 1))
    out.append(([
        text(110, 52, 600, 50, 'FOOTGUARD 360 AI', 30, BONE, DISPLAY),
        text(1610, 56, 200, 40, '09 / 09', 20, MUTED, align='r', space=2),
        text(110, 150, 1000, 150, 'THANK YOU', 120, BONE, DISPLAY, line=1.08),
        label(110, 350, 'References and research', ACCENT),
        text(110, 405, 1010, 620, refs, 23, MUTED, line=1.45),
        rect(1190, 150, 620, 410, BG2), image(1230, 190, 250, 250, qr_site),
        text(1510, 200, 280, 60, 'WEBSITE', 44, BONE, DISPLAY),
        text(1510, 275, 270, 200, 'Product, research and sources', 26, MUTED),
        text(1230, 475, 560, 70, SITE.removeprefix('https://'), 25, ACCENT),
        rect(1190, 590, 620, 410, BG2), image(1230, 630, 250, 250, qr_repo),
        text(1510, 640, 280, 60, 'GITHUB', 44, BONE, DISPLAY),
        text(1510, 715, 270, 200, 'Source code, firmware and documentation', 26, MUTED),
        text(1230, 915, 560, 70, REPO.removeprefix('https://'), 25, ACCENT),
    ],))
    return [(items[0], f'{secs} s. {script}') for items, (_, secs, script) in zip(out, SCRIPT)]


# ---------------- PowerPoint ----------------
EMU = 6350  # one layout pixel on a 13.333 in wide slide


def rgb(h):
    return RGBColor.from_string(h)


def build_pptx(deck, path):
    prs = Presentation()
    prs.slide_width, prs.slide_height = Emu(1920 * EMU), Emu(1080 * EMU)
    for items, notes in deck:
        s = prs.slides.add_slide(prs.slide_layouts[6])
        s.background.fill.solid()
        s.background.fill.fore_color.rgb = rgb(BG)
        for it in items:
            kind, box = it[0], [Emu(int(v * EMU)) for v in it[1:5]]
            if kind == 'rect':
                _, _, _, w, h, fill, r = it
                sh = s.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, *box)
                sh.adjustments[0] = r / min(w, h)
                sh.fill.solid()
                sh.fill.fore_color.rgb = rgb(fill)
                sh.line.fill.background()
                sh.shadow.inherit = False
            elif kind == 'image':
                s.shapes.add_picture(str(it[5]), *box)
            elif kind == 'movie':
                s.shapes.add_movie(str(it[5]), *box, poster_frame_image=str(it[6]), mime_type='video/mp4')
            else:
                _, _, _, _, _, body, size, color, font, align, line, space, anchor = it
                tf = s.shapes.add_textbox(*box).text_frame
                tf.word_wrap = True
                tf.margin_left = tf.margin_right = tf.margin_top = tf.margin_bottom = 0
                tf.vertical_anchor = MSO_ANCHOR.TOP
                for i, ln in enumerate(body.split('\n')):
                    p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
                    p.alignment = {'l': PP_ALIGN.LEFT, 'r': PP_ALIGN.RIGHT, 'c': PP_ALIGN.CENTER}[align]
                    p.line_spacing = Pt(size * line / 2)
                    r = p.add_run()
                    r.text = ln
                    f = r.font
                    f.size, f.name, f.color.rgb = Pt(size / 2), font, rgb(color)
                    rpr = r._r.get_or_add_rPr()
                    if space:
                        rpr.set('spc', str(int(space * 50)))
                    for tag in ('a:ea', 'a:cs'):
                        el = rpr.makeelement(qn(tag), {'typeface': font})
                        rpr.append(el)
        s.notes_slide.notes_text_frame.text = notes
    prs.save(path)


# ---------------- stills from the video composition ----------------
async def stills():
    ASSETS.mkdir(exist_ok=True)
    for name, url in (('qr_site', SITE), ('qr_repo', REPO)):
        segno.make(url, error='m').save(ASSETS / f'{name}.png', scale=20, border=3, dark='#191919', light='#fbf8f3')
    async with async_playwright() as p:
        b = await p.chromium.launch(channel='chrome')
        pg = await b.new_page(viewport={'width': 1920, 'height': 1080})
        await pg.goto(COMP.as_uri())
        await pg.evaluate('window.__ready')
        await pg.evaluate('window.__seek(51)')
        await pg.screenshot(path=str(ASSETS / 'poster.png'))
        await pg.add_style_tag(content='#grid,#brand,#chap,#note,.head,#sw,#tOld,#tNew{display:none}#stage{background:#191919}')
        await pg.evaluate('window.__seek(8)')
        await pg.screenshot(path=str(ASSETS / 'shoe.png'), clip={'x': 420, 'y': 430, 'width': 1080, 'height': 440})
        await b.close()


if __name__ == '__main__':
    write_script()
    asyncio.run(stills())
    deck, target = slides(), HERE / 'FootGuard360-pitch.pptx'
    try:
        build_pptx(deck, target)
    except PermissionError:  # the deck is open in PowerPoint
        target = HERE / 'FootGuard360-pitch-v2.pptx'
        build_pptx(deck, target)
    print('wrote', target)
