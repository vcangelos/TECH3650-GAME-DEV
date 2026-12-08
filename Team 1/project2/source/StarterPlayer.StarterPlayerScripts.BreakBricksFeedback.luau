-- BreakBricksFeedback (StarterPlayer > StarterPlayerScripts, LocalScript)
--
-- Handles confirmed gameplay audio cues (pickup & goal), carrier/thrown comet
-- trails, target ring highlight, and animated goal ring pulses (amplified for
-- 2-point long shots).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local matchState = ReplicatedStorage:WaitForChild("MatchState")
local announce = ReplicatedStorage:WaitForChild("Announce")
local ringsFolder = workspace:WaitForChild("Rings")
local rings = {
	Red = ringsFolder:WaitForChild("RedRing"),
	Blue = ringsFolder:WaitForChild("BlueRing"),
}
local sounds = SoundService:WaitForChild("BreakBricksSounds")
local pickupSound = sounds:WaitForChild("PickupSound")
local scoreSound = sounds:WaitForChild("ScoreSound")

local MOVE_SECONDS = 0.3
local HOLD_SECONDS = 0.15
local RISE_STUDS = 1.5
local SOUND_COOLDOWN = 0.15
local SEGMENTS = 24
local GOLD = Color3.fromRGB(255, 215, 65)
local TEAM_COLORS = {
	Red = Color3.fromRGB(255, 80, 80),
	Blue = Color3.fromRGB(80, 150, 255),
}

local effects = Instance.new("Folder")
effects.Name = "BreakBricksFeedbackEffects"
effects.Parent = workspace

local targetHighlight = Instance.new("Highlight")
targetHighlight.Name = "ActiveScoringRing"
targetHighlight.FillTransparency = 1
targetHighlight.OutlineColor = Color3.fromRGB(255, 220, 90)
targetHighlight.OutlineTransparency = 0.05
targetHighlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
targetHighlight.Enabled = false
targetHighlight.Parent = effects

local function enemyOf(teamName)
	if teamName == "Red" then return "Blue" end
	if teamName == "Blue" then return "Red" end
	return nil
end

local trailBall = nil
local carrierTrail = nil
local function updateTrail()
	local ball = workspace:FindFirstChild("Ball")
	if not ball or not ball:IsA("BasePart") then
		trailBall = nil
		carrierTrail = nil
		return
	end
	if trailBall ~= ball then
		trailBall = ball
		local left = Instance.new("Attachment")
		left.Name = "FeedbackTrailLeft"
		left.Position = Vector3.new(-0.6, 0, 0)
		left.Parent = ball
		local right = Instance.new("Attachment")
		right.Name = "FeedbackTrailRight"
		right.Position = Vector3.new(0.6, 0, 0)
		right.Parent = ball
		carrierTrail = Instance.new("Trail")
		carrierTrail.Name = "CarrierTrail"
		carrierTrail.Attachment0 = left
		carrierTrail.Attachment1 = right
		carrierTrail.FaceCamera = true
		carrierTrail.Lifetime = 0.22
		carrierTrail.MinLength = 0.05
		carrierTrail.LightEmission = 0.85
		carrierTrail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		carrierTrail.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9),
			NumberSequenceKeypoint.new(1, 0),
		})
		carrierTrail.Enabled = false
		carrierTrail.Parent = ball
	end

	local phase = matchState:GetAttribute("Phase")
	local state = matchState:GetAttribute("BallState")
	local carried = phase == "Playing" and state == "Carried"
	local thrown = phase == "Playing" and state == "Thrown"
	local active = carried or thrown

	local teamColor = TEAM_COLORS[matchState:GetAttribute("BallTeam")] or GOLD
	if thrown then
		-- Brighter comet trail when the ball is flying through the air
		carrierTrail.Lifetime = 0.36
		carrierTrail.Color = ColorSequence.new(GOLD, teamColor)
	else
		carrierTrail.Lifetime = 0.2
		carrierTrail.Color = ColorSequence.new(teamColor, Color3.fromRGB(255, 240, 180))
	end
	carrierTrail.Enabled = active
	if not active then
		carrierTrail:Clear()
	end
end

local function updateDestination()
	local teamName = player.Team and player.Team.Name
	local enemy = enemyOf(teamName)
	local carrying = matchState:GetAttribute("Phase") == "Playing"
		and matchState:GetAttribute("BallState") == "Carried"
		and matchState:GetAttribute("BallCarrier") == player.Name
		and matchState:GetAttribute("BallTeam") == teamName
	targetHighlight.Adornee = enemy and rings[enemy] or nil
	targetHighlight.Enabled = carrying and enemy ~= nil
	updateTrail()
