from datetime import date

from .conftest import login


def test_doctor_list_is_risk_sorted(client, doctor):
    pts = client.get("/api/doctor/patients", headers=doctor).json()["patients"]
    ranks = [p["status_rank"] for p in pts]
    assert ranks == sorted(ranks)
    assert pts[0]["persona"] == "lakshmi_redflag"  # urgent goes on top


def test_personas_reach_expected_status(client, doctor, ids):
    expect = {"ramesh_hotspot": "review", "sunita_forefoot": "review", "arjun_stable": "no_change",
              "meena_nonadherent": "insufficient_data", "farhan_activity": "watch", "lakshmi_redflag": "urgent"}
    for key, status in expect.items():
        d = client.get(f"/api/doctor/patients/{ids[key]}", headers=doctor).json()
        assert d["assessment"]["status"] == status, (key, d["assessment"]["rule_hits"])


def test_hotspot_explained_and_auto_booked(client, doctor, ids):
    d = client.get(f"/api/doctor/patients/{ids['ramesh_hotspot']}", headers=doctor).json()
    triggers = {h["trigger"] for h in d["assessment"]["rule_hits"]}
    assert "hotspot_2day" in triggers
    assert d["assessment"]["explanation"][0]["feature"] in ("dt_met1", "abs_dt_max")
    assert any(a["created_by"] == "auto_referral" for a in d["appointments"])


def test_no_change_never_says_healthy(client):
    h = login(client, "9000000003")  # Arjun, stable
    dash = client.get("/api/me/dashboard?lang=en", headers=h).json()
    assert dash["assessment"]["status"] == "no_change"
    text = " ".join(r["text"] for r in dash["assessment"]["recommendations"]).lower()
    assert "does not mean your feet are healthy" in text
    assert dash["demo_mode"] is True and dash["ribbon"]


def test_red_flag_checkin_overrides_sensors(client):
    h = login(client, "9000000003")
    r = client.post("/api/me/checkin", headers=h, json={"wound": True}).json()
    assert r["assessment"]["status"] == "urgent" and r["get_help_now"]
    client.post("/api/me/checkin", headers=h, json={})  # restore


def test_hindi_recommendations(client):
    h = login(client, "9000000001")
    recs = client.get("/api/me/recommendations?lang=hi", headers=h).json()["recommendations"]
    assert any("पैर" in r["text"] for r in recs)


def test_chat_lanes(client):
    h = login(client, "9000000005")
    normal = client.post("/api/me/chat", headers=h, json={"text": "how should I cut my toenail nails?"}).json()
    assert normal[-1]["lane"] == "ai" and normal[-1]["kb_id"] == "kb_nail_cutting"
    flagged = client.post("/api/me/chat", headers=h, json={"text": "there is pus coming from my toe"}).json()
    assert flagged[0]["red_flag"] and flagged[0]["lane"] == "human"
    assert all(m["lane"] != "ai" for m in flagged)
    hindi = client.post("/api/me/chat", headers=h, json={"text": "मेरे पैर में घाव है", "language": "hi"}).json()
    assert hindi[0]["red_flag"]
    socks = client.post("/api/me/chat", headers=h, json={"text": "can I wear black socks with my shoes?"}).json()
    assert not socks[0]["red_flag"] and socks[-1]["lane"] == "ai"


def test_glucose_low_is_urgent(client):
    h = login(client, "9000000002")
    r = client.post("/api/me/glucose", headers=h, json={"taken_on": str(date.today()), "test_type": "random", "value": 58}).json()
    assert r["urgent"] and r["urgent_card"]["emergency"] == "112"


def test_touch_test_failure_books_visit(client):
    h = login(client, "9000000005")
    answers = {f"{s}_{t}": True for s in "LR" for t in ("hallux", "toe3", "toe5")}
    answers["L_hallux"] = answers["R_toe5"] = False
    r = client.post("/api/me/touch-test", headers=h, json={"answers": answers}).json()
    assert r["loss_of_protective_sensation_suspected"] and r["auto_appointment"]


def test_doctor_cannot_see_other_doctors_patients(client, ids):
    other = login(client, "8000000002")
    mine = {p["id"] for p in client.get("/api/doctor/patients", headers=other).json()["patients"]}
    assert ids["ramesh_hotspot"] not in mine
    assert client.get(f"/api/doctor/patients/{ids['ramesh_hotspot']}", headers=other).status_code == 404


def test_patient_cannot_use_doctor_routes(client):
    h = login(client, "9000000001")
    assert client.get("/api/doctor/patients", headers=h).status_code == 403


def test_live_frames_ingested_and_tagged(client):
    h = login(client, "9000000003")
    frame = {"p": [200, 280, 260, 180, 100, 320], "t": [30.1, 31.0, 30.5], "rh": 61, "steps": 40, "battery": 77}
    r = client.post("/api/readings/batch", headers=h,
                    json={"source": "live", "transport": "serial", "frames": [{**frame, "shoe": "L"}, {**frame, "shoe": "R"}]}).json()
    assert r["stored"] == 2
    latest = client.get("/api/readings/latest", headers=h).json()
    assert latest["frames"]["L"]["source"] == "live"
    assert latest["today"]["source"] in ("mixed", "live")


def test_gateway_needs_device_key(client, ids):
    body = {"patient_id": ids["arjun_stable"], "frames": [{"shoe": "L", "p": [1] * 6, "t": [30, 30, 30]}]}
    assert client.post("/api/readings/device", json=body, headers={"X-Device-Key": "wrong"}).status_code == 401


def test_ml_lab_upload_train_predict(client, doctor):
    csv = client.get("/api/ml/sample-dataset?fmt=daily", headers=doctor)
    assert csv.status_code == 200
    up = client.post("/api/ml/upload", headers=doctor, files={"file": ("sim.csv", csv.content, "text/csv")}).json()
    assert up["data_quality"]["label_column"] == "label"
    for kind in ("isolation_forest", "random_forest", "xgboost"):
        r = client.post("/api/ml/train", headers=doctor, json={"dataset_id": up["dataset_id"], "kind": kind, "activate": False})
        assert r.status_code == 200, r.text
    pred = client.post("/api/ml/predict", headers=doctor, json={"dataset_id": up["dataset_id"]}).json()
    assert pred["predictions"] and "flagged" in pred["predictions"][0]
    assert len(client.get("/api/ml/models", headers=doctor).json()) >= 4


def test_demo_inject_creates_hotspot(client, doctor, ids):
    pid = ids["arjun_stable"]
    r = client.post("/api/demo/inject", json={"patient_id": pid, "kind": "hotspot", "foot": "R", "site": "heel",
                                              "magnitude": 3.2, "days": 2}).json()
    assert r["assessment"]["status"] in ("review", "urgent")
    assert any(h["trigger"] == "hotspot_2day" for h in r["assessment"]["rule_hits"])
    alerts = client.get("/api/doctor/alerts", headers=doctor).json()["alerts"]
    assert any(a["patient_id"] == pid and a["rule"] == "hotspot_2day" for a in alerts)


def test_ivr_wound_goes_to_call_list(client, doctor, ids):
    r = client.post("/api/ivr/simulate", headers=doctor, json={"patient_id": ids["meena_nonadherent"],
                                                               "answers": {"sugar": "2", "wound": "1"}}).json()
    assert r["call"]["outcome"] == "needs_human"
    cl = client.get("/api/doctor/call-list", headers=doctor).json()["call_list"]
    assert any(c["patient_id"] == ids["meena_nonadherent"] for c in cl)
