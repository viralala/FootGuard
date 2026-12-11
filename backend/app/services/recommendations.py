"""Turn rule hits + ML explanation + symptoms into a monitoring status and plain-language guidance.

Only clinician-approved items from shared/content/recommendations.json are ever shown.
The engine selects and fills templates; it never writes medical advice of its own.
"""

from __future__ import annotations

from ..ml.predict import dominant_group
from .content import foot_name, recommendation_items, site_name

LEVEL_ORDER = ["urgent", "review", "watch", "insufficient_data", "no_change"]
ML_TRIGGER = {"temperature": "ml_temperature_pattern", "pressure": "ml_pressure_pattern",
              "activity": "ml_activity_pattern", "humidity": "high_humidity"}


def _fill(text: str, ctx: dict, lang: str) -> str:
    return (text.replace("{foot}", foot_name(ctx.get("foot"), lang))
                .replace("{site}", site_name(ctx.get("site"), lang))
                .replace("{wear_target}", f"{ctx.get('wear_target') or 6:g}"))


def ml_hits(ml: dict, persisted: bool) -> list[dict]:
    """Convert an ML anomaly into a pseudo rule hit so it flows through the same template path."""
    if not ml.get("available") or not ml.get("is_anomaly"):
        return []
    group = dominant_group(ml["contributions"]) or "temperature"
    top = ml["contributions"][0] if ml["contributions"] else {}
    feat = top.get("feature", "")
    foot = "L" if "_L" in feat or feat.endswith("L") else "R" if "_R" in feat or feat.endswith("R") else None
    site = next((s for s in ("hallux", "met1", "met3", "met5", "midfoot", "heel") if s in feat), None)
    return [{
        "trigger": ML_TRIGGER.get(group, "ml_temperature_pattern"),
        "level": "review" if persisted else "watch",
        "severity": "medium" if persisted else None, "auto_book": False, "source": "ml",
        "message": f"Unusual {group} pattern vs personal baseline (top: {top.get('label', '?')}, z={top.get('z', '?')})"
                   + ("; 2nd day running" if persisted else ""),
        "foot": foot, "site": site,
    }]


def build(hits: list[dict], lang: str = "en", always: bool = True) -> dict:
    """Returns {status, recommendations: [{id, kind, text, why, sources}]}."""
    levels = {h["level"] for h in hits}
    status = next((lv for lv in LEVEL_ORDER if lv in levels), "no_change")

    items = recommendation_items()
    recs, seen = [], set()
    for h in sorted(hits, key=lambda h: LEVEL_ORDER.index(h["level"])):
        for it in items:
            if h["trigger"] in it["triggers"] and it["id"] not in seen:
                seen.add(it["id"])
                recs.append({"id": it["id"], "kind": it["kind"], "text": _fill(it[lang], h, lang),
                             "text_en": _fill(it["en"], h, "en"), "text_hi": _fill(it["hi"], h, "hi"),
                             "why": h["message"], "source": h.get("source", "rule"), "trigger": h["trigger"]})
    if status == "no_change":
        it = next(i for i in items if i["id"] == "no_change_disclaimer")
        recs.append({"id": it["id"], "kind": "routine", "text": it[lang], "text_en": it["en"], "text_hi": it["hi"],
                     "why": "No rule fired and no unusual change vs your baseline", "source": "rule", "trigger": "no_change"})
    if always:
        for it in items:
            if "always" in it["triggers"]:
                recs.append({"id": it["id"], "kind": "routine", "text": it[lang], "text_en": it["en"], "text_hi": it["hi"],
                             "why": "Daily care plan", "source": "care_plan", "trigger": "always"})
    return {"status": status, "recommendations": recs}