end

task.spawn(function()
	local ok, message = pcall(function()
		ContentProvider:PreloadAsync({ pickupSound, scoreSound }, function(asset, status)
			if status ~= Enum.AssetFetchStatus.Success then
				warn("BreakBricks: check permission for feedback audio " .. asset)
			end
		end)
	end)
	if not ok then
		warn("BreakBricks audio preload: " .. tostring(message))
	end
end)

local lastPlayed = {}
local function playCue(sound, speed)
	local now = os.clock()
	if lastPlayed[sound] and now - lastPlayed[sound] < SOUND_COOLDOWN then
		return
	end
	lastPlayed[sound] = now
	sound.PlaybackSpeed = speed or 1
	sound.TimePosition = 0
	sound:Play()
end

local pulseBusy = {}
local function spawnRingWave(zone, color, extraRadius, riseStuds)
	local pulse = Instance.new("Model")
	pulse.Name = "GoalPulse"
	local radius = zone.Size.Y / 2 + 0.65
	local parts = {}
	for index = 1, SEGMENTS do
		local angle = (index - 1) * math.pi * 2 / SEGMENTS
		local frame = zone.CFrame * CFrame.Angles(angle, 0, 0)
		local original = frame * CFrame.new(0, radius, 0)
		local raised = frame * CFrame.new(0, radius + extraRadius, 0) + Vector3.new(0, riseStuds, 0)
		local segment = Instance.new("Part")
		segment.Name = "PulseSegment"
		segment.Anchored = true
		segment.CanCollide = false
		segment.CanTouch = false
		segment.CanQuery = false
		segment.CastShadow = false
		segment.Material = Enum.Material.Neon
		segment.Color = color
		segment.Size = Vector3.new(0.28, 0.38, radius * 2 * math.pi / SEGMENTS + 0.12)
		segment.Transparency = 0.08
		segment.CFrame = original
		segment.Parent = pulse
		table.insert(parts, { part = segment, original = original, raised = raised })
	end
	pulse.Parent = effects
	Debris:AddItem(pulse, 2.2)

	task.spawn(function()
		local tweenInfo = TweenInfo.new(MOVE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local lastTween
		for _, entry in parts do
			lastTween = TweenService:Create(entry.part, tweenInfo, { CFrame = entry.raised })
			lastTween:Play()
		end
		lastTween.Completed:Wait()
		task.wait(HOLD_SECONDS)
		if pulse.Parent then
			for _, entry in parts do
				lastTween = TweenService:Create(entry.part, tweenInfo, {
					CFrame = entry.original,
					Transparency = 1,
				})
				lastTween:Play()
			end
			lastTween.Completed:Wait()
			pulse:Destroy()
		end
	end)
end

local function pulseGoal(scoringTeam, points)
	local enemy = enemyOf(scoringTeam)
	local ring = enemy and rings[enemy]
	if not ring or pulseBusy[ring] then
		return
	end
	local zone = ring:FindFirstChild("ScoreZone")
	if not zone then
		return
	end
	pulseBusy[ring] = true

	local isLongShot = (tonumber(points) or 1) >= 2
	spawnRingWave(zone, TEAM_COLORS[scoringTeam], 1.25, RISE_STUDS)
	if isLongShot then
		-- Second golden shockwave ring celebrates a 2-point long shot!
		task.delay(0.14, function()
			if zone.Parent then
				spawnRingWave(zone, GOLD, 3.0, RISE_STUDS + 1.5)
			end
		end)
	end

	task.delay(MOVE_SECONDS * 2 + HOLD_SECONDS + 0.2, function()
		pulseBusy[ring] = nil
	end)
end

announce.OnClientEvent:Connect(function(kind, playerName, teamName, points)
	if kind == "Pickup" and playerName == player.Name then
		playCue(pickupSound, 1)
	elseif kind == "Score" and TEAM_COLORS[teamName] then
		local isLongShot = (tonumber(points) or 1) >= 2
		playCue(scoreSound, if isLongShot then 1.12 else 1)
		pulseGoal(teamName, points)
	end
	updateDestination()
end)

for _, attribute in { "Phase", "BallState", "BallCarrier", "BallTeam" } do
	matchState:GetAttributeChangedSignal(attribute):Connect(updateDestination)
end
player:GetPropertyChangedSignal("Team"):Connect(updateDestination)
workspace.ChildAdded:Connect(function(child)
	if child.Name == "Ball" then
		task.defer(updateDestination)
	end
end)
updateDestination()

script.Destroying:Connect(function()
	effects:Destroy()
end)
