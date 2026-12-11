"""Sensor layout: the single source of truth shared by firmware, simulator, ML and UI.

Per shoe: 6 FSR pressure sites, 3 skin-temperature sites, 1 in-shoe humidity sensor, 1 IMU.
Site positions are a working assumption (PRD open question #1). Change them here only.
"""

FEET = ("L", "R")

PRESSURE_SITES = ("hallux", "met1", "met3", "met5", "midfoot", "heel")
TEMP_SITES = ("hallux", "met1", "heel")
FOREFOOT_SITES = ("hallux", "met1", "met3", "met5")

# x, y in a 0..1 box of a RIGHT foot seen from above (toes at y=0). Mirror x for the left foot.
SITE_POSITIONS = {
    "hallux": (0.30, 0.10),
    "met1": (0.28, 0.30),
    "met3": (0.50, 0.30),
    "met5": (0.72, 0.36),
    "midfoot": (0.62, 0.60),
    "heel": (0.48, 0.88),
}

# Plausible ranges. Values outside are treated as sensor faults, not as clinical findings.
VALID_RANGES = {
    "pressure_kpa": (0.0, 1500.0),
    "temp_c": (15.0, 42.0),
    "humidity_pct": (0.0, 100.0),
    "battery_pct": (0.0, 100.0),
}

READING_INTERVAL_SECONDS = 60  # firmware sends 1 aggregated frame per minute per shoe


def pressure_col(site: str) -> str:
    return f"p_{site}"


def temp_col(site: str) -> str:
    return f"t_{site}"


PRESSURE_COLS = [pressure_col(s) for s in PRESSURE_SITES]
TEMP_COLS = [temp_col(s) for s in TEMP_SITES]
