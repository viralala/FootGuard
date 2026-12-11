import json
from functools import lru_cache

from ..config import get_settings


@lru_cache
def load(name: str) -> dict:
    path = get_settings().content_dir / f"{name}.json"
    return json.loads(path.read_text(encoding="utf-8"))


def recommendation_items() -> list[dict]:
    return load("recommendations")["items"]


def site_name(site: str | None, lang: str) -> str:
    if not site:
        return ""
    return load("recommendations")["site_names"].get(site, {}).get(lang, site)


def foot_name(foot: str | None, lang: str) -> str:
    if not foot:
        return ""
    return load("recommendations")["foot_names"].get(foot, {}).get(lang, foot)
