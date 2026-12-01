-- BreakBricksServer (ServerScriptService)
--
-- BreakBricks V2: an "Uplink"-style ball game for Red vs Blue, converted from the
-- Project 1 Capture the Flag script. The old script is kept (disabled) in
-- ServerStorage > Legacy_Project1_CTF > Scripts for reference.
--
-- Kept from Project 1: the round loop, the 5-minute timer, first to 3 wins,
-- intermission ForceFields, the Wins/Losses leaderboard, and rebuilding the
-- objective from scratch instead of moving it.
-- Changed: the two flags are replaced by ONE neutral ball, and each team has ONE
-- scoring ring on top of its tower.
--
-- How a round goes:
--   1. The ball appears on the pad in the middle of the arena.
--   2. Walk into the ball to grab it. It floats above your head so everyone can
--      see who has it.
--   3. Carry it into the ENEMY team's ring (on top of their tower) for 1 point,
--      or press E / Left Click to throw it -- a thrown ball that lands in the
--      enemy ring also scores. The ball goes back to the center pad after a goal.
--   4. If the carrier dies, the ball drops where they fell and anyone can grab it.
--      If nobody does within DROP_RESET seconds, it goes back to the center pad.
--   5. First team to SCORE_TO_WIN, or the higher score when time runs out, wins.
--
-- The HUD (StarterGui > BreakBricksHUD) reads the match from Attributes on
-- ReplicatedStorage > MatchState, so this script never touches the GUI directly:
--   Phase        "Starting", "Playing" or "RoundOver"
--   Round        round number
--   TimeLeft     seconds left in the round
--   RedScore / BlueScore / ScoreToWin
--   BallState    "Center", "Carried", "Dropped", "Thrown" or "None" (between rounds)
--   BallCarrier  name of the player holding the ball ("" if nobody)
--   BallTeam     team of the player holding the ball ("" if nobody)
--   BallResetAt  server time when a dropped ball returns to center (0 otherwise)
--   Winner       "Red", "Blue", "Tie" or ""
--   NextRoundAt  server time when the next round starts (during RoundOver)
-- One-time messages (pickups, drops, goals, round results) go out on the
-- ReplicatedStorage > Announce RemoteEvent.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))

-- SETTINGS -------------------------------------------------------------------
-- The numbers live in ReplicatedStorage > GameConfig so the HUD shows the same rules.

local SCORE_TO_WIN = Config.SCORE_TO_WIN
local ROUND_TIME = Config.ROUND_TIME
local INTERMISSION = Config.INTERMISSION
local DROP_RESET = Config.DROP_RESET
local PICKUP_RANGE = Config.PICKUP_RANGE
local CARRY_HEIGHT = Config.CARRY_HEIGHT
local MIN_THROW_POWER = Config.MIN_THROW_POWER
local MAX_THROW_POWER = Config.MAX_THROW_POWER
local REGRAB_COOLDOWN = Config.REGRAB_COOLDOWN
local BALL_HOVER = 2.5 -- how high the ball floats above the center pad
local CHECK_EVERY = 0.1 -- seconds between pickup/scoring checks

local PLAYING_TEAMS = { Red = true, Blue = true } -- Spectators can't touch the ball

-- MAP OBJECTS ----------------------------------------------------------------

local ballPad = workspace:WaitForChild("BallSpawn"):WaitForChild("BallPad")
local ringsFolder = workspace:WaitForChild("Rings")
local rings = {
	Red = ringsFolder:WaitForChild("RedRing"):WaitForChild("ScoreZone"),
	Blue = ringsFolder:WaitForChild("BlueRing"):WaitForChild("ScoreZone"),
}
local ballTemplate = ServerStorage:WaitForChild("BallTemplate")

-- SHARED STATE FOR THE HUD -----------------------------------------------------

