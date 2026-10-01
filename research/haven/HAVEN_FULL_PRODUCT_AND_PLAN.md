# HAVEN: The Full Product, Where to Start, How to Get Big, How to Get into YC

**Date:** 1 October 2026 · Companion to `HAVEN_RESEARCH_REPORT.md`
**Labels:** [F] fact with source · [C] company claim · [E] my estimate · [I] my judgement · [V] verify before using

---

## 0. The straight answer first

Your goal is that every building, everywhere, has Haven monitoring everything (water, gas, fire, electricity, temperature), saying "all normal" or "something is wrong", calling the right repair person, logging every repair, and feeding insurance. **That is the right destination.** It is a $1B+ idea *if* you get there. Nobody has built it end to end; the pieces exist separately (section 7).

**What kills companies with this vision is the order they build in, not the vision itself.** Companies that tried to ship "everything, for everyone, with our own hardware" from day one stalled or shrank:
- SmartRent: revenue −13% in 2025 and a pivot away from hardware [F].
- Notion: sold off by Comcast [F].
- LeakBot: only £3.9m revenue after years of selling through insurers [F].

So below is:
1. **The best full product.** It is designed as the final system, with a build order that doesn't kill you.
2. **Where to start.** One updated finding matters a lot: Dubai's **Law No. 3 of 2026** (section 3).
3. **Country-by-country pain, insurer behaviour and competitors.**
4. **How AI is actually used.**
5. **Automatic shutoff, done safely, under your rule that the owner decides and it acts automatically only in severe cases.**
6. **How to raise pre-seed and get into YC.**

---

## 1. The product: Haven, a building's nervous system, mechanic and logbook

### 1.1 One sentence
**Haven watches every critical system in a building, tells you instantly when something is wrong, brings the right certified technician, verifies the fix and keeps a permanent service record that owners and insurers trust.**

### 1.2 The six parts of the product

