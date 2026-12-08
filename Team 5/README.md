City Tycoon Vault — Project 2

Michael Orenaiya | TECH 3650

City Tycoon Vault is a three-stage Roblox game. Find the vault key, race through the city checkpoints, and collect all 50 required coins to reach the finish.

Open and play

Download City-Tycoon-Project-2.rbxl and open it in Roblox Studio.

Press F5 to play solo. For multiplayer testing, select Server & Clients, set the count to 2, and press F7.

Use WASD to move, Space to jump, and E when an interaction prompt appears. Right-click and drag to rotate the camera.

Stage

Objective

1. City Starter

Find the gold key near spawn, collect at least five required coins, and use the bank vault gate.

2. Vault Relay

Use the teal terminal inside the vault and start the 45-second run. Follow the numbered marker and activate the three scattered street checkpoints in order. The timer and checkpoint count are in the top-left corner.

3. City Finish

Collect all 50 required coins, including elevated coins, and activate the green finish lane.

Stage instructions appear for 10 seconds. The active relay timer remains visible throughout the run. The shared bonus coin near spawn is separate from the 50 required coins.

Customize your avatar

Published Roblox game

Sign in to the Roblox Avatar Editor with the same account you use to play. Equip the clothing, hair, or accessories you want, then leave and rejoin the published game.

Roblox Studio preview

Stop the playtest.

In Explorer, open ServerScriptService → CityBuilder.

Find the addStudioAvatar function. Change skin, shirt, or trousers to customize the preview colors.

Save and press F5 to see the result.

For a blue shirt on every Studio test avatar, replace the local shirt line with:

local shirt = Color3.fromRGB(30, 105, 220)

The Studio preview uses built-in parts to display an avatar when external avatar assets fail to load.

Source and testing

The source ZIP contains the Luau scripts and the progression simulation. After extracting the ZIP, run node progression-simulation.js from its root. The simulation covers vault eligibility, checkpoint order, duplicates, timeouts, retries, independent player progress, and the 50-coin finish gate.