local matchState = Instance.new("Folder")
matchState.Name = "MatchState"
matchState:SetAttribute("Phase", "Starting")
matchState:SetAttribute("Round", 0)
matchState:SetAttribute("TimeLeft", ROUND_TIME)
matchState:SetAttribute("RedScore", 0)
matchState:SetAttribute("BlueScore", 0)
matchState:SetAttribute("ScoreToWin", SCORE_TO_WIN)
matchState:SetAttribute("BallState", "None")
matchState:SetAttribute("BallCarrier", "")
matchState:SetAttribute("BallTeam", "")
matchState:SetAttribute("BallResetAt", 0)
matchState:SetAttribute("Winner", "")
matchState:SetAttribute("NextRoundAt", 0)
matchState.Parent = ReplicatedStorage

local announce = Instance.new("RemoteEvent")
announce.Name = "Announce"
announce.Parent = ReplicatedStorage

local throwBallEvent = Instance.new("RemoteEvent")
throwBallEvent.Name = "ThrowBall"
throwBallEvent.Parent = ReplicatedStorage

local winner = nil -- "Red", "Blue" or "Tie" once the round is decided
local roundActive = false
local intermissionActive = false
local round = 0

local ball = nil -- the ball Part that's in the world right now
local carrier = nil -- the Player holding the ball, or nil
local ballVersion = 0 -- goes up whenever the ball changes hands, so old reset timers know they're stale
local lastThrower = nil -- the Player who last threw the ball, so thrown goals credit them
local noPickupUntil = 0 -- server time before which the thrower can't re-grab their throw

-- HELPERS --------------------------------------------------------------------

