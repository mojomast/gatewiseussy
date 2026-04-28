## Gatewise domain library: conservative pain-flare gate-load scoring.
## This module intentionally avoids diagnosis, medication guidance, treatment claims,
## exercise prescriptions, opioid guidance, or cure claims.

import std/[algorithm, json, math, sequtils, strformat, strutils]

type
  RiskBand* = enum
    rbLow = "low", rbWatch = "watch", rbHigh = "high", rbCareBoundary = "care_boundary"

  PainEpisode* = object
    category*: string
    location*: string
    baselinePain*: int          ## 0..10 self-report
    unusual*: bool
    onset*: string
    functionalImpact*: string
    safetyFlags*: seq[string]

  InputBlock* = object
    label*: string
    timeRange*: string
    physicalLoad*: int          ## 0..10
    sensoryLoad*: int           ## 0..10
    stressLoad*: int            ## 0..10
    breaksMinutes*: int
    notes*: string
    tags*: seq[string]

  GateCheckin* = object
    date*: string
    sleepHours*: float
    recentFlares*: int
    episode*: PainEpisode
    blocks*: seq[InputBlock]
    recoveryBuffers*: seq[string]
    questions*: seq[string]

  Contributor* = object
    name*: string
    score*: int
    rationale*: string

  GateEstimate* = object
    total*: int
    band*: RiskBand
    contributors*: seq[Contributor]
    combinations*: seq[string]
    pacingCards*: seq[string]
    redFlags*: seq[string]
    latencyWindow*: string
    uncertainty*: string

proc clampInt(x, lo, hi: int): int = max(lo, min(hi, x))
proc safe10(x: int): int = clampInt(x, 0, 10)

proc bandLabel*(band: RiskBand): string =
  case band
  of rbLow: "LOW"
  of rbWatch: "WATCH"
  of rbHigh: "HIGH"
  of rbCareBoundary: "CARE BOUNDARY"

proc bandFromScore*(score: int): RiskBand =
  if score < 35: rbLow
  elif score < 65: rbWatch
  else: rbHigh

proc newPainEpisode*(category, location: string; baselinePain: int; unusual: bool;
                    onset, functionalImpact: string; safetyFlags: seq[string] = @[]): PainEpisode =
  PainEpisode(category: category, location: location, baselinePain: safe10(baselinePain),
              unusual: unusual, onset: onset, functionalImpact: functionalImpact,
              safetyFlags: safetyFlags)

proc newInputBlock*(label, timeRange: string; physicalLoad, sensoryLoad, stressLoad,
                   breaksMinutes: int; notes: string = ""; tags: seq[string] = @[]): InputBlock =
  InputBlock(label: label, timeRange: timeRange, physicalLoad: safe10(physicalLoad),
             sensoryLoad: safe10(sensoryLoad), stressLoad: safe10(stressLoad),
             breaksMinutes: max(0, breaksMinutes), notes: notes, tags: tags)

proc sampleScenario*(): GateCheckin =
  result.date = "sample day"
  result.sleepHours = 5.5
  result.recentFlares = 2
  result.episode = newPainEpisode("head/neck pain", "neck and temple", 5, false,
    "gradual: during screen block, worse in evening", "reduced work pace; skipped chores")
  result.blocks = @[
    newInputBlock("Deep work on laptop", "09:00-11:30", 4, 8, 7, 5,
      "bright screen, deadline pressure", @["screen", "bright light", "deadline"]),
    newInputBlock("Grocery errand", "12:15-13:10", 7, 6, 4, 0,
      "carrying bags through busy store", @["carrying", "crowds", "noise"]),
    newInputBlock("Admin catch-up", "15:00-16:30", 3, 7, 6, 5,
      "more screen time before recovery", @["screen", "repetition"])
  ]
  result.recoveryBuffers = @["quiet room after dinner", "short support text to friend"]
  result.questions = @[
    "Could these repeated evening flares be discussed at my next appointment?",
    "Which red flags should be personal stop signs for my history?"
  ]

proc addContributor(contribs: var seq[Contributor], name: string, score: int, rationale: string) =
  if score > 0:
    contribs.add Contributor(name: name, score: score, rationale: rationale)

proc detectCombinations*(checkin: GateCheckin, contributors: seq[Contributor]): seq[string] =
  var combos: seq[string] = @[]
  for b in checkin.blocks:
    if b.physicalLoad >= 6 and b.sensoryLoad >= 6:
      combos.add &"{b.label}: physical load + sensory load may be associated with a wider open gate."
    if b.sensoryLoad >= 6 and b.stressLoad >= 6:
      combos.add &"{b.label}: sensory intensity + stress load are stacked; avoid single-cause conclusions."
    if b.breaksMinutes < 10 and (b.physicalLoad + b.sensoryLoad + b.stressLoad) >= 16:
      combos.add &"{b.label}: high-input block with limited breaks may leave recovery debt."
  if checkin.sleepHours < 6.5 and checkin.blocks.anyIt(it.sensoryLoad >= 6):
    combos.add "Short sleep + sensory-heavy blocks may be associated with a higher flare-risk day."
  if checkin.recentFlares > 0 and checkin.episode.unusual:
    combos.add "Recent flare history + unusual change increases uncertainty; consider discussing with a clinician."
  if combos.len == 0 and contributors.len >= 2:
    combos.add &"{contributors[0].name} + {contributors[1].name} are the main stacked inputs to watch, not proof of a single cause."
  result = combos[0 ..< min(3, combos.len)]

