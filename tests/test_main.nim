import std/[strutils, unittest]
import gatewise

suite "Gatewise scoring and safety":
  test "low scoring band for quiet recovered day":
    var c = sampleScenario()
    c.sleepHours = 8.0
    c.recentFlares = 0
    c.episode.baselinePain = 1
    c.blocks = @[newInputBlock("quiet admin", "10:00-10:30", 1, 1, 1, 20)]
    let e = scoreGateLoad(c)
    check e.band == rbLow
    check e.total < 35
    check e.pacingCards.len > 0

  test "watch band for moderate stacked day":
    var c = sampleScenario()
    c.sleepHours = 7.0
    c.recentFlares = 0
    c.episode.baselinePain = 3
    c.blocks = @[newInputBlock("screen block", "09:00-10:30", 3, 6, 4, 10)]
    let e = scoreGateLoad(c)
    check e.band == rbWatch
    check e.total >= 35
    check e.total < 65

  test "high band for sample scenario":
    let e = scoreGateLoad(sampleScenario())
    check e.band == rbHigh
    check e.total >= 65
    check e.contributors.len == 3

  test "red flags activate care boundary and suppress pacing":
    var c = sampleScenario()
    c.episode.safetyFlags = @["chest pain", "fainting"]
    let e = scoreGateLoad(c)
    check e.band == rbCareBoundary
    check e.total == 100
    check e.pacingCards.len == 0
    check e.redFlags.len == 2

  test "top contributors are sorted descending and capped to three":
    let e = scoreGateLoad(sampleScenario())
    check e.contributors.len == 3
    check e.contributors[0].score >= e.contributors[1].score
    check e.contributors[1].score >= e.contributors[2].score

  test "trigger stacking names combinations without causal overclaim":
    let e = scoreGateLoad(sampleScenario())
    check e.combinations.len > 0
    check e.combinations.join("\n").contains("may be associated") or e.combinations.join("\n").contains("stacked")

  test "sensory and physical pacing cards appear when relevant":
    let e = scoreGateLoad(sampleScenario())
    let cards = e.pacingCards.join("\n")
    check cards.contains("Split")
    check cards.contains("Lower sensory load")
    check cards.contains("Ask-help")
    check not cards.toLowerAscii.contains("medication")

  test "clinician export contains required safety and conversation sections":
    let c = sampleScenario()
    let e = scoreGateLoad(c)
    let md = clinicianExport(c, e)
    check md.contains("clinician conversation summary")
    check md.contains("Red flags / safety boundary")
    check md.contains("Functional impact") or md.contains("Functional impact".toLowerAscii)
    check md.contains("Questions")
    check md.contains("does not diagnose")

  test "red flag export states suppression":
    var c = sampleScenario()
    c.episode.safetyFlags = @["new weakness/numbness"]
    let md = clinicianExport(c, scoreGateLoad(c))
    check md.contains("PRESENT")
    check md.contains("suppressed")

  test "dashboard feels like terminal TUI and includes timeline":
    let c = sampleScenario()
    let d = renderDashboard(c, scoreGateLoad(c))
    check d.contains("GATEWISE")
    check d.contains("Risk band")
    check d.contains("Input timeline")
    check d.contains("Pacing cards")
    check d.contains("█")

  test "risk bar is capped":
    check riskBar(150).contains("100/100")
    check riskBar(-5).contains("0/100")

  test "new constructors clamp load values":
    let p = newPainEpisode("pain", "back", 99, false, "today", "limited")
    let b = newInputBlock("task", "now", -1, 50, 12, -5)
    check p.baselinePain == 10
    check b.physicalLoad == 0
    check b.sensoryLoad == 10
    check b.stressLoad == 10
    check b.breaksMinutes == 0
