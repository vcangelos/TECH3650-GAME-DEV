# TECH 3650 — BreakBricks (Team 1)

**Team:** Team 1 — Matthew Ngoy and Frankie  
**Course:** TECH 3650: Game Design & Development (Fall 2026, Kean University)  
**Roblox Experience:** https://www.roblox.com/games/104045118137429  

## Project 2 — BreakBricks V2 (Current Build)

BreakBricks V2 redesigns our Project 1 Capture the Flag prototype into a faster, one-ball Red vs. Blue arena mode inspired by Uplink (Black Ops 3). A neutral gold ball spawns on the center pad. Players grab the ball by walking within 5 studs, carry it toward the opposing team's tower, and either dunk it through the roof ring or hold **E / Left Click** to charge a throw with a live trajectory arc. First team to 3 points (or the higher score after 5 minutes) wins the round, followed by a 10-second ForceField intermission and a full round reset.

### What Is Implemented (Cloud Place Version 123 + Local Snapshot)

- **Core ball and round loop** ([`project2/source/ServerScriptService.BreakBricksServer.luau`](project2/source/ServerScriptService.BreakBricksServer.luau)): server-authoritative pickup, weld carry, drop on death/respawn with a 10-second reset timer, charged throw validation, cylinder ring scoring (`insideRing`), `leaderstats` (Points, Wins, Losses), 5-minute round timer, first-to-3 win condition, and 10-second ForceField intermission.
- **Shared configuration** ([`project2/source/ReplicatedStorage.GameConfig.luau`](project2/source/ReplicatedStorage.GameConfig.luau)): central settings for match rules, pickup range, throw power (`40`–`110`), charge time (`1.2s`), reduced in-flight gravity (`0.6`), trajectory preview, and UI timings.
- **HUD and onboarding** ([`project2/source/StarterGui.BreakBricksHUD.HUDController.luau`](project2/source/StarterGui.BreakBricksHUD.HUDController.luau)): 10-second onboarding card with `GOT IT` button (hides the default Roblox player list while open), top-center score bar with timer and `YOU` indicator, bottom status bar, `BALL` / `SCORE HERE` / `DEFEND!` world markers with stud distances, and event pop-up toasts.
- **Charged throw aiming** ([`project2/source/StarterPlayer.StarterPlayerScripts.ThrowBallClient.luau`](project2/source/StarterPlayer.StarterPlayerScripts.ThrowBallClient.luau)): client-side neon projectile arc preview that stretches and shifts from gold to red while holding E or Left Click, then sends aim direction and power to the server.
- **Moving aerial obstacles** ([`project2/source/ServerScriptService.AerialObstacleMotion.luau`](project2/source/ServerScriptService.AerialObstacleMotion.luau)): mirrored pairs of wood and stone obstacles tweened smoothly with `TweenService` so both teams get symmetrical shot-blocking lanes.
- **Audio and visual feedback** ([`project2/source/StarterPlayer.StarterPlayerScripts.BreakBricksFeedback.luau`](project2/source/StarterPlayer.StarterPlayerScripts.BreakBricksFeedback.luau)): distinct one-shot pickup and goal sounds (`SoundService.BreakBricksSounds`) with a 0.15s repeat guard, expanding neon `GoalPulse` ring animation on confirmed scores, gold target-ring highlight while carrying, and a team-colored carrier trail.

### Project 2 Files

- [`project2/BreakBricks_V2.rbxl`](project2/BreakBricks_V2.rbxl): local Roblox Studio place snapshot from the November 13 UI/UX milestone (note: the November 20 throwing, moving aerial obstacles, and Week 11 audio/pulse scripts are saved in the live Roblox Team Create place `104045118137429` at version 123 and exported under `project2/source/`).
- [`project2/source/`](project2/source/): all six current Project 2 Luau scripts exported from Studio version 123.
- [`project2/evidence/`](project2/evidence/): UI/UX before/after revision screenshots, moving-obstacle overview, scoring playtest capture, and Week 11 runtime check log.
- [`project2/docs/Week13_QA_Readiness_Summary.md`](project2/docs/Week13_QA_Readiness_Summary.md): Week 13 readiness status, end-to-end test notes, and documented open bugs before feature freeze.
- [`project2/docs/BreakBricks_Project2_UIUX_Submission.pdf`](project2/docs/BreakBricks_Project2_UIUX_Submission.pdf) and [`project2/docs/BreakBricks_Week11_Animation_Sound_Writeup.pdf`](project2/docs/BreakBricks_Week11_Animation_Sound_Writeup.pdf): milestone writeups.

### Week 13 Readiness & Known Issues (December 1, 2026)

1. **HUD status fallback when the ball is thrown (`HUDController.luau`, lines 144–182):** `BreakBricksServer` sets `BallState = "Thrown"` on throw, but `updateBallStatus()` does not handle `"Thrown"` and falls through to `"GET READY / The ball spawns on the center pad"`. Planned fix: add an `elseif state == "Thrown"` branch showing `"BALL IN FLIGHT"` with the reset countdown, and update the carrying hint to mention `Hold E / Left Click to throw`.
2. **Antigravity force frame on rotating balls (`BreakBricksServer.luau`, lines 177–185):** `BallAntigravity` (`VectorForce`) uses the default `Attachment0` frame instead of `Enum.ActuatorRelativeTo.World`, so a ball that spins after hitting an obstacle gets pushed off-axis. Planned fix: set `antigravity.RelativeTo = Enum.ActuatorRelativeTo.World`.
3. **Multi-level / stage progression status:** BreakBricks V2 currently runs as one complete playable arena with multi-round progression (first to 3 points per round). Separate Level 2 / Level 3 layouts or escalating stage variants are not yet built; our Week 13 recovery plan focuses on documenting and fixing the open bugs above, exporting a fresh local `.rbxl` from cloud version 123+, and adding clear stage/difficulty progression if required before the December 8 playtest.

---

## Project 1 Archive — Capture the Flag

Preserved unchanged from October 16, 2026:

- [Roblox place file](breakbricks_proj1.rbxl)
- [Project 1 report](BreakBricks_Project1_Submission.pdf) and [editable text](BreakBricks_Project1_Editable_Text.txt)
- [Historical CTF server script](source/CTFServer_v82.server.luau)
- [Project 1 screenshots](evidence/)

## Attribution

Matthew and Frankie set the design goals, playtested changes together over Discord, and directed all map, throw-physics, ring-size, and UI revisions. AI coding assistants (ChatGPT, Claude, Codex, and Gemini) were used for planning, Luau scripting assistance, Studio playtest verification, and documentation formatting, as detailed in the milestone PDFs.
