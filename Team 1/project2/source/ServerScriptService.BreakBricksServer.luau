-- BreakBricksServer (ServerScriptService)
--
-- BreakBricks V2: an "Uplink"-style ball game for Red vs Blue, converted from the
-- Project 1 Capture the Flag script. The old script is kept (disabled) in
-- ServerStorage > Legacy_Project1_CTF > Scripts for reference.
--
-- How a match goes:
--   1. Best ROUNDS_TO_WIN of MAX_ROUNDS rounds (best 3 of 5 by default).
--   2. First team to SCORE_TO_WIN points (6) or leading when ROUND_TIME runs out
--      wins the round.
--   3. Carrying the ball into the enemy ring (slam) scores 1 point.
--      Throwing the ball into the enemy ring from THROW_SCORE_DISTANCE (40+ studs)
--      scores 2 points; a close throw (< 30 studs) scores 1 point.
--   4. Moving obstacles ramp up each round:
--        Round 1 = static, Round 2 = vertical platforms move, Round 3+ = all move.
--
-- The HUD (StarterGui > BreakBricksHUD) reads the match from Attributes on
-- ReplicatedStorage > MatchState, so this script never touches the GUI directly.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))

-- SETTINGS -------------------------------------------------------------------

local SCORE_TO_WIN = Config.SCORE_TO_WIN
local ROUNDS_TO_WIN = Config.ROUNDS_TO_WIN
local MAX_ROUNDS = Config.MAX_ROUNDS
local THROW_SCORE_DISTANCE = Config.THROW_SCORE_DISTANCE
local ROUND_TIME = Config.ROUND_TIME
local INTERMISSION = Config.INTERMISSION
local DROP_RESET = Config.DROP_RESET
local PICKUP_RANGE = Config.PICKUP_RANGE
local CARRY_HEIGHT = Config.CARRY_HEIGHT
local MIN_THROW_POWER = Config.MIN_THROW_POWER
local MAX_THROW_POWER = Config.MAX_THROW_POWER
local REGRAB_COOLDOWN = Config.REGRAB_COOLDOWN
local BALL_HOVER = 2.5 -- how high the ball floats above the center pad

local PLAYING_TEAMS = { Red = true, Blue = true } -- Spectators can't touch the ball

-- MAP OBJECTS ----------------------------------------------------------------

local ballPad = workspace:WaitForChild("BallSpawn"):WaitForChild("BallPad")
local ringsFolder = workspace:WaitForChild("Rings")
local rings = {
	Red = ringsFolder:WaitForChild("RedRing"):WaitForChild("ScoreZone"),
	Blue = ringsFolder:WaitForChild("BlueRing"):WaitForChild("ScoreZone"),
}
local ballTemplate = ServerStorage:WaitForChild("BallTemplate")

local arena = workspace:FindFirstChild("Arena")
local floatingObstacles = arena and arena:FindFirstChild("FloatingObstacles")

-- SHARED STATE FOR THE HUD -----------------------------------------------------

local matchState = Instance.new("Folder")
matchState.Name = "MatchState"
matchState:SetAttribute("Phase", "Starting")
matchState:SetAttribute("Round", 0)
matchState:SetAttribute("MaxRounds", MAX_ROUNDS)
matchState:SetAttribute("MotionTier", 0)
matchState:SetAttribute("TimeLeft", ROUND_TIME)
matchState:SetAttribute("RedScore", 0)
matchState:SetAttribute("BlueScore", 0)
matchState:SetAttribute("ScoreToWin", SCORE_TO_WIN)
matchState:SetAttribute("RoundsToWin", ROUNDS_TO_WIN)
matchState:SetAttribute("RedRoundWins", 0)
matchState:SetAttribute("BlueRoundWins", 0)
matchState:SetAttribute("MatchWinner", "")
matchState:SetAttribute("BallState", "None")
matchState:SetAttribute("BallCarrier", "")
matchState:SetAttribute("BallTeam", "")
matchState:SetAttribute("BallResetAt", 0)
matchState:SetAttribute("BallPickupAt", 0)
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
local prevBallPos = nil -- previous Heartbeat position for anti-tunneling ring sweep
local carrier = nil -- the Player holding the ball, or nil
local ballVersion = 0 -- increments whenever ball state changes so stale timers cancel
local lastThrower = nil -- the Player who last threw the ball
local lastThrowerName = ""
local lastThrowerTeam = nil -- team name at throw time (protects against team swap / disconnect mid-flight)
local lastThrowOrigin = nil -- where they threw it from, so long throws score 2 points
local noPickupUntil = 0 -- server time before which the thrower can't re-grab their throw

