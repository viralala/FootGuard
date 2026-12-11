"""Builds FootGuard360-pitch.pptx, the 5 minute pitch, in the website's design language.

Run: python build_deck.py   (needs python-pptx and playwright with Google Chrome)

Layout is in 1920x1080 pixels. Fonts: Anton and Geist (both free, on Google Fonts).
Survey figures are totals from our Google Form (14 responses, 11 Dec 2026). No names or contacts are used.
"""
import asyncio
import pathlib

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
            text(1610, 56, 200, 40, f'{n:02d} / 08', 20, MUTED, align='r', space=2),
            label(110, 150, kicker, ACCENT), title(heading, 208, 84, h=110), *items]


def card(x, y, w, h, fill, big, body, foot, big_size=150):
    return [rect(x, y, w, h, fill),
            text(x + 40, y + 36, w - 60, big_size + 30, big, big_size, BONE, DISPLAY, line=1.05),
            text(x + 40, y + 36 + big_size + 40, w - 76, 180, body, 32),
            text(x + 40, y + h - 66, w - 76, 36, foot.upper(), 18, BONE, space=2)]


def slides():
    shoe, swap, vid_poster = ASSETS / 'shoe.png', ASSETS / 'switch.png', ASSETS / 'poster.png'
    out = []

    out.append(([
        text(110, 52, 600, 50, 'FOOTGUARD 360 AI', 30, BONE, DISPLAY),
        text(110, 300, 900, 380, 'CATCH IT\nBEFORE IT\nOPENS', 150, BONE, DISPLAY, line=1.04),
        text(110, 790, 780, 130, 'A smart insole that warns the patient, the family and the doctor.', 38, MUTED),
        image(960, 320, 860, 430, shoe),
        label(110, 980, 'Hackathon pitch · SSETC Symbiosis · concept demo'),
    ], "15 s. People with diabetes can lose feeling in their feet, so a wound can start without them knowing. "
       "FootGuard is a smart insole that notices early and tells the people who can help."))

    out.append((frame(2, 'The problem', 'A foot wound that does not hurt',
        *card(110, 380, 540, 520, RED, '101M', 'adults in India live with diabetes', 'ICMR-INDIAB, 2023', 130),
        *card(690, 380, 540, 520, PLUM, '19–34%', 'of people with diabetes get a foot ulcer in their lifetime', 'NEJM, 2017', 130),
        *card(1270, 380, 540, 520, COBALT, '80%', 'of diabetes-related leg amputations start with an ulcer', 'JAMA, 2023', 130),
        text(110, 950, 1700, 50, 'Nerve damage hides the pain, so people find out late.', 36, MUTED),
    ), "35 s. India has about 101 million adults with diabetes. Between one in five and one in three will get a foot ulcer, "
       "and four out of five amputations start as one. The reason it gets that far is simple: it does not hurt."))

    out.append((frame(3, 'The solution', 'Swap the insole, keep the shoe',
        image(80, 360, 1000, 500, shoe),
        rect(1130, 370, 680, 170, BG2), text(1170, 398, 600, 50, 'DROP-IN', 40, BONE, DISPLAY),
        text(1170, 458, 620, 70, 'The old insole comes out, ours goes in.', 28, MUTED),
        rect(1130, 560, 680, 170, BG2), text(1170, 588, 600, 50, 'WAKES ON PRESSURE', 40, BONE, DISPLAY),
        text(1170, 648, 620, 70, 'On with your foot, asleep without it.', 28, MUTED),
        rect(1130, 750, 680, 170, BG2), text(1170, 778, 600, 50, 'TELLS THREE PEOPLE', 40, BONE, DISPLAY),
        text(1170, 838, 620, 70, 'Patient, family or caretaker, and doctor.', 28, MUTED),
    ), "35 s. We do not ask anyone to buy new shoes. Take out the old insole and put ours in. "
       "The foot itself is the switch, so no battery is spent while the shoe sits by the door. "
       "A warning reaches the patient, the family and the doctor together."))

    out.append((frame(4, 'How it works', 'Four things in one insole',
        *card(110, 380, 400, 520, COBALT, '6', 'pressure sites show where the load stays too long', 'Pressure', 170),
        *card(543, 380, 400, 520, RED, '3', 'temperature sites find a warm spot, compared with the other foot', 'Temperature', 170),
        *card(976, 380, 400, 520, PLUM, 'BUZZ', '“Did you feel it?” checks vibration sense (dorsal column pathway)', 'Vibration check', 110),
        *card(1409, 380, 400, 520, GREEN, 'ON/OFF', 'the pressure switch runs the system only while worn', 'Battery saving', 110),
        text(110, 950, 1700, 50, 'Insole  →  Bluetooth  →  phone app  →  family and doctor', 34, MUTED),
    ), "40 s. Six pressure points, three temperature points. A small vibrator buzzes under the big toe and asks the patient "
       "if they felt it: missing it can point to nerve damage. It screens, it does not diagnose. "
       "And the pressure switch keeps it asleep until someone is standing on it."))

    out.append(([
        movie(240, 90, 1440, 810, VIDEO, vid_poster),
        label(240, 940, '58 second demo · click to play · simulated data'),
        text(1480, 936, 200, 40, '05 / 08', 20, MUTED, align='r', space=2),
    ], "60 s. Click the video and let it play without talking over it."))

    out.append((frame(6, 'Our survey · Google Form · 14 responses', 'What doctors and families told us',
        *card(110, 380, 400, 470, RED, '8/11', 'doctors say patients don’t notice symptoms', 'The problem', 140),
        *card(543, 380, 400, 470, COBALT, '9/11', 'doctors say early alerts could help them act sooner', 'Alerts', 140),
        *card(976, 380, 400, 470, GREEN, '10/11', 'doctors say a record over time helps follow-up', 'Tracking', 140),
        *card(1409, 380, 400, 470, PLUM, '3/3', 'patients and family want alerts sent to family', 'Care circle', 140),
        text(110, 900, 1700, 50, '7 of 11 doctors would use a dashboard. 7 of 11 would join a pilot, 3 said maybe.', 34),
        text(110, 960, 1700, 40, 'A small first survey (11 doctors, 3 patients or family). It shows interest, not clinical proof.', 24, MUTED),
    ), "40 s. We asked 14 people, mostly doctors. Their biggest problem is that patients do not notice anything. "
       "Nine of eleven say an early alert would help them act sooner. All three patients and family members asked for "
       "family alerts. It is a small sample, and we say so."))

    out.append((frame(7, 'Business · planning estimates', 'Clinics pay per patient',
        rect(110, 380, 820, 560, BG2),
        label(160, 420, 'Price'),
        text(160, 475, 420, 110, '₹299', 96, BONE, DISPLAY), text(530, 505, 380, 80, 'per patient per month, paid by the clinic', 28, MUTED),
        text(160, 625, 420, 110, '₹149', 96, BONE, DISPLAY), text(530, 655, 380, 80, 'per month insole lease (or ₹3,999 to buy)', 28, MUTED),
        text(160, 775, 420, 110, '≈37%', 96, ACCENT, DISPLAY), text(530, 805, 380, 80, 'margin per patient, payback in about 10 months', 28, MUTED),
        rect(990, 380, 820, 150, COBALT), text(1030, 405, 340, 100, '26.4M', 76, BONE, DISPLAY),
        text(1390, 418, 390, 90, 'Indians with diabetes and nerve damage', 28),
        rect(990, 550, 820, 150, PLUM), text(1030, 575, 340, 100, '4.5M', 76, BONE, DISPLAY),
        text(1390, 588, 390, 90, 'diagnosed and near partner clinics', 28),
        rect(990, 720, 820, 220, GREEN), text(1030, 748, 340, 100, '45K', 76, BONE, DISPLAY),
        text(1390, 760, 390, 90, 'patients, our 5-year target', 28),
        text(1030, 868, 750, 50, '≈ ₹16 crore a year from subscriptions', 32),
        text(110, 975, 1700, 40, 'Patients we surveyed leaned to ₹2,000 or less per pair, so the lease matters. Sizes rest on our assumptions.', 24, MUTED),
    ), "45 s. Clinics pay a monthly fee per monitored patient and the patient leases the insole. "
       "Of about 26 million Indians with diabetes and nerve damage, we aim at 45 thousand in five years, about 16 crore a year. "
       "Others sell smart mats, socks and insoles; ours is built for India: low price, Hindi, family in the loop. "
       "These are estimates, not sales."))

    out.append((frame(8, 'What we need', 'Help us run a pilot',
        *card(110, 380, 540, 460, COBALT, '1', 'Two or three diabetic foot clinics, with ethics approval', 'Partners', 130),
        *card(690, 380, 540, 460, GREEN, '2', 'Funding and a footwear maker for a thin, low-cost insole', 'Hardware', 130),
        *card(1270, 380, 540, 460, PLUM, '3', 'Test our readings and vibration check against clinic tools', 'Validation', 130),
        text(110, 890, 1700, 80, 'CATCH IT BEFORE IT OPENS.', 60, BONE, DISPLAY),
        text(110, 980, 1700, 40, 'FootGuard 360 AI is a concept prototype, not a medical device.', 24, MUTED),
    ), "30 s. We are asking for pilot clinics, support to build the thin insole, and a chance to test it properly. "
       "Thank you."))
    return out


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
    asyncio.run(stills())
    build_pptx(slides(), HERE / 'FootGuard360-pitch.pptx')
    print('wrote', HERE / 'FootGuard360-pitch.pptx')
