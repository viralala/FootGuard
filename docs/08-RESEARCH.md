# 08 · Research, market and business model

> **CONCEPT DEMO – SIMULATED DATA.** FootGuard 360 AI screens and escalates to a clinician. It does not diagnose. No clinical performance has been measured, and the ML numbers in `05-ML-AND-SAFETY.md` come from simulated data only.

This is the long-form version of `apps/website/src/content/research.json`. The two files share the same `source_id`s. Every number below was checked against its source: the PubMed abstract, the official PDF or the publisher page. Numbers I could not verify were dropped (listed at the end).

**How to read the confidence tags**
- **High:** peer-reviewed primary source or official statistic, with the number checked in the abstract or document.
- **Medium:** reputable source, but older, a single site or region, or read through secondary reporting.
- **Low:** commercial market report, company claim or estimate. Use only with the caveat.

**Labels:** anything marked HYPOTHESIS or PROPOSED is the team's own working number, not a finding.

---

## 1. The problem

| # | Number | What it says | Source | Confidence / caveats |
|---|---|---|---|---|
| P1 | **101 million** (11.4%) | Adults in India with diabetes; prediabetes 15.3% (~136 M) | ICMR-INDIAB-17, *Lancet Diabetes Endocrinol* 2023 [icmr_indiab_2023] | **High** for 11.4% and 15.3% (abstract). The 101 M / 136 M counts are the authors' extrapolation to the 2021 population, as reported in the paper and press. Survey fieldwork ran 2008–2020, so early states were sampled years before others. |
| P2 | **89.8 million** | Adults 20–79 in India with diabetes, 2024; 43% undiagnosed | IDF Diabetes Atlas 11th ed., India page [idf_india_2024] | **Medium.** The IDF page would not load through our tools, so the figures come from consistent secondary reporting of it. IDF and ICMR use different methods; quote one at a time and name it. |
| P3 | **589 million → 853 million** | Adults with diabetes worldwide in 2024, projected for 2050. About 1 in 9 adults; 3 in 4 live in low- and middle-income countries; 252 M undiagnosed | IDF Atlas 11th ed. news release, 7 Apr 2025 [idf_atlas_2025] | **High.** |
| P4 | **19–34%** | Lifetime incidence of a diabetic foot ulcer | Armstrong, Boulton, Bus, *NEJM* 2017 [armstrong_nejm_2017] | **High.** Review article; the range is a revised estimate from pooled data (the older range was 15–25%). |
| P5 | **~40% in 1 year; ~65% in 5 years** | Ulcer recurrence after healing | *NEJM* 2017 [armstrong_nejm_2017]; *JAMA* 2023 gives 42% at 1 year, 65% at 5 years [armstrong_jama_2023] | **High.** Pooled from cohort studies, mostly from high-income countries. |
| P6 | **18.6 million a year** | People worldwide who develop a diabetic foot ulcer each year | Armstrong et al., *JAMA* 2023 [armstrong_jama_2023] | **High** (abstract). |
| P7 | **80%** | Share of diabetes-related lower-extremity amputations that are preceded by a foot ulcer | *JAMA* 2023 [armstrong_jama_2023] | **High.** The older, often-quoted 85% comes from 1990s–2000s studies; the India MoHFW draft also says ~85%. Use 80% with the JAMA citation. |
| P8 | **30.5% / 46.2% / 56.6%** | Pooled 5-year mortality after DFU / minor amputation / major amputation. All reported cancers pooled: 31.0% | Armstrong et al., *J Foot Ankle Res* 2020 [armstrong_jfar_2020] | **High** for the numbers. It is a short report (letter) pooling post-2007 studies, and "comparable to cancer" depends on which cancer. *JAMA* 2023 gives ~30% for DFU and >70% after major amputation. |
| P9 | **6.3% (Asia 5.5%)** | Global prevalence of foot ulcers among people with diabetes | Zhang et al., *Ann Med* 2017 [zhang_2017] | **High** for the meta-analysis; high heterogeneity between countries. |
| P10 | **26.1%** | Prevalence of diabetic neuropathy (vibration threshold) among people with type 2 diabetes in urban Chennai | CURES-55, *Diabet Med* 2008 [cures55_2008] | **Medium.** One city, 2008, crude prevalence (age-adjusted 13.1%). No national pooled Indian estimate was found; published Indian figures vary widely by region and test. |
| P11 | **~63%** | Cumulative incidence of peripheral neuropathy over ~10–12 years among CURES participants who were complication-free at baseline | CURES-159, *Indian J Med Res* 2025 [cures159_2025] | **Medium.** Single South Indian cohort; biothesiometry. Shows that neuropathy is common over time, not a national rate. |
| P12 | **~45,000 a year** | Legs amputated in India each year; ~75% probably preventable | MoHFW Standard Treatment Guidelines, *The Diabetic Foot* (draft background document, Jan 2016) [mohfw_stg_2016] | **Low–medium.** Official, but a draft and explicitly an estimate ("recent population based data is not available"). Other sources quote 100,000 to 200,000; we did not use those. |
| P13 | **₹29,775 a year; 68.8% catastrophic** | Median annual out-of-pocket cost of DFU care, and share of patients facing catastrophic expenditure (154 patients, tertiary hospital, South India) | Seshadri et al., *Int Wound J* 2024 [seshadri_iwj_2024] | **Medium.** Single hospital. Lost income was 89% of indirect costs. |
| P14 | **5.7 years of income** | Cost burden to an Indian patient of a complex DFU ending in trans-tibial amputation | Cavanagh et al., *Diabetes Metab Res Rev* 2012 [cavanagh_2012] | **Medium–low.** A hypothetical, well-defined case costed by a local clinician, 2012 prices. Good for illustration, not a population average. |

