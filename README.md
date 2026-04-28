# Gatewise

Gatewise is a local Nim terminal/TUI-style pain-flare pacing dashboard inspired by gate-control pain science. It helps a user review stacked daily inputs (sleep debt, baseline pain, unusualness, physical load, sensory load, stress, insufficient breaks, and recent flare history) and produce conservative pacing cards and a clinician conversation export.

Gatewise is intentionally **not** a diagnostic, medication, opioid, exercise-prescription, physical-therapy, or cure tool. Red flags suppress routine pacing suggestions and direct the user toward urgent/professional care based on local guidance.

## Features

- Additive, capped gate-load scorer with LOW / WATCH / HIGH / CARE BOUNDARY bands.
- Trigger stacking detector that highlights top contributors and combinations rather than claiming a single cause.
- Conservative pacing cards: split, buffer, simplify, lower sensory load, ask for help/postpone, and recovery windows.
- Terminal dashboard with cards, bar graph, contributor table, timeline, red-flag banner, and sample scenario.
- Local clinician markdown export and JSON estimate export.
- Stdlib-only Nim implementation with domain logic in `src/gatewise.nim` and interface in `src/main.nim`.

## Build

```bash
cd ~/builds/gatewise
nimble build
```

This creates:

```bash
bin/main
```

## Run

```bash
bin/main --sample
bin/main --sample --export:gatewise-clinician-summary.md --json:gatewise-estimate.json
bin/main --redflag-sample
bin/main --help
```

If no option is supplied, Gatewise renders the sample scenario dashboard.

## Test

```bash
nimble test
```

The test suite uses Nim `unittest` and covers red flags, scoring bands, top contributors, pacing-card suppression, exports, dashboard output, risk-bar capping, and sample scenario behavior.

## Safety language

Gatewise uses cautious phrasing such as “may be associated” and “consider discussing with a clinician.” It does not infer diagnosis or provide treatment instructions. Red flags such as sudden worst headache, new weakness/numbness, chest pain, fever/infection signs, trauma, fainting, rapidly worsening pain, unexplained severe abdominal pain, bladder/bowel changes, pregnancy concern, or clinician-specified danger signs should not be treated as routine pacing problems.

## Privacy

No account, cloud sync, camera, geolocation, wearable, pharmacy, or medical API integration is used. Exports are written only when explicitly requested on the command line.

## Project layout

```text
src/gatewise.nim      Domain model, scorer, trigger stacking, pacing cards, rendering/export helpers
src/main.nim          CLI/TUI entry point
tests/test_main.nim   Nim unittest suite
gatewise.nimble       Build/test tasks
```
