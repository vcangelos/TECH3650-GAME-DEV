# Monster Hunter 2D

**Developer:** Ryan Ali  
**Course:** TECH 3650 – Game Design, Project 2  
**Date:** December 15, 2026

## About the Game

Monster Hunt is a 2D, turn-based Roblox game inspired by Monster Hunter. Players complete hunts, manage combat resources, collect materials, upgrade equipment, and unlock more difficult monsters. The final objective is to defeat Zinogre.

## How to Run

1. Open the submitted Roblox Studio project file (.rbxl) in Roblox Studio.
2. Click Play or press F5 to start the game.
3. Select Practice to play the Dodogama tutorial or Hunt to begin an available quest.
4. Use the on-screen buttons to play. Press Stop in Roblox Studio to end the test session.

No external software is required beyond Roblox Studio for local playtesting. Persistent data saving may require a published experience and appropriate Studio API access settings.

## Gameplay and Controls

The game is controlled using on-screen menus and buttons.

- **Attack:** Damage the monster and consume weapon sharpness.
- **Guard:** Defend against an incoming attack and consume sharpness.
- **Sharpen:** Restore weapon sharpness.
- **Heal:** Restore hunter health using a limited healing resource.
- **Equipment / Inventory:** View equipment and collected items.
- **Smithy / Shop:** Access equipment and crafting options.

Pay attention to the hunter's health, sharpness meter, remaining heals, and monster attack warnings. Monster health is hidden, so combat messages help communicate its condition. If a hunt fails, return to monster selection and try again.

## Quest Progression

| Stage | Monster |
| --- | --- |
| Tutorial (replayable) | Dodogama |
| Level 1 | Anjanath |
| Level 2 | Rathalos |
| Level 3 – Final Slay Quest | Zinogre |

Complete available hunts to progress and unlock later quests.

## Technical Overview

The project uses Luau, Roblox UI components, ModuleScripts, and RemoteEvents. GameClient and UI modules manage player input and display, while GameServer manages hunt state and validates actions. CombatService handles combat, with separate services for inventory, crafting, progression, and player data. GameRemote communicates requests and updated state between the client and server.

## Testing and Known Limitations

The game was tested in Roblox Studio, including quest selection, equipment display, the Anjanath encounter, and the quest failure screen. Server-side turn handling was revised to reduce the risk of duplicate enemy turns. Full progression, rapid-click stress testing, and multi-client behavior were not fully documented. The experience is designed around individual hunts rather than cooperative multiplayer.

## Credits and AI Assistance

Monster Hunter is owned by Capcom. Fan artwork and other asset credits are acknowledged in the in-game Credits menu. This is an educational, fan-inspired project.

ChatGPT was briefly used to assist with scripting and how to set up the UI. Changes were reviewed and tested in Roblox Studio as described in the accompanying project report.