**Website copy (problem):** Diabetes is now a 100-million-person problem in India. Nerve damage hides the injury. One in five to one in three people with diabetes will get a foot ulcer; about 40% of healed ulcers come back within a year; 80% of diabetes-related amputations start as an ulcer. Most of the bill is paid by the family.

---

## 2. The evidence for what FootGuard watches

| # | Finding | Source | Confidence / caveats |
|---|---|---|---|
| E1 | Home infrared temperature checks at 6 sites per foot; if left–right differed by **> 2.2 °C (4 °F)**, patients called a nurse and reduced activity. Ulcers: **8.5%** vs **29.3%** (standard therapy) and **30.4%** (structured foot exam) over 15 months, 173 high-risk patients. | Lavery et al., *Diabetes Care* 2007 [lavery_2007] | **Medium.** Physician-blinded RCT. A summary notes the lead author had financial ties to the thermometer maker. This is where the PRD's ΔT > 2.2 °C rule comes from. |
| E2 | Meta-analysis of **5 RCTs, 772 people** at IWGDF risk 2–3: at-home temperature monitoring with activity reduction for hot spots (> 2.2 °C on two consecutive days) gave **RR 0.51 (95% CI 0.31–0.84)**. **GRADE: low certainty.** | Golledge et al., *Diabetes Metab Res Rev* 2022 [golledge_2022] | **High** that this is what the evidence says. **Low** certainty in the effect itself: 3 of 5 trials were at high risk of bias. Say "low-certainty evidence" on the website. |
| E3 | IWGDF 2023: *consider* coaching moderate-to-high-risk people to self-monitor foot skin temperature once a day; if a foot is warm, reduce walking and contact the foot-care team. Prescribe footwear with a demonstrated plantar-pressure-relieving effect to help prevent plantar ulcer recurrence. | IWGDF prevention guideline 2023 [iwgdf_prevention_2023]; IWGDF Practical Guidelines 2023 [iwgdf_practical_2023] | **High** (guideline text checked). "Consider" means a conditional recommendation. |
| E4 | Home temperature mat, 129 evaluable patients with prior DFU: at **2.22 °C** asymmetry it flagged **97%** of plantar ulcers, **37 days** before clinical presentation on average, with a **57% false-positive rate**. At 3.20 °C: sensitivity 70%, false positives 32%. | Frykberg et al., *Diabetes Care* 2017 [frykberg_2017] | **High** (abstract). Cohort, company co-authors. Shows that early warnings come with many false alarms, which is why FootGuard routes alerts to a clinician. |
| E5 | Pressure-sensing insole with smartwatch alerts: **71% lower** plantar ulcer incidence (IRR 0.29, 95% CI 0.09–0.93). Good compliers: 86% lower. 90 recruited, 58 completed. | Abbott et al., *Lancet Digit Health* 2019 [abbott_2019] | **Medium.** Proof-of-concept RCT, co-funded by Orpyx. The number of patients who ulcerated did not differ significantly (6/26 vs 4/32); the effect is on ulcer incidence and sites. |
| E6 | Offloading-improved custom footwear: no significant effect overall (38.8% vs 44.2%), but in patients wearing it for ≥ 80% of steps, recurrence was **25.7% vs 47.8%**. | Bus et al., *Diabetes Care* 2013 [bus_2013] | **High** for the finding; the adherence result is a secondary analysis. Main lesson for us: measure wear time. |
| E7 | Pressure-relieving footwear **RR 0.49** for ulcers (13.3% vs 25.4%); temperature monitoring with offloading **RR 0.51**; multidisciplinary care associated with lower major amputation (**OR 0.40**). | Armstrong et al., *JAMA* 2023 [armstrong_jama_2023] | **High** (abstract). Narrative review pooling trials and cohorts. |
| E8 | **"49–85% fewer amputations"** (the PRD figure) | Quoted in Patel et al., *J Vasc Surg* 2021 [patel_jvs_2021], citing Kim 2012, van Acker 2014 and Driver 2010 | **Low.** A range collected from older single-centre programme reports with different designs, not a pooled estimate. Website: keep only with the caveat, or prefer E7's OR 0.40. |