-- HELPERS --------------------------------------------------------------------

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

local function playEffect(position)
	local explosion = Instance.new("Explosion")
	explosion.Position = position
	explosion.BlastPressure = 0
	explosion.DestroyJointRadiusPercent = 0
	explosion.Parent = workspace
end

local function setBallState(state, player, teamOverride)
	matchState:SetAttribute("BallState", state)
	matchState:SetAttribute("BallCarrier", if player then player.Name else "")
	local teamName = teamOverride or (if player and player.Team then player.Team.Name else "")
	matchState:SetAttribute("BallTeam", teamName)
	if state ~= "Dropped" and state ~= "Thrown" then
		matchState:SetAttribute("BallResetAt", 0)
	end
end

-- BALL -----------------------------------------------------------------------

local function spawnBall(position, loose)
	if ball then
		ball:Destroy()
	end
	ball = ballTemplate:Clone()
	ball.Name = "Ball"
	ball.CustomPhysicalProperties = PhysicalProperties.new(
		Config.BALL_DENSITY,
		Config.BALL_FRICTION,
		Config.BALL_ELASTICITY
	)
	if loose then
		ball.Anchored = false
		ball.CanCollide = true
	else
		ball.Anchored = true
		ball.CanCollide = false
	end
	if loose then
		-- Cancel part of gravity in WORLD +Y space so ball spin never tilts the force.
		local attachment = Instance.new("Attachment")
		attachment.Name = "BallAntigravityAttachment"
		attachment.Parent = ball
		local antigravity = Instance.new("VectorForce")
		antigravity.Name = "BallAntigravity"
		antigravity.Attachment0 = attachment
		antigravity.RelativeTo = Enum.ActuatorRelativeTo.World
		antigravity.ApplyAtCenterOfMass = true
		antigravity.Force = Vector3.new(
			0,
			(1 - Config.BALL_GRAVITY_SCALE) * ball:GetMass() * workspace.Gravity,
			0
		)
		antigravity.Parent = ball
	end
	ball.CFrame = CFrame.new(position)
	ball.Parent = workspace
	if loose then
		pcall(function()
			ball:SetNetworkOwner(nil) -- keep thrown/dropped physics 100% server-authoritative
		end)
	end
	prevBallPos = position
end

local function removeBall()
	matchState:SetAttribute("BallPickupAt", 0)
	if ball then
		ball:Destroy()
		ball = nil
	end
	prevBallPos = nil
	if carrier then
		carrier:SetAttribute("HasBall", nil)
		carrier = nil
	end
	lastThrower = nil
	lastThrowerName = ""
	lastThrowerTeam = nil
	lastThrowOrigin = nil
	noPickupUntil = 0
	ballVersion += 1
end

local function ballToCenter(pickupDelay)
	removeBall()
	spawnBall(ballPad.Position + Vector3.new(0, ballPad.Size.X / 2 + BALL_HOVER, 0), false)
	if pickupDelay and pickupDelay > 0 then
		matchState:SetAttribute("BallPickupAt", workspace:GetServerTimeNow() + pickupDelay)
	end
	setBallState("Center")
end

local function pickUp(player, root)
	ballVersion += 1
	carrier = player
	lastThrower = nil
	lastThrowerName = ""
	lastThrowerTeam = nil
	lastThrowOrigin = nil
	player:SetAttribute("HasBall", true)

	local antigravity = ball:FindFirstChild("BallAntigravity")
	if antigravity then
		antigravity.Enabled = false
	end

	ball.CFrame = root.CFrame * CFrame.new(0, CARRY_HEIGHT, 0)
	ball.CanCollide = false
	ball.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = ball
	weld.Parent = ball
	ball.Anchored = false

	setBallState("Carried", player)
	announce:FireAllClients("Pickup", player.Name, player.Team.Name)
end

