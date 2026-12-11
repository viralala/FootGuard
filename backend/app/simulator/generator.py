"""Synthetic patients and insole data for demo mode.

Every value produced here is SIMULATED and tagged so. Each persona has a personal baseline
(skin temperature, pressure map, activity) plus an optional scripted change near "today",
so the personal-baseline ML and the clinical rules have something real to find.

`scenario_label` = 1 on days where a scripted change is active. It is a SYNTHETIC label
used only to demonstrate the supervised models; it is not a clinical outcome.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date, datetime, timedelta

import numpy as np

from ..sensors import PRESSURE_SITES, TEMP_SITES

HISTORY_FRAME_S = 600  # history is stored as 10-minute frames to keep the demo DB small
BASE_PRESSURE = {"hallux": 240, "met1": 300, "met3": 280, "met5": 190, "midfoot": 110, "heel": 340}
BASE_TEMP = {"hallux": 29.2, "met1": 30.4, "heel": 30.0}


@dataclass
class Event:
    """A scripted change. Days are counted back from today (0 = today, 6 = six days ago)."""

    kind: str  # hotspot | forefoot_load | activity_spike | low_wear | none
    start_days_ago: int
    end_days_ago: int = 0
    foot: str = "L"
    site: str = "met1"
    magnitude: float = 1.0  # °C for hotspot, multiplier for load, x for activity
    labelled: bool = True

    def active(self, days_ago: int) -> bool:
        return self.end_days_ago <= days_ago <= self.start_days_ago

    def progress(self, days_ago: int) -> float:
        span = max(self.start_days_ago - self.end_days_ago, 1)
        return min(1.0, (self.start_days_ago - days_ago + 1) / span)


@dataclass
class Persona:
    key: str
    name: str
    phone: str
    age: int
    sex: str
    diabetes_type: str
    years: int
    risk_group: int
    city: str
    language: str = "hi"
    past_ulcer: bool = False
    past_amputation: bool = False
    neuropathy_known: bool = False
    medicines: list[str] = field(default_factory=list)
    pressure_scale: float = 1.0
    forefoot_bias: float = 1.0
    temp_offset: float = 0.0
    lr_temp_offset: float = 0.0  # natural L-R difference this person always has
    steps_mean: int = 5000
    wear_hours: float = 9.0
    humidity: float = 58.0
    glucose_fasting: float = 135.0
    hba1c: float = 7.4
    events: list[Event] = field(default_factory=list)
    checkin_symptoms_today: dict = field(default_factory=dict)
    touch_test_not_felt: int = 0
    story: str = ""


PERSONAS: list[Persona] = [
    Persona(
        key="ramesh_hotspot", name="Ramesh Patil", phone="9000000001", age=58, sex="M", diabetes_type="T2",
        years=12, risk_group=2, city="Mulshi", neuropathy_known=True, medicines=["Metformin 500 mg", "Glimepiride 1 mg"],
        lr_temp_offset=0.3, steps_mean=6200, glucose_fasting=162, hba1c=8.1, touch_test_not_felt=2,
        events=[Event("hotspot", start_days_ago=5, foot="L", site="met1", magnitude=3.0),
                Event("forefoot_load", start_days_ago=5, foot="L", site="met1", magnitude=1.25)],
        checkin_symptoms_today={"burning": True, "discomfort": True},
        story="PRD primary persona. Left forefoot warming for 5 days (ΔT rises past 2.2 °C), "
              "with rising pressure under the 1st metatarsal head. Touch test: 2 of 6 not felt.",
    ),
    Persona(
        key="sunita_forefoot", name="Sunita Deshmukh", phone="9000000002", age=63, sex="F", diabetes_type="T2",
        years=15, risk_group=2, city="Pune", forefoot_bias=1.15, steps_mean=4800, glucose_fasting=148, hba1c=7.6,
        events=[Event("forefoot_load", start_days_ago=9, foot="R", site="met3", magnitude=1.6)],
        story="Pressure is concentrating under the right forefoot (met3) over 9 days. Temperature unchanged.",
    ),
    Persona(
        key="arjun_stable", name="Arjun Mehta", phone="9000000003", age=47, sex="M", diabetes_type="T2",
        years=6, risk_group=1, city="Pune", language="en", steps_mean=7500, glucose_fasting=118, hba1c=6.9,
        story="Stable. Shows 'no unusual change' with the 'this does not mean healthy' disclaimer.",
    ),
    Persona(
        key="meena_nonadherent", name="Meena Kulkarni", phone="9000000004", age=69, sex="F", diabetes_type="T2",
        years=20, risk_group=3, city="Lavale", past_ulcer=True, neuropathy_known=True, steps_mean=3200, wear_hours=7.0,
        glucose_fasting=171, hba1c=8.6,
        events=[Event("low_wear", start_days_ago=4, magnitude=0.15, labelled=False)],
        story="Past ulcer (risk group 3). Stopped wearing the shoes 4 days ago -> insufficient data, clinic call list, IVR.",
    ),
    Persona(
        key="farhan_activity", name="Farhan Shaikh", phone="9000000005", age=52, sex="M", diabetes_type="T1",
        years=25, risk_group=1, city="Pune", language="en", steps_mean=5500, glucose_fasting=140, hba1c=7.8,
        events=[Event("activity_spike", start_days_ago=0, magnitude=2.6),
                Event("hotspot", start_days_ago=0, foot="R", site="heel", magnitude=1.8)],
        story="Walked a pilgrimage today: steps x2.6 and a one-day right-heel warm spot -> 'watch'.",
    ),
    Persona(
        key="lakshmi_redflag", name="Lakshmi Iyer", phone="9000000006", age=61, sex="F", diabetes_type="T2",
        years=18, risk_group=2, city="Pune", past_ulcer=True, steps_mean=4200, glucose_fasting=155, hba1c=7.9,
        checkin_symptoms_today={"wound": True, "discharge": True},
        story="Sensors look usual, but she reports a new wound with discharge today -> urgent, regardless of sensors.",
    ),
]

_BACKGROUND_NAMES = ["Vijay Rao", "Anita Joshi", "Prakash Nair", "Kavita Singh", "Suresh Pawar",
                     "Rekha Gupta", "Mohan Das", "Pooja Kale", "Imran Khan", "Geeta Bhosale"]


def background_personas(n: int = 10, seed: int = 7) -> list[Persona]:
    """Extra patients so the ML has more than 6 people to learn from. Some get a labelled event."""
    rng = np.random.default_rng(seed)
    out = []
    kinds = ["hotspot", "forefoot_load", "activity_spike"]
    for i in range(n):
        events = []
        if rng.random() < 0.6:
            kind = kinds[i % 3]
            start = int(rng.integers(8, 40))
            length = int(rng.integers(1, 6))
            events.append(Event(kind, start_days_ago=start, end_days_ago=max(start - length, 1),
                                foot=str(rng.choice(["L", "R"])),
                                site=str(rng.choice(TEMP_SITES if kind == "hotspot" else ["met1", "met3", "met5", "hallux"])),
                                magnitude={"hotspot": float(rng.uniform(2.0, 3.5)), "forefoot_load": float(rng.uniform(1.3, 1.7)),
                                           "activity_spike": float(rng.uniform(2.0, 3.0))}[kind]))
        out.append(Persona(
            key=f"bg_{i:02d}", name=_BACKGROUND_NAMES[i % len(_BACKGROUND_NAMES)], phone=f"90000001{i:02d}",
            age=int(rng.integers(40, 75)), sex=str(rng.choice(["M", "F"])), diabetes_type=str(rng.choice(["T2", "T2", "T1"])),
            years=int(rng.integers(3, 25)), risk_group=int(rng.integers(0, 4)), city="Pune",
            pressure_scale=float(rng.uniform(0.85, 1.2)), forefoot_bias=float(rng.uniform(0.9, 1.15)),
            temp_offset=float(rng.normal(0, 0.6)), lr_temp_offset=float(rng.normal(0, 0.35)),
            steps_mean=int(rng.integers(3000, 9000)), wear_hours=float(rng.uniform(7, 11)),
            humidity=float(rng.uniform(50, 68)), glucose_fasting=float(rng.uniform(110, 180)),
            hba1c=float(rng.uniform(6.5, 9.0)), events=events, story="Background synthetic patient.",
        ))
    return out


def all_personas() -> list[Persona]:
    return PERSONAS + background_personas()


def persona_by_key(key: str | None) -> Persona | None:
    return next((p for p in all_personas() if p.key == key), None)


def _day_modifiers(p: Persona, days_ago: int) -> dict:
    mod = {"temp_add": {}, "load_mult": {}, "steps_mult": 1.0, "wear_mult": 1.0, "label": 0}
    for ev in p.events:
        if not ev.active(days_ago):
            continue
        prog = ev.progress(days_ago)
        if ev.kind == "hotspot":
            mod["temp_add"][(ev.foot, ev.site)] = ev.magnitude * (0.45 + 0.55 * prog)
        elif ev.kind == "forefoot_load":
            mod["load_mult"][(ev.foot, ev.site)] = 1 + (ev.magnitude - 1) * (0.4 + 0.6 * prog)
        elif ev.kind == "activity_spike":
            mod["steps_mult"] *= ev.magnitude
        elif ev.kind == "low_wear":
            mod["wear_mult"] *= ev.magnitude
        if ev.labelled:
            mod["label"] = 1
    return mod


def frames_for_day(p: Persona, day: date, days_ago: int, rng: np.random.Generator,
                   interval_s: int = HISTORY_FRAME_S, end_at: datetime | None = None,
                   extra_events: list[Event] | None = None) -> tuple[list[dict], int]:
    """Frames for both shoes for one day. Returns (frames, scenario_label).

    end_at: if given (used for "today"), the wear window ends at this time instead of in the evening.
    extra_events: demo-injected events added on top of the persona's script.
    """
    if extra_events:
        p = Persona(**{**p.__dict__, "events": [*p.events, *extra_events]})
    mod = _day_modifiers(p, days_ago)
    wear_h = max(0.0, rng.normal(p.wear_hours, 0.7)) * mod["wear_mult"]
    day_start = datetime.combine(day, datetime.min.time())
    if end_at is not None:
        start = max(day_start + timedelta(minutes=5), end_at - timedelta(hours=wear_h))
        wear_h = max(0.0, (end_at - start).total_seconds() / 3600)
    else:
        start = day_start + timedelta(hours=float(rng.uniform(7, 9)))
    n = int(wear_h * 3600 / interval_s)
    steps_today = max(0.0, rng.normal(p.steps_mean, p.steps_mean * 0.12)) * mod["steps_mult"]
    walk_w = rng.gamma(2.0, 1.0, size=max(n, 1))
    walk_share = walk_w / walk_w.sum()
    temp_noise_day = rng.normal(0, 0.15)
    frames = []
    for i in range(n):
        ts = start + timedelta(seconds=i * interval_s)
        steps_frame = int(steps_today * walk_share[i])
        walking = steps_frame > 0.25 * steps_today / max(n, 1)
        state_load = 1.0 if walking else float(rng.choice([0.55, 0.15], p=[0.4, 0.6]))
        if not walking and state_load > 0.5:
            steps_frame = 0
        warm_up = min(1.0, i * interval_s / 7200)  # feet warm up over the first ~2 h in shoes
        for foot in ("L", "R"):
            f = {"ts": ts, "shoe": foot, "interval_s": interval_s, "steps": steps_frame, "source": "simulated",
                 "battery_pct": round(max(5.0, 100 - 70 * (i / max(n, 1)) - rng.normal(0, 1)), 1)}
            for s in PRESSURE_SITES:
                base = BASE_PRESSURE[s] * p.pressure_scale * (p.forefoot_bias if s in ("hallux", "met1", "met3", "met5") else 1.0)
                base *= mod["load_mult"].get((foot, s), 1.0)
                f[f"p_{s}"] = round(max(0.0, base * state_load * rng.uniform(0.85, 1.15)), 1)
            for s in TEMP_SITES:
                t = BASE_TEMP[s] + p.temp_offset + 1.2 * warm_up + temp_noise_day
                t += p.lr_temp_offset / 2 if foot == "L" else -p.lr_temp_offset / 2
                t += mod["temp_add"].get((foot, s), 0.0) * (0.6 + 0.4 * warm_up)
                f[f"t_{s}"] = round(t + rng.normal(0, 0.12), 2)
            f["humidity"] = round(float(np.clip(p.humidity + 8 * warm_up + (4 if walking else 0) + rng.normal(0, 1.5), 20, 99)), 1)
            frames.append(f)
    return frames, mod["label"]


def glucose_series(p: Persona, days: int, today: date, rng: np.random.Generator) -> list[dict]:
    out = []
    for d in range(days, -1, -1):
        day = today - timedelta(days=d)
        if p.key == "meena_nonadherent" and d < 4:
            continue  # not recording -> "no sugar data for 3 days" rule
        if rng.random() < 0.8:
            out.append({"taken_on": day, "test_type": "fasting", "value": round(float(rng.normal(p.glucose_fasting, 14)), 0),
                        "unit": "mg/dL", "place": "home"})
        if rng.random() < 0.3:
            out.append({"taken_on": day, "test_type": "pp", "value": round(float(rng.normal(p.glucose_fasting * 1.35, 20)), 0),
                        "unit": "mg/dL", "place": "home"})
    out.append({"taken_on": today - timedelta(days=min(days, 40)), "test_type": "hba1c", "value": round(p.hba1c, 1),
                "unit": "%", "place": "lab"})
    return out