**Website copy (evidence):** A 2.2 °C difference between feet is an early warning: in trials, people who checked daily and rested on hot spots got fewer ulcers. The pooled evidence is real but low-certainty, and early warnings come with false alarms. That is why every FootGuard alert goes to a clinician, and why we never call it a diagnosis.

### IWGDF 2023 risk categories (used in the doctor dashboard)

| Category | Risk | Characteristics | Screening |
|---|---|---|---|
| 0 | Very low | No loss of protective sensation (LOPS), no PAD | Once a year |
| 1 | Low | LOPS or PAD | Every 6–12 months |
| 2 | Moderate | LOPS + PAD, or LOPS + deformity, or PAD + deformity | Every 3–6 months |
| 3 | High | LOPS or PAD, plus history of ulcer, amputation or end-stage renal disease | Every 1–3 months |

Source: IWGDF Practical Guidelines 2023, Table 1 [iwgdf_practical_2023]. The intervals are expert opinion.

---

## 3. Market

### 3.1 India sizing, built from population numbers

All money values use the **₹299 per patient per month** subscription hypothesis (₹3,588 a year).

| Layer | People | Arithmetic | Value / year |
|---|---|---|---|
| **TAM**: adults with diabetes **and** neuropathy | **26.4 M** | 101.3 M [icmr_indiab_2023] × 26.1% neuropathy [cures55_2008] = 26.44 M | 26.44 M × ₹3,588 = **₹9,487 crore** |
| **SAM**: diagnosed, within reach of partner clinics | **4.5 M** | 26.44 M × 57% diagnosed (IDF: 43% undiagnosed) [idf_india_2024] × **30% urban/peri-urban private-clinic catchment (ASSUMPTION)** = 4.52 M | 4.52 M × ₹3,588 = **₹1,622 crore** |
| **SOM**: 5-year target | **45,000** | **150 partner clinics × 300 monitored patients (ASSUMPTION)** ≈ 1% of SAM | 45,000 × ₹3,588 = **₹16.1 crore ARR** (subscription only) |

