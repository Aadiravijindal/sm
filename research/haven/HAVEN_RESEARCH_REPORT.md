# HAVEN: Skeptical Venture Diligence Report

**Date:** 1 October 2026
**Scope:** Is there a venture-scale company inside the Haven "building operating system" vision? If so, where does it start, who pays, and how does it get to $1B+?

**Evidence labels used throughout**
- **[F] Fact**: from a primary or reputable source (linked).
- **[C] Company claim**: a vendor's own marketing or press release. Not independent evidence.
- **[E] Estimate**: my calculation from stated inputs. You can check the arithmetic.
- **[I] Inference**: my analytical judgement.
- **[V] Verify**: plausible but not independently confirmed in this research pass. Check before relying on it.

> **Method caveat.** This was produced in one research session using web search, with roughly 50 targeted queries across insurers, regulators, statistics agencies, company filings and trade press. It is broad but not exhaustive. Numbers marked [V] need a primary-source check before they go in a deck. I have **not** spoken to customers. Section 40's interview programme is how you get evidence that no desk research can provide.

> **UPDATE (same day): Dubai verdict revised.** Further research found **Dubai Law No. 3 of 2026** (building quality and safety). It requires periodic maintenance by licensed engineers, safety certificates, digital building-system enrolment and fines up to AED 1–2m, with about one year to comply. Combined with Law 6/2019 (owners associations must insure whole buildings) and UAE property claims paid rising 52% in 2024, **Dubai becomes the best launch market for the whole-building version of Haven**, provided a founder can be on the ground there. See `HAVEN_FULL_PRODUCT_AND_PLAN.md`, section 3.

---

## 1. Executive conclusion

**The verdict, in one paragraph.** The *full* Haven vision is not fundable as a starting point. That vision is a multi-hazard sensing, multi-utility auto-shutoff, service-marketplace, insurance-data "building OS". The graveyard is long and well documented: SmartRent's hardware-led revenue fell 13% in 2025 and the company pivoted to SaaS; Comcast offloaded Notion because "insurance wasn't core"; LeakBot has had about a decade of insurer distribution and still had only £3.9m of group revenue; Hippo's free sensor kits did not save its loss ratio. **But the underlying pain is real, large and measurable.** The best version of the company hiding inside the idea is **not** a hardware company and **not**, at first, an insurance company. It is:

> **The system of record and response for building hazards.** It turns any signal (a sensor, a tenant report or an inspection) into a tracked case with a legal clock, sends the right contractor, verifies the fix and keeps evidence that will stand up with a regulator, ombudsman, court or insurer.

The **Building Health Record** you want is the *by-product* of running that workflow. It is not a product you can sell on day one.

**Recommended start:** **English social housing (housing associations and councils), sold as an "Awaab's Law hazard compliance engine"**, hardware-agnostic. It ingests existing sensors (Aico/HomeLINK, Switchee and others), tenant reports and repair-system data. Then expand to **US multifamily**, where water-loss insurance pressure and the size of the market create the $1B path.

