import std/[json, os, parseopt, strformat]
import gatewise

proc helpText(app: string): string =
  &"""
Gatewise — terminal pain-flare pacing dashboard

Usage:
  {app} --sample [--export:FILE] [--json:FILE]
  {app} --redflag-sample
  {app} --help

What it does:
  - Scores additive, capped gate load from sleep debt, baseline pain, unusualness,
    physical load, sensory load, stress, insufficient breaks, and recent flares.
  - Highlights stacked contributors rather than claiming a single cause.
  - Generates conservative pacing cards only when no red flags are selected.
  - Exports a concise clinician conversation summary locally.

Safety boundary:
  Gatewise is not medical diagnosis or treatment advice. Red flags suppress routine
  pacing suggestions and recommend urgent/professional care.
"""

proc redflagScenario(): GateCheckin =
  result = sampleScenario()
  result.date = "red-flag sample"
  result.episode.safetyFlags = @[
    "sudden worst headache",
    "new weakness or numbness"
  ]
  result.episode.unusual = true
  result.episode.functionalImpact = "new severe symptoms; routine planning is not appropriate"

proc writeText(path, content: string) =
  writeFile(path, content)
  stderr.writeLine "wrote " & path

proc main() =
  var useSample = false
  var useRedflag = false
  var exportPath = ""
  var jsonPath = ""
  var parser = initOptParser(commandLineParams())
  for kind, key, val in parser.getopt():
    case kind
    of cmdLongOption, cmdShortOption:
      case key
      of "help", "h":
        echo helpText(getAppFilename())
        quit(0)
      of "sample": useSample = true
      of "redflag-sample": useRedflag = true
      of "export": exportPath = val
      of "json": jsonPath = val
      else:
        stderr.writeLine "Unknown option: --" & key
        stderr.writeLine helpText(getAppFilename())
        quit(2)
    of cmdArgument:
      stderr.writeLine "Unexpected argument: " & key
      quit(2)
    of cmdEnd: discard

  if not useSample and not useRedflag:
    useSample = true

  let checkin = if useRedflag: redflagScenario() else: sampleScenario()
  let estimate = scoreGateLoad(checkin)
  let dashboard = renderDashboard(checkin, estimate)
  echo dashboard

  if exportPath.len > 0:
    writeText(exportPath, clinicianExport(checkin, estimate))
  if jsonPath.len > 0:
    writeText(jsonPath, pretty(estimate.toJson))

when isMainModule:
  main()