proc scoreGateLoad*(checkin: GateCheckin): GateEstimate =
  result.latencyWindow = "same day to next morning; associations are not proof of causality"
  result.uncertainty = "single check-ins are pattern clues only; consider repeated observations and clinician context"
  result.redFlags = checkin.episode.safetyFlags
  if result.redFlags.len > 0:
    result.total = 100
    result.band = rbCareBoundary
    result.contributors = @[Contributor(name: "red flags", score: 100,
      rationale: "Selected safety flags stop routine pacing suggestions.")]
    result.combinations = @["Safety boundary is active; do not treat this as a routine pacing problem."]
    result.pacingCards = @[]
    return

  var contribs: seq[Contributor] = @[]
  let sleepScore = clampInt(int(round(max(0.0, 8.0 - checkin.sleepHours) * 6.0)), 0, 24)
  contribs.addContributor("sleep debt", sleepScore, &"{checkin.sleepHours:0.1f}h sleep may reduce recovery buffer.")

  let painScore = clampInt(safe10(checkin.episode.baselinePain) * 4, 0, 40)
  contribs.addContributor("baseline pain", painScore, &"Starting at {checkin.episode.baselinePain}/10 means fewer spare inputs may fit today.")

  let unusualScore = if checkin.episode.unusual: 15 else: 0
  contribs.addContributor("unusual change", unusualScore, "Unusual or changed pain increases uncertainty; consider discussing with a clinician.")

  let maxPhysical = if checkin.blocks.len == 0: 0 else: checkin.blocks.mapIt(it.physicalLoad).max
  let physicalScore = clampInt(maxPhysical * 4, 0, 24)
  contribs.addContributor("physical load", physicalScore, "Carrying, repetition, posture, or errands add gate-opening input.")

  let maxSensory = if checkin.blocks.len == 0: 0 else: checkin.blocks.mapIt(it.sensoryLoad).max
  let sensoryScore = clampInt(maxSensory * 3, 0, 21)
  contribs.addContributor("sensory load", sensoryScore, "Light, screens, noise, or crowds may be associated with higher gate load.")

  let maxStress = if checkin.blocks.len == 0: 0 else: checkin.blocks.mapIt(it.stressLoad).max
  let stressScore = clampInt(maxStress * 3, 0, 21)
  contribs.addContributor("stress load", stressScore, "Deadline, conflict, or social demand can turn volume up without making pain imaginary.")

  var breakScore = 0
  for b in checkin.blocks:
    if b.breaksMinutes < 10 and (b.physicalLoad + b.sensoryLoad + b.stressLoad) >= 16:
      breakScore = 12
  contribs.addContributor("insufficient breaks", breakScore, "High-input blocks with short breaks may create recovery debt.")

  let flareScore = clampInt(checkin.recentFlares * 7, 0, 21)
  contribs.addContributor("recent flare history", flareScore, &"{checkin.recentFlares} recent flare(s) may mean the gate starts more open.")

  contribs.sort(proc(a, b: Contributor): int = cmp(b.score, a.score))
  let raw = contribs.mapIt(it.score).foldl(a + b, 0)
  result.total = clampInt(raw, 0, 100)
  result.band = bandFromScore(result.total)
  result.contributors = contribs[0 ..< min(3, contribs.len)]
  result.combinations = detectCombinations(checkin, result.contributors)

  var cards: seq[string] = @[]
  if result.band == rbLow:
    cards.add "Keep the plan simple and leave a small recovery buffer after high-input blocks."
  if result.band in {rbWatch, rbHigh}:
    cards.add "Split: divide one high-input errand or screen block into smaller segments."
    cards.add "Buffer: place quiet, low-demand time before the next obligation."
    cards.add "Simplify: choose the lower-input version of one non-essential task."
  if maxSensory >= 6:
    cards.add "Lower sensory load: dim screen, reduce noise/crowds, or choose a quieter route if feasible."
  if maxPhysical >= 6:
    cards.add "Ask-help/postpone: move carrying, repetitive, or optional high-load tasks when practical."
  if result.band == rbHigh:
    cards.add "Recovery: protect tomorrow by scheduling a low-input recovery window; do not push through escalating pain."
  cards.add "Clinician note: if unusual, persistent, or worsening, consider discussing this pattern with a clinician."
  result.pacingCards = cards

proc riskBar*(score: int; width: int = 28): string =
  let filled = clampInt(int(round((float(clampInt(score, 0, 100)) / 100.0) * float(width))), 0, width)
  result = "[" & repeat("█", filled) & repeat("░", width - filled) & &"] {clampInt(score, 0, 100)}/100"