-- The player's HumanoidRootPart if they're alive, otherwise nil
local function getLivingRoot(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return root
	end
	return nil
end

local function isPlaying(player)
	return player.Team ~= nil and PLAYING_TEAMS[player.Team.Name] == true
end

local function enemyOf(teamName)
	return if teamName == "Red" then "Blue" else "Red"
end

-- Same cosmetic explosion Project 1 used for flag events: no blast pressure,
-- so it can't fling or hurt anyone
local function playEffect(position)
	local explosion = Instance.new("Explosion")
	explosion.Position = position
	explosion.BlastPressure = 0
	explosion.DestroyJointRadiusPercent = 0
	explosion.Parent = workspace
end

local function setBallState(state, player)
	matchState:SetAttribute("BallState", state)
	matchState:SetAttribute("BallCarrier", if player then player.Name else "")
	matchState:SetAttribute("BallTeam", if player and player.Team then player.Team.Name else "")
	if state ~= "Dropped" then
		matchState:SetAttribute("BallResetAt", 0)
	end
end

-- BALL -----------------------------------------------------------------------

-- Like the Project 1 flags, the ball is rebuilt from a template instead of being
-- moved, so a ball that fell out of the world with its carrier can't break the game.
-- loose = true gives it real physics so it falls, bounces and rolls like a basketball.
local function spawnBall(position, loose)
	if ball then
		ball:Destroy()
	end
	ball = ballTemplate:Clone()
	ball.Name = "Ball"
	-- Basketball-like bounce: high elasticity, low friction
	ball.CustomPhysicalProperties = PhysicalProperties.new(
		Config.BALL_DENSITY, Config.BALL_FRICTION, Config.BALL_ELASTICITY
	)
	if loose then
		ball.Anchored = false
		ball.CanCollide = true
	else
		ball.Anchored = true
		ball.CanCollide = false
	end
	if loose then
		-- Cancel part of gravity so charged throws fly higher and hang longer.
		-- The force is set from the ball's mass, so it scales with BALL_DENSITY.
		local attachment = Instance.new("Attachment")
		attachment.Name = "BallAntigravityAttachment"
		attachment.Parent = ball
		local antigravity = Instance.new("VectorForce")
		antigravity.Name = "BallAntigravity"
		antigravity.Attachment0 = attachment
		antigravity.Force = Vector3.new(
			0,
			(1 - Config.BALL_GRAVITY_SCALE) * ball:GetMass() * workspace.Gravity,
			0
		)
		antigravity.Parent = ball
	end
	ball.CFrame = CFrame.new(position)
	ball.Parent = workspace
end

-- Take the ball out of the world and clear whoever was holding it
local function removeBall()
	if ball then
		ball:Destroy()
		ball = nil
	end
	if carrier then
		carrier:SetAttribute("HasBall", nil)
		carrier = nil
	end
	lastThrower = nil
	noPickupUntil = 0
	ballVersion += 1
end

-- A fresh ball on the center pad. The pad is a cylinder lying on its side, so its
-- thickness is Size.X.
local function ballToCenter()
	removeBall()
	spawnBall(ballPad.Position + Vector3.new(0, ballPad.Size.X / 2 + BALL_HOVER, 0), false)
	setBallState("Center")
end

-- Weld the ball above the carrier's head
local function pickUp(player, root)
	ballVersion += 1
	carrier = player
	lastThrower = nil
	player:SetAttribute("HasBall", true)

	-- Stop the antigravity force while carried, or it would lift the carrier
	local antigravity = ball:FindFirstChild("BallAntigravity")
	if antigravity then
		antigravity.Enabled = false
	end

	ball.CFrame = root.CFrame * CFrame.new(0, CARRY_HEIGHT, 0)
	ball.CanCollide = false
	ball.Massless = true -- otherwise carrying it would slow the player down
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = ball
	weld.Parent = ball
	ball.Anchored = false

	setBallState("Carried", player)
	announce:FireAllClients("Pickup", player.Name, player.Team.Name)
end

-- If nobody grabs a loose ball in time, send it back to the center pad
local function armBallReset()
	matchState:SetAttribute("BallResetAt", workspace:GetServerTimeNow() + DROP_RESET)
	local myVersion = ballVersion
	task.delay(DROP_RESET, function()
		if ballVersion == myVersion and roundActive and not winner then
			ballToCenter()
			announce:FireAllClients("Reset")
		end
	end)
end

-- Carrier died, respawned or left: the ball drops with real physics and bounces
-- where they fell
local function dropBall(player)
	if carrier ~= player then
		return -- they weren't holding it
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local dropFrom = root and root.Position
	local teamName = if player.Team then player.Team.Name else ""
	removeBall() -- also clears the carrier

	if not roundActive or winner then
		return -- between rounds, startRound() puts a new ball out
	end

	if not dropFrom then
		ballToCenter()
		announce:FireAllClients("Reset")
		return
	end

	spawnBall(dropFrom + Vector3.new(0, 2, 0), true)
	setBallState("Dropped")
	armBallReset()
	announce:FireAllClients("Drop", player.Name, teamName)
end

-- THROWING ---------------------------------------------------------------------

-- The carrier asked to throw (ThrowBallClient fires ThrowBall on releasing E /
-- Left Click, with the charge level as a power value and the camera's full look
-- direction as the aim, so the ball can be lobbed upward, fired downward or
-- thrown anywhere in between). The server validates everything: the sender must
-- actually be carrying the ball, the aim must be a usable direction, and the
-- power is clamped to the configured range so a modified client can't throw
-- superhuman distances.
throwBallEvent.OnServerEvent:Connect(function(player, aimDirection, power)
	if carrier ~= player or not roundActive or winner or not ball then
		return
	end
	if typeof(aimDirection) ~= "Vector3" then
		return
	end
	if typeof(power) ~= "number" or power ~= power then -- reject NaN/missing values
		power = MIN_THROW_POWER
	end
	power = math.clamp(power, MIN_THROW_POWER, MAX_THROW_POWER)
	if aimDirection.Magnitude ~= aimDirection.Magnitude -- NaN direction
		or aimDirection.Magnitude < 0.05 then
		return -- no usable direction
	end
	local aim = aimDirection.Unit

	local root = getLivingRoot(player)
	if not root then
		return
	end

	local teamName = if player.Team then player.Team.Name else ""
	removeBall() -- destroys the welded ball and clears the carrier

	-- A fresh physics ball launched straight along the camera aim
	spawnBall(root.Position + Vector3.new(0, 3, 0) + aim * 2, true)
	ball.AssemblyLinearVelocity = aim * power

	lastThrower = player
	noPickupUntil = workspace:GetServerTimeNow() + REGRAB_COOLDOWN
	setBallState("Thrown")
	armBallReset()
	announce:FireAllClients("Throw", player.Name, teamName)
end)

-- FORCEFIELD DURING INTERMISSION (unchanged from Project 1) ----------------------

local function protectPlayer(player)
	local character = player.Character
	if character and not character:FindFirstChild("RoundForceField") then
		local field = Instance.new("ForceField")
		field.Name = "RoundForceField"
		field.Visible = true
		field.Parent = character
	end
end

local function removeProtection(player)
	local character = player.Character
	if character then
		local field = character:FindFirstChild("RoundForceField")
		if field then
			field:Destroy()
		end
	end
end

-- Shield everyone as soon as the round is decided
local function beginIntermission()
	if intermissionActive then
		return
	end
	roundActive = false
	intermissionActive = true
	for _, player in Players:GetPlayers() do
		protectPlayer(player)
	end
end

-- SCORING --------------------------------------------------------------------

-- Is a position inside a ring's score zone? The zone is a cylinder whose axis is
-- the part's X axis, so depth is measured along X and the radius across Y and Z.
-- A little extra room makes fast dunks count.
local function insideRing(zone, position)
	local offset = zone.CFrame:PointToObjectSpace(position)
	local depth = zone.Size.X / 2 + 2
	local radius = zone.Size.Y / 2 + 1
	return math.abs(offset.X) <= depth and Vector2.new(offset.Y, offset.Z).Magnitude <= radius
end

local function score(player)
	local teamName = player.Team.Name
	local zone = rings[enemyOf(teamName)]
	removeBall()
	playEffect(zone.Position)

	player.leaderstats.Points.Value += 1
	local newScore = matchState:GetAttribute(teamName .. "Score") + 1
	matchState:SetAttribute(teamName .. "Score", newScore)
	announce:FireAllClients("Score", player.Name, teamName)
	print("BreakBricks: " .. player.Name .. " scored for " .. teamName .. " (" .. newScore .. "/" .. SCORE_TO_WIN .. ")")

	if newScore >= SCORE_TO_WIN then
		winner = teamName
		setBallState("None")
		beginIntermission() -- shield everyone immediately on the winning point
	else
		ballToCenter()
	end
end

-- Runs every CHECK_EVERY seconds: did the carrier reach the enemy ring, or did
-- someone walk into a loose ball? A distance check is more reliable than Touched
-- for an anchored ball and for players moving fast through the ring.
local function checkBall()
	if not roundActive or winner or not ball then
		return
	end

	if carrier then
		local root = getLivingRoot(carrier)
		if root and isPlaying(carrier) and insideRing(rings[enemyOf(carrier.Team.Name)], root.Position) then
			score(carrier)
		end
		return
	end

	if ball.Position.Y < -20 then -- fell out of the world somehow
		ballToCenter()
		return
	end

	-- A thrown ball that reaches the enemy ring scores for the thrower's team
	if lastThrower and lastThrower.Team and PLAYING_TEAMS[lastThrower.Team.Name] then
		if insideRing(rings[enemyOf(lastThrower.Team.Name)], ball.Position) then
			score(lastThrower)
			return
		end
	end

	local now = workspace:GetServerTimeNow()
	for _, player in Players:GetPlayers() do
		-- The thrower can't instantly re-grab their own throw
		if player ~= lastThrower or now >= noPickupUntil then
			local root = getLivingRoot(player)
			if root and isPlaying(player) and (root.Position - ball.Position).Magnitude <= PICKUP_RANGE then
				pickUp(player, root)
				return
			end
		end
	end
end

-- ROUNDS ---------------------------------------------------------------------

-- New round: scores and points reset, everyone respawns, ball goes to the center
local function startRound()
	winner = nil
	roundActive = false
	round += 1

	matchState:SetAttribute("Round", round)
	matchState:SetAttribute("RedScore", 0)
	matchState:SetAttribute("BlueScore", 0)
	matchState:SetAttribute("Winner", "")
	matchState:SetAttribute("TimeLeft", ROUND_TIME)
	matchState:SetAttribute("NextRoundAt", 0)

	removeBall()
	for _, player in Players:GetPlayers() do
		player.leaderstats.Points.Value = 0
		player:LoadCharacter()
	end

	ballToCenter()
	intermissionActive = false
	for _, player in Players:GetPlayers() do
		removeProtection(player)
	end
	roundActive = true
	matchState:SetAttribute("Phase", "Playing")
	announce:FireAllClients("RoundStart", round)
end

-- PLAYERS --------------------------------------------------------------------

local function setupPlayer(player)
	-- A folder named "leaderstats" shows up on the player list automatically
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local points = Instance.new("IntValue")
	points.Name = "Points" -- goals this round (was "Captures" in Project 1)
	points.Parent = leaderstats

	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Parent = leaderstats

	local losses = Instance.new("IntValue")
	losses.Name = "Losses"
	losses.Parent = leaderstats

	-- If the carrier dies or respawns, the ball drops instead of staying on the old body
	player.CharacterAdded:Connect(function(character)
		if intermissionActive then
			protectPlayer(player)
		end
		character:WaitForChild("Humanoid").Died:Connect(function()
			dropBall(player)
		end)
	end)
	player.CharacterRemoving:Connect(function()
		dropBall(player)
	end)
	if intermissionActive then
		protectPlayer(player)
	end
end

Players.PlayerAdded:Connect(setupPlayer)
-- Catch anyone who joined before this script started (happens in Studio)
for _, player in Players:GetPlayers() do
	setupPlayer(player)
end
Players.PlayerRemoving:Connect(dropBall)

-- GAME LOOP ------------------------------------------------------------------

task.spawn(function()
	while true do
		task.wait(CHECK_EVERY)
		checkBall()
	end
end)

while true do
	startRound()
	print("BreakBricks: round " .. round .. " started")

	local timeLeft = ROUND_TIME
	while timeLeft > 0 and not winner do
		task.wait(1)
		timeLeft -= 1
		matchState:SetAttribute("TimeLeft", timeLeft)
	end
	beginIntermission() -- also shield everyone when time runs out
	removeBall()
	setBallState("None")

	-- Time ran out: higher score wins
	if not winner then
		local redScore = matchState:GetAttribute("RedScore")
		local blueScore = matchState:GetAttribute("BlueScore")
		if redScore > blueScore then
			winner = "Red"
		elseif blueScore > redScore then
			winner = "Blue"
		else
			winner = "Tie"
		end
	end

	-- A win for the winning team and a loss for the losing team. A tie changes neither.
	if winner ~= "Tie" then
		for _, player in Players:GetPlayers() do
			if isPlaying(player) then
				if player.Team.Name == winner then
					player.leaderstats.Wins.Value += 1
				else
					player.leaderstats.Losses.Value += 1
				end
			end
		end
	end

	matchState:SetAttribute("Winner", winner)
	matchState:SetAttribute("Phase", "RoundOver")
	matchState:SetAttribute("NextRoundAt", workspace:GetServerTimeNow() + INTERMISSION)
	announce:FireAllClients("RoundOver", winner)
	print("BreakBricks: round " .. round .. " ended, winner: " .. winner)

	-- ForceFields stay up for the whole intermission
	task.wait(INTERMISSION)
end