local function armBallReset()
	matchState:SetAttribute("BallResetAt", workspace:GetServerTimeNow() + DROP_RESET)
	local myVersion = ballVersion
	task.delay(DROP_RESET, function()
		if ballVersion == myVersion and roundActive and not winner then
			ballToCenter(Config.RESPAWN_PICKUP_DELAY)
			announce:FireAllClients("Reset")
		end
	end)
end

local function dropBall(player, oldCharacter)
	if carrier ~= player then
		return
	end
	-- When a character is swapped out (LoadCharacter/respawn), use the departing
	-- character's position, NOT player.Character (which is already the new one).
	local character = oldCharacter or player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local dropFrom = root and root.Position
	local teamName = if player.Team then player.Team.Name else ""
	removeBall()

	if not roundActive or winner then
		return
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

throwBallEvent.OnServerEvent:Connect(function(player, aimDirection, power)
	if carrier ~= player or not roundActive or winner or not ball then
		return
	end
	if typeof(aimDirection) ~= "Vector3" then
		return
	end
	if typeof(power) ~= "number" or power ~= power then
		power = MIN_THROW_POWER
	end
	power = math.clamp(power, MIN_THROW_POWER, MAX_THROW_POWER)
	if aimDirection.Magnitude ~= aimDirection.Magnitude or aimDirection.Magnitude < 0.05 then
		return
	end
	local aim = aimDirection.Unit

	local root = getLivingRoot(player)
	if not root or not isPlaying(player) then
		return
	end

	local teamName = player.Team.Name
	local throwerName = player.Name
	local origin = root.Position
	removeBall()

	spawnBall(origin + Vector3.new(0, 3, 0) + aim * 2, true)
	ball.AssemblyLinearVelocity = aim * power

	lastThrower = player
	lastThrowerName = throwerName
	lastThrowerTeam = teamName
	lastThrowOrigin = origin
	noPickupUntil = workspace:GetServerTimeNow() + REGRAB_COOLDOWN
	setBallState("Thrown", nil, teamName)
	armBallReset()
	announce:FireAllClients("Throw", throwerName, teamName)
end)

-- FORCEFIELD DURING INTERMISSION ----------------------------------------------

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

local function insideRing(zone, position)
	local offset = zone.CFrame:PointToObjectSpace(position)
	local depth = zone.Size.X / 2 + 2
	local radius = zone.Size.Y / 2 + 1
	return math.abs(offset.X) <= depth and Vector2.new(offset.Y, offset.Z).Magnitude <= radius
end

local function segmentHitsRing(zone, fromPos, toPos)
	if insideRing(zone, toPos) then
		return true
	end
	if not fromPos then
		return false
	end
	local delta = toPos - fromPos
	if delta.Magnitude <= 0.5 then
		return false
	end
	-- Sample along the frame motion so 110 stud/s throws can never tunnel through the ring
	for _, t in { 0.25, 0.5, 0.75 } do
		if insideRing(zone, fromPos + delta * t) then
			return true
		end
	end
	return false
end

local function score(scorerPlayer, scorerName, teamName, points, scoreType, throwDist)
	points = points or 1
	scoreType = scoreType or "Slam"
	local zone = rings[enemyOf(teamName)]
	removeBall()
	playEffect(zone.Position)

	if scorerPlayer and scorerPlayer.Parent == Players then
		local ls = scorerPlayer:FindFirstChild("leaderstats")
		local pts = ls and ls:FindFirstChild("Points")
		if pts then
			pts.Value += points
		end
	end

	local newScore = (matchState:GetAttribute(teamName .. "Score") or 0) + points
	matchState:SetAttribute(teamName .. "Score", newScore)
	announce:FireAllClients("Score", scorerName, teamName, points, scoreType, throwDist or 0)
	print(
		"BreakBricks: "
			.. scorerName
			.. " scored "
			.. points
			.. " ("
			.. scoreType
			.. ") for "
			.. teamName
			.. " ("
			.. newScore
			.. "/"
			.. SCORE_TO_WIN
			.. ")"
	)

	if newScore >= SCORE_TO_WIN then
		winner = teamName
		setBallState("None")
		beginIntermission()
	else
		ballToCenter(Config.RESPAWN_PICKUP_DELAY)
	end
end

