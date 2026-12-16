# BreakBricks | Team 1

Matthew Ngoy and Frankie Sosa · TECH 3650-01 · Kean University · Fall 2026

**[Download the final Roblox Studio place](project2/BreakBricks_Final.rbxl)** and open it in Studio. Choose **Play** for a solo check or **Server & Clients** with two clients to try both sides. The place contains the court, interface and scripts. No setup or script imports are needed. Roblox streams the music and effects.

This file is the December 15 export of Team Create version 151. The [Roblox experience](https://www.roblox.com/games/104045118137429) may point to an earlier published version. The November V2 file is a milestone.

## How to play

Walk within five studs of the gold ball at midfield. Take it to the opposing tower. Carry it through the roof ring for one point or shoot from farther out for two. For a throw, the server rounds the distance from the player's position at release to the center of the opposing scoring zone. A rounded distance of 40 studs or more earns two points. Shorter shots earn one.

| Action | Control |
| --- | --- |
| Move and sprint | WASD to move. Hold Shift for up to 3.5 seconds of sprint. |
| Jump | Space, then Space again in the air. After the second jump, land and wait for the 1.75-second cooldown to expire. |
| Shoot | Hold E or left click to charge. Follow the arc and release to throw. Use E if a tool is equipped. |
| Cancel a shot | Q or right click |
| Toggle music | M leaves pickup and scoring sounds on. |

Reach six points or lead after five minutes to win the round. Three round wins take the match. If it reaches the five-round limit, the higher number of round wins decides the result. Equal totals produce a tie. Round one has stationary obstacles, round two introduces moving platforms and round three activates all seven pairs.

An untouched loose ball returns to midfield after ten seconds. After that reset or a goal during the round, both teams see the same five-second countdown. Opening possession has no delay. A player waiting in range can collect the ball as soon as the timer expires.

## How the game works

The [13 active scripts](project2/source/) are exported from the final place. Dots in each filename show its location in Explorer.

- **Possession and scoring.** [BreakBricksServer](project2/source/ServerScriptService.BreakBricksServer.luau) owns the ball, clock and score. The client sends a direction and power through the ThrowBall RemoteEvent. The server checks possession, limits power and checks the ball's path through the opposing ring. It publishes the result through MatchState attributes and announcements.
- **Interface and feedback.** [HUDController](project2/source/StarterGui.BreakBricksHUD.HUDController.luau) reads those attributes. [ThrowBallClient](project2/source/StarterPlayer.StarterPlayerScripts.ThrowBallClient.luau) draws the predicted arc. [BreakBricksFeedback](project2/source/StarterPlayer.StarterPlayerScripts.BreakBricksFeedback.luau) highlights the target and plays a cue on pickup or a confirmed score.
- **Shared rules.** [GameConfig](project2/source/ReplicatedStorage.GameConfig.luau) sets the live scoring threshold, clock and delays. An older comment in the server header still mentions 30 studs. The server, HUD and preview use the configured value of 40. [MovementRules](project2/source/ReplicatedStorage.MovementRules.luau) supplies the stamina and jump settings.
- **Court.** [AerialObstacleMotion](project2/source/ServerScriptService.AerialObstacleMotion.luau) moves mirrored obstacles from their home positions according to the round.

## Development and verification

| Milestone | Evidence |
| --- | --- |
| Nov 13 · Objective visibility | The status panel hid the ball [before](project2/evidence/10_before_carry.png). Moving it above the hotbar cleared the view [afterward](project2/evidence/11_after_carry.png). |
| Nov 20 · Feedback | [Moving obstacles](project2/evidence/04_moving_obstacles.png), [scoring](project2/evidence/05_scoring_playtest.png) and [scripted audio and pulse checks](project2/evidence/runtime_checks_week11.json) |
| Dec 1 to 8 · Flight and rounds | [Issue log](project2/docs/Week13_QA_Readiness_Summary.md), [three-round Studio run](project2/evidence/runtime_checks_dec8.json) and [aiming checks](project2/evidence/runtime_checks_throw_preview_dec8.json) |
| Dec 15 · Court and movement | [Arena tuning, music credits and earlier Studio checks](project2/docs/Arena_balance.md) |
| Dec 15 · Final export | [Final build verification](project2/docs/Final_checks.md) |

The earlier records use the rules in effect on their test dates. Frankie's round structure, hazard progression and scoring rules build on the one-ball redesign. Matthew directed revisions to the throw physics, target size and interface. The team tested together over Discord. ChatGPT, Claude, Codex and Gemini assisted with planning, scripting, debugging, Studio checks and documentation. Scripted checks are identified separately from human playtests.

## Project 1 Archive — Capture the Flag

Preserved unchanged from October 16, 2026:

- [Roblox place file](breakbricks_proj1.rbxl)
- [Project 1 report](BreakBricks_Project1_Submission.pdf) and [editable text](BreakBricks_Project1_Editable_Text.txt)
- [Historical CTF server script](source/CTFServer_v82.server.luau)
- [Project 1 screenshots](evidence/)
