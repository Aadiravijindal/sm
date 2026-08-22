# StudentOS

An AI operating system for a student's time, commitments, classes and learning.

The premise is that **plans fail**. You sleep through a 9am. A friend drags you out.
A professor cancels. An assignment takes four hours instead of thirty minutes.
StudentOS assumes all of that, and rebuilds the schedule around what actually
happened rather than asking you to repair a timetable by hand.

> Other productivity apps help you follow a plan.
> This one helps you live when the plan inevitably breaks.

---

## Running it

Open `StudentOS.xcodeproj` in Xcode 16 or later and run on an iOS 17+ simulator
or device. There is no package manager step, no CocoaPods, no server: the app is
one target with no third-party dependencies.

The project uses Xcode's synchronised file-system groups, so files added to
`StudentOS/` on disk are picked up without touching the project file.

**Nothing is required to make the app work.** With no API key and no network it
runs entirely on device: the scheduler, the natural-language parser, lecture
transcription (Apple's on-device recogniser), lecture analysis, quiz generation
and answer marking all have real local implementations. A cloud model, if you add
one in Settings → AI, makes the summaries and conversation better — it is not
what makes the product function.

---

## The architectural spine: PLAN vs REALITY

The most important decision in the codebase is that **what you intended** and
**what happened** are separate stores.

```
Preferences ─┐
Courses      │
Events       ├──▶ PlanningContext ──▶ SchedulerEngine ──▶ DayPlan (blocks)
Work items   │         ▲                                        │
Reviews     ─┘         │                                        ▼
                       │                                    you live it
                  BehaviourLearner ◀── RealityEntry ◀───────────┘
```

`ScheduleBlock`s are the plan. `RealityEntry`s are the truth. `BehaviourLearner`
compares them and updates the model of *you* — your estimation bias, your focus
curve, your follow-through by time of day. That comparison is where the app's
memory and its moat come from.

---

## How the scheduler works

Everything schedulable — a lecture, a gym session, dinner with a friend, a
half-finished compiler assignment — reduces to a `ConstraintSet`
(`Models/Constraints.swift`). The solver never sees "an event" or "a task".

| Field | Why it exists |
|---|---|
| `flexibility` | `fixed` / `flexible` / `soft`. The field that stops the AI moving your exam. |
| `importance` | Does this matter — kept deliberately separate from urgency. |
| `deadline`, `earliestStart`, `latestEnd` | Hard temporal bounds. |
| `demand` | Deep / medium / light / physical / admin / creative / social / rest. |
| `dependsOn` | Stage *n* cannot start before stage *n−1* finishes. |
| `minChunkMinutes` / `maxChunkMinutes` / `splittable` | How the work may be broken up. |
| `location` | Drives travel-time penalties. |
| `preferredStartMinute`, `allowedDayRanges`, `requiresModes` | Soft shaping. |

`SchedulerEngine` (`Engine/SchedulerEngine.swift`) then runs:

1. **Commitment pass** — everything with a real deadline inside the horizon
   reserves its minutes first, earliest-deadline-first, picking the best-scoring
   feasible window before that deadline.
2. **Opportunity pass** — remaining free time is filled with whatever scores best
   right there: reviews, long-horizon work, rest.
3. **Repair pass** — adjacent slivers of the same item merge into real sessions,
   breaks are inserted after long stretches, and anything below the "worth doing"
   bar is dropped and *reported* rather than silently lost.

`ScoringModel` produces a bounded, named score per (candidate, window) pair —
urgency, importance, energy fit, preferred time, continuity, fragmentation,
saturation, overwork, travel, lateness. Every term carries a human sentence, which
is what the "Why?" disclosure in the UI shows. The app can always explain itself.

### Modes are different objective functions

`DayMode` is not decoration. Each mode swaps in a different `StrategyWeights`, so
recovery genuinely optimises for something other than a normal Tuesday:

| Mode | What changes |
|---|---|
| `normal` | Balanced. |
| `recovery` | Urgency and importance dominate; soft commitments may be displaced. |
| `exhausted` | Deep-work budget cut to 45%, sleep window extended, chunks capped at 50 minutes. |
| `exam` | Academic bias doubled; leisure discounted. |
| `deadline` | Urgency weighted 2.4×; slack requirement relaxed. |
| `free` | Preference and energy fit lead; more slack protected. |
| `travel` | Deep work nearly disabled; short chunks only. |

`ModeDetector` infers the mode from evidence — sleep debt, exam proximity,
48-hour deadline load, measured backlog, an unexpectedly empty afternoon — rather
than waiting for you to flip a switch.

### Sleep is a constraint, not a resource

`SleepModel` carries a rolling debt and a depletion score. The protected sleep
window is subtracted from plannable time *before* anything is scheduled, and in
`exhausted` mode it is widened. When you are underslept the planner reduces the
load instead of moving it into the night — `CatchUpPlanner` will refuse to
recover a backlog if the only way to do it is out of sleep, and says so.

---

## Recovery

`RecoveryPlanner` is the "my day went sideways" button, and the tone rules are
part of the design, not the copy deck:

- Record what actually happened as `RealityEntry`s.
- Mark the plan's elapsed and lost blocks as missed/skipped — evidence, not blame.
- Switch the mode to whatever the situation implies.
- Rebuild the remaining day from *now*.
- Report what moved, what shortened, what was pushed forward, and whether anything
  became genuinely overdue.

It never says you failed. Your schedule failed.

---

## University and lecture intelligence

```
Timetable ──▶ Class ──▶ Recording ──▶ Transcript ──▶ Notes ──▶ Knowledge graph
                                                                     │
                                                       ┌─────────────┴────────────┐
                                                       ▼                          ▼
                                              Spaced repetition               Quiz / tutor
                                                       │                          │
                                                       └──────────┬───────────────┘
                                                                  ▼
                                                          Adaptive scheduler
```

- **Import** — `.ics` feeds, files, or EventKit. `TimetableImporter` detects
  repeating classes and collapses them into a single `EventSeries` with stable
  per-occurrence identity (FNV-1a over series id + start), so a recording attached
  to week 4 stays attached when the calendar is regenerated.
- **Record** — explicit start only, always-visible indicator, an in-lecture
  "mark this" button, and a consent prompt that names your retention policy.
- **Analyse** — `LocalLectureAnalyser` does extractive analysis on device using
  `NaturalLanguage`: key terms, definitions, outline, and — the useful part —
  **professor emphasis**, detected from the phrases lecturers actually use
  ("this will be on the exam", "a common mistake is…"). With cloud processing on,
  a model's output is *merged into* the local analysis, never allowed to replace
  it, and quotes are rejected unless they appear verbatim in the transcript.
- **Knowledge graph** — concepts become nodes; prerequisite edges are inferred
  from teaching order, syllabus order, and stated language ("this builds on…").
  That is what lets the app answer *"why am I struggling with integration?"* with
  *"you never nailed the chain rule"* (`KnowledgeGraphBuilder.diagnose`).
- **Revision** — every lecture schedules its own reviews, first touch the same
  evening. Intervals are SM-2, compressed by exam proximity and stretched by
  demonstrated mastery. You never write "study chapter 4 on Friday".

---

## The AI layer

Six specialists behind one conversation (`AI/Agents/Agent.swift`), each with its
own remit and its own subset of tools:

| Agent | Question it owns |
|---|---|
| Day | "How should I handle today?" |
| Scheduler | "When should this happen?" |
| Planner | "How do I achieve this goal?" |
| Academic | "What did I learn?" |
| Lectures | "What happened in that recording?" |
| Tutor | "Do I understand this?" |

Tools are real mutations (`AI/ToolExecutor.swift`): `add_event`, `add_assignment`,
`recover_day`, `log_sleep`, `protect_time`, `explain_struggle`, and so on. Every
one triggers a replan, so "going out 7 till 11" rebuilds the evening and reports
what it displaced, rather than producing a paragraph about what you might do.

`OnDeviceProvider` implements the same `AIProvider` protocol with no model behind
it: `NaturalLanguageParser` and `DateExpressionParser` resolve intent
deterministically, call the same tools, and write the reply from the results. A
cloud failure mid-sentence silently falls back to it rather than losing your
instruction.

**The assistant is allowed to disagree with you.** Ask for six hours of study on
five hours of sleep and it will say what it thinks, propose an alternative, and
then do what you asked if you insist.

---

## Privacy

Designed in, not bolted on:

- **Encrypted at rest** — AES-GCM, key in the data-protection Keychain, available
  only after first unlock, never leaving the device. Covers the snapshot and
  lecture audio.
- **On-device by default** — planning, parsing, transcription and analysis all
  have local implementations. `ProcessingLocation` is a first-class setting with
  a per-request consent prompt that shows exactly what would be sent.
- **Audio never leaves** — transcripts only travel if you explicitly allow it, and
  only for the lecture you are working with.
- **Retention** — delete-after-processing, 30 days, end of semester, or keep.
  Enforced on every launch. Deleting audio keeps the notes.
- **Export and erase** — full readable JSON export; erase removes the data, the
  media and the key itself.

---

## Layout

```
StudentOS/
  App/            StudentOSApp, RootView, AppStore (single source of truth)
  Core/           Time primitives, encrypted persistence, Keychain, media vault
  Models/         Constraints, events, work items, university, lectures,
                  knowledge, reviews, quizzes, reality, wellbeing, preferences
  Engine/         PlanningContext, ScoringModel, SchedulerEngine, Replanner,
                  ModeStrategy, RiskEngine, NowEngine, RecoveryPlanner,
                  CatchUpPlanner, AssignmentDecomposer, BehaviourLearner
  Learning/       KnowledgeGraphBuilder, RevisionScheduler, QuizService
  Recording/      AudioRecorder, SpeechTranscriber, LocalLectureAnalyser,
                  LecturePipeline
  AI/             Provider protocol, Anthropic + on-device providers, prompts,
                  tools, tool executor, agents, NL and date parsers
  Services/       Notifications, EventKit import, .ics import
  Features/       Now, Plan, University, Learn, Assistant, Insights, Settings,
                  Onboarding
  DesignSystem/   Theme and shared components
StudentOSTests/   Engine, parser, importer and persistence tests
```

## Tests

`StudentOSTests` covers the parts where a bug is invisible until it ruins someone's
week: interval arithmetic, fixed-commitment and sleep-window inviolability,
deadline placement, dependency ordering, per-mode load reduction, daily budgets,
block non-overlap, risk levels, recovery, backlog spreading, assignment
decomposition and reflow, SM-2 with exam compression, mastery decay, estimation
convergence, local quiz generation and marking, date/intent parsing, `.ics`
collapsing with stable occurrence identity, and snapshot round-tripping.

Run them with `⌘U`, or:

```
xcodebuild test -scheme StudentOS -destination 'platform=iOS Simulator,name=iPhone 15'
```

## Status

Phases 1–5 of the product plan are implemented in this target: adaptive
scheduling, the university layer, lecture capture and intelligence, the learning
engine, and the personal layer (sleep, energy, habits, behavioural learning).

Not built here, and honest about it: LMS connectors beyond `.ics`/EventKit
(Canvas, Moodle, Blackboard) are stubs at the import boundary rather than live
integrations; there is no sync between devices; and there is no widget or Watch
extension. None of those change the architecture — they attach at
`Services/` and at the `AppStore` mutation surface.