**Assumptions and caveats**
- The neuropathy share is from one urban Chennai study (2008). Real prevalence varies by region and test method.
- IDF says 43% of Indian adults with diabetes are undiagnosed; ICMR-INDIAB's 15-state paper found 47.3% [icmr_indiab_2017].
- The 30% catchment share, 150 clinics and 300 patients per clinic are team assumptions with no external source.
- Using IDF's 89.8 M instead of ICMR's 101.3 M gives a TAM of 23.4 M people.
- Not everyone with neuropathy needs continuous monitoring. The commercial focus is IWGDF risk 2–3, which is a subset of the TAM; we found no national Indian split by risk category.

### 3.2 Third-party market reports (low confidence, scope varies)

| Market | Figure | Publisher, year | Caveat |
|---|---|---|---|
| Smart insoles, global | US$202.1 M (2025) → US$798.2 M (2033), ~25% CAGR | Verified Market Research [vmr_smart_insole] | Other publishers put 2024 at US$30.7 M–US$195 M with ~10% CAGR. Wide spread; mostly sports/fitness. |
| DFU treatment, global | US$7.14 B (2025) → US$12.46 B (2034) | Fortune Business Insights [fbi_dfu] | Publishers range US$5.5–10 B for 2024. Treatment, not prevention. |
| Diabetic footwear, India | US$40.3 M (2025) → US$90.2 M (2034), 9.36% CAGR | Deep Market Insights [dmi_india_footwear] | Single commercial estimate. |
| Diabetes health expenditure, India | US$9.83 B (2024) | IDF Atlas India page [idf_india_2024] | All diabetes care. Read via secondary reporting. |

India remote-patient-monitoring estimates ranged from about US$50 M to US$2.6 B for 2024 depending on publisher and scope. They were too inconsistent to use.

---

## 4. Competitors and alternatives

| Name | What it does | Evidence / status | How FootGuard differs |
|---|---|---|---|
| **Podimetrics SmartMat** (USA) | Mat the patient stands on daily; remote nurse review of plantar temperature asymmetry | FDA 510(k) **K150557**, 8 Oct 2015, Class I; intended use: periodic evaluation for signs of inflammation, adjunct to care, does not diagnose [podimetrics_510k]. Cohort: 97% sensitivity, 57% false positives [frykberg_2017] | Measures during walking; adds pressure, steps and humidity; personal-baseline ML; Hindi voice; India price |
| **Siren Socks** (USA) | Prescription socks that monitor foot temperature; data to a nurse and doctor through a plug-in hub, no smartphone needed | Company states coverage by Medicare and many insurers [siren_site]. Siren's "up to 87.5%" efficacy claim is not used here (study not shown) | Adds pressure/offloading, two-way patient app, IVR, India-first pricing |
| **Orpyx SI / SurroSense Rx** (Canada/USA) | Sensory insoles monitoring plantar pressure (and temperature) with real-time offloading cues | AccessGUDID: exempt from premarket submission, adjunct to standard foot care [orpyx_gudid]. RCT: 71% lower ulcer incidence [abbott_2019] | Low-cost Indian BOM, ΔT hot-spot rules plus pressure, doctor dashboard with alert triage, Hindi voice |
| **Ayati Devices VibraSense** (India) | Handheld clinic screener grading neuropathy by vibration perception | Reported CDSCO-approved (BioSpectrum, Jun 2022) [ayati_biospectrum]; accuracy study in 562 patients [ayati_accuracy_2023] | **Complementary:** one-off clinic screening vs daily home monitoring. Possible referral partner |
| **Diabetic footwear brands** (e.g. Dr. Brinsley, pharmacy private labels) | Offloading footwear through pharmacies, clinics and online | Press and marketplace listings only [brinsley_tbi] | **Partners:** the insole ships inside their footwear and shows whether offloading is working |
| **Manual care** | Hand-held IR thermometer + periodic foot exam | Guideline-supported, low certainty [lavery_2007, iwgdf_practical_2023] | Automates the same 2.2 °C check, logs it, escalates without daily self-measurement |