proc toJson*(c: Contributor): JsonNode = %* {"name": c.name, "score": c.score, "rationale": c.rationale}
proc toJson*(e: GateEstimate): JsonNode = %* {
  "total": e.total, "band": $e.band,
  "contributors": e.contributors.mapIt(it.toJson),
  "combinations": e.combinations, "pacingCards": e.pacingCards,
  "redFlags": e.redFlags, "latencyWindow": e.latencyWindow, "uncertainty": e.uncertainty
}

proc renderDashboard*(checkin: GateCheckin; estimate: GateEstimate): string =
  var lines: seq[string] = @[]
  lines.add "╔════════════════════════════════════════════════════════════╗"
  lines.add "║ GATEWISE — pain-flare pacing dashboard (local, non-medical)║"
  lines.add "╚════════════════════════════════════════════════════════════╝"
  lines.add &"Date: {checkin.date}   Context: {checkin.episode.category} / {checkin.episode.location}"
  lines.add &"Risk band: {bandLabel(estimate.band)}   Gate load: {riskBar(estimate.total)}"
  if estimate.band == rbCareBoundary:
    lines.add ""
    lines.add "!!! RED-FLAG / CARE BOUNDARY !!!"
    for f in estimate.redFlags: lines.add "  - " & f
    lines.add "Routine pacing suggestions are suppressed. Seek urgent/professional care based on local guidance."
    return lines.join("\n")
  lines.add ""
  lines.add "Open gates — top contributors (may be associated, not single-cause proof):"
  for c in estimate.contributors:
    lines.add &"  • {c.name:<22} {c.score:>3}  {c.rationale}"
  lines.add ""
  lines.add "Trigger stacking notes:"
  for combo in estimate.combinations: lines.add "  • " & combo
  lines.add ""
  lines.add "Input timeline:"
  for b in checkin.blocks:
    lines.add &"  {b.timeRange:<13} {b.label:<22} physical {b.physicalLoad}/10 | sensory {b.sensoryLoad}/10 | stress {b.stressLoad}/10 | breaks {b.breaksMinutes}m"
  lines.add ""
  lines.add "Pacing cards (conservative; no treatment advice):"
  for card in estimate.pacingCards: lines.add "  ▣ " & card
  lines.add ""
  lines.add &"Functional impact: {checkin.episode.functionalImpact}"
  lines.add &"Latency window: {estimate.latencyWindow}"
  lines.add &"Uncertainty: {estimate.uncertainty}"
  result = lines.join("\n")

proc clinicianExport*(checkin: GateCheckin; estimate: GateEstimate): string =
  var lines: seq[string] = @[]
  lines.add "# Gatewise clinician conversation summary"
  lines.add ""
  lines.add "This local export is for discussion support only. It does not diagnose, prescribe, or claim treatment effects."
  lines.add ""
  lines.add &"- Date/window: {checkin.date}"
  lines.add &"- Pain context: {checkin.episode.category} at {checkin.episode.location}; baseline {checkin.episode.baselinePain}/10"
  let usualText = if checkin.episode.unusual: "unusual change reported" else: "roughly usual pattern reported"
  lines.add &"- Usual pattern?: {usualText}"
  lines.add &"- Onset/latency notes: {checkin.episode.onset}; {estimate.latencyWindow}"
  lines.add &"- Functional impact: {checkin.episode.functionalImpact}"
  lines.add &"- Gate load estimate: {estimate.total}/100 ({bandLabel(estimate.band)})"
  lines.add ""
  lines.add "## Red flags / safety boundary"
  if estimate.redFlags.len == 0:
    lines.add "No red flags were selected in this check-in. If new severe, rapidly worsening, neurological, chest, fever/infection, trauma, fainting, pregnancy-related, bladder/bowel, or clinician-specified danger signs occur, seek urgent/professional care."
  else:
    for f in estimate.redFlags: lines.add "- PRESENT: " & f
    lines.add "Routine pacing suggestions were suppressed because a care boundary is active."
  lines.add ""
  lines.add "## Timeline"
  for b in checkin.blocks:
    lines.add &"- {b.timeRange}: {b.label}; physical {b.physicalLoad}/10, sensory {b.sensoryLoad}/10, stress {b.stressLoad}/10, breaks {b.breaksMinutes}m; tags: {b.tags.join(\", \")}"
  lines.add ""
  lines.add "## Top contributors / stacking"
  for c in estimate.contributors:
    lines.add &"- {c.name} ({c.score}): {c.rationale}"
  for combo in estimate.combinations:
    lines.add &"- Combination note: {combo}"
  lines.add ""
  lines.add "## Recovery buffers already used or planned"
  if checkin.recoveryBuffers.len == 0:
    lines.add "- None recorded."
  else:
    for r in checkin.recoveryBuffers:
      lines.add "- " & r
  lines.add ""
  lines.add "## Questions to consider discussing with a clinician"
  if checkin.questions.len == 0:
    lines.add "- Are these unusual, persistent, or worsening changes medically important for my situation?"
    lines.add "- Which personal red flags should stop self-management?"
  else:
    for q in checkin.questions: lines.add "- " & q
  result = lines.join("\n")
