# Package
version       = "0.1.0"
author        = "mojomast"
description   = "Nim TUI for pain-flare pacing using gate-control science"
license       = "MIT"
srcDir        = "src"
bin           = @["main"]
binDir        = "bin"

# Dependencies
requires "nim >= 2.0.0"

task test, "Run Gatewise unittest suite":
  exec "nim c -r --path:src tests/test_main.nim"
