-- Run from the folder containing the final place with Lune 0.11.2.
-- Optional first argument: a different path to the .rbxl file.
local rb = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local file = require("@lune/process").args[1] or "BreakBricks_Final.rbxl"
local place = rb.deserializePlace(fs.readFile(file))
local storage = place.ReplicatedStorage
local config = luau.load(storage.GameConfig.Source, {environment = {Color3 = rb.Color3}})()
local rules = luau.load(storage.MovementRules.Source)()
local server = place.ServerScriptService.BreakBricksServer.Source

-- Run the original functions in the place. Supply the player, clock and
-- network interfaces locally so the test needs no running Roblox server.
local function section(first, after)
    local start = assert(server:find(first, 1, true), first)
    local finish = assert(server:find(after, start + 1, true), after)
    return server:sub(start, finish - 1)
end
local function geometry(part)
    return {Position = part.CFrame.Position, Size = part.Size, CFrame = part.CFrame}
end
local rings = {
    Red = geometry(place.Workspace.Rings.RedRing.ScoreZone),
    Blue = geometry(place.Workspace.Rings.BlueRing.ScoreZone),
}
local setup = [[
return function(team, origin, target, now, state, player)
    local workspace = {GetServerTimeNow = now}
    local Players = {GetPlayers = function() return {player} end}
    local announce = {FireAllClients = function() end}
    local matchState = {
        GetAttribute = function(_, k) return state[k] end,
        SetAttribute = function(_, k, val) state[k] = val end,
    }
    local function playEffect() end
    local function getLivingRoot() return player.root end
    local lastThrowOrigin, lastThrowerTeam, lastThrowerName = origin, team, player.Name
    local lastThrower, carrier, winner, prevBallPos
    local roundActive, ballVersion, noPickupUntil = true, 0, 0
    local ball
    local function spawnBall(position)
        ball = {Position = position, Parent = workspace,
            Destroy = function() end, FindFirstChild = function() return nil end}
        state.position = position
    end
    spawnBall(target)
]]
local build = luau.load(table.concat({
    setup,
    section("local SCORE_TO_WIN =", "-- MAP OBJECTS"),
    section("local function isPlaying(", "local function playEffect("),
    section("local function setBallState(", "-- BALL --"),
    section("local function removeBall(", "local function armBallReset("),
    section("local function insideRing(", "-- ROUNDS --"),
    "return checkBall\nend",
}, "\n"), {environment = {
    Config = config, rings = rings, ballPad = geometry(place.Workspace.BallSpawn.BallPad),
    Vector3 = rb.Vector3, Vector2 = rb.Vector2, CFrame = rb.CFrame,
    Instance = {new = function() return {} end}, print = function() end,
}})()

assert(config.THROW_SCORE_DISTANCE == 40 and config.RESPAWN_PICKUP_DELAY == 5)
for _, team in {"Red", "Blue"} do
    local target = rings[if team == "Red" then "Blue" else "Red"].Position
    for _, case in {{39, 1}, {39.49, 1}, {39.5, 2}, {40, 2}} do
        local distance, expected = case[1], case[2]
        local origin = target + rb.Vector3.new(if team == "Red" then -distance else distance, 0, 0)
        local t, state = 0, {}
        local player = {Name = "Waiting", Team = {Name = team}, SetAttribute = function() end}
        local step = build(team, origin, target, function() return t end, state, player)
        step()
        local points = state[team .. "Score"]
        assert(points == expected and state.BallState == "Center" and state.BallPickupAt == 5)
        player.root = {Position = state.position, CFrame = rb.CFrame.new(state.position)}
        t = 4.999
        step()
        assert(state.BallState == "Center" and state.BallPickupAt == 5)
        t = 5
        step()
        assert(state.BallState == "Carried" and state.BallCarrier == player.Name and state.BallPickupAt == 0)
        print(string.format("PASS  %-4s  %5.2f studs  +%d  pickup blocked at 4.999 s, allowed at 5.000 s", team, distance, points))
    end
end

local sprint = rules.newSprint()
rules.step(sprint, 1, true, false)
assert(not sprint.active and sprint.left == 3.5)
for _ = 1, 69 do rules.step(sprint, 0.05, true, true) end
assert(sprint.active and sprint.left > 0)
rules.step(sprint, 0.05, true, true)
assert(sprint.exhausted and not sprint.active and sprint.left == 0)
for _ = 1, 59 do rules.step(sprint, 0.05, true, true) end
assert(sprint.exhausted and sprint.left < 3.5)
rules.step(sprint, 0.05, true, true)
assert(not sprint.exhausted and sprint.left == 3.5)
print("PASS  Sprint held still for 1 s cost no stamina. Moving exhausted it at 3.50 s. Full recovery at 3.00 s.")