**Why this wedge:**
1. **A legal forcing function with a clock.** Since 27 Oct 2025, social landlords must investigate significant damp and mould within 10 working days and make emergency hazards safe within 24 hours. Phase 2 (30 Nov 2026) extends this to more HHSRS hazards, including **fire and electrical** [F]. ([Shelter](https://england.shelter.org.uk/professional_resources/news_and_updates/how_awaabs_law_changes_the_rules_on_hazards_in_social_housing), [Federation of Damp](https://federationofdamp.co.uk/awaabs-law-phase-2/))
2. **Money is already moving.** Social landlords spent a record **£10bn** on repairs and maintenance in 2024/25, up 13% [F] ([RSH Global Accounts](https://www.gov.uk/government/news/regulator-of-social-housing-2025-global-accounts-published)). The sector has **4.5m homes and 1,581 registered providers** [F] ([RSH](https://www.gov.uk/government/news/rsh-publishes-annual-statistics-on-stocks-and-rents-in-the-social-housing-sector)).
3. **Measurable cost of failure.** **Over 40% of all Housing Ombudsman compensation in 2024/25 was for leaks, damp and mould**, and repairs complaints were upheld 73% of the time [F] ([Housing Ombudsman](https://www.housing-ombudsman.org.uk/annual-complaint-review-reports/annual-complaints-review-2024-25/)).
4. **Buyers already buy the category.** Switchee sells to 130+ providers [C] and Aico HomeLINK runs whole-stock deployments [C]. So the risk is *differentiation*, not whether anyone buys.

**The honest catch.** UK social housing alone is **not** a $1B market (≈£50–90m/yr serviceable, section 23). It is a **proving ground** with the strongest forcing function. The $1B case depends on porting the workflow and data model to **US multifamily** (~21m units in buildings with 5+ units [F]) and to **insurers** once you hold longitudinal hazard-to-repair data. If you cannot win 3 UK paying customers inside about 9 months, the wedge is wrong (see the kill criteria in section 34).

**Dubai/UAE:** Answer **C, with some B.** It is a good enterprise market *after* proof elsewhere, and an acceptable paid pilot market through a master developer or FM firm. It is a bad launch market and a bad HQ for this company. The state has already nationalised connected fire monitoring (Hassantuk). Home insurance penetration is ≈11% [F], so the insurer channel barely exists. Enterprise decisions are concentrated in a few developers and FM firms whose cycles are long and relationship-driven.

**Hardware:** Do **not** manufacture hardware in V1. Integrate certified third-party sensors and valves. The one exception, later, is a thin gateway or "Haven-certified kit" bundle once volumes justify it.

**Automatic intervention:** Water shutoff is acceptable through certified valves with user-set policies. Gas shutoff only through certified interlocks installed by registered engineers, in plant rooms and commercial kitchens. **Never** let your software actuate electrical isolation or anything inside a life-safety fire system.

**$1B+?** Plausible but **not probable**. I put it at roughly 5–10% *conditional on* winning the UK wedge [I]. The mechanism is in section 35. Most likely outcomes are failure (≈55–65%) or a good $50–200m company (≈25–35%) [I].

---

## 2. What Haven actually is (restated without the marketing)

Haven currently describes **four companies at once**:

| Layer | What it really is | Existing category leaders | Fundable from zero? |
|---|---|---|---|
| Sensing | IoT hardware across water, gas, electrical, fire, HVAC | Moen Flo, Phyn, Ting, LeakBot, Aico, Switchee, SmartRent, Kairos, WINT | No, as a multi-hazard hardware startup |
| Response / control | Automatic shutoff and isolation | Valve OEMs, AFCI/RCD makers, fire panel OEMs (certified, liability-heavy) | No. Integrate, don't build |
| Workflow / marketplace | Triage → contractor → repair → verification | Plentific, Fixflo, Lula, Latchel, Vendoroo, YC's Brickwise and CentralComs | Crowded, but **hazard-specific compliance workflow** is open |
| Record / data | Building health record, risk data for insurers | Golden-thread vendors, LexisNexis/Verisk (insurer data), building logbook pilots | Not as a standalone product. It must be a by-product |

**[I]** The defensible thing is the **join** between layers: a sensor or tenant signal → a legally timed case → a verified repair → an evidence trail, building by building, over time. Nobody owns that join today. Sensor companies stop at the alert. Repairs platforms start at the work order. Insurers see only the claim.

---

## 3. Problem validation: is the pain real?

### 3.1 Water is the single largest *predictable* building loss in every market examined

| Market | Water-damage evidence | Source |
|---|---|---|
| US | 1 in 67 insured homes claim for water/freezing each year; average severity **$15,400** (2019–23); ≈22.6% of homeowner claims | [F] [Triple-I](https://www.iii.org/fact-statistic/facts-statistics-homeowners-and-renters-insurance) |
| UK | Escape of water ≈29% of domestic claims; **£1.04bn paid in 2023**; ABI cites ~£1.8m/day | [F] [ABI via Aviva/LeakSafe](https://leaksafe.com/articles/the-insurance-win-win-assessing-the-benefits-of-water-leak-detection/), [Direct Line](https://www.directline.com/home-cover/magazine/cost-of-water-claims); 2024 total property claims £5.7bn [F] [ABI](https://www.abi.org.uk/news/news-articles/2025/2/more-action-needed-to-protect-properties-as-adverse-weather-takes-record-toll-on-insurance-claims-in-2024/) |
| Germany | Leitungswasser claims **€4.9bn in 2024**, double 2015; ≈**1.1m** claims/yr; nearly half of Wohngebäude claims spend | [F] GDV via [presseportal](https://www.presseportal.de/pm/112681/6153291), [cash-online](https://www.cash-online.de/a/leitungswasserschaeden-treiben-kosten-fuer-wohngebaeudeversicherungen-auf-rekordniveau-706163/) |
| France | Dégâts des eaux = **34% of home claims, 24% of cost** (2023): ≈1.39m claims, ≈€1.87bn [E from F] | [F] [France Assureurs](https://www.franceassureurs.fr/nos-chiffres-cles/assurance-de-dommages-et-responsabilite/lassurance-habitation-en-2023/) |
| Spain | **3.4m** home water claims, **€1.497bn** (2024); communities of owners €682m more; water total €2.035bn | [F] [UNESPA](https://www.unespa.es/notasdeprensa/siniestros-inmuebles-asegurados-datos-2024/) |
| Canada | Water now the leading home claim cause; 68% of home claims paid in Quebec in 2024 | [F/V] [money.ca citing IBC](https://money.ca/insurance/home-insurance/water-damage-leading-claim-home-insurance-canada) |
| Netherlands | Average water claim ≈€3,400 per Verbond van Verzekeraars | [V] [Consumentenbond-adjacent sources](https://www.consumentenbond.nl/woonverzekering/waterschade) |
| Switzerland | No reliable national water-loss figure found. One figure (CHF 40m/yr) is implausibly low and should be ignored | [V] |

### 3.2 Electrical fire: a smaller but proven insurer-funded prevention category
- US home fires from electrical distribution and lighting: **31,650/yr, 430 deaths, $1.6bn direct damage** (2019–23) [F] ([NFPA](https://content.nfpa.org/-/media/Project/Storefront/Catalog/Files/Research/NFPA-Research/Building-and-life-safety/oshomes.pdf)).
- State Farm offers Ting free to **2m+ homes**; ~700k installed at announcement; "nearly 10,000 homes saved from electrical fire hazards" [C, insurer + vendor] ([State Farm](https://newsroom.statefarm.com/state-farm-expands-ting-fire-safety-program-to-2-million-homes/)).

### 3.3 Damp, mould and repairs in rented housing: the pain with a legal clock
- Awaab's Law timelines [F] (above). Phase 2 from **30 Nov 2026** covers more hazards including excess cold, fire and electrical [F/V on the exact list].
- Ombudsman: >40% of compensation for leaks/damp/mould; **93 landlords** got wider orders; "poor knowledge and information management" is among the most frequent failings [F] ([Housing Ombudsman](https://www.housing-ombudsman.org.uk/annual-complaint-review-reports/annual-complaints-review-2024-25/)). **This is the "we don't know what's going on in our buildings" pain, stated by a regulator.**
- Private rented sector: Awaab's Law is expected to extend there (implementation subject to consultation, likely 2027+). The Decent Homes Standard applies to PRS from 2035 [F] ([Burges Salmon](https://www.burges-salmon.com/articles/102mggs/the-renters-rights-act-2025-awaabs-law-epc-level-c-and-the-decent-homes-stan/)).

**Verdict on problem validation:** Real, large and quantified. **But a large loss pool is not the same as a willing buyer.** The person who suffers the loss (insurer, landlord, tenant) is often not the person who would install or pay. That split incentive is the core structural problem (section 12).

---

## 4. Customer pain: who actually feels it

| Customer | Pain intensity | Has budget? | Forcing function | Evidence | Verdict |
|---|---|---|---|---|---|
| UK social landlords | **Very high** | Yes (£10bn R&M) | Awaab's Law, Ombudsman, RSH consumer standards | F (above) | **Beachhead** |
| US multifamily owners/operators | High (insurance premiums, deductibles) | Yes (opex, capex) | Insurance renewals, deductibles | Premium increases of 15–30% reported [V] | **Expansion market #1** |
| Insurers (US personal lines) | Medium–high on water/electrical | Yes, for proven ROI | Loss ratios | Ting at 2m homes; LeakBot with 7 US insurers (incl. Liberty Mutual) [C] | **Channel later, not first customer** |
| Commercial / construction (builders' risk) | High | Yes | Deductibles, contractor liability | WINT $36m Series D; HSB warranty programme [C] | Crowded by WINT; avoid at first |
| German Verwalter / WEGs | Medium (water is a real problem, but owners pay via premiums) | Weak (WEG votes; Verwalter shortage) | Insurer premium hikes | 22k Verwalter, 1.5m WEGs [F/V] | Later. Partner via metering firms |
| Dubai developers and FM firms | Medium | Yes, but low-margin FM contracts | Civil Defence, brand risk after fires | Marina Pinnacle fire: residents said alarms didn't alert them [F] | Paid pilot later |
| Homeowners (D2C) | Low until an incident | Small | None | Device-sale economics, false alarms | **Avoid** |
| Governments | Medium | Procurement only | Policy | Hassantuk is a state-run model | Avoid as first customer |

---

## 5. Insurance industry analysis

### 5.1 What insurers do today [I, with F where linked]
- **Underwriting data:** address, construction year and type, sum insured, roof age, prior claims (CLUE in the US), cat models and aerial imagery. They rarely know **plumbing age, appliance condition, maintenance behaviour or response time to incidents.**
- **Water:** reactive claims handling plus restoration panels. Prevention so far: discounts for devices (Chubb: 5–10% plus hardware subsidy for high-value homes [V]), and free devices (LeakBot, Ting).
- **Electrical:** State Farm/Ting is the standout insurer-funded programme [F/C].
- **Commercial:** risk engineers and loss-prevention standards (Aviva's escape-of-water guidance for construction sites [F]).

### 5.2 What insurers *don't* have, and what Haven could create
1. **Time-to-detect and time-to-fix per incident** (behaviour, not static attributes).
2. **Maintenance quality and history** (was the leak fixed properly? did it recur?).
3. **Landlord or operator responsiveness**, which is arguably the best predictor of escalation in managed portfolios [I].
4. **Verified remediation evidence**: photos, contractor credentials, before/after readings.

**[I]** Item 3 is the most underpriced risk variable in multifamily and social housing, and only a workflow system sees it. That is the moat thesis for insurance. It only becomes real at roughly 100k+ units with 2+ years of history.

### 5.3 Evidence that insurers move slowly (bad news)
- **LeakBot/Ondo:** founded inside HomeServe about a decade ago. FY to Mar-2025 group revenue was only **£3.9m** (recurring £2.5m; contracted ARR £5.9m), despite claims of a 39% frequency and 50% severity reduction [F revenue; C efficacy] ([Ondo results](https://www.voxmarkets.com/articles/ondo-insurtech-reports-70-revenue-growth-for-fy25-secures-major-us-contract-with-liberty-mutual-5ea9a25)). **This is the strongest single piece of evidence against "sell prevention to insurers first."** A product insurers agree works still grows slowly through insurer distribution.
- **Notion (Comcast):** divested to Pepper because "insurance wasn't a core initiative" [F] ([Stacey on IoT](https://staceyoniot.com/pepper-acquires-notion-for-connected-insurance-play/)).
- **Hippo:** free sensor kits as standard, yet it paused writing in its programme after 2023 weather losses [F]. Sensors don't fix cat-driven loss ratios.

---

## 6. Building and property-management analysis

- **UK social housing:** 4.5m homes; 1,581 providers (228 councils, 1,353 private registered providers) [F]. Heavily regulated and complaint-driven. Procurement runs through frameworks; the SHED framework (up to £100m over 3 years) exists specifically for SMEs and disruptors [F] ([Switchee news](https://switchee.com/news/social-housing-emerging-disruptors-framework/)). Systems are typically a housing management system (NEC, MRI, Civica, Capita/OHMS [V]) plus a repairs contractor's own system, plus spreadsheets for compliance.
- **US multifamily:** ~21.3m multifamily households (2022) [F] ([Arbor](https://arbor.com/blog/multifamily-households-reach-a-record-high/)). Software stack: Yardi, RealPage, Entrata, AppFolio. Smart-building penetration: SmartRent at 870k units [F].
- **Germany:** ~10m condominiums in >1.5m WEGs; professional Verwalter firms down from 24k to <22k; IT spend >8% of revenue; about one fifth already use AI tools [F/V] ([VDIV](https://vdiv.de/presse/details/vdiv-deutschland-veroeffentlicht-branchenbarometer-2025-immobilienverwaltungen-zwischen-wachstum-transformation-und-fachkraeftemangel)). **Important:** by **31 Dec 2026** heat meters and allocators must be remote-readable [F] ([ista](https://www.ista.com/de/gesetze-und-verordnungen/heizkostenverordnung/)). ista, Techem and Brunata are therefore putting radio infrastructure into most German rental buildings. They are the natural incumbents *and* the natural partners. A startup should not try to out-deploy them.
- **Dubai:** service charges are budgeted and approved by RERA through **Mollak**; jointly owned property law (Law 6 of 2019) [F] ([DLD Mollak](https://mollak.dubailand.gov.ae/publicpages/about-us.html)). The FM market is large but fragmented (top 5 ≈18% share [V]). Estimates range from $8bn to $21bn depending on the analyst, which shows how unreliable those reports are.

---

## 7. Country-by-country comparison

### Scoring methodology
Each dimension is scored **1 (worst for Haven) to 5 (best)** using the evidence cited in sections 3–6 and the notes below. Scores are ordinal judgements [I], not measurements. Where evidence was thin, the score is marked "?".

### 7A. Scorecard, part 1

| Country | Core pain | Insurance loss opportunity | Building stock (target-relevant) | Smart-building adoption | IoT readiness | Regulation difficulty (5 = easy) | HW deployment difficulty (5 = easy) | Insurance integration potential | Property-manager opportunity | Service marketplace opportunity |
|---|---|---|---|---|---|---|---|---|---|---|
| **UK** | Damp/mould/leaks with legal timelines; EoW claims | 4 (£1.04bn EoW) | 4 (4.5m social homes, concentrated owners) | 3 | 4 | 3 (GDPR; Awaab helps demand) | 4 (landlord controls install) | 3 (LeakBot, Aviva/LeakSafe exist) | **5** | 3 (Plentific entrenched) |
| **US** | Water/electrical insurance losses; multifamily opex | **5** ($15.4k avg, 1/67 homes) | **5** (21m MF units) | 4 | 5 | 3 (state-by-state insurance) | 4 | **5** (Ting, LeakBot, Chubb) | 4 (crowded) | 4 (fragmented trades) |
| **Germany** | Leitungswasser €4.9bn | 5 | 4 | 3 | 4 | 2 (GDPR plus works councils and tenant-data sensitivity [I]) | 3 (WEG approvals) | 3 | 2 (Verwalter shortage, slow) | 2 |
| **France** | Dégâts des eaux 1.39m claims | 4 | 4 (copropriétés) | 2? | 3 | 2 | 3 | 3 (IRSI convention [V]) | 3 (syndics) | 2 |
| **Spain** | 3.4m home water claims + communities | 4 (€2.0bn) | 4 (comunidades) | 2 | 3 | 3 | 3 | 3 (80%+ home cover) | 3 (administradores de fincas) | 2 |
| **Switzerland** | High-value homes; good maintenance culture | 3? (no national figure found) | 2 (small) | 4 | 4 | 3 (cantonal insurers) | 4 | 3 | 2 | 2 |
| **UAE/Dubai** | Tower fire safety, HVAC, FM quality | 1 (≈11% home insurance) | 3 (concentrated in developers) | 4 | 5 (Hassantuk, smart-city) | 3 (Civil Defence approvals) | 4 (new stock) | 1 | 3 (FM firms) | 3 |
| **Netherlands** | Water, damp in social housing (woningcorporaties) | 3 | 3 (~29% social [V]) | 4 | 5 | 3 | 4 | 2 | 4 | 2 |
| **Canada** | Water now the #1 home claim | 4 | 3 | 4 | 4 | 3 | 4 | 4 | 3 | 3 |
| **Australia** | Strata defects, water | 3 [V] | 3 (strata) | 3 | 4 | 3 | 4 | 3 (Honey + Notion precedent) | 3 | 3 |
| **Ireland** | Social/approved housing bodies; damp | 2 | 2 | 3 | 4 | 3 | 4 | 2 | 3 | 2 |
| **Singapore** | HDB/condo maintenance; government-led | 2 | 3 (HDB = single buyer) | 4 | 5 | 2 (govt procurement) | 4 | 2 | 2 | 2 |
| **Saudi Arabia** | Giga-projects; new stock | 1 | 3 | 3 | 4 | 2 | 3 | 1 | 3 | 2 |

### 7B. Scorecard, part 2

| Country | WTP | Competition (5 = light) | Startup ecosystem | VC ecosystem | Ease of pre-seed | Founder accessibility [I] | Expansion potential | Biggest obstacle | Recommended entry strategy |
|---|---|---|---|---|---|---|---|---|---|
| **UK** | 4 (regulated spend) | 3 (Switchee, Aico, Plentific) | 4 | 4 | 4 (SEIS/EIS) | 5 (English, common law, small) | 4 (→ Ireland, NL, US) | Procurement speed; differentiation vs Aico | **Launch here**: social landlords, hazard-compliance engine |
| **US** | 5 | 2 (very crowded) | 5 | **5** | 5 (YC) | 3 (far for a non-US founder, expensive) | 5 | Crowding; CAC | **Year-2 expansion** into multifamily; raise here |
| **Germany** | 2 | 3 (ista/Techem latent) | 4 | 4 | 3 | 2 | 3 | Slow WEG decisions; data sensitivity | Partner with metering firms (year 3+) |
| **France** | 2 | 3 | 4 | 4 | 3 | 2 | 3 | Language, syndic fragmentation | Later, via insurer partnership |
| **Spain** | 2 | 4 | 3 | 3 | 3 | 3 | 2 | Low WTP per dwelling | Later, via insurers or administradores |
| **Switzerland** | 4 | 3 | 3 | 3 | 2 | 3 | 1 | Small market | Premium segment only; skip early |
| **UAE/Dubai** | 3 (enterprise) / 1 (consumer) | 3 | 4 | 3 | 3 (Hub71 AED 250k SAFE + AED 250k in-kind [F]) | 4 | 3 (GCC) | Concentrated buyers; FM margin pressure; no insurer pull | **Paid pilot with one developer or FM firm after UK proof** |
| **Netherlands** | 3 | 3 | 4 | 3 | 3 | 3 | 3 | Corporaties already digitised [V] | Second EU market (social housing analogue) |
| **Canada** | 3 | 3 | 3 | 3 | 3 | 3 | 3 | Market size | Bundle with the US expansion |
| **Australia** | 3 | 3 | 3 | 3 | 3 | 3 | 3 | Distance | Later |
| **Ireland** | 3 | 4 | 3 | 2 | 3 | 4 | 2 | Small | Expansion from UK |
| **Singapore** | 2 | 3 | 4 | 4 | 3 | 3 | 2 | Single-buyer government | Skip |
| **Saudi Arabia** | 3 (project budgets) | 4 | 3 | 3 | 3 | 2 | 3 | Procurement, localisation | Skip early |

---

## 8. Best launch country: **United Kingdom (England first)**

**Reasons, with evidence:**
1. **Statutory clock** (Awaab's Law) converts "nice to know" building data into "legally required response evidence". No other country examined has an equivalent timed-response obligation on the largest landlord class.
2. **Concentrated buyers:** 1,581 providers own 4.5m homes, so a single contract can cover 5k–100k homes.
3. **Large budget:** £10bn/yr R&M, forecast ≈£10.9bn/yr average over the next five years [F].
4. **Proven willingness to buy sensors:** Switchee (130+ providers [C]), Aico HomeLINK (whole-stock deployments such as West Dunbartonshire, 10,400 homes [C]).
5. **Procurement routes for startups:** SHED framework [F].

**Why not the US first?** Bigger market, but the multifamily IoT and maintenance-AI space is crowded (SmartRent, Kairos, Lula, Latchel, Vendoroo, and YC's own Brickwise and CentralComs [F]). There is also no statutory clock comparable to Awaab's Law. Go there second, with UK proof.

---

## 9. Best first customer (beachhead)

> **English housing associations and stock-holding councils with 3,000–30,000 homes, under active pressure on damp, mould or repairs.** Signals include a Housing Ombudsman severe-maladministration finding, a C3/C4 consumer grading from RSH, or a published damp-and-mould action plan.

| Attribute | Detail |
|---|---|
| Economic buyer | Director of Property / Asset Management, or Director of Repairs; in councils, the Head of Housing Property Services |
| Champion | Head of Damp & Mould (a role created in many HAs since 2023 [I]), Building Safety Manager, Head of Compliance |
| User | Damp & mould case officers, repairs schedulers, surveyors, contact-centre staff |
| Blocker | IT/Data Protection Officer (DPIA), Procurement |
| Existing software | Housing management system (NEC/MRI/Civica [V]), repairs system or contractor portal (e.g. Plentific), compliance spreadsheets, sometimes Aico/Switchee dashboards |
| Current workflow | Tenant calls → contact centre → job raised → surveyor visit → contractor → job closed. Evidence lives in emails, photos and spreadsheets. Awaab's Law timers are tracked manually or by bolt-on fields [I] |
| Current cost | Disrepair claims, ombudsman compensation (average £947 per upheld case [F]), repeat visits, regulator scrutiny |
| Budget | Revenue (opex) for software; capital for sensors (can be grant-backed, e.g. Social Housing Decarbonisation / regional quality funds [V]) |
| Sales cycle | 3–6 months for a pilot under threshold (<£30–60k, direct award [V on thresholds]); 6–12+ months for a framework call-off |
| Why they switch | Existing tools don't produce **auditable timed evidence per hazard case across all signal sources** [I, to be validated in interviews] |

---

## 10. Best initial wedge

Each wedge was scored 1–5 (5 = best) against the requested criteria [I].

| Wedge | Pain | Ease of deploy | Sales cycle | WTP | ROI proof | Retention | Expansion | Data moat | YC story | **Total** |
|---|---|---|---|---|---|---|---|---|---|---|
| **Hazard case + evidence engine for social landlords (Awaab's Law), hardware-agnostic** | 5 | 5 | 3 | 4 | 4 | 5 | 4 | 4 | 4 | **38** |
| Water leak detection + shutoff for US multifamily | 4 | 3 | 3 | 4 | 4 | 4 | 4 | 3 | 3 | 32 |
| Insurer-funded water prevention (LeakBot model) | 4 | 3 | 1 | 3 | 4 | 3 | 3 | 3 | 2 | 26 |
| Electrical anomaly detection (Ting model) | 3 | 4 | 1 | 3 | 3 | 3 | 2 | 3 | 2 | 24 |
| Fire monitoring and compliance | 4 | 2 | 2 | 3 | 2 | 4 | 2 | 2 | 2 | 23 |
| Construction-site water (WINT model) | 4 | 3 | 3 | 4 | 4 | 2 (project ends) | 2 | 2 | 3 | 27 |
| Commercial predictive maintenance | 3 | 1 | 1 | 4 | 2 | 4 | 3 | 3 | 2 | 23 |
| D2C smart-home multi-sensor | 2 | 3 | 5 | 1 | 1 | 1 | 1 | 1 | 1 | 16 |

**The wedge, precisely:** *"Every damp, mould, leak, and (from Nov 2026) electrical/fire hazard report in your stock becomes a tracked case with the legal clock running. Haven triages it (with sensor data where available), books the right contractor, verifies the fix, and produces an Ombudsman-ready evidence pack."*

---

## 11. Competitor landscape

> Funding figures are from the press and databases cited; valuations are mostly undisclosed. "—" means not found.

| Company | Country | Founded | Funding (public) | Target | Product | HW | AI | Insurance | Marketplace | Records | Auto-intervene | Weaknesses / gaps |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **Switchee** | UK | ~2014 [V] | £6.5m (AXA IM, 2023) + £5m (Octopus, 2024) [F] | Social housing | Smart thermostat + environmental sensing | Yes (own) | Analytics | No | No | Partial | Heating control | Requires replacing the thermostat; doesn't own the repair workflow |
| **Aico / HomeLINK** (Ei Electronics) | UK/IE | — | Corporate | Social housing | Connected smoke/CO alarms + environmental sensors + case mgmt | Yes | Analytics | No | No | Partial | No | Tied to Aico hardware; strongest distribution (alarms already in homes) |
| **Plentific** | UK/US/DE | 2012 [V] | $100m Series C (2021) + £72m [F] | Social housing, BTR | Repairs and maintenance marketplace/SaaS | No | Some | No | **Yes** | Work orders | No | No sensor/hazard intelligence; not hazard-clock native [I] |
| **Fixflo** | UK | — | — | Letting agents, PRS | Repair reporting | No | Some | No | Partial | Yes | No | SME agent focus |
| **LeakBot (Ondo)** | UK/US | ~2015 | Listed (AIM) | Insurers | Clip-on leak detector + repair service | Yes | Some | **Core** | Plumber network | Partial | No | £3.9m revenue; slow channel |
| **Ting (Whisker Labs)** | US | 2015 [V] | State Farm Ventures [F] | Insurers | Plug-in electrical arc sensing | Yes | Yes | **Core** | Remediation credit ($1,000) | Partial | No | Single-insurer dependency [I] |
| **Moen Flo / Phyn** | US | — | Corporate (Fortune Brands / Belkin+Uponor) | Homeowners, insurers | Whole-home flow + shutoff | Yes | Flow ML | Discounts (Chubb, 15+ carriers for Phyn [V]) | No | No | **Yes (water)** | False alarms in reviews [F, app store]; D2C |
| **Kairos** | US | 2017 | $7.25m [F] | Multifamily | Leak sensors, meter + shutoff, LoRaWAN | Yes | Some | Certificates for discounts | No | No | Yes (water) | Small; hardware-heavy |
| **SmartRent** | US | 2017 | Public (NYSE: SMRT) | Multifamily | Access, IoT, leak, SaaS | Yes (pivoting away) | Some | No | No | Partial | Limited | Revenue −13% in 2025; ARR $61.6m on 870k units [F] |
| **WINT** | IL/US | 2012 [V] | $35m C (2023) + $36m D (2025) [F] | Commercial, construction | AI water management + shutoff | Yes | **Yes** | HSB warranty | No | No | **Yes** | Commercial focus; not residential workflow |
| **Lula / Latchel / Vendoroo** | US | — | Lula $28m A (2025); Latchel $16.7m [F] | SFR/MF PMs | Maintenance coordination | No | Yes | No | **Yes** | Work orders | No | No sensing, no hazard compliance |
| **Brickwise, CentralComs, AveryIQ** | US (YC) | 2024–26 | Brickwise >$3m [C] | Landlords, PMs | AI maintenance agents | No | **Yes** | No | Chasing contractors | Partial | No | Early; generic maintenance, not hazard/regulatory |
| **Hassantuk** | UAE | 2019± | State (MoI + e&) | All villas and buildings | Connected fire alarm monitoring | Yes | Claims "AI" | No | No | No | Dispatch | Government monopoly; fee AED 237/month for 24 months or AED 5,903 one-off [F] |
| **ista / Techem / Brunata** | DE | — | PE-owned | Rental buildings | Metering, gateways, billing | Yes | Some | No | No | Consumption | No | Latent competitor or partner in DE |
| **Vericon, Polygon, IoTSG (COSIE), Invisible Systems** | UK | — | — | Social housing | Damp/mould monitoring | Yes | Some | No | No | Partial | No | Fragmented point solutions |
| **Hippo** | US | 2015 | Public | Homeowners | Insurance + free sensors | Partner | — | **Is the insurer** | No | No | No | Sensors didn't fix cat losses |

**Takeaway [I]:** Sensing, maintenance marketplaces and AI maintenance agents all exist. **No one owns the regulator-grade hazard case record that joins them.** That is the gap, and it is narrow enough to defend for only ~18–24 months unless you build the data and integration depth fast.

---

## 12. Why competitors haven't built the full vision

The strongest structural answer, with evidence:

1. **Split incentives (strongest).** The insurer pays the loss, the owner pays for the device, the tenant hosts it, and the property manager runs the workflow. Each party captures only part of the value. *Evidence:* insurer-funded programmes only scale when one giant carrier pays outright (State Farm/Ting). LeakBot's slow revenue despite proven efficacy shows the cost of multi-party alignment.
2. **Hardware economics punish breadth.** Each hazard needs different, certified sensors with different install skills. *Evidence:* SmartRent's retreat from hardware-led growth toward SaaS [F].
3. **Corporate owners treat it as non-core.** *Evidence:* Comcast divested Notion [F].
4. **False positives destroy trust and engagement.** *Evidence:* Flo app reviews describe false micro-leak alarms and nuisance shutoffs [F, user reviews].
5. **No forcing function until recently.** Prevention is a "vitamin" until regulation or insurance makes it a "painkiller". *Evidence:* the UK purchases surged after Awaab Ishak's death (2020), the coroner's report (2022) and the Act (2023, in force 2025) [F timeline].
6. **Data didn't compound.** Without verified repair outcomes, sensor data is "anomaly noise" that insurers can't price [I].
7. **Unstructured records.** Repair histories are free-text, photos and PDFs, and were too expensive to structure before LLMs [I].

**What has changed now?** Statutory clocks (Awaab, 2025–26); mandated digital records (Building Safety Act golden thread for higher-risk buildings [F]; EPBD renovation passports due by May 2026 and digital building logbooks [F]); mandated in-building radio infrastructure in Germany by end-2026 [F]; insurers now proven willing to fund devices at scale (Ting 2m+) [F]; and LLMs that make it cheap to turn messy repair text, photos and documents into structured events [I].

---

## 13. Product architecture (V1)

```
Signals in                      Haven core                                 Actions out
───────────                     ──────────                                 ───────────
Tenant reports (phone/web) ─┐   ┌────────────────────────────────────┐    ┌─ Contractor job (via repairs system API / email / Plentific)
HMS job records (API/CSV)  ─┼──►│ Event normaliser + hazard classifier│──►├─ Tenant updates (SMS/WhatsApp)
3rd-party sensors          ─┤   │ Case engine with statutory clocks   │    ├─ Escalations to managers
 (Aico, Switchee, LoRaWAN)  │   │ Evidence store (photos, readings)   │    ├─ Ombudsman/RSH evidence pack (PDF)
Surveys/inspections (PDF)  ─┘   │ Building/unit timeline (the Record) │    └─ (later) insurer risk feed
                                └────────────────────────────────────┘
```

**V1 modules:**
1. **Intake:** a unified hazard inbox from all channels; LLM extraction of hazard type, location and severity from free text and photos.
2. **Case engine:** Awaab timers (24h / 10 working days / 3 days / 5 days), SLA alerts, an audit log.
3. **Triage assist:** suggests the HHSRS hazard category and urgency; a human confirms.
4. **Dispatch:** pushes jobs into the existing repairs system. **Haven does not become the contractor marketplace in V1.**
5. **Verification:** post-repair sensor readings (where present), tenant confirmation, photo evidence.
6. **Building record:** a per-unit and per-block timeline of hazards, repairs, recurrences and evidence.
7. **Portfolio view:** risk-ranked properties (recurrence, environmental readings, vulnerability flags).

**Cost estimates [E]:** cloud plus LLM inference ≈ £0.03–£0.10 per home per month at typical case volumes (most homes generate a few events a year; sensor streams are cheap time series). Third-party sensors cost about £40–£120 per home installed (customer-funded, [V] supplier quotes needed). Cellular or LoRaWAN gateways run about £1–£3 per gateway per month.

---

## 14. Hardware strategy

**Decision: don't manufacture in years 0–2.**

| Component | Decision | Rationale |
|---|---|---|
| Environmental sensors (T/RH/CO2) | **Integrate** (Aico, Switchee, Milesight, Elsys etc. [V]) | Commodity; incumbents already in homes |
| Leak sensors | **Integrate/Buy** | Commodity LoRaWAN sensors |
| Smart water shutoff | **Partner** (certified valves) | WRAS/UL approvals, plumber install, liability |
| Gas detection/shutoff | **Partner, commercial only**, installed by Gas Safe engineers | Life-safety; BS 6173 / IGEM interlocks [F/V] |
| Electrical monitoring | **Partner** (Ting-like or CT clamps) | Certification and liability |
| Fire alarms | **Read-only integrate** (Aico gateway) | BS 5839 / NFPA 72 regimes; never control |
| Gateway | **Buy** off-the-shelf; consider a Haven-branded gateway in year 3 if needed | Not a differentiator |
| Software, AI, case engine, record | **Build** | This is the company |

**The one argument for hardware [I]:** owning the sensor lets you guarantee data quality and capture device margin. The counter-evidence is SmartRent's move away from hardware and the Aico/Switchee incumbency. Revisit only if integrations fail to deliver usable data.

---

## 15. AI architecture: what's real versus gimmick

| AI capability | Real value? | Why |
|---|---|---|
| **Document and record intelligence** (repair notes, surveys, photos, certificates → structured events) | **Highest, and real now** | LLMs collapse the cost of structuring messy records. This is the core of the "record" moat |
| **Triage and hazard classification** from tenant text/photos (HHSRS category, urgency) | **High** | Directly saves the 24h/10-day clocks; human-in-the-loop |
| **Building memory / recurrence detection** ("third leak in this riser in 18 months") | **High** | Unique when combined with repair outcomes |
| **Technician copilot** (history, likely cause, photos) | Medium–high | Valuable once you own the record; contractors adopt it slowly |
| **Anomaly detection on sensor streams** | Medium | Useful but commoditised (every sensor vendor has it); false positives are the hard part |
| **Risk model** (which homes will produce a hazard case) | Medium now, high later | Needs ≥12–24 months of outcomes |
| **Insurance underwriting model** | Later | Needs scale (≥100k units) and insurer partnerships |
| **Fault diagnosis from multi-sensor fusion** | Low now | Most homes won't have enough sensors |
| **Predictive pump/HVAC failure** | Low for V1 | Commercial BMS territory; incumbents dominate |
| **Autonomous "fix this" agent** | **Gimmick at V1, real at V3** | Contractor scheduling is the bottleneck; agents help only after integrations |
| **AI service-provider matching** | Low for social housing | Landlords already have term contractors |

**The strongest AI component:** turning unstructured repair, complaint and inspection history into a structured, time-stamped hazard record per home, then using it to triage and to prove compliance.

---

## 16. Automatic intervention and safety architecture

| System | Technically feasible? | Legally feasible? | Who is liable | Required certification [V] | Recommendation |
|---|---|---|---|---|---|
| **Water** | Yes (motorised valves) | Yes | Installer + device OEM + operator policy | WRAS (UK), UL/NSF (US), plumber install | **Automatic** above user-set thresholds, with local fail-safe and manual override. Always notify. Exception: never shut supply automatically where it feeds a fire sprinkler system |
| **Gas** | Yes (solenoid valves + detectors) | Commercial kitchens and plant rooms: yes, via interlocks. Residential retrofit by a startup: high risk | Gas Safe installer; designer | BS 6173, IGEM/UP/19 (UK) [F/V]; local codes (US) | **Automatic only through certified local interlocks.** Haven monitors and notifies; it never actuates gas from the cloud |
| **Electrical** | Yes (smart breakers) | Only through certified devices and licensed electricians | Device OEM, electrician | BS 7671, UL 489 etc. | **Never automatic from Haven software in V1–V3.** Rely on RCD/AFCI; Haven alerts and dispatches |
| **HVAC** | Yes | Yes | Operator | — | Automatic for comfort or frost protection with tenant consent; never disable heating for vulnerable tenants (excess cold is itself an HHSRS hazard) |
| **Fire systems** | Technically yes | **No**: certified life-safety systems | Fire engineer, panel OEM | BS 5839, NFPA 72; UAE Civil Defence | **Read-only. Never control, silence or reset.** |

**Design principles:**
1. **Local-first:** every automatic action is executed by a certified local device that works without internet or cloud.
2. **Fail-safe state:** on power loss, water valves stay in their last state (fail-as-is) unless the owner opts in to fail-closed, with tenant notice.
3. **Two-key rule:** automatic actions need both a sensor trigger and a confirming signal (e.g. a leak puck plus abnormal flow) to cut false positives.
4. **Policy owner:** the property owner sets thresholds in writing. Haven logs consent.
5. **Never automatic:** gas or electrical isolation from the cloud; anything touching a life-safety system; anything that cuts water to a vulnerable tenant without a human check.

---

## 17. Service marketplace

**Recommendation: do not build a marketplace in years 0–2.**
- UK social landlords use **term contractors** (multi-year repairs contracts). A marketplace competes with their procurement.
- Plentific already occupies the marketplace position.
- **Build "dispatch adapters" instead:** push jobs into whatever contractor system exists, then capture the outcome evidence back.
- **Revisit in the US (year 2–3):** smaller operators and SFR lack term contractors, and Lula and Latchel show demand. Partner before building.

---

## 18. Building Health Record

**[I]** The Record should never be sold as "a digital twin". It should be the **evidence of what happened**: hazards, readings, repairs, who did them, recurrence and outcomes, at unit level, all exportable.

**Why landlords will value it:** Ombudsman and court evidence, RSH inspections, golden-thread duties for higher-risk buildings [F], and stock condition planning.

**Long-term value:** portable across owners (portfolio transactions), usable by insurers (with consent), and mappable to EPBD renovation passports and logbooks in the EU [F].

---

## 19. Insurance opportunity (models A–I)

| Model | Who pays | Viable? | Evidence | When |
|---|---|---|---|---|
| A. Customer pays Haven | Landlord/operator | **Yes: primary** | Switchee, Aico, SmartRent all landlord-paid | Now |
| B. Insurer pays Haven | Insurer | Yes, but slow | LeakBot (£3.9m revenue after years); Ting | Year 3+ |
| C. Insurer subsidises hardware | Insurer | Yes, for proven devices | State Farm/Ting; Chubb Masterpiece subsidies [V] | Year 3+ |
| D. Premium discount drives adoption | Policyholder | Weak alone | Discounts of 5–15% rarely cover device + install [I] | Supporting only |
| E. Sell risk data to insurers | Insurer | Possible at scale | Requires consent and history | Year 4+ |
| F. Embedded in underwriting | Insurer/MGA | Possible | Needs proven predictive lift | Year 4+ |
| G. Embedded in claims prevention | Insurer | **Most realistic insurance model**: per-policy prevention fee | LeakBot ROI claims (188% in US [C]) | Year 3+ |
| H. Loss-prevention platform for portfolio insurers | Insurer of landlord portfolios | **Best fit with the wedge** | Social and multifamily portfolios are insured as blocks | Year 2–3 |
| I. Become an insurer/MGA | Haven | Possible late; capital-heavy | Hippo's struggles show risk | Year 5+ (MGA only) |

**Best insurance path [I]:** H → G → F. Use your landlord customers' data, with their consent, to negotiate **better portfolio insurance terms**. Your customer then gets a premium benefit, which strengthens retention and gives you a sales argument, *without* waiting on insurer procurement.

---

## 20. Data moat

**Monetisable** [I]:
- Recurrence and remediation-quality data per building and per contractor (landlord value: avoid repeat jobs and compensation).
- Landlord responsiveness metrics (insurer value for portfolio pricing).
- Hazard-to-fix benchmarks across landlords (regulator and board reporting).

**"Sounds valuable" fantasy:**
- Generic sensor streams (commoditised).
- Building valuation adjustments (hard to monetise; sellers resist disclosure).
- "Digital twin" geometry for retrofit (already a crowded consultancy market).

**Network effect check:** "more buildings → better AI → more customers" is **weak**. The improvement saturates quickly for classification tasks. The **real** compounding asset is (a) integrations and (b) longitudinal outcomes that create benchmarks landlords and insurers can't get elsewhere. That is a **data/scale economy, not a true network effect** [I]. Only the contractor-performance graph has mild cross-side effects.

---

## 21. Business model

| Model | Gross margin | Retention | Recurring | Scalability | Defensibility | Verdict |
|---|---|---|---|---|---|---|
| Hardware sale | 20–40% | Low | No | Low | Low | ✗ |
| Hardware + subscription | 40–60% blended | Medium | Partial | Medium | Medium | Later, via partners |
| **Per-home platform SaaS (full stock)** | **80%+** | **High** (multi-year) | **Yes** | **High** | **Medium–High** | **✓ Core** |
| **Monitoring add-on (per monitored home)** | 70–80% (excl. HW) | High | Yes | Medium | Medium | **✓ Add-on** |
| Per-sensor pricing | — | — | — | — | — | ✗ (perverse incentives) |
| Marketplace commission | 10–20% take | Medium | Partial | Medium | Medium | Later (US) |
| Insurance prevention fees | High | Medium | Yes | Slow | Medium | Year 3+ |
| Data/analytics licensing | High | Medium | Yes | Medium | High | Year 4+ |

**Recommended pricing structure [E]:** £0.50–£0.90 per home per month across the full stock (the case engine and record), plus £2–£4 per monitored home per month for sensor integration and analytics, plus a one-off integration fee of £10–£30k.

---

## 22. Unit economics (illustrative; validate every number)

**Reference customer: a housing association with 15,000 homes** [E]

| Line | Assumption | Annual |
|---|---|---|
| Platform | 15,000 × £0.65 × 12 | £117,000 |
| Monitoring add-on | 1,500 high-risk homes × £3 × 12 | £54,000 |
| Integration (one-off) | — | £20,000 (year 1) |
| **ACV (recurring)** | | **≈£171,000** |
| Cloud + AI | £0.08/home/mo on 15k homes | £14,400 |
| Connectivity pass-through | Customer-paid or included in add-on (≈£1/monitored home/mo) | £18,000 |
| Support / CSM | 0.3 FTE | £20,000 |
| **Gross margin** | | **≈78%** |
| CAC (founder-led, includes tender effort) | 6–12 months | £40–80k |
| Payback on GM | | **4–7 months** |
| Logo churn | 3–5 year contracts | <5%/yr (target) |

**Comparables:** SmartRent's ARR of $61.6m on 870k units ≈ **$5.90 per unit per month** [E from F]. That is a ceiling reference for a hardware-integrated multifamily platform in the US. Vendoroo starts at "$3 per door per month" [F]. My UK pricing of ~£0.65 (full stock) + monitoring is deliberately conservative; social housing price sensitivity must be tested.

**Sensitivity [E]:** if UK social landlords will only pay ≈£0.30 per home per month, ACV drops to ≈£108k and the UK SAM halves. That makes the US expansion mandatory earlier.

---

## 22a. Pain economics model (per customer type)

All figures are **[E]** unless linked. Conservative / base / aggressive.

**UK housing association, 15,000 homes**

| Cost line | Conservative | Base | Aggressive | Basis |
|---|---|---|---|---|
| Responsive + planned R&M | £2,000/home | £2,200/home | £2,400/home | £10bn ÷ 4.5m homes [E from F] |
| Damp/mould/leak cases per year | 3% of homes (450) | 6% (900) | 10% (1,500) | [V]: ask in interviews |
| Officer + surveyor admin per case | £150 | £250 | £400 | 3–8 hours at loaded cost [E] |
| Repeat visits (recurrence) | 15% of cases × £300 | 25% × £400 | 35% × £500 | [V] |
| Ombudsman compensation | 10 cases × £947 | 25 × £947 | 50 × £947 | £947 average [F] |
| Disrepair claims (legal + damages) | 10 × £5k | 30 × £8k | 60 × £12k | [V], highly variable |
| **Addressable annual pain** | **≈£190k** | **≈£590k** | **≈£1.4m** | Excludes regulatory/reputational cost |
| Haven price (section 22) | £171k | £171k | £171k | |
| **Value capture needed** | 90% ✗ | 29% ~ | 12% ✓ | |

**Reading:** at conservative incidence, the price is **too high** and needs ~£0.30/home/month. At base incidence it works if Haven removes about 30% of the admin, repeat and compensation cost. **Interviews must establish real incidence and per-case cost**, because this table decides the pricing.

**US multifamily operator, 5,000 units**

| Line | Base | Basis |
|---|---|---|
| Water incidents/yr | 1 per 60–100 units → 50–80 | Triple-I homeowner frequency 1/67 as a proxy [F] |
| Average incident cost (uninsured share + deductible + vacancy) | $5k–$15k | $15.4k homeowner severity [F]; MF deductibles often $10k–$50k [V] |
| Annual water pain | **$250k–$1.2m** | [E] |
| Haven at $4/unit/mo | $240k | [E] |
| Value capture needed | 20–95% | Only works with high-incidence or high-deductible portfolios, so target those |

**Insurer (per 100k policies)**

| Line | Base |
|---|---|
| Water claims | 1.5% × 100k = 1,500 × $15.4k ≈ **$23m/yr** [E from F] |
| Avoidable share (LeakBot claims 44% spend reduction [C]; assume 15–25% realistic) | $3.5–5.8m |
| Programme cost at $15/policy/yr on 30% take-up | $450k |
| **ROI** | Strong on paper. The slow part is take-up and procurement, not maths (see LeakBot) |

---

## 23. Market size (bottom-up)

| Segment | Units | Price (per unit/yr) | Penetration assumption | Annual revenue pool |
|---|---|---|---|---|
| UK social housing: platform | 4.5m homes [F] | £6–£11 [E] | 100% of addressable | **£27–50m** |
| UK social housing: monitoring add-on | 15% monitored (675k) | £24–£48 | — | **£16–32m** |
| **UK social SAM** | | | | **≈£45–80m** |
| UK PRS (agents/BTR, after Awaab extension) | ~4–5m homes [V] | £3–£6 | 30% reachable via agents | £4–9m |
| **US multifamily (5+ units)** | ~21m units [F] | $36–$72 | — | **$0.75–1.5bn** |
| US SFR professional managers | ~2–3m [V] | $36–$60 | — | $0.07–0.18bn |
| EU (DE/FR/ES/NL multi-unit) | ~30m+ units [V] | €12–€36 | — | €0.36–1.1bn |
| Insurer prevention fees (later) | Policies in force | $5–$20/policy/yr [E] | — | Large but slow |

**SOM (5-year) [E]:** 400k UK homes (≈9% of social stock) × £10 ≈ £4m, plus 800k US units × $45 ≈ $36m. That is **≈$40m ARR**. This is the realistic "good company" path. **$1B requires ~$100m+ ARR**, i.e. roughly 2m+ US units or a meaningful insurer revenue line (section 35).

---

## 24. Regulatory analysis

| Area | UK | US | EU (DE/FR/ES) | UAE |
|---|---|---|---|---|
| Privacy | UK GDPR; DPIA needed; sensor data linked to a tenant is likely personal data [F, LOTI guidance](https://loti.london/wp-content/uploads/2024/09/Guidance-on-the-drivers-foundations-and-data-protection-considerations-for-damp-mould-related-data-projects.pdf) | State laws (CCPA etc.) | GDPR; tenant consent sensitivity | Federal PDPL; executive regulations delayed [F]; DIFC/ADGM separate regimes |
| Device certification | UKCA/CE, RED, PSTI Act (security of consumer IoT) [V] | FCC, UL | CE, RED, Cyber Resilience Act (phasing in 2026–27) [V] | TDRA type approval; Civil Defence for fire |
| Water | WRAS | UL/NSF | DVGW (DE) | DEWA rules [V] |
| Gas | Gas Safe; BS 6173 | Local codes | DVGW | Civil Defence |
| Electrical | BS 7671; Part P | NEC | VDE | DEWA |
| Fire | BS 5839; Fire Safety Order; BSA | NFPA 72 | National | **Civil Defence + Hassantuk** |
| Housing compliance | **Awaab's Law, HHSRS, BSA golden thread** | Local habitability codes | EPBD logbooks/passports | Mollak/RERA |
| AI | No AI-specific law; ICO guidance | State-level | **EU AI Act**: probably low risk for triage; check if it ever affects access to essential services [V] | — |
| Contractor licensing | Gas Safe, NICEIC | State licensing | Handwerksrolle (DE) | Municipality trade licences |

**Deployment blockers [I]:** (1) a failed DPIA or tenant consent issue; (2) attempting to control gas or electrical systems; (3) contracting via procurement rules that cap direct awards.

---

## 25. Pre-seed strategy

| Question | Recommendation | Rationale |
|---|---|---|
| **Incorporate where?** | **Delaware C-corp** parent + **UK Ltd** operating subsidiary | YC and US VCs expect Delaware. The UK subsidiary holds UK contracts and employees. (Caveat: a Delaware parent can't offer SEIS/EIS. If you raise UK angels before YC, consider a UK Ltd first and flip later, with legal advice) |
| **Build where?** | **London** | Proximity to the first customers; UK engineering talent |
| **First customers?** | **England** | Section 8 |
| **Raise where?** | **YC (US) + UK PropTech funds**; MENA capital later for a GCC push | Hardware-lite SaaS fits YC; Pi Labs and Concrete VC are dedicated PropTech funds |
| **UAE role?** | Year-3 enterprise expansion; Hub71 is optional if a GCC customer emerges | AED 250k SAFE + AED 250k in-kind requires Abu Dhabi presence [F] |

---

## 26. Investor list (verify every entry before outreach)

> Cheque sizes are public estimates, often stale. **⚠** marks investors already backing a direct competitor, who may decline or be conflicted.

| # | Investor | Base | Stage | Cheque (public) | PropTech | InsurTech | AI | HW | Relevant portfolio / why |
|---|---|---|---|---|---|---|---|---|---|
| 1 | **Pi Labs** | London | Pre-seed–A | £200k–£2m [F] | ✓✓ | ✓ | ✓ | ~ | Europe's most active PropTech VC |
| 2 | **Concrete VC** | London | Seed | €100k–€3m [F] | ✓✓ | ~ | ✓ | ~ | PropTech-only |
| 3 | A/O PropTech | London | Seed+ | [V] | ✓✓ | ~ | ✓ | ~ | PropTech-only; too late for pre-seed? |
| 4 | Seedcamp | London | Pre-seed/seed | ~£100k–£500k [V] | ~ | ✓ | ✓ | ~ | Generalist |
| 5 | LocalGlobe | London | Pre-seed/seed | [V] | ~ | ✓ | ✓ | ~ | Generalist, early |
| 6 | Ada Ventures | London | Pre-seed/seed | [V] | ~ | ~ | ✓ | ~ | Impact angle (housing) |
| 7 | Bethnal Green Ventures | London | Pre-seed | Small [V] | ~ | ~ | ✓ | ~ | Tech for good; social housing fit |
| 8 | Entrepreneur First | London | Pre-team | Small [V] | ~ | ~ | ✓ | ✓ | If founders are not yet complete |
| 9 | Octopus Ventures ⚠ | London | Seed–A | [V] | ✓ | ✓ | ✓ | ✓ | Led Switchee £5m: conflict |
| 10 | Big Society Capital ecosystem / social funds | London | Fund-of-funds | — | Housing | — | — | — | Intro to social-impact funds [V] |
| 11 | **Y Combinator** | SF | Pre-seed | $500k [F] | ✓ | ✓ | ✓✓ | ✓ | Brickwise, CentralComs (adjacent) |
| 12 | Fifth Wall | US | Seed–growth | [V] | ✓✓ | ✓ | ✓ | ✓ | Largest PropTech VC; strategic LPs (landlords) |
| 13 | MetaProp | NYC | Pre-seed/seed | [V] | ✓✓ | ✓ | ✓ | ✓ | Backed by Dubai Future District Fund [F]: MENA bridge |
| 14 | RET Ventures | US | Seed–A | [V] | ✓✓ (multifamily) | ~ | ✓ | ✓ | Backed Lula; owners as LPs |
| 15 | Camber Creek | US | Seed–A | [V] | ✓✓ | ~ | ✓ | ✓ | Real-estate-ops focus |
| 16 | Shadow Ventures ⚠ | Atlanta | Pre-seed/seed | [V] | ✓✓ | ~ | ✓ | ✓ | Backed Kairos: conflict |
| 17 | Moderne Ventures ⚠ | Chicago | Seed–A | [V] | ✓✓ | ✓ | ✓ | ✓ | Backed Kairos: conflict |
| 18 | Root Ventures | SF | Seed | [V] | ~ | ~ | ✓ | ✓✓ | Hardware-friendly seed |
| 19 | Brick & Mortar Ventures | SF | Seed–A | [V] | ✓ (construction) | ~ | ✓ | ✓ | Built environment |
| 20 | Munich Re Ventures | US/DE | Seed–growth | [V] | ~ | ✓✓ | ✓ | ✓ | HSB (Munich Re) is already in water warranties |
| 21 | State Farm Ventures | US | Strategic | [V] | ~ | ✓✓ | ✓ | ✓ | Backed Whisker Labs; later-stage strategic |
| 22 | Anthemis | London/NY | Seed–A | [V] | ~ | ✓✓ | ✓ | ~ | InsurTech specialist |
| 23 | **Foundamental** | Berlin | Pre-seed–A | [V] | ✓✓ (built env.) | ~ | ✓ | ✓ | Construction/built environment |
| 24 | Proptech1 Ventures | Berlin | Seed–A | [V] | ✓✓ | ~ | ✓ | ~ | DACH PropTech |
| 25 | Blackhorn Ventures | Europe/US | Seed–A | [V] | ✓ | ~ | ✓ | ✓ | Industrial/resource efficiency |
| 26 | Inven Capital ⚠ | Prague | Growth | — | ✓ | ~ | ✓ | ✓ | Co-led WINT Series D |
| 27 | BECO Capital | Dubai | Seed–A | [V] | ~ | ~ | ✓ | ~ | Leading GCC early-stage VC |
| 28 | Shorooq Partners | Abu Dhabi | Seed–A | [V] | ~ | ✓ | ✓ | ~ | Fintech/insurtech in GCC |
| 29 | Global Ventures | Dubai | Seed–A | [V] | ✓ | ✓ | ✓ | ~ | MENA |
| 30 | Hub71 (programme) | Abu Dhabi | Pre-seed | AED 250k cash SAFE + AED 250k in-kind [F] | — | — | — | — | Non-dilutive-heavy landing package |
| 31 | Antler | Singapore/global | Pre-seed | ~$100–250k [V] | ~ | ~ | ✓ | ~ | Team formation |
| 32 | Wavemaker Partners | Singapore | Seed | [V] | ✓ | ~ | ✓ | ~ | SEA PropTech |

**Warm-intro paths [I]:** Pi Labs and MetaProp run demo days and open calls. HouseMark and the Housing Technology conference are where social-housing tech buyers and investors meet. YC alumni in PropTech (Brickwise, CentralComs) may be adjacent but friendly.

---

## 27. Grants and non-dilutive funding

| Programme | Fit | Status | Realistic? |
|---|---|---|---|
| **SEIS/EIS** (UK tax relief for angels) | Very high (UK Ltd only) | Active [V current limits] | **Yes**, the biggest non-dilutive lever for UK pre-seed |
| Innovate UK Smart Grants | — | **Paused since Jan 2025** [F] | No |
| Innovate UK Growth Catalyst / thematic competitions | Medium | Running [F] | Maybe (AI feasibility studies) |
| SHED framework | Procurement route, not a grant | Active (£100m over 3 years) [F] | **Yes**: a route to sell |
| Local social housing quality funds (e.g. Greater Manchester) | Customer-side funding for sensors | Varies [V] | Yes, via customers |
| EU EIC Accelerator | Low at pre-seed | Active [V] | Not yet |
| Hub71 (UAE) | Medium if relocating | Active [F] | Only with a GCC plan |
| Dubai Future Foundation / DLD PropTech Sandbox | Medium (data access, regulators) | Active [F] | For the GCC phase |
| R&D tax credits (UK merged scheme) | High once spending | Active [V] | Yes, from year 1 |

---

## 28. YC strategy

**Facts:** the standard deal is **$500k**: $125k for 7% on a post-money SAFE plus $375k on an uncapped MFN SAFE [F]. There are four batches a year in San Francisco, in person [F/V] ([YC W26 summary](https://ycinsight.com/yc-w26)). YC does fund PropTech AI agents (Brickwise, CentralComs) [F].

**What Haven should look like at application [I]:**
- A **software product live with real customers' data**, not a sensor prototype.
- **≥2 social landlords** using it on real cases (paid pilots preferred; LOIs are weaker).
- **Metrics:** cases handled, % within Awaab deadlines before vs after, time-to-first-action, recurrence caught.
- **No hardware** in the demo except third-party sensors feeding in.

**Rejection triggers:** "OS for buildings" framing; hardware BOM slides; insurance-first with no insurer signed; no evidence of customer conversations; founders with no domain access.

**Strongest framing:** *"Landlords now have legal deadlines to fix dangerous homes. We're the system that makes sure every hazard gets fixed on time, and proves it."*

---

## 29. YC application (hypothetical; replace bracketed items with truth)

1. **What does your company make (≤50 chars)?** *Software that gets dangerous homes fixed on time.*
2. **Where do you live / where after YC?** *[City]. Company based in London (customers), with a US presence from 2027.*
3. **Explain what your company makes.** *UK social landlords now have legal deadlines (Awaab's Law) to investigate damp, mould, leaks and, from Nov 2026, fire and electrical hazards within days. Reports arrive through phone calls, emails, sensors and surveys and are tracked in spreadsheets. Haven turns every signal into a case with the legal clock running, triages it with AI, dispatches the landlord's contractor, verifies the fix and produces an evidence pack for the Ombudsman. Over time, each home gets a complete hazard-and-repair history.*
4. **Where are you based?** *[Truth.]*
5. **How far along?** *[e.g. Live with 2 housing associations covering 18,000 homes; 340 cases processed.]*
6. **How long working on this?** *[Truth.]*
7. **Users/customers?** *[e.g. 2 paying pilots, 3 in procurement.]*
8. **Revenue?** *[Truth; even £3k MRR matters.]*
9. **Other traction?** *[e.g. Pilot landlord's on-time rate for damp investigations rose from X% to Y%.]*
10. **Competitors?** *Sensor vendors (Aico HomeLINK, Switchee), repairs platforms (Plentific), housing management systems (NEC, MRI). They each see one part; none owns the hazard case end to end.*
11. **What do you understand that they don't?** *The bottleneck isn't detection; landlords already know about most hazards because tenants report them. The failure is tracking, evidence and follow-through across fragmented systems. The Ombudsman calls out "poor knowledge and information management". The record of response is the valuable asset, not the sensor.*
12. **How do you make money?** *Per-home annual subscription across the whole stock, plus a per-monitored-home add-on. ACV ≈ £100–200k for a 15k-home landlord.*
13. **Raised?** *[Truth.]*
14. **Fundraising?** *[Truth.]*
15. **Why this idea?** *[Founder story; must be specific.]*
16. **Unique insight?** *Regulation just turned building data from "nice to have" into legal evidence with deadlines, starting with 4.5m social homes. Whoever owns the hazard-to-fix record there can extend it to every rented home and, eventually, to insurers.*
17. **Why you?** *[Domain access, technical depth, unfair distribution. Without this, the application is weak.]*

---

## 30. Six-month execution plan

| Month | Product | Customers | Fundraising | Metrics |
|---|---|---|---|---|
| **0–1** | Mock-up; no code beyond a clickable prototype | **40 interviews** (section 37 lists who) | None | Interviews done; # landlords with acute pain |
| **1–2** | V0: intake + case clocks + evidence pack (CSV/email ingestion) | 5 design partners; 1 paid pilot signed (£5–15k) | Angels / SEIS if UK Ltd | LOIs, pilot £ |
| **2–4** | Integrate one sensor source (Aico or LoRaWAN) and one HMS export; LLM triage | 2–3 live pilots | Apply to YC (next batch) | Cases/week, on-time % |
| **4–6** | Verification flow; portfolio risk view; DPIA pack | Convert 1 pilot to annual; join SHED or a similar framework | YC interview / pre-seed close ($750k–$1.5m) | ARR, logo count |

## 31. Twelve-month plan
- **Months 6–9:** 5 paying landlords, ~50k homes on the platform, first framework listing; hire 2 engineers and 1 housing-sector salesperson (ex-housing association).
- **Months 9–12:** £300–600k ARR target [E]; publish a sector benchmark ("Awaab compliance index"); open US discovery (20 multifamily interviews); first portfolio-insurer conversation.

## 32. Three-year roadmap

| Stage | Timing | What |
|---|---|---|
| V0 | Months 0–3 | Hazard case engine (no sensors) |
| V1 | Months 3–9 | + Sensor integrations, AI triage, evidence packs |
| V2 | Months 9–18 | + Verification, recurrence detection, portfolio risk |
| V3 | Year 2 | US multifamily launch (water/leaks + habitability codes); dispatch adapters to US maintenance tools (Lula, AppFolio, Yardi) |
| V4 | Year 2–3 | Building Health Record export; golden-thread module for higher-risk buildings (UK) |
| V5 | Year 3 | Predictive risk models; portfolio insurer partnerships (Model H) |
| V6 | Year 4+ | Insurer prevention fees and underwriting data; certified auto-shutoff bundles via partners |
| V7 | Year 5+ | "Building OS" positioning becomes credible only now |

**Hiring:** founders + 2 engineers (year 1) → 8–12 people (year 2) → 25–40 (year 3). **Fundraising:** pre-seed (now) → seed $3–5m at ~£1m ARR → Series A $12–20m at $3–5m ARR with a US beachhead.

---

## 33. Biggest risks (failure modes)

| # | Failure mode | Prob. | Severity | Early warning | Mitigation |
|---|---|---|---|---|---|
| 1 | Landlords see it as "a feature of our HMS/Plentific" | High | High | Buyers ask "can NEC do this?" | Integrate deeply; be the cross-system layer; partner with HMS vendors |
| 2 | Aico adds case clocks and evidence packs | High | High | HomeLINK roadmap | Be hardware-agnostic; win on workflow and AI; move fast |
| 3 | Procurement too slow | High | High | Pilots stuck >6 months | SHED framework; under-threshold pilots |
| 4 | Social housing price ceiling too low | Medium | High | Pushback above £0.30/home/mo | US expansion sooner |
| 5 | Sensor data unreliable | Medium | Medium | High false-positive rate | Two-key rules; human triage |
| 6 | Tenant privacy backlash | Medium | High | Complaints, DPIA failures | Opt-in, minimal data, transparency |
| 7 | Insurers don't care | Medium | Medium | No pilot after 12 months | Don't depend on them before year 3 |
| 8 | US market too crowded | Medium | High | CAC > 2× ACV | Niche: habitability compliance + water |
| 9 | AI liability (missed hazard) | Low–Med | High | Near-misses | Human-in-the-loop; no autonomous closure |
| 10 | Founder–market fit gap | Medium | High | Can't get meetings | Hire or recruit a housing insider |
| 11 | Regulation diluted or delayed | Low | High | Government consultation | Diversify hazards; PRS extension |
| 12 | Contractors won't use the app | High | Medium | Low verification completion | Email/SMS-only flows |
| 13 | Data never becomes valuable | Medium | Medium | No insurer interest at 100k units | Keep core value in workflow |
| 14 | Incumbent HMS vendors bundle | Medium | High | NEC/MRI announcements | Partnerships; neutrality |
| 15 | Hardware creep | Medium | Medium | Roadmap pull | Kill criteria for HW work |
| 16 | Cybersecurity incident | Low | High | Pen-test findings | SOC 2 / Cyber Essentials Plus early |
| 17 | Over-customisation per landlord | High | Medium | Bespoke requests | Productised configuration |
| 18 | Founders split between UK and US too early | Medium | High | Divided pipeline | Sequence strictly |
| 19 | Pilots don't convert | Medium | High | <50% conversion | Pre-agree success criteria |
| 20 | Big Tech enters | Low | Medium | — | Irrelevant to regulated housing workflow |
| 21 | Siemens/Honeywell/JCI enter | Low | Low | — | Not their segment |
| 22 | Cash runs out before ARR | Medium | High | Burn > plan | Raise to the proof point (section 47) |
| 23 | Sales hires fail | Medium | Medium | Rep quota | Founder-led to £1m ARR |
| 24 | Disrepair lawyers use the data against the landlord | Medium | Medium | Customer fear | Data governance; landlord controls disclosure |
| 25 | Misclassification of hazard severity | Medium | High | Audit misses | Conservative defaults |
| 26 | Unions or works councils resist (EU) | Low | Medium | DE pilots | Later markets |
| 27 | GCC distraction | Medium | Medium | Dubai pilot eats a founder | Paid only, after UK proof |
| 28 | Churn when the regulatory focus fades | Low–Med | Medium | Usage drops | Broaden to full repairs intelligence |
| 29 | Customers only buy after incidents | Medium | Medium | Pipeline spikes after news | Target landlords already in scrutiny |
| 30 | Unit economics fail in the US | Medium | High | ACV < $30/unit/yr | Bundle monitoring, insurer co-funding |

---

## 34. Kill criteria (decide in advance)

1. **After 40 interviews**, fewer than 8 landlords describe the hazard-tracking pain unprompted as a top-3 problem → **pivot the wedge.**
2. **By month 6**, zero paid pilots (any amount) → stop UK social housing.
3. **By month 9**, pilot customers won't pay ≥£0.30/home/month → test the US earlier or reframe.
4. **By month 12**, <£200k ARR, or <2 renewals committed → re-evaluate.
5. If >30% of engineering time goes to hardware or bespoke work → stop.

---

## 35. Bull / base / bear scenarios

**Scenario 1: Haven fails (≈55–65%) [I].** It builds a sensor dashboard that duplicates Aico/Switchee; landlords say "nice, but our HMS will add this"; procurement drags; the founders split across the UK, Dubai and the US; the money runs out at ~£150k ARR.

**Scenario 2: $50–200m company (≈25–35%) [I].** It becomes the standard hazard-compliance layer for 20–40% of UK social housing (1–2m homes) plus PRS agents, at ~£10–15m ARR. It expands to Ireland and the Netherlands, then is acquired by an HMS vendor, Plentific, an insurer or Ei/Aico.

**Scenario 3: $1B+ (≈5–10%) [I].** What must happen:
1. UK proof by year 2 (≥500k homes, ≥£4m ARR, measurable on-time and recurrence improvements).
2. A US multifamily beachhead (habitability and water) reaching ≥1.5–2m units at ~$4–5/unit/month by year 5–6 → ≈$100m ARR. For reference, SmartRent took ~8 years to reach 870k units and $61.6m ARR [F].
3. The longitudinal record becomes an insurer asset: portfolio insurers price on it (Model H→F), creating a second revenue line and lock-in.
4. Optional: an MGA for landlord portfolios once loss data proves lift.

**The assumptions that separate the scenarios:** price per home; US go-to-market efficiency; whether the record measurably predicts losses; whether HMS incumbents stay neutral.

---

## 36. Final recommendation

**A. Real painful problem?** Yes. Water is the largest predictable loss in every market (US $15.4k average, 1 in 67 homes; DE €4.9bn; ES €2.0bn; UK £1.04bn). UK landlords now face legal clocks on hazards.
**B. Who feels it most?** UK social landlords (legal plus reputational pain) and US multifamily operators (insurance pain).
**C. Who pays?** Landlords and operators first; insurers later.
**D. Why now?** Awaab's Law (2025/26), golden thread, EPBD logbooks, insurer-funded device precedent (Ting 2m+), and LLMs for record structuring.
**E. Why unsolved?** Split incentives, hardware breadth, false positives, no forcing function and unstructured records (section 12).
**F. Strongest wedge?** A hardware-agnostic hazard case and evidence engine for social landlords.
**G. Country?** England.
**H. Incorporate?** Delaware C-corp + UK Ltd subsidiary (or a UK Ltd first for SEIS, then flip; take legal advice).
**I. Raise?** YC + UK PropTech funds (Pi Labs, Concrete) + SEIS angels.
**J. V1?** Intake → AI triage → legal clock → dispatch adapter → verification → evidence pack → per-home timeline.
**K. Don't build:** your own sensors, valves, gateways, a marketplace, insurance products, fire/gas/electrical control, a D2C app, or a "digital twin".
**L. Strongest AI?** Structuring messy repair and complaint history into a hazard record, plus triage.
**M. Automatic intervention?** Water: yes, through certified local valves with policies. Gas: only through certified interlocks. Electrical and fire: never from Haven.
**N. Strongest moat?** Longitudinal hazard-to-repair outcomes per home, plus deep integrations into HMS and repairs systems, plus landlord-responsiveness data for insurers.
**O. $1B+?** Plausible only via the UK proof → US multifamily → insurer-data path. Probability is low (5–10%). The mechanism is explicit in section 35.

### One-sentence company
**"Haven makes sure every dangerous problem in a rented home gets fixed on time, and proves it."**

### 30-second pitch
*"Since October 2025, UK social landlords have had legal deadlines to fix damp, mould and dangerous hazards, and from November 2026 that includes fire and electrical. But reports arrive by phone, email, sensors and surveys, and get tracked in spreadsheets. 40% of Ombudsman compensation last year was for leaks, damp and mould. Haven turns every signal into a case with the legal clock running, triages it with AI, dispatches the contractor, verifies the fix and builds a permanent hazard history for every home. We're live with [X] landlords covering [Y] homes."*

### 2-minute pitch
Add these beats to the 30-second version:
1. **Size:** £10bn/yr spent on social housing repairs; 4.5m homes.
2. **Why existing tools fail:** sensors stop at the alert; repairs tools start at the work order; nobody owns the case.
3. **Traction:** real metrics.
4. **Expansion:** PRS when Awaab extends; US multifamily, where water damage averages $15.4k per claim and owners face premium hikes.
5. **Moat:** the hazard-to-repair record, which insurers will eventually price on.
6. **Ask:** $[X] to reach [proof point].

---

## 37. First 100 customers

**Targets:**
- **Tier 1 (first 10):** housing associations with 3k–30k homes that have had Ombudsman severe-maladministration findings or RSH C3/C4 consumer gradings. These are published, so build the list from Ombudsman decisions and RSH judgements.
- **Tier 2 (next 40):** remaining mid-size HAs and stock-holding councils.
- **Tier 3 (next 50):** BTR operators, large letting agents (PRS), ALMOs; then the first US multifamily operators.

**Outreach message (example):**
> *Subject: Awaab's Law clocks across [HA name]'s 12,000 homes*
> *Hi [Name], we're building a tool that tracks every damp, mould and leak report against the Awaab's Law deadlines and produces an evidence pack automatically. We're running 3 free-to-cheap, 90-day pilots with mid-size landlords. Could I show you a 15-minute demo using a sample of your anonymised repairs data?*

**Pilot offer:** 90 days, £5–15k (paid, deliberately), 1–3k homes or the full stock in read-only mode. Pre-agreed success criteria (section 38). Converts to annual at the list price minus a design-partner discount.

**Contract:** an under-threshold direct award, or a SHED call-off; a DPIA template supplied by Haven; a data processing agreement.

---

## 38. Pilot design

- **Scope:** one landlord; full stock read-only for case tracking (repairs data export), plus **100–300 high-risk homes** with environmental sensors (where the landlord already owns Aico/Switchee, integrate rather than install).
- **Duration:** 90 days.
- **Metrics:** % of hazard cases investigated within 10 working days (baseline vs pilot); time-to-first-action; repeat hazards caught; officer hours per case; evidence-pack completeness; sensor-flagged homes with no prior tenant report.
- **Success:** ≥20% improvement in the on-time rate, or ≥30% fewer officer hours per case, **and** a written intent to buy.
- **YC evidence:** before/after charts plus a named customer quote.

---

## 39. Metrics that matter (from day one)

1. Homes on platform (contracted).
2. Active hazard cases per month.
3. **On-time rate against statutory clocks.**
4. Median time-to-first-action.
5. Recurrence rate (same hazard, same home, within 12 months).
6. Sensor alert precision (true-positive rate).
7. Evidence-pack completeness.
8. ARR and net revenue retention.
9. Pilot-to-paid conversion.
10. Sales cycle length.
11. Gross margin.
12. CAC payback.

---

## 40. Interview plan (non-leading questions)

### Property managers / social landlords (50)
1. Walk me through the last damp or mould report you received, from first contact to closure.
2. How did you first hear about it?
3. Who logged it, and where?
4. How long until someone visited?
5. What happened next?
6. How did you decide how serious it was?
7. Which systems did the information pass through?
8. Where do photos and surveyor notes end up?
9. How do you know today whether a case is on track against Awaab's deadlines?
10. Show me the report your board sees on damp and mould.
11. How was that report produced last month, and how long did it take?
12. Tell me about the last Ombudsman case you lost. What evidence was missing?
13. How much compensation did you pay last year for damp/mould/leaks?
14. How many disrepair claims are open? What do they cost to defend?
15. Tell me about a case where the same problem came back.
16. How did you find out it had recurred?
17. How do contractors report job completion?
18. How do you verify a repair actually fixed the cause?
19. What happens when a tenant reports through multiple channels?
20. Which hazards worry you most for Phase 2 (fire, electrical, excess cold)?
21. What are you doing now to prepare for Phase 2?
22. Who in your organisation owns Awaab's Law compliance?
23. What tools have you bought for damp and mould since 2022?
24. Which of them are still used weekly?
25. Why did you stop using any of them?
26. If you have sensors installed, what happens when one alerts?
27. Who looks at sensor dashboards, and how often?
28. What fraction of sensor alerts lead to action?
29. How do you handle tenants who refuse sensors or access?
30. What does your DPO say about environmental sensor data?
31. What's your stock condition data like? When was it last updated?
32. How do you prioritise planned versus responsive repairs?
33. What was your responsive repairs spend last year?
34. How many repairs officers and case handlers do you employ?
35. Which part of their day is most wasted?
36. What spreadsheets exist outside your main systems?
37. How do you prepare for a regulator inspection?
38. What did RSH ask for last time?
39. Which frameworks do you buy technology through?
40. What was the last software purchase, and how long did it take?
41. Who signed it off?
42. What budget line did it come from?
43. What would have made it faster?
44. How do you evaluate a pilot?
45. Tell me about a pilot that didn't convert. Why?
46. What does your HMS vendor say it will add for Awaab's Law?
47. How do you share information with your insurer?
48. Have insurers ever asked about your damp/leak processes?
49. If you could see one number every morning, what would it be?
50. Who else should I talk to?

### Insurers (30)
1. Walk me through your last large escape-of-water claim in a residential portfolio.
2. How long between the leak starting and notification?
3. What data did you have at underwriting for that property?
4. What did you wish you'd known?
5. How do you price landlord portfolios today?
6. Which variables actually move the price?
7. Do you capture anything about maintenance quality?
8. How do you assess a landlord's responsiveness?
9. What prevention programmes have you run?
10. What were the take-up rates?
11. What happened to engagement after 6 and 12 months?
12. How did you measure the ROI?
13. Who internally owned the programme?
14. Why did any programme stop?
15. How do you subsidise devices, and through which budget?
16. What evidence would make you change a premium?
17. How long does it take to change a rating factor?
18. What are your data-sharing constraints?
19. How do you handle consent for tenant-linked data?
20. Which vendors do you currently work with on prevention?
21. What did LeakBot or similar teach you?
22. What's your claims-handling cost per escape-of-water claim?
23. How much is lost to delayed notification?
24. How do you choose restoration contractors?
25. What do you do with repair documentation after a claim?
26. Would a verified repair history change subrogation or disputes?
27. How do brokers influence prevention adoption?
28. Which partners have you onboarded fastest, and why?
29. What does procurement require from a startup?
30. Who else should I speak to?

### Facility managers (30)
1. Tell me about the last unplanned outage or leak in a building you manage.
2. How did you find out?
3. Who responded, and how long did it take?
4. What did it cost (labour, parts, downtime)?
5. Where is the record of that incident now?
6. How do technicians get history before a visit?
7. Which systems do you use (CAFM, BMS)?
8. Which data do you re-enter manually?
9. How are PPM tasks scheduled and evidenced?
10. How do you prove compliance to clients?
11. What happens when an audit finds a gap?
12. What's your SLA structure and penalty exposure?
13. How do you subcontract specialist trades?
14. How do you verify subcontractor work?
15. What sensors already exist in your buildings?
16. Who looks at BMS alarms, and how many are false?
17. What alarms do you ignore?
18. What would you automate first?
19. Tell me about the last tender you lost or won.
20. What do clients ask for that you can't provide?
21. How do you price technology into contracts?
22. Who decides on new software?
23. How long are your contracts?
24. What is your margin pressure like?
25. How do you handle handover from developers?
26. What information is missing at handover?
27. How do fire-system contractors report?
28. How do you work with Civil Defence (UAE) or fire authorities?
29. What would you need to see to try a new tool?
30. Who else should I talk to?

### Building owners (30)
1. What was your most expensive building incident in the last two years?
2. How was it discovered?
3. Who managed the response?
4. What did it cost in total, including insurance?
5. How did your premium change afterwards?
6. What records exist of maintenance on your building?
7. How do you know your managing agent is doing a good job?
8. What reporting do you get?
9. What would you change about it?
10. How do you budget for repairs?
11. How do you decide on capex replacements?
12. Tell me about a recurring problem.
13. How do you handle tenant complaints about conditions?
14. Have you faced legal claims about disrepair?
15. What sensors or smart systems have you installed? Why?
16. Which of them still work?
17. Who maintains them?
18. What did they cost?
19. Did any insurer ask about them?
20. Did you get a discount? How much?
21. What would make you install more?
22. What would make you remove them?
23. How do you handle data privacy with tenants?
24. When you sold or bought a building, what documentation changed hands?
25. What did you wish you'd had?
26. How do you compare buildings across your portfolio?
27. Who decides on technology purchases?
28. How long did the last purchase take?
29. What's your biggest operational headache this year?
30. Who else should I talk to?

### Contractors (20)
1. Walk me through your last leak or damp job for a landlord.
2. How did you receive the job?
3. What information did you have before arriving?
4. What was missing?
5. How often do you find the root cause differs from the report?
6. How do you report completion?
7. How many systems or portals do you use per client?
8. How long does admin take per job?
9. How do you take and send photos?
10. How often are you called back for the same problem?
11. Who decides if a repair is complete?
12. How do you get paid, and how long does it take?
13. What causes disputes?
14. What certifications do clients ask you to prove?
15. How do you keep those current?
16. Which client is easiest to work with? Why?
17. Which tools have you been forced to adopt?
18. Which ones did you stop using?
19. Would you use a tool that gives you building history? What would it need?
20. Who else should I talk to?

### Homeowners (20)
1. Tell me about the last water leak in your home.
2. How did you discover it?
3. How long had it been happening?
4. What did you do first?
5. Who fixed it? How did you find them?
6. What did it cost?
7. Did you claim on insurance? Why or why not?
8. How did the claim go?
9. Do you know where your water stop tap is?
10. What devices do you have for safety (smoke, CO, leak)?
11. Who installed them?
12. Do you get alerts? What do you do when you get one?
13. Have you had false alarms? What happened?
14. Have you ever disabled a device?
15. Where do you keep repair receipts and warranties?
16. When you bought the home, what history did you receive?
17. What would you have liked to know?
18. Has an insurer offered you any device? Did you take it?
19. What did you pay for home safety tech last year?
20. What would make you pay for monitoring?

---

## 41. YC interview simulation (30 hard questions)

| # | Question | Weak answer | Evidence needed | Strong answer contains |
|---|---|---|---|---|
| 1 | What do you do, in one sentence? | "Building OS" | — | "Get dangerous homes fixed on time and prove it" |
| 2 | Who's the customer? | "Landlords, insurers, homeowners…" | Named customers | One segment, one buyer title |
| 3 | How many customers pay? | "We're talking to many" | Contracts | A number and £ |
| 4 | Why would they switch from NEC/Plentific? | "We're better" | Interviews, pilot data | A specific gap (cross-system clock and evidence) |
| 5 | Isn't this a feature? | "No" | Integration depth | Why HMS vendors structurally won't build it (single-system bias) |
| 6 | Why does Aico not crush you? | "They're hardware" | Customer quotes | Hardware-agnostic, workflow-owned, already integrated with Aico |
| 7 | How big is this? | "$X trillion PropTech" | Bottom-up maths | UK £45–80m → US $0.75–1.5bn → insurers |
| 8 | Why not start in the US? | "UK is easier" | Regulation evidence | The statutory clock as forcing function, plus the US plan |
| 9 | What's the sales cycle? | "Short" | Pilot timelines | Real days, with procurement route |
| 10 | What do you charge? | "TBD" | Signed pricing | £/home/month and ACV |
| 11 | Why will they pay that? | "ROI" | Pain economics | Compensation, disrepair, officer hours |
| 12 | What's the AI actually doing? | "Machine learning" | Demo | Structuring records, triage, recurrence |
| 13 | What if the AI misses a hazard? | "It won't" | Design | Human-in-the-loop; conservative defaults |
| 14 | Do you build hardware? | "Yes, a hub" | — | "No, we integrate. Here's why" |
| 15 | What's the moat? | "Data" | Data volumes | Longitudinal outcomes + integrations |
| 16 | Network effects? | "Yes, AI improves" | — | Honest: scale economies, not network effects |
| 17 | Insurers? | "They'll pay us" | Insurer LOIs | Later; Model H first |
| 18 | Biggest risk? | "Competition" | — | Procurement speed; pricing ceiling |
| 19 | What did you learn from customers that surprised you? | Generic | Interviews | A specific, non-obvious insight |
| 20 | Why you? | "Passion" | Background | Domain access, a technical edge, a shipped product |
| 21 | How do you get the next 10 customers? | "Sales team" | Pipeline | Named list, channel, framework |
| 22 | What does the regulator think? | "Don't know" | Conversations | Ombudsman reports aligned |
| 23 | Privacy? | "Encrypted" | DPIA | Opt-in, DPIA template, minimal data |
| 24 | What happens if Awaab's Law is weakened? | "It won't be" | — | Broader repairs value; PRS extension |
| 25 | Unit economics? | "Great" | Model | GM, CAC, payback figures |
| 26 | How fast are you shipping? | "Fast" | Changelog | Weekly releases, customer-driven |
| 27 | What's your US plan? | "Expand" | US interviews | Segment, product delta, timing |
| 28 | What would make you quit? | "Never" | — | Explicit kill criteria |
| 29 | How much are you raising, and for what? | "As much as possible" | Plan | Amount → milestone → next round |
| 30 | Why now? | "AI" | Regulation, data | Awaab + golden thread + LLM record structuring |

---

## 42. Competitive matrix

| | Monitoring | AI | Fire | Gas | Elec | Water | HVAC | Auto-intervene | Marketplace | Maint. records | Building history | Insurance | Predictive | PM workflow | Hardware | Software | API | Twin |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **Haven V1 (proposed)** | Via partners | ✓✓ | Read-only (Phase 2 cases) | Cases only | Cases only | ✓ | Env. | ✗ | ✗ (adapters) | ✓✓ | ✓✓ | Later | Later | ✓✓ | ✗ | ✓✓ | ✓ | ✗ |
| Aico HomeLINK | ✓ | ✓ | ✓ | CO | ✗ | ~ | Env. | ✗ | ✗ | ~ | ~ | ✗ | ~ | ~ | ✓ | ✓ | ~ | ✗ |
| Switchee | ✓ | ✓ | ✗ | ✗ | ✗ | ✗ | ✓ | Heating | ✗ | ~ | ~ | ✗ | ~ | ~ | ✓ | ✓ | ~ | ✗ |
| Plentific | ✗ | ~ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✓✓ | ✓✓ | ✓ | ✗ | ✗ | ✓✓ | ✗ | ✓ | ✓ | ✗ |
| LeakBot | ✓ | ✓ | ✗ | ✗ | ✗ | ✓✓ | ✗ | ✗ | ✓ (plumbers) | ~ | ✗ | ✓✓ | ~ | ✗ | ✓ | ✓ | ~ | ✗ |
| Ting | ✓ | ✓ | ~ | ✗ | ✓✓ | ✗ | ✗ | ✗ | ✓ (electricians) | ~ | ✗ | ✓✓ | ✓ | ✗ | ✓ | ✓ | ~ | ✗ |
| SmartRent | ✓ | ~ | ✗ | ✗ | ✗ | ✓ | ✓ | ~ | ✗ | ~ | ~ | ✗ | ~ | ✓ | ✓ | ✓ | ✓ | ✗ |
| WINT | ✓ | ✓✓ | ✗ | ✗ | ✗ | ✓✓ | ✗ | ✓ | ✗ | ~ | ~ | ✓ | ✓ | ✗ | ✓ | ✓ | ✓ | ✗ |
| Lula / Latchel | ✗ | ✓ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✓✓ | ✓ | ~ | ✗ | ✗ | ✓✓ | ✗ | ✓ | ✓ | ✗ |
| Brickwise (YC) | ✗ | ✓✓ | ✗ | ✗ | ✗ | ✗ | ✗ | ✗ | ✓ | ✓ | ~ | ✗ | ✗ | ✓ | ✗ | ✓ | ? | ✗ |

**Is Haven differentiated?** Only as **the regulator-grade hazard case layer across systems**. As a multi-sensor monitoring platform, it is **not** differentiated. That is why the product was redesigned above.

---

## 43. Willingness-to-pay test (estimates; validate in interviews)

| Customer | Current spend reference | Minimum viable | Likely | High-end enterprise |
|---|---|---|---|---|
| UK social landlord (platform) | £2,200/home/yr R&M [E from £10bn/4.5m]; Ombudsman average £947/upheld case [F] | £0.30/home/mo | £0.50–£0.90 | £1.20 |
| UK social landlord (monitoring add-on) | Switchee/Aico pricing [V] | £1.50/home/mo | £2–£4 | £5 |
| US multifamily | SmartRent ≈$5.90/unit/mo ARR [E]; Vendoroo from $3/door [F] | $2/unit/mo | $3–$6 | $8 |
| Insurer prevention fee | LeakBot ROI claims [C] | $5/policy/yr | $10–$20 | $40 (high value) |
| Dubai FM / developer | Hassantuk AED 237/mo per villa (fire only) [F] | AED 10/unit/mo | AED 15–25 | AED 40 |

---

## 44. Build vs buy

| Component | Build | Buy | Integrate | Partner |
|---|---|---|---|---|
| Case engine / clocks | ✓ | | | |
| AI triage / record structuring | ✓ (on foundation models) | | | |
| Evidence store / timeline | ✓ | | | |
| Sensors | | | ✓ | |
| Gateway | | ✓ | | |
| Connectivity | | ✓ | | |
| Shutoff valves | | | | ✓ |
| Electrical monitoring | | | | ✓ |
| Fire monitoring | | | ✓ (read-only) | |
| Payments | | ✓ (Stripe) | | |
| Contractor network | | | ✓ (adapters) | ✓ (US later) |
| Insurance APIs | | | | ✓ (year 3+) |
| HMS connectors | ✓ | | ✓ | |

---

## 45. Company structure
- **Parent:** Delaware C-corp (YC standard) [I].
- **Operating:** a UK Ltd for contracts, employees and R&D tax credits.
- **IP:** held by the parent, licensed to subsidiaries.
- **Hardware:** none in years 0–2.
- **Engineering:** London (plus remote).
- **Sales:** London (UK), then a US hub (likely NY/Atlanta/Dallas multifamily centres [I]) from year 2.
- **Trade-off:** a Delaware parent gives up SEIS/EIS. If you raise UK angels before YC, start as a UK Ltd and flip later (legal and tax advice required).

---

## 46. YC timeline (working backwards)

YC runs four batches a year; check [ycombinator.com/apply](https://www.ycombinator.com/apply) for the exact next deadline. Assume the **application is due around February 2027** for a spring/summer batch [V].

| When | Deliverable |
|---|---|
| **Week 1** | 15 interviews booked; target list of 60 landlords (built from Ombudsman and RSH publications) |
| **Week 2** | 15 interviews done; clickable prototype; pain-economics template |
| **Week 3** | 30 interviews; 5 design-partner commitments |
| **Month 1** | 40 interviews; **1 paid pilot signed**; V0 build started |
| **Month 2** | V0 live on one landlord's anonymised data; DPIA pack |
| **Month 3** | 2–3 live pilots; first sensor integration; **submit the YC application** if the deadline falls here |
| **Month 4** | First before/after metrics; one pilot converts to annual |
| **Month 5** | 3–5 paying customers; framework listing; pre-seed conversations |
| **Month 6** | YC interview / pre-seed close |

**Evidence by application time:** ≥2 paying landlords, ≥10k homes on the platform, ≥200 cases processed, one before/after metric, one customer quote.

---

## 47. Pre-seed amounts

| Raise | Buys | Proof point reached |
|---|---|---|
| $250k | 9–12 months for 2 founders | V1 + 2–3 paid pilots |
| **$500k (YC standard)** | 12–15 months, 1–2 hires | 5 paying customers; ~£300k ARR |
| **$1–1.5m** | 18 months, 3–4 hires | £500k–£1m ARR; US discovery; seed-ready |
| $2m | 24 months | Same as above plus a US pilot; risk of over-raising before PMF |

**Recommendation:** **$750k–$1.5m** (YC + a small pre-seed), aimed at **£500k ARR, 5–8 landlords, ≥50k homes and a published on-time improvement.** That is what seed investors will need to see.

---

## 48. Product demo (first prototype)

| Step | Real or simulated in V0 |
|---|---|
| 1. Building connected | **Real** (landlord's anonymised repairs export + one sensor feed) |
| 2. Normal status | Real |
| 3. Abnormal event (humidity spike + tenant WhatsApp photo) | Sensor real; tenant message can be simulated |
| 4. AI detects it | Real (classifier on photo + text + readings) |
| 5. AI explains it ("Likely condensation mould; 2 prior reports in 14 months; vulnerable occupant flag") | Real (LLM over the record) |
| 6. Alert with the Awaab clock running | Real |
| 7. Recommended action | Real |
| 8. Contractor dispatched | Real email/API to a test contractor |
| 9. Repair recorded (photos, readings) | Simulated contractor upload |
| 10. Building history updated + Ombudsman evidence pack PDF | **Real** |

**The 60-second YC video shows:** steps 3 → 6 → 10, with the case clock running throughout.

---

## 49. Contradictory evidence (what argues that Haven is a bad business)

Prominently reported, as requested:

1. **LeakBot's revenue (£3.9m) after years of insurer distribution** shows that proven loss prevention still sells slowly to insurers.
2. **SmartRent: revenue −13% in 2025** and a shift away from hardware. Smart-building hardware platforms struggle even at 870k units.
3. **Comcast divested Notion** because "insurance wasn't core".
4. **Hippo's free sensors** didn't protect its loss ratio from weather losses.
5. **Moen Flo users report false alarms and nuisance shutoffs**, the classic auto-intervention failure.
6. **Switchee and Aico already sell to social housing**, so the "untouched market" story is false.
7. **Social housing budgets are stretched**, even as repairs spending hits records (some of that is regulatory remediation, not discretionary spend).
8. **UK social housing alone is ≈£45–80m SAM.** Insufficient on its own for venture outcomes.
9. **Damp/mould sensor evidence is mostly pilots and social-value studies** (e.g. a "£2.68 social value per £1" claim [C]), not hard cash-ROI trials.
10. **Insurer discounts of 5–15% rarely pay for the hardware**, which weakens the D2C insurance pitch.

**Net:** this evidence kills the original framing (hardware-led, insurance-led, multi-hazard OS). It does **not** kill the workflow-led, regulation-driven wedge. In fact it argues *for* it.

---

## Sources (primary or reputable, as cited inline)
- Triple-I homeowners facts: https://www.iii.org/fact-statistic/facts-statistics-homeowners-and-renters-insurance
- ABI 2024 property claims: https://www.abi.org.uk/news/news-articles/2025/2/more-action-needed-to-protect-properties-as-adverse-weather-takes-record-toll-on-insurance-claims-in-2024/
- Escape of water £1.04bn (ABI via LeakSafe/Aviva): https://leaksafe.com/articles/the-insurance-win-win-assessing-the-benefits-of-water-leak-detection/
- GDV Leitungswasser 2024: https://www.presseportal.de/pm/112681/6153291
- France Assureurs habitation 2023: https://www.franceassureurs.fr/nos-chiffres-cles/assurance-de-dommages-et-responsabilite/lassurance-habitation-en-2023/
- UNESPA siniestros 2024: https://www.unespa.es/notasdeprensa/siniestros-inmuebles-asegurados-datos-2024/
- NFPA home structure fires (Aug 2025): https://content.nfpa.org/-/media/Project/Storefront/Catalog/Files/Research/NFPA-Research/Building-and-life-safety/oshomes.pdf
- State Farm / Ting: https://newsroom.statefarm.com/state-farm-expands-ting-fire-safety-program-to-2-million-homes/
- Ondo / LeakBot FY25: https://www.voxmarkets.com/articles/ondo-insurtech-reports-70-revenue-growth-for-fy25-secures-major-us-contract-with-liberty-mutual-5ea9a25
- LeakBot insurer claims: https://leakbot.io/for-insurers/success-stories/
- SmartRent FY2025: https://investors.smartrent.com/news/news-details/2026/SmartRent-Reports-Fourth-Quarter-and-Full-Year-2025-Financial-Results/default.aspx
- Kairos profile: https://shadow.vc/investments/kairos
- WINT Series D: https://dealroom.co/news/149717-wint-raises-36m-series-d-to-scale-ai-water-intelligence/
- Awaab's Law (Shelter): https://england.shelter.org.uk/professional_resources/news_and_updates/how_awaabs_law_changes_the_rules_on_hazards_in_social_housing
- Awaab's Law Phase 2: https://federationofdamp.co.uk/awaabs-law-phase-2/
- Renters' Rights Act / PRS: https://www.burges-salmon.com/articles/102mggs/the-renters-rights-act-2025-awaabs-law-epc-level-c-and-the-decent-homes-stan/
- RSH stock statistics: https://www.gov.uk/government/news/rsh-publishes-annual-statistics-on-stocks-and-rents-in-the-social-housing-sector
- RSH 2025 Global Accounts: https://www.gov.uk/government/news/regulator-of-social-housing-2025-global-accounts-published
- Housing Ombudsman Annual Complaints Review 2024-25: https://www.housing-ombudsman.org.uk/annual-complaint-review-reports/annual-complaints-review-2024-25/
- Golden thread (GOV.UK): https://www.gov.uk/guidance/keeping-information-about-a-higher-risk-building-the-golden-thread
- EPBD (BPIE): https://www.bpie.eu/wp-content/uploads/2024/04/082_BRIEF_The-revised-EPBD-%E2%80%93-decrypted_08.pdf
- Heizkostenverordnung (ista): https://www.ista.com/de/gesetze-und-verordnungen/heizkostenverordnung/
- VDIV Branchenbarometer 2025: https://vdiv.de/presse/details/vdiv-deutschland-veroeffentlicht-branchenbarometer-2025-immobilienverwaltungen-zwischen-wachstum-transformation-und-fachkraeftemangel
- Switchee funding: https://tech.eu/2024/07/10/switchee-granted-ps5m-to-tackle-mould-in-british-social-housing/
- Switchee SHED framework: https://switchee.com/news/social-housing-emerging-disruptors-framework/
- Aico West Dunbartonshire: https://www.aico.co.uk/news/west-dunbartonshire-council-to-deploy-aicos-homelink-environmental-sensors-across-10000-homes/
- LOTI damp/mould data guidance: https://loti.london/wp-content/uploads/2024/09/Guidance-on-the-drivers-foundations-and-data-protection-considerations-for-damp-mould-related-data-projects.pdf
- Plentific: https://thenegotiator.co.uk/news/property-management-proptech-raises-72-million-for-global-expansion/
- Lula Series A: https://startlandnews.com/2025/02/lula-series-a-round/
- Latchel: https://www.prnewswire.com/news-releases/latchel-closes-16-7-million-to-enhance-resident-services-and-maintenance-workflow-301593940.html
- YC housing/proptech companies: https://www.ycombinator.com/companies/industry/housing-and-real-estate
- Brickwise (YC): https://www.ycombinator.com/launches/Om2-brickwise-ai-property-manager
- CentralComs (YC): https://www.ycombinator.com/companies/centralcoms
- YC deal summary: https://ycinsight.com/yc-w26
- Hassantuk: https://www.thenationalnews.com/uae/2024/01/19/dubai-civil-defence-expects-hassantuk-fire-alarm-system-in-all-villas-by-end-of-2024/ and https://gulfnews.com/uae/government/centralised-fire-alert-system-mandatory-for-all-buildings-soon-1.2290527
- Dubai Marina Pinnacle fire (2025): https://www.thenationalnews.com/news/uae/2025/06/14/all-3820-residents-reported-to-be-safe-in-dubai-marina-fire/
- UAE home insurance penetration: https://www.thenationalnews.com/business/money/only-11-of-uae-residents-have-home-contents-insurance-survey-says-1.720705
- Mollak: https://mollak.dubailand.gov.ae/publicpages/about-us.html
- UAE FM market (Mordor): https://www.mordorintelligence.com/industry-reports/uae-facility-management-market
- UAE PDPL status: https://www.dlapiperdataprotection.com/countries/uae-general/law.html
- Hub71: https://www.hub71.com/i-am-a-startup
- DFF/DLD PropTech sandbox: https://www.dubaifuture.ae/latest-news/dubai-future-foundation-dubai-land-department-partner-to-drive-proptech-innovation/
- MetaProp + Dubai Future District Fund: https://www.zawya.com/en/press-release/government-news/dubai-future-district-fund-backs-metaprop-to-anchor-early-stage-proptech-innovation-phj2dzvu
- Notion → Pepper: https://staceyoniot.com/pepper-acquires-notion-for-connected-insurance-play/
- Hippo / ADT: https://newsroom.adt.com/corporate-news/adt-and-hippo-partner-add-professionally-installed-and-monitored
- Flo app reviews: https://apps.apple.com/us/app/flo-by-moen/id1114650234?see-all=reviews&platform=iphone
- Arbor multifamily households: https://arbor.com/blog/multifamily-households-reach-a-record-high/
- Innovate UK Smart Grants status: https://www.krestonreeves.com/news/whats-next-for-uk-smart-grants/
- Pi Labs / Concrete VC cheque ranges: https://www.ellty.com/investors/london-proptech-investors
- Canada water damage: https://money.ca/insurance/home-insurance/water-damage-leading-claim-home-insurance-canada
