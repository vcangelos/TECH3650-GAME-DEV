# BreakBricks | Final checks

Team 1 · December 15, 2026 · Studio export of Team Create v151

Open [BreakBricks_Final.rbxl](../BreakBricks_Final.rbxl) in Roblox Studio. The 13 active files in [source](../source/) match the embedded scripts byte for byte. Six additional scripts remain in archived folders in ServerStorage. The Studio download contains 1,634 instances.

Place SHA-256 `5f7c94175b73c414d43e8c4abebde34ac91f8ac72805b1a7eddeb651b571b273`

## Single-player Studio run

A separate local copy of the submitted file ran in Play mode. Scripted positioning moved one avatar to the center pad and then to the opposing ring. The game handled pickup, scoring, the return to center and the lock. The test did not write the score or force possession.

| Step | Expected behavior | Observation |
| --- | --- | --- |
| [Join](../evidence/12_final_onboarding.jpg) | The player sees the scoring rules and team target. | The card identified Red, the Blue ring, the 40-stud target and the six-point round. |
| [Reach center](../evidence/13_final_carry.jpg) | The player takes possession and sees the shot value. | The score was 0-0. The HUD showed two-point range at 141 studs. |
| [Carry into Blue's ring](../evidence/14_final_slam.jpg) | Red gains a point and the ball returns to center. | Red led 1-0. The goal message showed +1 and the lock started at five seconds. |
| [Wait at midfield](../evidence/15_final_wait.jpg) | Both teams have to wait until the lock expires. | The player stood in range without the ball during the countdown, then regained possession when the lock expired. |

The [recorded states](../evidence/studio_final.json) show the score, ball state, HUD text and remaining delay. Studio reported a startup wait for the HUD. Both the movement panel and match HUD subsequently appeared. This run used one client. A contested simultaneous pickup remains a useful two-client test.

## Studio throws at 39 and 40 studs

The same scripted Red avatar took two shots from ring height. For each shot, the test fixed the release position and sent a direction and power of 110 through ThrowBall. Studio simulated the flight. The server registered both throws, awarded points and returned the ball to center.

| Release distance | HUD before release | Red score | Evidence |
| --- | --- | --- | --- |
| 39 studs | YOU HAVE THE BALL | 1 to 2 | [Goal](../evidence/16_goal_39.jpg) and [states](../evidence/throw39.json) |
| 40 studs | YOU HAVE THE BALL / 2-PT RANGE | 2 to 4 | [Goal](../evidence/17_goal_40.jpg) and [states](../evidence/throw40.json) |

These two controlled shots check the scoring boundary. They do not measure how easily players can line up a shot while moving.

## Offline rules checks

The [Lune script](../checks/Final_rules.luau) reads the server logic, movement module and ring positions from the exported place. It supplies simulated players, ball positions and a controlled clock. From the project2 directory, run `lune run checks/Final_rules.luau` with Lune 0.11.2. Lune is optional for playing the game.

- For each team, releases at 39.00 and 39.49 studs earned one point. Releases at 39.50 and 40.00 earned two. The server rounds to the nearest whole stud before comparing against 40.
- Across those eight cases a player waiting on the pad was blocked at 4.999 seconds and eligible at 5.000 seconds.
- Holding sprint while stationary for one second cost no stamina. Continuous running exhausted a full bar after 3.50 seconds. A full recharge took 3.00 seconds.

[Full results and method](../checks/Final_rules_results.txt). The offline test checks the decision after a ball reaches the ring. The earlier [December 8 run](../evidence/runtime_checks_dec8.json) covers flight and three rounds under the earlier rules.