Research prototypes also exist in India (e.g. IIT Delhi's *Diabot* pressure insole, IISc/KIER self-offloading footwear, an IIT Kharagpur smart-insole project). These are not commercial products, so they are not in the table.

**FootGuard's position (from the build, not from external sources):** personal-baseline ML on top of clinical rules (rules always win); temperature asymmetry and pressure in one insole; Hindi voice and an IVR path for feature phones; doctor-in-the-loop alert triage; low-cost off-the-shelf parts.

---

## 5. Business model (HYPOTHESES)

**Model:** B2B2C. Clinics and hospitals pay per monitored patient; patients get the insole by purchase, lease or footwear bundle; government, insurers and CSR fund scale.

### Revenue streams
1. **Clinic subscription**: per monitored patient per month (dashboard, alerts, ML, IVR, reports).
2. **Insole hardware**: sale or monthly lease, bundled with the subscription.
3. **Footwear bundle**: insole inside diabetic footwear; revenue share per pair.
4. **Public and insurer programmes**: per-enrolled-patient fee for IWGDF 2–3 patients; ASHA-assisted onboarding; ABHA-linked records.
5. **Pharma / CSR**: sponsored devices for low-income high-risk patients; consented, anonymised programme reporting only.

### Pricing hypotheses

| Item | Hypothesis | Rationale |
|---|---|---|
| Clinic subscription | ₹199–399 per patient per month (base ₹299) | A year at ₹299 = ₹3,588, about 12% of the ₹29,775 median annual out-of-pocket cost of treating one DFU [seshadri_iwj_2024] |
| Prototype insole pair | BOM ≈ **₹7,620** | 2× ESP32 (~₹420) = ₹840; 12× FSR402 (~₹350) = ₹4,200; 6× DS18B20 (~₹100) = ₹600; 2× DHT22 (~₹280) = ₹560; 2× Li-Po + charger (~₹310) = ₹620; wiring/insole/enclosure ≈ ₹800. FSRs are ~55%. Prices are indicative Indian hobby-retail prices, **not quotes** |
| Volume insole pair (10k units) | Target BOM ₹1,500–2,500; sell ₹3,999 or lease ₹149/month | Printed piezoresistive pressure sheet instead of discrete FSRs, one MCU module per shoe, smaller humidity sensor. Needs design-for-manufacture and supplier quotes |
| Government / insurer | ₹100–150 per enrolled patient per month | Volume price; IVR and ASHA onboarding instead of app-first |

### Unit economics sketch (clinic channel, per patient per month, HYPOTHESIS)

| Line | ₹ |
|---|---|
| Subscription | 299 |
| Insole lease | 149 |
| **Revenue** | **448** |
| Hardware amortisation (₹3,000 landed ÷ 24 months) | −125 |
| Cloud, SMS, IVR minutes | −30 |
| Care coordination / support | −60 |
| Channel commission (15%) | −67 |
| **Contribution** | **166 (≈ 37%)** |

Hardware payback = ₹3,000 ÷ (₹448 − ₹157 non-hardware costs) ≈ **10.3 months**. Every input is a team estimate; the biggest risks are wear-time adherence (churn) and clinician time per alert.

### Go-to-market
1. **Pilot clinics** (2–3 diabetic-foot clinics, IWGDF 2–3 patients, ethics-approved protocol).
2. **Clinic network**: diabetology chains and podiatry units.
3. **Footwear partners**: bundle and distribute.
4. **Public programmes**: state NCD programmes and PM-JAY empanelled hospitals, ASHA onboarding, IVR, ABHA linkage.
5. **Insurers and CSR**: outcome-linked contracts once pilot data exist.

**Scale context (official figures):**
- **73.98 crore** ABHA accounts as of 6 Feb 2025 (PIB) [pib_abha_2025]. Later reports put it above 90 crore in 2026; not independently checked.
- **Over 10.29 lakh** ASHA workers (PIB, Jan 2025) [pib_asha_2025].
- PM-JAY covers **~55 crore** people in **12.37 crore** families (Rajya Sabha reply, Feb 2025) [rs_pmjay_2025]. **Medium** confidence; later PIB material uses ~12 crore families.

---

## 6. Regulatory and trust

| Topic | What applies | Status |
|---|---|---|
| **CDSCO, Medical Devices Rules 2017** | Risk classes A (low), B (low-moderate), C (moderate-high), D (high), by intended use. A monitoring insole and software that flag temperature and pressure changes for clinician review is **most likely Class B** (licensed by the State Licensing Authority). | **Our interpretation, unconfirmed.** Confirm with CDSCO or a regulatory consultant before any claim. |
| **Medical device software** | CDSCO's draft guidance (Oct 2025) classes software by intended use; software embedded in a device takes the device's class [cdsco_mdsw_2025]. Position FootGuard as an *adjunct to standard foot care that does not diagnose*, the same intended-use framing FDA accepted for the Podimetrics mat [podimetrics_510k]. | Draft guidance; check the current version. |
| **DPDP Act 2023 + DPDP Rules 2025** | Health and sensor data are personal data: explicit consent, purpose limitation, security safeguards, breach reporting, erasure on request. Rules notified Nov 2025 with phased commencement over 18 months; consent-manager provisions after one year [pib_dpdp_2025]. | Applies. Build consent and deletion flows before the pilot. |
| **ABHA / ABDM** | Link records to the patient's ABHA so reports move between clinics with consent [pib_abha_2025]. | Planned. |
| **Clinical safety** | Red flags override sensors; rules always fire; readings tagged live/simulated; recommendation text only from a clinician-approved library (`05-ML-AND-SAFETY.md`). | Built into the demo backend. Content still marked DRAFT pending clinician sign-off. |

---

## 7. Roadmap

The PRD release plan was not in this repository. The phases below follow the website README (hackathon → pilot → v2 → later) and the open items in `01-ANALYSIS.md` and `06-OPEN-QUESTIONS.md`. **Check them against the PRD before publishing.**

| Phase | Contents |
|---|---|
| **Now · Hackathon demo** | Backend (rules, personal-baseline ML, bilingual recommendations, chat router, mock IVR); patient app, doctor dashboard, website on simulated data; one shoe wired live (Uno + DHT22), rest simulated and labelled |
| **Next · Pilot** | ESP32 BLE insole pair with FSRs and skin-temperature probes, calibrated; clinician sign-off on content; native-speaker Hindi review; ethics approval; 2–3 partner clinics; DPDP consent flow; CDSCO classification confirmed |
| **Then · v2** | Lower-cost printed pressure sheet; footwear-partner bundle; real IVR in Hindi and more languages; ABHA linkage; models retrained and validated on pilot data with outcomes |
| **Later** | Public-programme and insurer deployments with ASHA onboarding; prospective study of ulcer outcomes; other high-risk foot conditions |

## 8. Impact metrics (PROPOSED, PRD pilot metrics not in repo)

| Metric | Proposed target | Why |
|---|---|---|
| Wear-time adherence | ≥ 6 h/day on ≥ 80% of days (6 h matches `config` wear target) | Offloading only works when worn [bus_2013] |
| Alert response | ≥ 90% of review/urgent alerts acknowledged within 24 h | A warning only matters if someone acts |
| Alert burden | False alerts per patient-month tracked and capped | Temperature-only monitoring had 57% false positives [frykberg_2017] |
| Lead time | Days from first alert to any clinically confirmed lesion | Early warning, not diagnosis |
| Ulcer incidence | vs matched usual-care patients (ethics-approved study) | The outcome that matters |
| Reach | Share using Hindi voice / IVR; share without a smartphone | Tests whether we reach people current tools miss |

---

## 9. Dropped or not used (could not verify)

- **"Every 20/30 seconds a limb is lost to diabetes"**: traced to a 2005 *Lancet* press release and later restatements with different numbers. Not used.
- **"Up to 85% of amputations are preventable"**: only older reviews and secondary restatements found. Not used.
- **India amputations of 100,000 or 200,000 a year**: secondary or anecdotal. Only the MoHFW ~45,000 estimate is used, with its caveat.
- **National Indian pooled neuropathy prevalence**: no meta-analysis found. Single-city CURES data are used instead, labelled.
- **Siren's "up to 87.5% reduction"**: company claim; underlying study not shown.
- **NP-NCD screening counts and India RPM market size**: sources inconsistent or not reachable for checking.
- **PRD pilot metrics and release plan**: the PRD file is not in the repo. The roadmap and metrics above are proposals.

## 10. Full references

1. Anjana RM et al. Metabolic non-communicable disease health report of India: ICMR-INDIAB-17. *Lancet Diabetes Endocrinol* 2023;11(7):474–489. https://doi.org/10.1016/S2213-8587(23)00119-5
2. Anjana RM et al. Prevalence of diabetes and prediabetes in 15 states of India (ICMR-INDIAB). *Lancet Diabetes Endocrinol* 2017;5(8):585–596. https://doi.org/10.1016/S2213-8587(17)30174-2
3. International Diabetes Federation. IDF Diabetes Atlas, 11th edition, news release, 7 Apr 2025. https://idf.org/news-and-resources/news/idf-diabetes-atlas-11th-edition/
4. International Diabetes Federation. IDF Diabetes Atlas, India country page. https://diabetesatlas.org/data-by-location/country/india/
5. Armstrong DG, Boulton AJM, Bus SA. Diabetic foot ulcers and their recurrence. *N Engl J Med* 2017;376:2367–2375. https://doi.org/10.1056/NEJMra1615439
6. Armstrong DG, Tan TW, Boulton AJM, Bus SA. Diabetic foot ulcers: a review. *JAMA* 2023;330(1):62–75. https://doi.org/10.1001/jama.2023.10578
7. Armstrong DG et al. Five year mortality and direct costs of care for people with diabetic foot complications are comparable to cancer. *J Foot Ankle Res* 2020;13:16. https://doi.org/10.1186/s13047-020-00383-2
8. Zhang P et al. Global epidemiology of diabetic foot ulceration: a systematic review and meta-analysis. *Ann Med* 2017;49(2):106–116. https://doi.org/10.1080/07853890.2016.1231932
9. Pradeepa R et al. Prevalence and risk factors for diabetic neuropathy in an urban south Indian population (CURES-55). *Diabet Med* 2008;25(4):407–412. https://doi.org/10.1111/j.1464-5491.2008.02397.x
10. Mohan V et al. Sex differences in the incidence of complications… 12 years follow up of CURES (CURES-159). *Indian J Med Res* 2025;162(6):863–872. https://doi.org/10.25259/IJMR_346_2025
11. Ministry of Health & Family Welfare. Standard Treatment Guidelines: The Diabetic Foot, prevention and management in India (draft background document), Jan 2016. https://clinicalestablishments.mohfw.gov.in/sites/default/files/standard-treatment-guidelines/5381.pdf
12. Seshadri H et al. Out-of-pocket expenditure among patients with diabetic foot ulcer in a tertiary care hospital of south India. *Int Wound J* 2024;21(4):e14552. https://doi.org/10.1111/iwj.14552
13. Cavanagh P et al. Cost of treating diabetic foot ulcers in five different countries. *Diabetes Metab Res Rev* 2012;28 Suppl 1:107–111. https://doi.org/10.1002/dmrr.2245
14. Lavery LA et al. Preventing diabetic foot ulcer recurrence in high-risk patients: use of temperature monitoring as a self-assessment tool. *Diabetes Care* 2007;30(1):14–20. https://doi.org/10.2337/dc06-1600
15. Golledge J et al. Efficacy of at home monitoring of foot temperature for risk reduction of diabetes-related foot ulcer: a meta-analysis. *Diabetes Metab Res Rev* 2022;38(6):e3549. https://doi.org/10.1002/dmrr.3549
16. Bus SA et al. Guidelines on the prevention of foot ulcers in persons with diabetes (IWGDF 2023 update). *Diabetes Metab Res Rev* 2024;40(3):e3651. https://doi.org/10.1002/dmrr.3651
17. IWGDF. Practical Guidelines on the prevention and management of diabetes-related foot disease, 2023. https://iwgdfguidelines.org/wp-content/uploads/2023/07/IWGDF-2023-01-Practical-Guidelines.pdf
18. Frykberg RG et al. Feasibility and efficacy of a smart mat technology to predict development of diabetic plantar ulcers. *Diabetes Care* 2017;40(7):973–980. https://doi.org/10.2337/dc16-2294
19. Abbott CA et al. Innovative intelligent insole system reduces diabetic foot ulcer recurrence at plantar sites. *Lancet Digit Health* 2019;1(6):e308–e318. https://doi.org/10.1016/S2589-7500(19)30128-1
20. Bus SA et al. Effect of custom-made footwear on foot ulcer recurrence in diabetes: a multicenter RCT. *Diabetes Care* 2013;36(12):4109–4116. https://doi.org/10.2337/dc13-0996
21. Patel N et al. Economic value of podiatry service in limb salvage alliance. *J Vasc Surg* 2021. https://doi.org/10.1016/j.jvs.2021.07.126
22. US FDA 510(k) K150557, Podimetrics Remote Temperature Monitoring System, 8 Oct 2015. https://fda.innolitics.com/device/K150557
23. Siren Care, patient page. https://siren.care/patient
24. AccessGUDID, Orpyx SI sensory insoles (18557100000045). https://accessgudid.nlm.nih.gov/devices/18557100000045
25. BioSpectrum India. Ayati Devices introduces diabetic neuropathy screener VibraSense, 24 Jun 2022. https://biospectrumindia.com/news/20/21483/ayati-devices-introduces-diabetic-neuropathy-screener-vibrasense.html
26. Assessment of the diagnostic accuracy of Vibrasense compared to a biothesiometer and nerve conduction study, 2023. https://www.ncbi.nlm.nih.gov/pmc/articles/PMC10537102/
27. The Better India. Dr Brinsley diabetic footwear, Chennai. https://www.thebetterindia.com/267222/dr-brinsley-diabetic-fashionable-footwear-chennai-engineer-vidhan-bhaiya-entrepreneur/
28. Verified Market Research. Smart insole market. https://www.verifiedmarketresearch.com/product/smart-insole-market/
29. Fortune Business Insights. Diabetic foot ulcer treatment market. https://www.fortunebusinessinsights.com/press-release/diabetic-foot-ulcer-dfu-treatment-market-9508
30. Deep Market Insights. India diabetic footwear market. https://deepmarketinsights.com/vista/insights/diabetic-footwear-market/india
31. CDSCO. Guidance document on Medical Device Software under MDR 2017 (draft). https://www.cdsco.gov.in/opencms/export/sites/CDSCO_WEB/Pdf-documents/Guidance-document-on-Medical-Device-Software-under-MDR-2017.pdf
32. PIB. Digital Personal Data Protection Rules, 2025 (backgrounder). https://pib.gov.in/PressReleasePage.aspx?PRID=2190655
33. PIB, MoHFW. ABDM progress (ABHA as of 6 Feb 2025). https://pib.gov.in/PressReleasePage.aspx?PRID=2101737
34. PIB, MoHFW. ASHA workforce. https://pib.gov.in/PressReleasePage.aspx?PRID=2096075
35. Rajya Sabha, reply on AB PM-JAY, 4 Feb 2025. https://rsdebate.nic.in/bitstream/123456789/757667/1/PQ_267_04022025_S26_p78_p81.pdf

Peer-reviewed metadata and abstracts were retrieved from PubMed.
