# TECH 3650 — BreakBricks (Team 1)

**Team:** Team 1 — Matthew Ngoy and Frankie  
**Course:** TECH 3650: Game Design & Development (Fall 2026, Kean University)  
**Roblox Experience:** https://www.roblox.com/games/104045118137429  

## Project 2 — BreakBricks V2 (Current Build — Cloud Version 136, Dec 8, 2026)

BreakBricks V2 redesigns our Project 1 Capture the Flag prototype into a faster, one-ball Red vs. Blue arena mode inspired by Uplink (Black Ops 3). A neutral gold ball spawns on the center pedestal. Players grab the ball by walking within 5 studs, carry it toward the opposing team's tower, and either dunk it through the roof ring for **1 point** or hold **E / Left Click** to charge a throw with a live trajectory arc—sinking a shot from **30+ studs away scores 2 points**. Matches run **Best 3 of 5 rounds** (first team to **6 points** or leading after 5 minutes wins each round), with **3-stage arena hazard progression** unlocking across rounds.

### What Is Implemented (Cloud Place Version 136, Dec 8, 2026)

- **Core match, scoring, and round loop** ([`project2/source/ServerScriptService.BreakBricksServer.luau`](project2/source/ServerScriptService.BreakBricksServer.luau)): server-authoritative pickup, weld carry, drop on death/respawn with 10-second reset, charged throw validation with `World`-frame antigravity (`Enum.ActuatorRelativeTo.World`, `ApplyAtCenterOfMass = true`, server network ownership), Heartbeat segment-sweep ring scoring (`insideRing` + 3-point anti-tunneling sweep), slam (+1) vs. 30+ stud long-throw (+2) point differential, Best 3 of 5 match flow (`RoundOver` / direct `MatchOver` with single 10s ForceField intermission), `leaderstats` (`Points`, `Wins`, `Losses`), and automatic `MotionTier` escalation per round.
- **Shared configuration** ([`project2/source/ReplicatedStorage.GameConfig.luau`](project2/source/ReplicatedStorage.GameConfig.luau)): central settings for match rules (`SCORE_TO_WIN = 6`, `ROUNDS_TO_WIN = 3`, `MAX_ROUNDS = 5`, `THROW_SCORE_DISTANCE = 30`), pickup range, throw power (`40`–`110`), charge time (`1.2s`), reduced in-flight gravity (`0.6`), trajectory preview colors (1-pt vs. 2-pt range), and UI timings.
- **3-Stage escalating aerial obstacles** ([`project2/source/ServerScriptService.AerialObstacleMotion.luau`](project2/source/ServerScriptService.AerialObstacleMotion.luau)): deterministic `Heartbeat` sine motion for all 7 mirrored obstacle pairs (14 parts) starting at exact `HomeCFrame` with rideable `AssemblyLinearVelocity` and dynamic neon `MotionStrip` indicators:
  - **Round 1 (`MotionTier = 0` — `ARENA: STATIC`):** All obstacles stay frozen at exact `HomeCFrame` (`0.000` stud error) so players learn the core loop.
  - **Round 2 (`MotionTier = 1` — `PLATFORMS MOVING`):** Vertical floating platforms activate with glowing neon-gold strips while horizontal blockers stay static.
  - **Round 3+ (`MotionTier = 2` — `ALL HAZARDS ACTIVE`):** All 7 pairs (vertical platforms, flank wood gates, and high throw blockers) move smoothly with neon-gold / neon-amber indicators, gliding cleanly back to `HomeCFrame` on a new match.
