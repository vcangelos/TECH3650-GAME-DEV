# BreakBricks | Arena balance
Team 1 · TECH 3650 · December 15, 2026

These notes cover the earlier version 147 arena milestone. For the final game, open [BreakBricks_Final.rbxl](../BreakBricks_Final.rbxl) in Roblox Studio and press **Play**. The final long-shot threshold is 40 rounded studs.

## Team Create draft

On December 15, Studio saved the changes to [Team 1's BreakBricks place](https://www.roblox.com/games/104045118137429) as **version 147**. The save did not publish the game. After reopening from Roblox, all 11 gameplay scripts matched the local build byte for byte. The checks also confirmed the locations of the 130 moved parts, 110 obstacle and trim parts, and 12 archived ramp pieces.

In an isolated single-player Studio session, an automated slam started the five-second pickup lock. The HUD and marker counted down together from 5 to 1. A player waiting on the pad received the ball about 0.03 seconds after the deadline. Both music tracks loaded.

An initial idle test dropped the ball at the player's own spawn and possession resumed before the idle timeout. A second test dropped it away from spawn and left it untouched. It returned to center after 10 seconds, stayed locked for 5 seconds and was picked up about 0.02 seconds after the lock ended. These checks used scripted actions. Simultaneous pickups in a multiplayer match remain untested.

## Movement

- Hold **Shift** while moving to sprint at 26 studs per second. A full bar now lasts **3.5 seconds**, down from 4. An empty bar takes 3 seconds to refill. Releasing early keeps the existing 0.65-second delay before recovery.
- Press **Space** again in the air for the higher second jump. The **1.75-second cooldown** starts on use. The HUD counts down, and the charge returns once the timer has expired and the player has landed. Normal jumps still work during the countdown.
- Gold trails and a short whoosh signal an active sprint. A cyan pulse, sparks and a different whoosh signal a successful second jump.
- Press **M** to mute or resume the two full-length music tracks. The movement, pickup and scoring sounds remain active. The first available track plays, then the playlist alternates as tracks finish. Roblox loads the audio from the Creator Store.
  - [Moshi](https://create.roblox.com/store/asset/7024340270) by Pegboard Nerds & Tokyo Machine
  - [Future Funk A](https://create.roblox.com/store/asset/1846493013) by Lars Kurz
  - Movement sounds from Pro Sound Effects for [sprinting](https://create.roblox.com/store/asset/9120704709) and the [air jump](https://create.roblox.com/store/asset/9126014962)

## Court and scoring

Both towers, their rings, ladders and spawn plates moved 32 studs farther from midfield. Each ring is now 129.5 studs from center. Angled walls and staggered hurdles guard the sides. A raised transparent panel at each end deflects direct high throws while leaving room to move underneath or shoot from an angle.

Returning to a spawn plate no longer moves either team or the ball. The shared reset, its recharge rule and the HUD prompt are gone. Spectator mode is unchanged.

## When the ball returns to center

A slam or thrown goal that keeps the round going starts a **5-second pickup delay** for both teams when the ball reappears. The same delay applies when a dropped or thrown ball goes untouched for 10 seconds and returns to center. The HUD and marker above the ball count down together. Anyone still in range can automatically pick up the ball when it unlocks.

Each round opens with immediate pickup. Live drops, interceptions and the existing 1.5-second restriction on reclaiming your own throw are unchanged. To adjust the shared delay, change RESPAWN_PICKUP_DELAY in ReplicatedStorage.GameConfig.

## Five-second lock check

A controlled-clock Luau test exercised the game scripts for both teams. After a slam, a two-point throw, an idle drop or an idle throw, pickup was blocked at 4.999 seconds and allowed at 5.000 seconds. The HUD and marker counted down from 5 to 1. The idle timer remained at 10 seconds and the start of a round stayed unlocked.

## Earlier Studio retest with a three-second lock

A single-player Studio test copy passed 45 scripted checks. The avatar landed before the countdown ended. The jump became available again 1.7503 seconds after the second takeoff. A separate Luau test using a simulated clock blocked reuse at 1.749 seconds and allowed it at 1.750. The HUD rounds remaining time up to tenths of a second.

- The server blocked early pickups after a slam, a two-point throw, an idle drop and an idle throw. In all four cases a waiting player received the ball within 0.02 seconds after the shared deadline. The HUD and marker showed 3, 2 and 1.
- Both songs loaded and produced an audio signal in Studio. Seeking near the end of one track triggered the next. Mute, unmute, both movement sounds, the jump emitters and sprint trail activation passed their checks.
- The checks used one local client with scripted inputs. Simultaneous pickups by multiple players and audio access in a published game are untested.

## Earlier court retest

An instrumented, single-player copy passed 43 automated checks. The clean place file contains no test sequence. These scripted throws used the game's throw handling and physics. They cover specific trajectories, and multiplayer balance still needs a live match.

| Check | Observed result |
| --- | --- |
| Full sprint and recovery | Sprint ended after about 3.5 seconds. Walking speed returned to 16 and the bar refilled in about 3 seconds. |
| Second jump | The extra jump remained higher. Landing early kept the timer active. Normal jumps worked and early second jumps were blocked. |
| Direct throw after the same run-up | Scored 2 on the original layout. Hit the panel for 0 on both ends of the revised court. |
| Diagonal approach | Scored 2 at each end. |
| Spawn plates and access | Both teams respawned at the moved plates. No shared reset fired. All four ladder approaches passed clearance checks. |

Movement tuning is in `source/ReplicatedStorage.MovementRules.luau`. The court geometry is stored in the place file.
