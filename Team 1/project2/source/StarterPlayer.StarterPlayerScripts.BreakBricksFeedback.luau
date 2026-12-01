-- BreakBricks Week 11: movement, two event sounds, and purposeful polish.
-- Place: StarterPlayer > StarterPlayerScripts > BreakBricksFeedback (LocalScript).
-- Based on the class FeedbackPad/DangerPad examples: confirmed event -> one
-- sound + clear visual feedback, short tweens, reset, and a repeat guard.
-- The existing server still decides possession, scoring, and the round result.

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

-- Class example: a 0.3-second lift, a short hold, and a 0.3-second return.
local MOVE_SECONDS = 0.3
local HOLD_SECONDS = 0.15
local RISE_STUDS = 1.5
local SOUND_COOLDOWN = 0.15
local SEGMENTS = 24
local TEAM_COLORS = {
	Red = Color3.fromRGB(255, 80, 80),
	Blue = Color3.fromRGB(80, 150, 255),
}

local effects = Instance.new("Folder")
effects.Name = "BreakBricksFeedbackEffects"
effects.Parent = workspace

-- Purposeful polish: only the carrier sees a gold outline around the ring
-- they should attack. Team colors and the existing SCORE HERE label remain.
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

-- Extra polish: a brief team-colored trail makes a moving carrier readable.
-- Attachments belong to the current ball, so replacing the ball cleans them up.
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
		left.Position = Vector3.new(-0.55, 0, 0)
		left.Parent = ball
		local right = Instance.new("Attachment")
		right.Name = "FeedbackTrailRight"
		right.Position = Vector3.new(0.55, 0, 0)
		right.Parent = ball
		carrierTrail = Instance.new("Trail")
		carrierTrail.Name = "CarrierTrail"
		carrierTrail.Attachment0 = left
		carrierTrail.Attachment1 = right
		carrierTrail.FaceCamera = true
		carrierTrail.Lifetime = 0.18
		carrierTrail.MinLength = 0.05
		carrierTrail.LightEmission = 0.7
		carrierTrail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		carrierTrail.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(1, 0),
		})
		carrierTrail.Enabled = false
		carrierTrail.Parent = ball
	end
	local carried = matchState:GetAttribute("Phase") == "Playing"
		and matchState:GetAttribute("BallState") == "Carried"
	local color = TEAM_COLORS[matchState:GetAttribute("BallTeam")]
		or Color3.fromRGB(255, 205, 60)
	carrierTrail.Color = ColorSequence.new(color, Color3.fromRGB(255, 240, 180))
	carrierTrail.Enabled = carried
	if not carried then carrierTrail:Clear() end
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

-- Loading is asynchronous, so an inaccessible audio asset never blocks play.
task.spawn(function()
	local ok, message = pcall(function()
		ContentProvider:PreloadAsync({pickupSound, scoreSound}, function(asset, status)
			if status ~= Enum.AssetFetchStatus.Success then
				warn("BreakBricks: check permission for feedback audio " .. asset)
			end
		end)
	end)
	if not ok then warn("BreakBricks audio preload: " .. tostring(message)) end
end)

local lastPlayed = {}
local function playCue(sound)
	local now = os.clock()
	if lastPlayed[sound] and now - lastPlayed[sound] < SOUND_COOLDOWN then return end
	lastPlayed[sound] = now
	sound.TimePosition = 0
	sound:Play()
end

local pulseBusy = {}
local function pulseGoal(scoringTeam)
	local enemy = enemyOf(scoringTeam)
	local ring = enemy and rings[enemy]
	if not ring or pulseBusy[ring] then return end
	local zone = ring:FindFirstChild("ScoreZone")
	if not zone then return end
	pulseBusy[ring] = true

	-- Only these decorative segments move; the goal's scoring zone stays fixed.
	local pulse = Instance.new("Model")
	pulse.Name = "GoalPulse"
	local radius = zone.Size.Y / 2 + 0.65
	local parts = {}
	for index = 1, SEGMENTS do
		local angle = (index - 1) * math.pi * 2 / SEGMENTS
		local frame = zone.CFrame * CFrame.Angles(angle, 0, 0)
		local original = frame * CFrame.new(0, radius, 0)
		local raised = frame * CFrame.new(0, radius + 1.25, 0)
			+ Vector3.new(0, RISE_STUDS, 0)
		local segment = Instance.new("Part")
		segment.Name = "PulseSegment"
		segment.Anchored = true
		segment.CanCollide = false
		segment.CanTouch = false
		segment.CanQuery = false
		segment.CastShadow = false
		segment.Material = Enum.Material.Neon
		segment.Color = TEAM_COLORS[scoringTeam]
		segment.Size = Vector3.new(0.25, 0.35, radius * 2 * math.pi / SEGMENTS + 0.1)
		segment.Transparency = 0.1
		segment.CFrame = original
		segment.Parent = pulse
		table.insert(parts, {part = segment, original = original, raised = raised})
	end
	pulse.Parent = effects
	Debris:AddItem(pulse, 2) -- fallback cleanup if this player's script stops

	task.spawn(function()
		local tweenInfo = TweenInfo.new(MOVE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local lastTween
		for _, entry in parts do
			lastTween = TweenService:Create(entry.part, tweenInfo, {CFrame = entry.raised})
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
		pulseBusy[ring] = nil
	end)
end

announce.OnClientEvent:Connect(function(kind, playerName, teamName)
	if kind == "Pickup" and playerName == player.Name then
		-- Sound 1: only the player whose pickup was confirmed hears this cue.
		playCue(pickupSound)
	elseif kind == "Score" and TEAM_COLORS[teamName] then
		-- Sound 2: everyone hears a confirmed goal and sees the matching pulse.
		playCue(scoreSound)
		pulseGoal(teamName)
	end
	updateDestination()
end)

for _, attribute in {"Phase", "BallState", "BallCarrier", "BallTeam"} do
	matchState:GetAttributeChangedSignal(attribute):Connect(updateDestination)
end
player:GetPropertyChangedSignal("Team"):Connect(updateDestination)
workspace.ChildAdded:Connect(function(child)
	if child.Name == "Ball" then task.defer(updateDestination) end
end)
updateDestination()

script.Destroying:Connect(function()
	effects:Destroy()
end)