- **HUD, round-win pips, and live 2-PT range feedback** ([`project2/source/StarterGui.BreakBricksHUD.HUDController.luau`](project2/source/StarterGui.BreakBricksHUD.HUDController.luau)): wrapped 10-second onboarding card with `GOT IT` button (hides Roblox player list while open), top-center score bar with gold round-win pips (`RoundPips`), round counter (`ROUND X/5 • FIRST TO 6`), live arena hazard badge (`ARENA: STATIC` / `PLATFORMS MOVING` / `ALL HAZARDS ACTIVE`), bottom ball-status panel covering all states (`Center`, `Carried`, `Thrown` → `BALL IN FLIGHT`, `Dropped`, `RoundOver`, `MatchOver`) plus live 2-PT range indicator and throw charge bar, world markers (`BALL` / `IN FLIGHT` / `2-PT TARGET!` / `DEFEND!`), and animated event toasts (`LONG SHOT! +2!`, `SLAM DUNK! +1!`).
- **Daylight-proof collision-aware throw preview** ([`project2/source/StarterPlayer.StarterPlayerScripts.ThrowBallClient.luau`](project2/source/StarterPlayer.StarterPlayerScripts.ThrowBallClient.luau)): opaque dual-layer `Beam` ribbon (dark obsidian outline + vivid core, zero sky washout) + animated marching beads + natural upward lob lift (`THROW_LOB_LIFT = 0.22`) so players aim at the hoop instead of empty sky; real `Spherecast` collision against walls, towers, cover, and live moving obstacles with a 3D impact ring + post-bounce preview (`BLOCKED` callout when obstructed) and exact enemy `ScoreZone` lock-on (emerald green **`SWISH! +2 PTS` / `+1 PT`** ring + center-screen `AimReticle`), plus Right-Click / `Q` cancel and sword-equip Left-Click guard.
- **Audio and visual feedback** ([`project2/source/StarterPlayer.StarterPlayerScripts.BreakBricksFeedback.luau`](project2/source/StarterPlayer.StarterPlayerScripts.BreakBricksFeedback.luau)): `PickupSound` and `ScoreSound` (`SoundService.BreakBricksSounds`) with 0.15s repeat guard, expanding neon `GoalPulse` ring animation (amplified with a second golden shockwave on 2-point long shots), gold target-ring highlight while carrying, and a comet trail active during both `Carried` and `Thrown` states.
- **Sunlit stadium visual polish:** Golden-afternoon lighting, real `Grass` turf with mowed pitch stripes and crisp white/gold court markings, architectural Red/Blue concrete towers with steel pilasters, team banners, anchored hoop stanchions, glowing gold 2-PT perimeter lines on both tower roofs, invisible sky-clean containment walls, stadium perimeter curbing, North/South grandstands, 4 corner floodlight towers, and scenic outer hills/trees.

### Project 2 Files

- [`project2/BreakBricks_V2.rbxl`](project2/BreakBricks_V2.rbxl): local Roblox Studio place snapshot (Nov 13 UI/UX milestone; live Team Create cloud build `104045118137429` is at **version 136** and all 6 current Luau scripts are synced in `project2/source/`).
- [`project2/source/`](project2/source/): all six current Project 2 Luau scripts exported from Studio version 136.
- [`project2/evidence/`](project2/evidence/): UI/UX before/after screenshots, Week 11 checks, and December 8 v134 screenshots (`06`–`09`) plus full 3-round end-to-end automated playtest log ([`runtime_checks_dec8.json`](project2/evidence/runtime_checks_dec8.json)).
- [`project2/docs/Week13_QA_Readiness_Summary.md`](project2/docs/Week13_QA_Readiness_Summary.md): Week 13 readiness baseline plus the December 8 bug-fix, polish, and end-to-end verification log.
- [`project2/docs/BreakBricks_Project2_UIUX_Submission.pdf`](project2/docs/BreakBricks_Project2_UIUX_Submission.pdf) and [`project2/docs/BreakBricks_Week11_Animation_Sound_Writeup.pdf`](project2/docs/BreakBricks_Week11_Animation_Sound_Writeup.pdf): milestone writeups.

### December 8 QA & Bug-Fix Status (All Week 13 Recovery Items Resolved)

1. **HUD `Thrown` fallback (Week 13 Issue #1) — FIXED & VERIFIED:** Added `elseif state == "Thrown"` (`BALL IN FLIGHT` + reset timer) plus live carry/2-PT range hints.
2. **Antigravity force frame on spinning balls (Week 13 Issue #2) — FIXED & VERIFIED:** Set `BallAntigravity.RelativeTo = Enum.ActuatorRelativeTo.World`, `ApplyAtCenterOfMass = true`, and server network ownership.
3. **3-Stage progression (Week 13 multi-stage gap) — IMPLEMENTED & VERIFIED:** Best 3 of 5 match format with escalating `MotionTier` obstacles across Rounds 1, 2, and 3+, plus slam (+1) vs. 30+ stud throw (+2) scoring.
4. **Additional weekend-build bugs fixed & verified in v134:** Round 1 obstacles spawning 6–18 studs off `HomeCFrame`; `OnboardingCard.Rules` (99px) and `TimerBox.Goal` (12px) text clipping; double 10s intermission on `MatchOver`; high-speed throw tunneling through the scoring ring; per-frame arc part allocation & sword left-click conflict; and mid-flight disconnect / ForceField race edge cases. All checks passed in Studio Play mode with zero Luau errors ([`runtime_checks_dec8.json`](project2/evidence/runtime_checks_dec8.json)).

---

## Project 1 Archive — Capture the Flag

Preserved unchanged from October 16, 2026:

- [Roblox place file](breakbricks_proj1.rbxl)
- [Project 1 report](BreakBricks_Project1_Submission.pdf) and [editable text](BreakBricks_Project1_Editable_Text.txt)
- [Historical CTF server script](source/CTFServer_v82.server.luau)
- [Project 1 screenshots](evidence/)

## Attribution

Matthew and Frankie set the design goals, playtested changes together over Discord, and directed all map, throw-physics, ring-size, and UI revisions. AI coding assistants (ChatGPT, Claude, Codex, and Gemini) were used for planning, Luau scripting assistance, Studio playtest verification, and documentation formatting, as detailed in the milestone PDFs.
