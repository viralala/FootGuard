# Pitch script (5 minutes)

## Slide 1: Introduction (20 s)

Good morning. We are presenting FootGuard 360 AI, a sensor insole with a patient app and a clinician portal. It monitors the feet of people with diabetic neuropathy, to flag ulcer risk early. The aim is to detect risk before skin breakdown occurs.

## Slide 2: Clinical problem (35 s)

India has about 101 million adults with diabetes. A 2026 global meta-analysis found that about 5.5 percent of people with diabetes have an active foot ulcer, and about 7 percent have had one before. 80 percent of related amputations are preceded by one. The cause of delay is neuropathy: with protective sensation lost, injury is painless, so patients present late. Today, screening mostly depends on clinic visits, and changes between visits go unnoticed.

## Slide 3: Solution (35 s)

Our solution is a drop-in insole that replaces the one already in the patient's shoe. A pressure switch activates it only when worn, which conserves battery. When readings cross a threshold, the patient, the caregiver and the clinician are alerted together. No new footwear is needed, which lowers the barrier to daily use. The app also presents results in plain language for the family.

## Slide 4: System design (50 s)

Each insole has six force-sensing resistors for plantar pressure and three temperature sensors. A temperature difference above 2.2 degrees Celsius between matching sites on the two feet is flagged. For neuropathy screening, a vibration motor stimulates the big toe and the patient reports whether it was felt. This tests large-fibre, dorsal column function. An ESP32 sends the readings over Bluetooth Low Energy to the app. Pressure shows where load concentrates, and temperature shows early inflammation. Together they guide offloading. This is a screening aid; any positive finding goes to a clinician.

## Slide 5: Demonstration (60 s)

(Play the video. Do not talk over it.)

## Slide 6: Survey findings (40 s)

We surveyed 14 people: 11 doctors and 3 patients or family members. Eight doctors said patients miss symptoms. Nine said early alerts could allow earlier intervention, and ten said longitudinal records aid follow-up. All three patients and family members wanted family alerts. This is a small sample showing acceptability, not efficacy. Seven of the eleven doctors would use the dashboard, and seven would join a pilot. Their responses shaped our focus on alerts and follow-up.

## Slide 7: Business model (40 s)

Clinics subscribe at 299 rupees per patient per month, and the insole is leased at 149. We estimate a 37 percent contribution margin. Our five-year target is 45,000 patients, about 16 crore rupees in annual recurring revenue. These are projections. The addressable market is about 26 million Indians with diabetes and neuropathy, of whom about 4.5 million are diagnosed and within reach of clinics. Patients we surveyed preferred 2,000 rupees or less per pair, which is why we offer a lease.

## Slide 8: Pilot and validation (15 s)

Next, we need pilot clinics, a manufacturing partner, and validation against standard clinical tools. We will compare vibration screening with biothesiometry, and temperature readings with infrared thermometry, under ethics approval. Our goal is earlier detection and timely offloading.

## Slide 9: Thank you (5 s)

Thank you. The QR codes open our website and code. We welcome your questions.
