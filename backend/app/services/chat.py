"""Chat router. Two lanes, as in the PRD:

* AI lane   – answers ONLY by retrieving an entry from the approved knowledge base.
* Human lane – doctor / nurse. Red-flag words skip the AI entirely and raise an urgent alert.

Retrieval is keyword overlap for the demo. To plug in an LLM later, keep this contract:
the LLM may only rephrase the retrieved approved entry, and red-flag routing stays here, before it.
"""

from __future__ import annotations

import re
from datetime import date

from sqlalchemy.orm import Session

from ..models import Alert, Message, Patient
from .content import load

MIN_SCORE = 2


def _tokens(text: str) -> set[str]:
    return set(re.findall(r"[\wऀ-ॿ]+", text.lower()))


def find_red_flags(text: str) -> list[str]:
    """English matches whole words only ('cut my nails' is not 'deep cut'); Hindi matches substrings."""
    rf = load("red_flags")
    low = text.lower()
    en = [w for w in rf["en"] if re.search(rf"\b{re.escape(w.lower())}\b", low)]
    hi = [w for w in rf["hi"] if w in text]
    return en + hi


def retrieve(text: str) -> tuple[dict | None, int]:
    toks = _tokens(text)
    best, best_score = None, 0
    for e in load("knowledge_base")["entries"]:
        score = sum(1 for k in e["keywords"] if (k in toks if " " not in k else k in text.lower()))
        if score > best_score:
            best, best_score = e, score
    return best, best_score


def handle_patient_message(db: Session, patient: Patient, text: str, lang: str) -> list[Message]:
    msgs = [Message(patient_id=patient.id, sender_id=patient.user_id, lane="human", text=text, language=lang)]
    flags = find_red_flags(text)
    if flags:
        msgs[0].red_flag = True
        db.add(Alert(patient_id=patient.id, rule="red_flag_chat", severity="urgent", day=date.today(),
                     message=f"Red-flag words in chat: {', '.join(flags)}", details={"text": text, "flags": flags},
                     assigned_to=patient.doctor_id))
        card = {"en": "This sounds like it needs a person today. Your care team has been alerted. "
                      "Call your clinic now, or 112 if you feel very unwell.",
                "hi": "इसके लिए आज ही किसी व्यक्ति से बात ज़रूरी लगती है। आपकी केयर टीम को सूचना दे दी गई है। "
                      "अभी अपने क्लिनिक को कॉल करें, या बहुत तबीयत खराब लगे तो 112 पर कॉल करें।"}
        msgs.append(Message(patient_id=patient.id, lane="system", text=card[lang], language=lang, red_flag=True))
    else:
        msgs[0].lane = "ai"  # an ordinary question goes to the AI lane first
        entry, score = retrieve(text)
        if entry is None or score < MIN_SCORE:
            fallback = {"en": "I don't have an approved answer for that. I've passed your question to your care team; "
                              "you'll see their reply in the 'My doctor / nurse' lane.",
                        "hi": "इसका कोई स्वीकृत जवाब मेरे पास नहीं है। मैंने आपका सवाल आपकी केयर टीम को भेज दिया है; "
                              "उनका जवाब 'मेरे डॉक्टर / नर्स' वाले हिस्से में दिखेगा।"}
            msgs.append(Message(patient_id=patient.id, lane="ai", text=fallback[lang], language=lang))
        else:
            msgs.append(Message(patient_id=patient.id, lane="ai", text=entry[lang], language=lang, kb_id=entry["id"]))
    for m in msgs:
        db.add(m)
    db.flush()
    return msgs