| # | Part | What it is | Build or buy |
|---|---|---|---|
| 1 | **Haven Hub** | The building's local brain: a gateway with its own rules engine. It keeps working with **no internet** (LTE + Wi-Fi + Ethernet, 24h battery backup). Radios: LoRaWAN for whole buildings, Zigbee/Thread for apartments, Modbus/BACnet for plant rooms | **Haven firmware on an off-the-shelf (ODM) gateway.** Don't design boards in year 1 |
| 2 | **Haven Sense** | Sensor modules: leak, flow, pressure, temperature/humidity, gas (LPG/natural gas), CO, smoke/heat (via certified alarms), electrical (current clamps, power quality, arcing), pump vibration/current, tank level, door/access | **Buy certified sensors, branded and pre-paired as "Haven kits"** |
| 3 | **Haven Guard** | Automatic protection: motorised water valve, gas solenoid valve, smart circuit control | **Certified third-party devices only** (section 5) |
| 4 | **Haven Connect** | Plugs into what buildings already have: BMS (BACnet/Modbus), fire alarm panel outputs (read-only), utility smart meters, FM software (CAFM) | **Build** (this is where the moat starts) |
| 5 | **Haven Fix** | Repair network: the right certified technician, dispatched, tracked and verified | **Build the software; aggregate the technicians** |
| 6 | **Haven Record** | The permanent building service log: every incident, diagnosis, technician, part, cost, photo, certificate and next-due date. Tamper-evident and transferable when the building is sold | **Build** (this is the company's long-term asset) |

Plus four apps on top:
- **Haven Owner/Resident app:** status, alerts, approvals, service log tab.
- **Haven Ops:** dashboard for building managers, owners associations (OAs) and FM firms.
- **Haven Pro:** the technician app (job, history, likely cause, parts, proof of fix).
- **Haven Risk:** insurer portal, consent-based.

### 1.3 What the user sees

**Home screen:** one status per system.

```
┌────────────────────────────────────────────┐
│  MARINA HEIGHTS  ·  Building Health 92/100 │
│                                            │
│  💧 Water        ● Normal                   │
│  🔥 Fire         ● Normal  (panel online)   │
│  ⚡ Electrical   ● Watch   (DB-3 heating up)│
│  🧪 Gas          ● Normal                   │
│  🌡 Temp/Humid   ● Normal                   │
│  ⚙  Pumps        ● Normal                   │
│                                            │
│  Next due: Fire pump service in 12 days    │
│  [ Service Log ]  [ Incidents ]  [ Team ]  │
└────────────────────────────────────────────┘
```

**When something goes wrong (example: leak in Apt 1204):**
1. **Detect:** the leak puck under the sink is wet *and* flow on that apartment's meter is 6 L/min with no taps registered.
2. **Diagnose (AI):** "Likely supply hose failure under the kitchen sink. The same model of hose failed in Apt 0804 and 1504 in the last 10 months."
3. **Severity:** Severe, because water is reaching the floor and the flat below (1104) has wiring in the ceiling void.
4. **Act (per the owner's chosen rule):** "Auto in severe" is on, so the Hub closes the apartment valve **locally** in under 10 seconds.
5. **Alert:** the resident, the building manager and the owner of the flat below.
6. **Fix:** Haven Fix offers 3 certified plumbers with ETA and price. The manager taps one. The plumber gets the history and the likely cause in Haven Pro.
7. **Verify:** the plumber uploads photos and the replaced part. Haven reopens the valve. Flow returns to normal and the leak puck is dry. **The system itself confirms the fix.**
8. **Record:** the Service Log gets incident #0457: who, what, part (brand and serial), cost AED 380, photos, warranty to Oct 2027. Haven also flags the other 40 apartments with the same hose model for preventive replacement.

**That last step is the business.** One incident becomes prevention across the building, and the record is what insurers and buyers will pay for.

### 1.4 The Service Log: the core asset

Each entry is structured, not free text:

| Field | Example |
|---|---|
| Asset | Kitchen supply hose, Apt 1204 (asset ID) |
| Trigger | Sensor + flow anomaly, 02:14 |
| Diagnosis | AI suggestion + technician confirmation |
| Action | Auto valve close 02:14:08; plumber on site 03:05 |
| Technician | Name, company, trade licence no., rating |
| Parts | Braided hose, brand X, serial, warranty |
| Cost | Labour AED 250 + parts AED 130 |
| Evidence | 4 photos, sensor graphs before and after |
| Verification | Flow normal + puck dry for 24h ✔ |
| Next due | Inspect 6 months; replace all hoses of model Y |
| Sign-off | Building manager + owner (digital) |

The record is **tamper-evident**: each entry is hash-chained, so edits are visible. It is **exportable** to a PDF/API for insurers, buyers and regulators, and **transferable** when the unit or building is sold. This matches what new regulation now demands (Dubai Law 3/2026 digital enrolment; UK golden thread; EU digital building logbooks) [F, sections 3–4].

### 1.5 Repair network (Haven Fix)
- **Phase 1:** the building's existing FM technicians or term contractors, plus a curated list of 20–50 certified pros per city. Haven routes and verifies.
- **Phase 2:** an open marketplace with vetted licensed pros (trade licence, insurance, Civil Defence or Gas Safe certification where relevant). SLAs; 10–15% take rate [E].
- **Unique edge:** Haven can *prove* whether a repair worked (sensors back to normal, no recurrence in 90 days). Contractor ratings are therefore **objective, not reviews**. Nobody else has this.

### 1.6 Insurance (Haven Risk)
- **Year 1:** a "Haven-protected building" certificate plus an incident log export to support renewal negotiations. In Dubai, building policies are bought by the **management entity for the whole building** (Law 6/2019) [F], so one policy covers the whole tower. That is a concentrated buyer.
- **Year 2–3:** insurer partnerships with a premium credit or claims-prevention fee per building.
- **Year 4+:** risk scores for underwriting; possibly a Haven MGA for protected buildings.

---

## 2. AI: exactly where it's used, and where it's hype

| AI job | What it does | Real value | When |
|---|---|---|---|
| **1. Learn "normal" per building** | Baseline per sensor and per hour/day (e.g. this tower's 3am water flow, this DB board's temperature curve) | **High.** It cuts false alarms, the #1 killer of these products (Flo users complain about false shutoffs [F]) | V1 |
| **2. Multi-signal confirmation ("two-key")** | Only calls a severe event when two independent signals agree (puck wet + abnormal flow; gas sensor + second gas sensor) | **High.** Makes auto-shutoff safe enough to trust | V1 |
| **3. Diagnosis assistant** | Turns signals + building history + asset data into "likely cause, confidence, what to check" | **High** | V1–V2 |
| **4. Severity triage** | Decides emergency now / today / this week / planned | **High.** Decides auto action and contractor urgency | V1 |
| **5. Technician copilot** | Gives the plumber/electrician the history, previous photos, manuals, likely parts | **High** for first-time fix rate | V2 |
| **6. Document intelligence** | Reads old invoices, AMC contracts, Civil Defence certificates, warranties and manuals; builds the asset register and service log automatically | **Very high.** This is how you onboard a building in days, not months | V1 |
| **7. Building memory / pattern detection** | "Same hose model failed 3 times", "Riser B leaks every summer" | **Very high.** Unique to having the record | V2 |
| **8. Predictive maintenance** | Pump bearing wear from vibration; DB board hotspots; chiller drift | Medium–high (plant rooms) | V2–V3 |
| **9. Repair verification** | Confirms the fix from sensor return-to-normal + photo check | **High.** Powers objective contractor ratings | V2 |
| **10. Contractor matching** | Problem + location + licence + availability + verified quality | Medium | V3 |
| **11. Risk score** | Probability of a claim per building in the next 12 months | High for insurers, but **needs 1–2 years of data** | V4 |
| **12. "Fix it for me" agent** | One tap: it books, chases, verifies and logs | Real once 1–9 work | V3 |
| Hype to avoid | "Digital twin" 3D models, chatbots with no data, "AI predicts fires" claims without evidence | Low | — |

**The strongest AI moat:** #6 + #7 + #9. Turning messy building history into a structured record, learning patterns across buildings, and proving fixes. Sensor anomaly detection alone is copied easily; every sensor vendor has it.

---

## 3. Updated finding: Dubai is now much stronger for the *full* vision

**In my first report I rated Dubai "C: good later, not for launch". New evidence changes that for the whole-building product.**

1. **Law No. 3 of 2026 on the Quality and Safety of Buildings (issued 10 March 2026)** [F]:
   - It applies to **all buildings** in Dubai, including free zones and private development areas [F].
   - Owners must use licensed engineers for **periodic maintenance** and fix defects threatening safety [F].
   - Buildings over 20 years old need a **Quality and Safety Certificate** after inspection, valid 10 years (5 years if 40+ years old) [F].
   - **Dubai Municipality is building a digital management system and a unified building database** [F].
   - Fines run from AED 100 to AED 1m, doubled to AED 2m for repeats; building permits can be suspended [F].
   - It entered force 60 days after publication, with **one year to comply**, so roughly **mid-2027** [F/V on the exact dates].
   - Sources: [Time Out Dubai](https://www.timeoutdubai.com/news/dubai-building-safety-law-2026), [The National](https://www.thenationalnews.com/news/uae/2026/03/10/dubai-issues-law-to-boost-building-safety-with-fines-of-up-to-dh2-million/), [Al Tamimi](https://www.tamimi.com/news/dubai-enacts-comprehensive-new-framework-for-building-quality-and-safety-law-no-3-of-2026-on-the-quality-and-safety-of-buildings-in-the-emirate-of-dubai/), [official text](https://dlp.dubai.gov.ae/Legislation%20Reference/2026/Law%20No.%20(3)%20of%202026%20Concerning%20the%20Quality%20and%20Safety%20of%20Buildings.html).

   **→ Every building owner, OA and FM company in Dubai now needs maintenance evidence and records within about a year.** That is exactly the Haven Record.

2. **Building insurance is mandatory per building and bought centrally.** The management entity must insure the jointly owned property (fire, damage, reconstruction) and third-party liability; the premiums sit inside service charges [F] ([Law 6/2019](https://dlp.dubai.gov.ae/Legislation%20Reference/2019/Law%20No.%20(6)%20of%202019%20Concerning%20Ownership%20of%20Jointly%20Owned%20Real%20Property%20in%20the%20Emirate%20of%20Dubai.html)).

3. **UAE insurers are under pressure on property claims:**
   - Property and liability claims paid grew **52% to AED 11.4bn in 2024**.
   - The market's net profit was only **4% of net written premium** [F] ([Commercial Risk / CBUAE](https://www.commercialriskonline.com/uae-insurance-market-sees-gwp-increase-by-21/)).

   Insurers have a reason to want prevention data.

4. **The fire and safety pain is visible:**
   - Al Ras fire, April 2023: **16 dead**, blamed on non-compliance with safety requirements; witnesses said alarms didn't go off until smoke had spread [F] ([The National](https://www.thenationalnews.com/uae/2023/04/15/dubai-fire-16-dead-and-9-injured-in-deira-blaze/)).
   - Marina Pinnacle fire, June 2025: **3,820 residents evacuated**; many said fire alarms did not alert them [F].

5. **The infrastructure is already digital:**
   - DEWA has **100% smart electricity and water meters** (about 2.2m meters) [F] ([DEWA](https://www.electricnet.com/doc/dewa-installs-over-million-electricity-and-water-smart-meters-0001)). Whether third parties can access the data is [V].
   - **Hassantuk** connects fire alarms to Civil Defence [F].
   - Central LPG systems already need gas detectors with shutoff valves under Civil Defence approval [F/V].
   - **Mollak** runs service-charge budgets [F].

6. **The buyers are concentrated:** master developers (Emaar, Nakheel, Dubai Holding, DAMAC, Sobha [I]), OA management companies, and FM companies (Emrill, Imdaad, Farnek, EFS, Khidmah) [F]. One deal can cover thousands of units.

**What is still bad about Dubai:**
- Home contents insurance is only ~11% [F], so the consumer insurance channel is weak.
- FM contracts run on thin margins, and sales are relationship-driven.
- The VC ecosystem is smaller than the US/UK.
- The details of Law 3/2026's implementing resolutions are still emerging [V].
- Your *story* to YC must be global, not Dubai-only.

**New verdict: Dubai is the best launch market for the whole-building Haven** (common areas + plant rooms + apartments + service log), *if* the founders have access in Dubai. The **UK** remains the best market for the rented-home hazard wedge. The **US** remains the scale market.

---

## 4. Country deep dive: pain, what insurers do now, their problems, competitors, how Haven wins

### 4.1 UAE / Dubai
| | |
|---|---|
| **Core pain** | Fire safety in towers (Al Ras, Marina Pinnacle); AC/FCU and riser water leaks; pump and chiller failures; poor maintenance records; new legal duty to maintain and certify (Law 3/2026) |
| **Real numbers** | Property and liability claims paid AED 11.4bn in 2024 (+52%); market profit 4% of NWP [F]; Hassantuk: AED 237/month for 24 months or AED 5,903 one-off per villa, plus up to AED 2,200 install [F]; fines up to AED 1–2m [F] |
| **What insurers do now** | Annual building policies through the management entity; underwriting on building age, construction, fire certificate and claims history; surveys for large buildings [I] |
| **Insurer problems** | Fast-rising property claims, thin margins, little live data on maintenance quality, weak home-insurance uptake [F/I] |
| **Competitors** | Hassantuk (fire monitoring, government); BMS vendors (Honeywell, Siemens, Johnson Controls); CAFM software (e.g. FM firms' in-house systems); local IoT integrators [I]. **Nobody combines the maintenance record, multi-hazard monitoring and verified repair for OAs** [I] |
| **How Haven wins** | Sell **"Law 3/2026-ready building"**: monitoring of plant and common areas + digital service log + licensed engineer workflow + insurer-ready report. Integrate Hassantuk/fire panels read-only; don't compete |
| **Entry** | 1 master developer or 1 top-5 FM company; 3–5 towers paid pilot |

### 4.2 United Kingdom
| | |
|---|---|
| **Core pain** | Leaks, damp, mould; legal response deadlines (Awaab's Law since Oct 2025; Phase 2 adds fire and electrical from 30 Nov 2026) [F] |
| **Real numbers** | Escape of water £1.04bn in 2023, ~29% of home claims [F]; social landlords spent £10bn on repairs in 2024/25 [F]; >40% of Ombudsman compensation is for leaks/damp/mould [F] |
| **What insurers do now** | Aviva + LeakSafe (automatic shutoff for business and high-value homes) [F]; LeakBot through HomeServe/insurers [F]; escape-of-water guidance for construction sites |
| **Insurer problems** | Escape of water is the largest and fastest-rising claims line; high-value claims up 42% [F/C]; leak source is hard to find, causing long, expensive claims |
| **Competitors** | Aico HomeLINK, Switchee, LeakBot, LeakSafe, Plentific, Fixflo |
| **How Haven wins** | Hazard case + service record for landlords; integrate existing sensors |
| **Entry** | Housing associations of 3k–30k homes |

### 4.3 United States
| | |
|---|---|
| **Core pain** | Water and freezing claims (1 in 67 homes a year, $15,400 average) [F]; electrical fires (31,650/yr, $1.6bn) [F]; multifamily insurance premium increases |
| **What insurers do now** | **The most active market:** State Farm gives free Ting electrical sensors (offered to 2m+ homes) [F]; Chubb discounts and subsidies for Phyn/Flo shutoff valves [V]; LeakBot with 7 US insurers including Liberty Mutual [F]; HSB (Munich Re) with Flume [F] |
| **Insurer problems** | Big loss ratios from water and weather; device programmes struggle with uptake and engagement |
| **Competitors** | Moen Flo, Phyn, Ting, LeakBot, Kairos (multifamily), SmartRent, WINT (commercial), SPAN smart panels (Eaton invested $75m at ~$1.07bn valuation, Jan 2026) [F], ABB-Lumin [F]; maintenance software (Lula, Latchel, Vendoroo); YC AI property managers (Brickwise, CentralComs) |
| **How Haven wins** | Not on devices (crowded). Win on the **building record + verified repair + multifamily ops**, using the Dubai/UK proof |
| **Entry** | Year 2–3: multifamily operators with 2k–20k units in high-water-loss states |

### 4.4 Germany
| | |
|---|---|
| **Core pain** | Pipe-water damage: **€4.9bn in 2024, 1.1m claims, nearly half of building-insurance claims spend** [F]; ageing pipes in older buildings |
| **What insurers do now** | Premium discounts for leak-protection devices (e.g. **R+V: 10% off the pipe-water premium** if a Leckageschutz device is installed) [F/V]; **DEVK launched a water-sensor service via the Onpier platform in June 2026, claiming up to 70% less damage** [F/C]; Onpier serves 8+ major carriers (HUK-COBURG, LVM, Debeka, ERGO) [F] |
| **Insurer problems** | Pipe-water costs doubled in 10 years; premiums rising sharply; customers angry |
| **Regulation to use** | Heat meters and allocators must be **remote-readable by 31 Dec 2026** [F], so ista, Techem and Brunata radios are going into almost every rental building |
| **Competitors** | ista, Techem, Brunata (latent), Grohe Sense, Judo/Syr leak-protection valves, Onpier (distribution) |
| **How Haven wins** | Later: partner with Onpier for insurer distribution, or with metering firms for data. Don't fight them |
| **Entry** | Year 3+ |

### 4.5 France
| | |
|---|---|
| **Core pain** | Dégâts des eaux: **34% of home claims (≈1.39m) and 24% of cost (≈€1.87bn)** in 2023 [F/E] |
| **What insurers do now** | Most building water claims under €5,000 go through the **IRSI convention**: one insurer manages the whole claim, in two bands (≤€1,600 and €1,600–5,000) [F]. Finding the leak source ("recherche de fuite") is a known pain and cost [F] |
| **Insurer problems** | A huge volume of small claims; slow leak-source finding; disputes between co-owners, the syndic and insurers |
| **Competitors** | Leak-detection services, syndic software, insurer assistance networks |
| **How Haven wins** | Fast leak-source diagnosis + a record for the syndic. **Insurers' claims cost per small claim is the target.** Year 3+ via an insurer partnership |

### 4.6 Spain
| | |
|---|---|
| **Core pain** | **3.4m home water claims, €1.497bn (2024)**; communities of owners 1.5m incidents, 2/3 water-related, €682m [F] |
| **What insurers do now** | Home insurance in >80% of homes; large assistance networks of plumbers [F] |
| **Insurer problems** | Very high claim *frequency* with low average cost, so handling cost dominates [E: €1,497m / 3.4m ≈ €440 per claim] |
| **How Haven wins** | Insurer channel (reduce repeat claims and handling cost), administradores de fincas. Year 3+ |

### 4.7 Switzerland
| | |
|---|---|
| **Core pain** | High-value buildings; good maintenance culture; water damage common but no solid national figure found [V] |
| **Insurer structure** | Cantonal building insurers cover natural hazards and fire in most cantons; pipe water damage needs separate cover [F] |
| **How Haven wins** | Premium / high-value niche only; small market. Skip early |

### 4.8 Others worth watching
- **Saudi Arabia:** giga-projects and new stock; long procurement. Expansion from the UAE in year 3+.
- **Netherlands:** social housing corporations similar to the UK. Second EU market.
- **Canada:** water is now the #1 home claim [F/V]. Bundle with the US.
- **Singapore:** a government-led single buyer (HDB). Skip.

### 4.9 Scorecard for the full-building product (1 = worst, 5 = best) [I]

| Country | Forcing function (law) | Insurance pull | Buyer concentration | Ease of selling | Market size | VC access | **Total** |
|---|---|---|---|---|---|---|---|
| **UAE/Dubai** | **5** (Law 3/2026, Law 6/2019, Hassantuk) | 3 (building policies; claims +52%) | **5** | 3 | 3 | 3 | **22** |
| **UK** | **5** (Awaab, golden thread) | 3 | 4 | 3 | 3 | 4 | **22** |
| **US** | 2 | **5** | 3 | 3 | **5** | **5** | **23** (but most crowded) |
| Germany | 3 (meter mandate) | 4 | 2 | 2 | 4 | 4 | 19 |
| France | 2 | 3 | 2 | 2 | 4 | 4 | 17 |
| Spain | 2 | 3 | 3 | 3 | 3 | 3 | 17 |
| Switzerland | 2 | 3 | 2 | 3 | 2 | 3 | 15 |

**How to read it:** the US scores highest on paper but is where competitors are thickest. **Dubai and the UK both have laws forcing action right now.** Dubai fits the *whole-building* vision best (towers, plant rooms, OAs, FM). The UK fits the *apartment hazard* wedge best.

---

## 5. Automatic shutoff: your rule, made safe

**Your rule:** the owner decides; it acts automatically only in severe cases. Good. Here is how to make that legally and technically real.

### 5.1 Three protection modes (the owner picks per system)
1. **Monitor:** alert only.
2. **Ask me:** Haven asks for approval to shut off. If there is no answer within X minutes and severity is high, it escalates to the next contact.
3. **Auto in severe:** the Hub acts locally *only* when severity = Severe **and** two independent signals agree.

### 5.2 Per-system rules

| System | Automatic in severe? | How | Hard limits |
|---|---|---|---|
| **Water** | **Yes** | Certified motorised valve; Hub decides locally; works offline; manual override on the valve | Never cut water feeding fire sprinklers or hose reels; notify within seconds; auto-reopen only after a human confirms |
| **Gas** | **Yes, but done by the certified gas detector + solenoid valve locally**, not by Haven's cloud | Detector trips the valve at the alarm threshold; Haven records, alerts and dispatches the gas technician | Installed only by licensed gas contractors (Civil Defence approval in Dubai; Gas Safe in the UK); Haven never reopens gas remotely |
| **Electrical** | **Only non-critical circuits, only through certified smart panels/relays** (e.g. SPAN, ABB-Lumin, Schneider [F/V]) | Owner pre-selects which circuits may be cut (e.g. water heater, AC unit with hotspot) | **Never** cut fire pumps, lifts, emergency lighting, life-support or medical, or the main supply. Normal breakers/RCDs remain the primary protection |
| **HVAC** | Yes, for leaks (AC drain-pan overflow → stop that FCU) | Via BMS or a smart relay | Never disable heating or cooling for vulnerable occupants without a human check |
| **Fire** | **No control. Ever.** | Read-only from the fire panel / Hassantuk; Haven alerts, shows location, logs | Fire systems are certified life-safety systems (Civil Defence, BS 5839, NFPA 72). Haven must not silence, reset or delay them |

### 5.3 Safety architecture
- **Local first:** the Hub and certified devices act without the internet. The cloud only reports.
- **Power loss:** the Hub runs 24h on battery. Valves stay in their last position, or fail closed if the owner chooses.
- **Two-key rule:** two independent signals before any automatic action. This is AI job #2.
- **Full audit log:** every action, with who set the rule and when. This is your legal protection.
- **Liability:** written owner consent for each rule; installer certification; product liability insurance; contracts that say Haven provides "monitoring and owner-configured control", not guaranteed prevention [I, needs a lawyer in each country].

---

## 6. Hardware: what it costs (estimates, verify with suppliers)

### 6.1 Apartment kit (≈80–150 m²) [E]
| Item | Qty | Unit cost to Haven | Total |
|---|---|---|---|
| Hub (ODM gateway, LTE + Wi-Fi + Thread/Zigbee, battery) | 1 | $40–70 | $40–70 |
| Leak sensors (kitchen, bathrooms, AC drain pans) | 4 | $6–10 | $24–40 |
| Temp/humidity | 2 | $5–8 | $10–16 |
| CO alarm (certified) | 1 | $15–25 | $15–25 |
| Gas detector with relay (if gas) | 1 | $25–40 | $25–40 |
| Electrical monitor (current clamps on the DB board) | 1 | $30–60 | $30–60 |
| **Subtotal (monitoring)** | | | **$145–250** |
| Motorised water valve (optional Guard) | 1 | $80–200 | $80–200 |
| Installation (technician, 1.5–3h) | | | $60–150 |
| **Total with valve, installed** | | | **≈$285–600** |

### 6.2 Building plant/common-area kit (≈30-floor tower) [E]
| Item | Cost |
|---|---|
| LoRaWAN gateways (2–3) | $1,000–2,000 |
| Riser leak cable/sensors (per riser ~$200–400) | $2,000–6,000 |
| Pump monitors (vibration + current), tanks, pressure | $2,000–5,000 |
| Electrical room / DB thermal + current monitoring | $2,000–5,000 |
| BMS and fire panel integration (labour) | $3,000–10,000 |
| **Total** | **≈$10,000–28,000 per tower** |

### 6.3 Pricing (to test) [E]
- **Building plan (Dubai):** AED 3,000–8,000 per month per tower (monitoring + service log + Law 3/2026 compliance pack + Haven Fix).
- **Apartment plan:** AED 15–30 per unit per month (opt-in, or included by the developer).
- **Hardware:** sold at cost + 20%, or **leased inside a 36-month subscription** (hardware-as-a-service), which removes the upfront barrier.
- **Haven Fix take rate:** 10–15% of the repair value [E].

### 6.4 Unit economics for one 300-unit tower [E]
| Line | Annual |
|---|---|
| Building plan AED 5,000 × 12 | AED 60,000 |
| 30% of units opt in at AED 20 × 12 | AED 21,600 |
| Haven Fix: ~150 jobs × AED 600 × 12% | AED 10,800 |
| **Revenue per tower** | **≈AED 92k ≈ $25k** |
| Hardware ($20k plant kit + 90 units × $250), amortised over 3 years | ≈$14k/yr |
| Cloud, AI, connectivity, support | ≈$3–4k/yr |
| **Gross margin (year 1–3, with hardware amortised)** | **≈30–40%** |
| **Gross margin (after hardware is paid off, year 4+)** | **≈80%+** |

**What this means:** hardware is the drag. Once the hardware is paid off, software margins are excellent. **Push customers to pay for hardware upfront (developers and OAs can capitalise it), and keep Haven's own hardware spend near zero.** That one decision changes how much money you need to raise.

**Scale check:** 100 towers ≈ $2.5m ARR. 1,000 towers ≈ $25m ARR. $100m ARR needs about 4,000 towers equivalent, or a mix with US multifamily units. The number of jointly owned buildings in Dubai is [V]; get it from DLD/Mollak.

---

## 7. Competitors: who is closest to the full Haven vision

| Company | Water | Gas | Fire | Elec | Temp | Auto-shutoff | Repair network | Service log | Insurance | Where |
|---|---|---|---|---|---|---|---|---|---|---|
| **Haven (target)** | ✓ | ✓ | read-only | ✓ | ✓ | ✓ (owner rules) | ✓ | **✓✓** | ✓ | Dubai → UK → US |
| Ting (Whisker Labs) | ✗ | ✗ | ~ | ✓✓ | ✗ | ✗ | ✓ ($1,000 credit) | ✗ | ✓✓ | US |
| LeakBot (Ondo) | ✓✓ | ✗ | ✗ | ✗ | ✗ | ✗ | ✓ (plumbers) | ~ | ✓✓ | UK/US |
| Moen Flo / Phyn | ✓✓ | ✗ | ✗ | ✗ | ✗ | ✓ | ✗ | ✗ | discounts | US |
| SPAN / Lumin smart panels | ✗ | ✗ | ✗ | ✓✓ | ✗ | ✓ (circuits) | ✗ | ✗ | ✗ | US |
| Aico HomeLINK | ~ | CO | ✓ | ✗ | ✓ | ✗ | ✗ | ~ | ✗ | UK |
| Switchee | ✗ | ✗ | ✗ | ✗ | ✓ | heating | ✗ | ~ | ✗ | UK |
| WINT | ✓✓ | ✗ | ✗ | ✗ | ✗ | ✓ | ✗ | ~ | ✓ (HSB) | Global commercial |
| Kairos | ✓ | ✗ | ✗ | ✗ | ✗ | ✓ | ✗ | ✗ | certificates | US multifamily |
| SmartRent | ✓ | ✗ | ✗ | ✗ | ✓ | ~ | ✗ | ~ | ✗ | US multifamily |
| Hassantuk | ✗ | ~ | ✓✓ | ✗ | ✗ | dispatch | Civil Defence | ✗ | ✗ | UAE |
| Honeywell / Siemens / JCI BMS | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ (own service) | ~ | ✗ | Large commercial |
| Plentific / Lula / Latchel | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✓✓ | ✓ | ✗ | UK/US |
| Onpier | via partners | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✓✓ (distribution) | DE |

**Read this carefully:**
- **BMS giants** (Honeywell, Siemens, JCI) already monitor everything in *large commercial* buildings. They are expensive, need integrators, and don't run a repair marketplace or an owner-facing service log. **Avoid big commercial towers with full BMS as your first target. Go for residential towers and communities, where BMS is partial and the OA/FM owns the problem.**
- **No one has the full loop of all hazards, verified repair and a service log for residential buildings.** That loop is the gap. Each competitor is strong in one cell; Haven wins only if the *loop* is better than the sum of the parts.

---

## 8. Why nobody has done this, and why you can now

| Why it failed before | Evidence | What changed now |
|---|---|---|
| Nobody was forced to buy | Prevention is a "vitamin" | **Laws now force records and maintenance:** Dubai Law 3/2026, UK Awaab's Law and golden thread, EU building logbooks [F] |
| Hardware for every hazard is too expensive to build | SmartRent's pivot [F] | Certified sensors are cheap commodities; **you integrate, not invent** |
| False alarms killed trust | Flo reviews [F] | AI baselines + two-key confirmation |
| Repair records were messy paper and PDFs | — | LLMs read invoices, certificates and photos into structured logs cheaply |
| Insurers had no data, and partners didn't scale | LeakBot's slow growth [F] | Insurers now fund devices at scale (State Farm/Ting 2m+) [F]; UAE property claims +52% [F] |
| Buildings had no connectivity | — | DEWA 100% smart meters; LoRaWAN; LTE-M; Hassantuk shows connected safety works [F] |

---

## 9. How Haven becomes big (the mechanism, not vibes)

1. **Win Dubai towers** through Law 3/2026 compliance + monitoring + service log: 100 → 1,000 towers.
2. **Every incident creates prevention elsewhere** ("replace all 40 hoses of model Y"). Owners see fewer incidents, which drives renewals and referrals.
3. **The Service Log becomes the building's official history.** Buyers, banks and insurers ask for it. Switching away means losing the history, so lock-in is strong.
4. **Insurers price on it.** Haven-protected buildings get better terms; Haven earns a prevention fee per policy. Revenue line #2.
5. **Haven Fix turns verified repairs into a trusted contractor network.** A take rate on every repair gives revenue line #3. Objective ratings beat Google reviews.
6. **Export the playbook:**
   - GCC (Saudi Arabia, Qatar).
   - UK (Awaab's Law landlords).
   - US multifamily (21m units, the biggest water-loss market).
   - EU via insurer platforms (Onpier) and metering partners.
7. **Long-term:** a Haven MGA for protected buildings; maintenance financing; equipment warranties based on real failure data.

**$1B math [E]:** $100m ARR × 10× = $1B. For example: 3,000 Dubai/GCC towers at $25k = $75m, plus 500k US units at $5/month = $30m, plus insurer fees. This is hard but mechanically possible. Probability is low (≈5–10%); that is normal for venture outcomes.

---

## 10. Where to start: the decision

**Default recommendation (assuming at least one founder can be on the ground in Dubai):**

| Decision | Answer |
|---|---|
| **First market** | **Dubai**: residential towers and communities managed by OA management companies and FM firms, sold as "Law 3/2026-ready" |
| **First buyer** | Head of FM / Operations at a master developer's community management arm, or the owner of a top-tier OA management company |
| **First product** | Building plan (plant rooms, risers, pumps, electrical rooms, fire panel read-only) + Service Log + Haven Fix with the FM's own technicians. Apartment kits as an optional add-on |
| **Second market** | UK (Awaab's Law landlords) or Saudi Arabia, depending on traction |
| **Scale market** | US multifamily (year 2–3) |
| **If no founder can be in Dubai** | Start in the UK with the rented-home hazard wedge from the first report |

**What you must NOT do at the start:**
- Design your own circuit boards.
- Build a consumer app for villas first.
- Sign with insurers before you have data.
- Go to 3 countries at once.
- Control fire systems.
- Remotely reopen gas.

---

## 11. Pre-seed: where and how

### 11.1 Structure
- **Parent:** Delaware C-corp (YC standard).
- **UAE operating company:** a free-zone entity, e.g. DMCC, in5, Dubai Silicon Oasis or DIFC Innovation Hub [V]. Check whether you need a mainland permit or partner to install in mainland buildings; Dubai has recently allowed free-zone firms to operate onshore with permits [V, ask a corporate services firm].
- **Hardware imports:** TDRA type approval for radios [V]; Civil Defence approval for anything fire- or gas-related (your *partners'* devices should already be approved).

### 11.2 Who to raise from (verify current details before outreach)
| Region | Names | Why |
|---|---|---|
| **YC** | $500k standard deal [F] | Brand + US investor access |
| **UAE / MENA** | BECO Capital, Shorooq, Global Ventures, COTU Ventures, Nuwa Capital, **Dubai Future District Fund** (backed MetaProp [F]), **Hub71** (AED 250k SAFE + AED 250k in-kind, requires Abu Dhabi presence [F]), **DFF/DLD PropTech Sandbox** (regulator data access [F]) | Local customers and regulators |
| **PropTech specialists** | MetaProp (NY, with Dubai links), Fifth Wall, Pi Labs (£200k–£2m [F]), Concrete VC (€100k–€3m [F]), Foundamental (Berlin) | Sector knowledge, landlord networks |
| **InsurTech / strategic** | Munich Re Ventures (HSB is already in water prevention), Anthemis; later State Farm Ventures and UAE insurers' innovation arms | Insurance path |
| **Hardware-friendly** | Root Ventures, Bolt-style hardware seed funds [V] | Hardware comfort |

### 11.3 How much
- **Before YC:** $0–150k from angels/grants to build the pilot. Ideally the pilot customer pays for hardware.
- **YC + pre-seed:** **$1–1.5m total**. That buys 18 months, 4–5 people and 20–40 paid towers. **Proof point for seed:** ≥$500k ARR, ≥30 towers, ≥X incidents caught with verified savings, 1 insurer pilot.

---

## 12. YC: how to actually get in

### 12.1 What YC needs to see (for this company) [I]
1. **It works in real buildings:** a live demo from a real tower, not a simulation.
2. **Someone pays:** at least 1 paid pilot, ideally 2–3 buildings or customers.
3. **Proof it matters:** "We caught 14 incidents in 60 days, including 2 leaks stopped automatically that would have cost ~AED X."
4. **A huge market story:** Dubai is the beachhead; the record is global.
5. **Founders who ship fast and can sell to FM and developer bosses.**

### 12.2 Timeline (working backwards; check [ycombinator.com/apply](https://www.ycombinator.com/apply) for the exact next deadline)

| When | Goal |
|---|---|
| **Weeks 1–2 (Oct 2026)** | 25 interviews: 10 FM heads, 8 OA managers, 4 developers' community teams, 3 insurers. Use the questions in report section 40. Find **1 champion** |
| **Weeks 3–4** | Buy off-the-shelf sensors + gateway; build the Hub rules engine, dashboard, Service Log and AI document import. Sign **1 paid pilot**: 1–3 towers, AED 10–30k, customer pays hardware |
| **Month 2 (Nov)** | Install in tower #1 (plant rooms + risers + 20 apartments). Import 3 years of old maintenance records with AI. Live alerts |
| **Month 3 (Dec)** | Towers #2–3. First automatic water shutoff in a real event (or a controlled test). Haven Fix with the FM's technicians. **Submit the YC application** (Winter/Spring 2027 cycle [V]) |
| **Month 4 (Jan 2027)** | Second customer. First insurer conversation using real incident data. Record a 1-minute demo video |
| **Month 5 (Feb)** | YC interview prep (30 hard questions in report section 41). Metrics dashboard |
| **Month 6 (Mar)** | YC interview / pre-seed close |

**Evidence by application time:** ≥3 towers live, ≥1 paying customer, ≥10 real incidents logged, ≥1 automatic shutoff that worked, before/after maintenance-record completeness, and a customer quote.

### 12.3 Application answers (fill in the truth)
- **What do you make?** *Haven monitors every critical system in a building (water, gas, electrical, fire, plant), catches problems early, brings a certified technician, verifies the fix and keeps a permanent service record.*
- **Why now?** *Dubai's Law No. 3 of 2026 requires every building to be maintained, inspected and enrolled in a digital system by about 2027. UAE property claims paid rose 52% in 2024. Sensors are cheap, and AI can read years of messy maintenance records in minutes.*
- **Insight:** *The valuable thing isn't the sensor; it's the verified service history. When the system can prove a repair worked, the record becomes something owners, buyers and insurers trust.*
- **Traction:** *[X towers, Y units, Z incidents, AED revenue].*
- **Competition:** *Single-hazard devices (Ting, LeakBot, Flo), BMS giants for big commercial, maintenance software. Nobody closes the loop for residential buildings.*
- **Business model:** *Per-tower subscription + per-unit add-on + 10–15% on repairs + insurer prevention fees later.*

### 12.4 The 1-minute demo
1. Building dashboard: all green.
2. Pour water near a leak sensor in the riser (real).
3. Hub confirms with the flow signal → **Severe** → valve closes locally (real).
4. Alert on the phone, with the AI explaining the likely cause and history (real).
5. Haven Fix assigns a technician (real FM tech).
6. The tech uploads a photo and part → sensors back to normal → **verified** (real).
7. The Service Log entry appears → export the "Law 3/2026 maintenance pack" PDF (real).

### 12.5 What gets you rejected
- "Building OS for everything" with no live building.
- Custom hardware with no customers.
- Dubai-only story with no global path.
- Insurance claims you can't back with data.
- Unclear who pays.

---

## 13. Metrics from day one
1. Towers / units live.
2. Systems monitored per building.
3. Incidents detected (by type).
4. **True-positive rate** (target >90% for severe alerts).
5. Automatic shutoffs (and the false-shutoff rate, target ≈0).
6. Time from detection to technician on site.
7. **Verified fix rate** (fixed and no recurrence in 90 days).
8. Estimated loss avoided (conservative, method shown).
9. Maintenance-record completeness (% of assets with a full history).
10. ARR, gross margin, hardware payback.
11. Customer renewals and expansions (more towers per customer).

---

## 14. Kill criteria (be honest with yourselves)
- After 25 interviews, fewer than 5 Dubai FM/OA leaders say Law 3/2026 compliance or maintenance records are a top-3 headache → reconsider Dubai.
- No paid pilot by the end of month 2 → change the buyer (developer vs FM vs OA).
- False shutoff rate above 1 per 50 buildings per month → stop auto mode until fixed.
- Customers won't pay for hardware → switch to leasing, or reduce the kit to plant rooms only.
- By month 9, fewer than 15 paid towers → re-evaluate market or product.

---

## 15. Summary

| Question | Answer |
|---|---|
| **Final product** | Haven Hub (local brain) + certified sensor kits + owner-controlled auto-shutoff (water and gas local, electrical non-critical only, fire read-only) + Haven Fix (verified repair network) + **Haven Record (permanent service log)** + Haven Risk (insurers) |
| **Strongest AI** | Reading old records into a structured log; learning each building's "normal"; two-key severe detection; verifying repairs; pattern detection across buildings |
| **First market** | Dubai residential towers via FM/OA/developer, riding Law 3/2026 (if you have a founder there); otherwise UK landlords |
| **Scale market** | US multifamily; GCC; EU through insurer platforms |
| **Raise** | YC + UAE funds (BECO, Shorooq, Global Ventures, Dubai Future District Fund) + PropTech funds (MetaProp, Pi Labs, Concrete); $1–1.5m |
| **Structure** | Delaware parent + UAE free-zone operating company |
| **Biggest risks** | Hardware cost and installation, false alarms, long FM sales cycles, BMS incumbents in big commercial buildings |
| **What makes it huge** | The verified service record becomes the building's official history, which insurers price on and contractors compete through. Every new building makes the network smarter and harder to leave |

---

### Sources added in this document
- Dubai Law No. 3 of 2026: [official text](https://dlp.dubai.gov.ae/Legislation%20Reference/2026/Law%20No.%20(3)%20of%202026%20Concerning%20the%20Quality%20and%20Safety%20of%20Buildings.html), [Al Tamimi](https://www.tamimi.com/news/dubai-enacts-comprehensive-new-framework-for-building-quality-and-safety-law-no-3-of-2026-on-the-quality-and-safety-of-buildings-in-the-emirate-of-dubai/), [The National](https://www.thenationalnews.com/news/uae/2026/03/10/dubai-issues-law-to-boost-building-safety-with-fines-of-up-to-dh2-million/), [Time Out Dubai](https://www.timeoutdubai.com/news/dubai-building-safety-law-2026)
- Dubai Law No. 6 of 2019 (jointly owned property, insurance duty): [official text](https://dlp.dubai.gov.ae/Legislation%20Reference/2019/Law%20No.%20(6)%20of%202019%20Concerning%20Ownership%20of%20Jointly%20Owned%20Real%20Property%20in%20the%20Emirate%20of%20Dubai.html)
- UAE insurance 2024 (CBUAE data): [Commercial Risk](https://www.commercialriskonline.com/uae-insurance-market-sees-gwp-increase-by-21/), [ME Insurance Review](https://www.meinsurancereview.com/News/View-NewsLetter-Article?id=91107&Type=MiddleEast)
- Al Ras fire 2023: [The National](https://www.thenationalnews.com/uae/2023/04/15/dubai-fire-16-dead-and-9-injured-in-deira-blaze/), [Gulf Today](https://www.gulftoday.ae/News/2023/04/15/16-dead-9-injured-in-Dubai-Al-Ras-building-fire-due-to-violating-safety-rules)
- DEWA smart meters: [ElectricNet](https://www.electricnet.com/doc/dewa-installs-over-million-electricity-and-water-smart-meters-0001)
- Dubai LPG detection/shutoff: [Abdullah Gas Tech](https://abdullahgastech.com/our-services/central-gas-system-in-dubai-uae/), [Dar Al Naseeb DCD guide](https://daralnaseeb.com/blog/civil-defense-approval-dubai-complete-guide-2026)
- Germany insurer prevention: [cash-online DEVK/Onpier](https://www.cash-online.de/a/devk-und-onpier-smarter-wassersensor-soll-schaeden-um-bis-zu-70-prozent-reduzieren-724600/), [Onpier press](https://www.mynewsdesk.com/de/onpier/pressreleases/devk-versicherung-startet-auf-der-onpier-plattform-den-service-wassersensor-3458087), [hausbautipps24 R+V](https://www.hausbautipps24.de/finanzen/versicherungen/beitragsvorteil-in-der-wohngebaeudeversicherung-durch-leckageschutzgeraet.html)
- France IRSI convention: [Allianz France](https://www.allianz.fr/assurance-particulier/habitation-biens/assurance-habitation/conseils-pratiques/convention-irsi-recherche-fuite.html), [Index Habitation](https://www.index-habitation.fr/multirisque/sinistres/convention-irsi)
- Smart panels: [Sacra on SPAN](https://sacra.com/c/span-io/), [Canary Media](https://www.canarymedia.com/articles/electrification/span-edge-smart-panel-utility-meter)
- HSB + Flume: [Munich Re HSB](https://www.munichre.com/hsb/en/press-and-publications/press-releases/2025/2025-03-06-flow-based-water-leak-homeowners-protection.html)
- All other sources: see `HAVEN_RESEARCH_REPORT.md`.