local function checkBall()
	if not roundActive or winner or not ball or not ball.Parent then
		return
	end

	if carrier then
		local root = getLivingRoot(carrier)
		if root and isPlaying(carrier) and insideRing(rings[enemyOf(carrier.Team.Name)], root.Position) then
			score(carrier, carrier.Name, carrier.Team.Name, 1, "Slam", 0)
		end
		return
	end

	local currPos = ball.Position
	local lastPos = prevBallPos or currPos
	prevBallPos = currPos

	if currPos.Y < -20 then
		ballToCenter()
		announce:FireAllClients("Reset")
		return
	end

	-- Thrown ball reaching enemy ring: 2 pts from >= THROW_SCORE_DISTANCE, 1 pt up close
	if lastThrowerTeam and PLAYING_TEAMS[lastThrowerTeam] then
		local zone = rings[enemyOf(lastThrowerTeam)]
		if segmentHitsRing(zone, lastPos, currPos) then
			local dist = if lastThrowOrigin then math.floor((lastThrowOrigin - zone.Position).Magnitude + 0.5) else 0
			local points = if dist >= THROW_SCORE_DISTANCE then 2 else 1
			local scoreType = if points >= 2 then "Throw2" else "Throw1"
			score(lastThrower, lastThrowerName, lastThrowerTeam, points, scoreType, dist)
			return
		end
	end

	local now = workspace:GetServerTimeNow()
	-- Both teams share this deadline. Scan for nearby players on the first
	-- eligible heartbeat, even if they arrived before the countdown ended.
	local pickupAt = matchState:GetAttribute("BallPickupAt")
	if now < pickupAt then
		return
	end
	if pickupAt > 0 then
		matchState:SetAttribute("BallPickupAt", 0)
	end
	for _, player in Players:GetPlayers() do
		if player ~= lastThrower or now >= noPickupUntil then
			local root = getLivingRoot(player)
			if root and isPlaying(player) and (root.Position - currPos).Magnitude <= PICKUP_RANGE then
				pickUp(player, root)
				return
			end
		end
	end
end

-- ROUNDS ---------------------------------------------------------------------

local function startRound()
	winner = nil
	roundActive = false
	intermissionActive = false -- clear before respawning so new characters don't receive RoundForceField
	round += 1

	local tier = if round <= 1 then 0 elseif round == 2 then 1 else 2
	if floatingObstacles then
		floatingObstacles:SetAttribute("MotionTier", tier)
	end

	matchState:SetAttribute("Round", round)
	matchState:SetAttribute("MotionTier", tier)
	matchState:SetAttribute("RedScore", 0)
	matchState:SetAttribute("BlueScore", 0)
	matchState:SetAttribute("Winner", "")
	matchState:SetAttribute("TimeLeft", ROUND_TIME)
	matchState:SetAttribute("NextRoundAt", 0)

	removeBall()

	-- Respawn everyone in parallel, but wait until every LoadCharacter has
	-- finished before the ball spawns and the round goes live. Otherwise a
	-- player whose old character was still standing at the center pad could
	-- grab the ball and drag it to their team spawn on the new character.
	local respawnsRemaining = 0
	for _, player in Players:GetPlayers() do
		local ls = player:FindFirstChild("leaderstats")
		local pts = ls and ls:FindFirstChild("Points")
		if pts then
			pts.Value = 0
		end
		removeProtection(player)
		respawnsRemaining += 1
		task.spawn(function()
			if player.Parent == Players then
			pcall(function()
				player:LoadCharacter()
			end)
		end
			respawnsRemaining -= 1
		end)
	end

	local waitDeadline = workspace:GetServerTimeNow() + 10 -- never hang round start
	while respawnsRemaining > 0 and workspace:GetServerTimeNow() < waitDeadline do
		task.wait(0.05)
	end

	ballToCenter()
	roundActive = true
	matchState:SetAttribute("Phase", "Playing")
	announce:FireAllClients("RoundStart", round, tier)
end

-- PLAYERS --------------------------------------------------------------------

