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

---

## 4. December 8, 2026 Update — Resolution, Polish & End-to-End Verification (Cloud Version 134)

Ahead of the December 8 independent playtest, Frankie implemented the Best 3 of 5 match format (`SCORE_TO_WIN = 6`), round-based `MotionTier` obstacle escalation (Round 1 static, Round 2 vertical platforms, Round 3+ all obstacles), and slam (+1) vs. 30+ stud long-throw (+2) point differential. Matthew then ran a full bug-test, fix, and visual/UI polish pass saved to Team Create **version 134**:

- **Week 13 Issue 1 — RESOLVED:** Added `BallState == "Thrown"` handling (`BALL IN FLIGHT` + reset timer) in `HUDController.luau`, plus live 2-PT range callouts and a throw charge bar.
- **Week 13 Issue 2 — RESOLVED:** Set `BallAntigravity.RelativeTo = Enum.ActuatorRelativeTo.World`, `ApplyAtCenterOfMass = true`, and server network ownership in `BreakBricksServer.luau`.
- **Additional Bugs Fixed & Verified (v134):**
  1. Rewrote `AerialObstacleMotion.luau` onto a deterministic `Heartbeat` sine loop so Round 1 obstacles start at exact `HomeCFrame` (`0.000` stud error instead of 6–18 studs off-center), players can ride moving platforms cleanly (`AssemblyLinearVelocity`), and match resets glide smoothly back to home.
  2. Fixed HUD text clipping on `OnboardingCard.Rules` (was 99px overflow) and `ScoreBar.TimerBox.Goal` (was 12px overflow); added crisp gold `RoundPips` and a live `TierBadge`; removed stray empty `StarterGui.ScreenGui`.
  3. Eliminated the double 10-second intermission when clinching Best 3 of 5 so `BreakBricksServer` transitions directly into `Phase = "MatchOver"` with a live `NextRoundAt` countdown.
  4. Added Heartbeat 3-point segment-sweep ring detection so max-speed `110 stud/s` throws cannot tunnel through `ScoreZone`.
  5. Pooled `ThrowBallClient` arc segments (zero per-frame part allocations), guarded `MouseButton1` throws when `ClassicSword` is equipped (`E` always throws), and added disconnect/team-swap throw guards + ForceField ordering fix.
- **Visual Polish:** Upgraded lighting, mowed `Grass` pitch + court markings, framed concrete Red/Blue towers with banners and gold 2-PT roof lines, ring stanchions, dynamic neon `MotionStrip` obstacle indicators, invisible containment walls, stadium grandstands, corner floodlights, and outer scenery.
- **Automated Playtest Evidence:** Full 3-round Best-of-5 Studio playtest passed with zero Luau errors ([`../evidence/runtime_checks_dec8.json`](../evidence/runtime_checks_dec8.json) and screenshots `06`–`09` in `../evidence/`).
- **Throw Preview Overhaul (v136):** Replaced the thin pastel-part line with an opaque dark-outlined dual-layer `Beam` ribbon + animated marching beads + `THROW_LOB_LIFT = 0.22`, real `Spherecast` collision/bounce detection (`BLOCKED` ring), exact emerald-green **`SWISH! +2 PTS`** hoop lock-on, center `AimReticle`, and `Right-Click / Q` cancel. Verified in live Play mode: caught a 0.4-stud ladder-tip block and drained a 64.3-stud locked-on `+2` swish with zero console errors ([`../evidence/runtime_checks_throw_preview_dec8.json`](../evidence/runtime_checks_throw_preview_dec8.json)).
