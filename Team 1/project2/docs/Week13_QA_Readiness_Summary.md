# Week 13 Integration & QA Readiness Summary — BreakBricks (Team 1)

**Date:** Tuesday, December 1, 2026  
**Team:** Team 1 — Matthew Ngoy & Frankie  
**Place ID / Link:** https://www.roblox.com/games/104045118137429 (Team Create cloud build v123; Nov 13 local `.rbxl` snapshot in `project2/BreakBricks_V2.rbxl`)

## 1. Current Build Status

- **Arena / Core Loop (Playable):** Red vs. Blue one-ball Uplink arena with mirrored towers, enlarged roof scoring rings, moving aerial obstacles (`AerialObstacleMotion.luau`), charged throw mechanics with neon preview arc (`ThrowBallClient.luau`), HUD and world markers (`HUDController.luau`), and pickup/goal audio + `GoalPulse` animation (`BreakBricksFeedback.luau`).
- **Round Completion (Playable):** Scoring 3 goals (or leading when the 5-minute timer expires) triggers `RoundOver`, updates `leaderstats` (`Points`, `Wins`, `Losses`), applies `RoundForceField` for the 10-second intermission, and resets the arena for the next round.
- **Multi-Level Status (Honest Gap / Recovery Plan):** The current game is a single-arena multiplayer match rather than three separate linear levels. Rather than claiming Levels 2 and 3 exist, we are documenting this gap clearly and focusing on stabilizing the playable loop, fixing the two live bugs below, exporting an updated `.rbxl` from cloud v123+, and deciding whether to add escalating arena stages (e.g., obstacle speed/layout shifts across rounds) without breaking feature-freeze reliability.

## 2. Documented Live Technical Issues (Verified in Version 123 Source)

### Issue 1 — HUD Displays "GET READY" While Ball Is in Flight (MINOR / UI CLARITY)
- **Where:** `StarterGui.BreakBricksHUD.HUDController` (`updateBallStatus`, lines 144–182) vs. `ServerScriptService.BreakBricksServer` (line 320).
- **Reproduction steps:**
  1. Press Play in Roblox Studio and dismiss or wait out the 10-second onboarding card.
  2. Walk within 5 studs of the center gold ball to pick it up.
  3. Hold `E` or Left Click to charge and release to throw the ball.
  4. Look at the bottom ball-status panel while the ball is flying or bouncing.
- **Expected behavior:** The status panel reports that the ball is in flight (e.g., `BALL IN FLIGHT`) and displays the 10-second return-to-center countdown.
- **Actual behavior:** Because `updateBallStatus()` handles `"Center"`, `"Dropped"`, and `"Carried"` but has no branch for `"Thrown"`, it hits the `else` fallback and displays `"GET READY / The ball spawns on the center pad"`.
- **Planned fix:** Add an `elseif state == "Thrown"` branch showing `"BALL IN FLIGHT"` with `secondsUntil(matchState:GetAttribute("BallResetAt"))`, and update the carrying hint to mention `Hold E / Left Click to throw`.

### Issue 2 — Ball Antigravity Force Rotates With Ball Spin (MAJOR / PHYSICS)
- **Where:** `ServerScriptService.BreakBricksServer` (`spawnBall`, lines 177–185).
- **Reproduction steps:**
  1. Pick up the ball and throw it so it clips a moving aerial obstacle or bounces and starts spinning.
  2. Observe the ball's trajectory after rotation.
- **Expected behavior:** The upward partial-antigravity `VectorForce` (`0.4 * mass * g`) always points straight up along world `+Y`.
- **Actual behavior:** `BallAntigravity.RelativeTo` defaults to `Enum.ActuatorRelativeTo.Attachment0`, so when the ball rotates 90 degrees, the force pushes sideways/downward instead of upward (measured in prior Studio rotation probe).
- **Planned fix:** Set `antigravity.RelativeTo = Enum.ActuatorRelativeTo.World` in `spawnBall()`.

## 3. Feature Freeze Backlog (Deferred Until After Showcase)

- Ranged weapons / additional gear beyond `ClassicSword`
- 5v5 AI bots
- Additional cosmetic skins or extra arena themes