local function setupPlayer(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local points = Instance.new("IntValue")
	points.Name = "Points"
	points.Parent = leaderstats

	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Parent = leaderstats

	local losses = Instance.new("IntValue")
	losses.Name = "Losses"
	losses.Parent = leaderstats

	player.CharacterAdded:Connect(function(character)
		if intermissionActive then
			protectPlayer(player)
		end
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid then
			humanoid.Died:Connect(function()
				dropBall(player)
			end)
		end
	end)
	player.CharacterRemoving:Connect(function(character)
		dropBall(player, character)
		-- pass the departing character so the ball drops from where the
		-- old character actually was, never from the freshly spawned one
	end)
	if intermissionActive then
		protectPlayer(player)
	end
end

Players.PlayerAdded:Connect(setupPlayer)
for _, player in Players:GetPlayers() do
	setupPlayer(player)
end
Players.PlayerRemoving:Connect(dropBall)

-- GAME LOOP ------------------------------------------------------------------

RunService.Heartbeat:Connect(checkBall)

-- MATCH LOOP ------------------------------------------------------------------
-- Best ROUNDS_TO_WIN of MAX_ROUNDS rounds (best 3 of 5 by default).

while true do
	round = 0
	matchState:SetAttribute("RedRoundWins", 0)
	matchState:SetAttribute("BlueRoundWins", 0)
	matchState:SetAttribute("MatchWinner", "")

	local matchWinner = nil
	while not matchWinner do
		startRound()
		print("BreakBricks: round " .. round .. " started (MotionTier=" .. tostring(matchState:GetAttribute("MotionTier")) .. ")")

		local roundEndAt = workspace:GetServerTimeNow() + ROUND_TIME
		local lastReported = ROUND_TIME
		while not winner do
			local remaining = math.max(0, math.ceil(roundEndAt - workspace:GetServerTimeNow()))
			if remaining ~= lastReported then
				lastReported = remaining
				matchState:SetAttribute("TimeLeft", remaining)
			end
			if remaining <= 0 then
				break
			end
			task.wait(0.1)
		end

		beginIntermission()
		removeBall()
		setBallState("None")

		if not winner then
			local redScore = matchState:GetAttribute("RedScore") or 0
			local blueScore = matchState:GetAttribute("BlueScore") or 0
			if redScore > blueScore then
				winner = "Red"
			elseif blueScore > redScore then
				winner = "Blue"
			else
				winner = "Tie"
			end
		end

		if winner ~= "Tie" then
			matchState:SetAttribute(winner .. "RoundWins", (matchState:GetAttribute(winner .. "RoundWins") or 0) + 1)
			for _, player in Players:GetPlayers() do
				if isPlaying(player) then
					local ls = player:FindFirstChild("leaderstats")
					if ls then
						if player.Team.Name == winner and ls:FindFirstChild("Wins") then
							ls.Wins.Value += 1
						elseif player.Team.Name ~= winner and ls:FindFirstChild("Losses") then
							ls.Losses.Value += 1
						end
					end
				end
			end
		end

		local redWins = matchState:GetAttribute("RedRoundWins") or 0
		local blueWins = matchState:GetAttribute("BlueRoundWins") or 0
		if redWins >= ROUNDS_TO_WIN or blueWins >= ROUNDS_TO_WIN then
			matchWinner = if redWins > blueWins then "Red" else "Blue"
		elseif round >= MAX_ROUNDS then
			matchWinner = if redWins > blueWins then "Red" elseif blueWins > redWins then "Blue" else "Tie"
		end

		matchState:SetAttribute("Winner", winner)
		matchState:SetAttribute("NextRoundAt", workspace:GetServerTimeNow() + INTERMISSION)

		if matchWinner then
			matchState:SetAttribute("MatchWinner", matchWinner)
			matchState:SetAttribute("Phase", "MatchOver")
			announce:FireAllClients("MatchOver", matchWinner, redWins, blueWins)
			print("BreakBricks: match over, winner: " .. matchWinner .. " (" .. redWins .. "-" .. blueWins .. ")")
		else
			matchState:SetAttribute("Phase", "RoundOver")
			announce:FireAllClients("RoundOver", winner, redWins, blueWins)
			print("BreakBricks: round " .. round .. " ended, winner: " .. winner .. " (series " .. redWins .. "-" .. blueWins .. ")")
		end

		-- Single clean intermission with ForceFields active
		task.wait(INTERMISSION)
	end
end
