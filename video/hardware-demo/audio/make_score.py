"""Synthesised score + UI sound effects for the 55.3 s hardware demo.

Writes music.wav (ambient pad + soft arpeggio + light pulse) and sfx.wav (whooshes, callout ticks, BLE ping,
notification chime, end hit), both 48 kHz stereo, timed to the scene changes of hardware-demo.mp4.
Run: python make_score.py   (needs numpy + soundfile)
"""
import numpy as np
import soundfile as sf

SR = 48000
DUR = 55.3
N = int(SR * DUR)
rng = np.random.default_rng(7)
t_all = np.arange(N) / SR


def midi(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def env_adsr(n, a, d, s, r):
    a = min(int(a * SR), n)
    d = min(int(d * SR), n - a)
    r = min(max(int(r * SR), 0), n)
    e = np.full(n, s, dtype=np.float64)
    if a:
        e[:a] = np.linspace(0, 1, a, endpoint=False)
    if d:
        e[a:a + d] = np.linspace(1, s, d, endpoint=False)
    if r:
        e[-r:] *= np.linspace(1, 0, r)
    return e


def onepole_lp(x, fc):
    a = np.exp(-2 * np.pi * fc / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):  # short buffers only
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y


def lp_fft(x, fc):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= 1 / np.sqrt(1 + (f / fc) ** 4)
    return np.fft.irfft(X, len(x))


def place(buf, sig, t0, gain=1.0, pan=0.0):
    i = int(t0 * SR)
    j = min(len(buf), i + len(sig))
    if j <= i:
        return
    l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
    buf[i:j, 0] += sig[: j - i] * gain * l * 1.414
    buf[i:j, 1] += sig[: j - i] * gain * r * 1.414


# ---------------- music ----------------
music = np.zeros((N, 2))
BPM = 96
beat = 60 / BPM
bar = 4 * beat  # 2.5 s
# Progression (A minor-ish, calm and modern): Am9 - Fmaj7 - C(add9) - G6, 2 bars each
chords = [[57, 60, 64, 67, 71], [53, 57, 60, 64, 69], [48, 55, 60, 62, 64], [55, 59, 62, 64, 67]]

# Pad: detuned sines + soft saw partials, slow swells per chord (2 bars)
seg = 2 * bar
k = 0
t0 = 0.0
while t0 < DUR:
    ch = chords[k % 4]
    n = int(min(seg + 1.5, DUR - t0) * SR)
    tt = np.arange(n) / SR
    s = np.zeros(n)
    for m in ch:
        f = midi(m)
        for det in (-0.12, 0.0, 0.12):
            ff = f * 2 ** (det / 12)
            s += np.sin(2 * np.pi * ff * tt + rng.uniform(0, 6.28))
            s += 0.18 * np.sin(2 * np.pi * 2 * ff * tt + rng.uniform(0, 6.28))
    s *= env_adsr(n, 1.4, 0.5, 0.85, min(1.6, n / SR - 1.5))
    s = lp_fft(s, 1400)
    place(music, s / 18, t0, 0.55, pan=-0.15)
    place(music, np.roll(s, 900) / 18, t0, 0.55, pan=0.15)
    t0 += seg
    k += 1

# Bass: root note, long and round
k = 0
t0 = 0.0
while t0 < DUR:
    root = chords[k % 4][0] - 12
    n = int(min(seg, DUR - t0) * SR)
    tt = np.arange(n) / SR
    s = np.sin(2 * np.pi * midi(root) * tt) + 0.25 * np.sin(2 * np.pi * 2 * midi(root) * tt)
    s *= env_adsr(n, 0.25, 0.6, 0.7, 0.4)
    place(music, s, t0, 0.16)
    t0 += seg
    k += 1

# Arpeggio pluck: 8th notes from 5 s, gentle, panned alternately
pattern = [0, 2, 4, 2, 3, 4, 1, 4]
step = beat / 2
tq = 5.0 - (5.0 % step)
i = 0
while tq < DUR - 2.0:
    ch = chords[int(tq // seg) % 4]
    m = ch[pattern[i % 8]] + 12
    n = int(0.9 * SR)
    tt = np.arange(n) / SR
    f = midi(m)
    s = (np.sin(2 * np.pi * f * tt) + 0.35 * np.sin(2 * np.pi * 2 * f * tt) + 0.12 * np.sin(2 * np.pi * 3 * f * tt))
    s *= np.exp(-tt * 6.5) * np.minimum(1, tt / 0.004)
    # quieter under the dense callout section, brighter in the integration section
    g = 0.07 if tq < 37.5 else 0.09
    place(music, s, tq, g, pan=0.35 if i % 2 else -0.35)
    tq += step
    i += 1

# Soft pulse: muted kick + shaker from 10 s to 49 s
tq = 10.0
while tq < 49.0:
    n = int(0.35 * SR)
    tt = np.arange(n) / SR
    f = 95 * np.exp(-tt * 18) + 45
    kick = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt * 9)
    place(music, kick, tq, 0.22)
    tq += beat
tq = 10.0 + beat / 2
while tq < 49.0:
    n = int(0.06 * SR)
    tt = np.arange(n) / SR
    sh = rng.standard_normal(n) * np.exp(-tt * 70)
    sh = sh - lp_fft(sh, 5000)
    place(music, sh, tq, 0.05, pan=0.4)
    tq += beat

# Master envelope: fade in, a lift at the integration section, swell then fade at the end card
m_env = np.ones(N)
m_env *= np.clip(t_all / 2.0, 0, 1)
m_env *= np.where(t_all > 53.0, np.clip((DUR - t_all) / 2.3, 0, 1), 1)
music *= m_env[:, None]

# ---------------- sound effects ----------------
sfx = np.zeros((N, 2))


def whoosh(length, f0, f1, rising=True):
    n = int(length * SR)
    tt = np.arange(n) / SR
    noise = rng.standard_normal(n)
    out = np.zeros(n)
    blocks = 64
    for b in range(blocks):
        a, z = b * n // blocks, (b + 1) * n // blocks
        frac = b / blocks if rising else 1 - b / blocks
        fc = f0 * (f1 / f0) ** frac
        seg_ = lp_fft(noise[max(0, a - 512):z], fc)[-(z - a):]
        out[a:z] = seg_
    e = np.sin(np.pi * np.clip(tt / length, 0, 1)) ** 1.6
    return out * e


def tick(f=1800):
    n = int(0.12 * SR)
    tt = np.arange(n) / SR
    return (np.sin(2 * np.pi * f * tt) + 0.5 * np.sin(2 * np.pi * f * 1.5 * tt)) * np.exp(-tt * 45)


def chime(notes, spacing=0.09):
    out = np.zeros(int(1.6 * SR))
    for j, m in enumerate(notes):
        n = int(1.2 * SR)
        tt = np.arange(n) / SR
        f = midi(m)
        s = (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * 2.01 * f * tt)) * np.exp(-tt * 4.5)
        a = int(j * spacing * SR)
        out[a:a + n] += s[: len(out) - a]
    return out


# layers separate (explode) and close up
place(sfx, whoosh(1.2, 300, 4000), 5.0, 0.35)
place(sfx, whoosh(1.1, 4000, 300, rising=False), 37.0, 0.3)
# each callout card appears
for tc, f in [(11.3, 1600), (15.3, 1700), (20.3, 1800), (24.3, 1900), (27.3, 1700), (31.3, 1600)]:
    place(sfx, tick(f), tc, 0.22, pan=-0.3)
# BLE pulse rings
for j in range(3):
    n = int(0.5 * SR)
    tt = np.arange(n) / SR
    s = np.sin(2 * np.pi * 1320 * tt) * np.exp(-tt * 9)
    place(sfx, s, 39.8 + j * 0.45, 0.12 * (1 - j * 0.25), pan=-0.2)
# app notification + doctor's review request
place(sfx, chime([84, 88]), 42.6, 0.16, pan=0.25)
place(sfx, chime([79, 84, 88]), 46.6, 0.16, pan=0.25)
# end card hit
n = int(2.5 * SR)
tt = np.arange(n) / SR
hit = (np.sin(2 * np.pi * midi(45) * tt) + 0.5 * np.sin(2 * np.pi * midi(57) * tt)) * np.exp(-tt * 1.6)
hit += lp_fft(rng.standard_normal(n), 2500) * np.exp(-tt * 6) * 0.6
place(sfx, whoosh(0.9, 400, 6000), 49.4, 0.25)
place(sfx, hit, 50.3, 0.28)


def norm(x, peak):
    return x / (np.max(np.abs(x)) + 1e-9) * peak


sf.write("music.wav", norm(music, 0.7).astype(np.float32), SR)
sf.write("sfx.wav", norm(sfx, 0.7).astype(np.float32), SR)
print("ok", DUR)
