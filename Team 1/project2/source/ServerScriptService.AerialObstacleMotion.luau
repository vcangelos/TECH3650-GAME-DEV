-- Aerial obstacles share one deterministic server Heartbeat loop per mirrored pair.
-- Tune each BlueSide part's HomeCFrame, TweenOffset, TweenSeconds and TweenStartDelay.
-- MotionTier on FloatingObstacles controls what moves each round:
--   0 = everything frozen at its exact HomeCFrame (round 1)
--   1 = only the vertical (up/down) platforms move (round 2)
--   2 = everything moves (round 3 and later)
local RunService = game:GetService("RunService")

local arena = workspace:WaitForChild("Arena", 10)
local obstacles = arena and arena:WaitForChild("FloatingObstacles", 10)
if not obstacles then
	warn("AerialObstacles: missing obstacle folder")
	return
end
local blueSide = obstacles:WaitForChild("BlueSide", 10)
local redSide = obstacles:WaitForChild("RedSide", 10)
if not (blueSide and redSide) then
	warn("AerialObstacles: missing mirrored sides")
	return
end
local centerX = arena:GetAttribute("CenterX")
assert(typeof(centerX) == "number", "Arena.CenterX must be a number")

local IDLE_STRIP_COLOR = Color3.fromRGB(95, 105, 120)
local VERTICAL_ACTIVE_COLOR = Color3.fromRGB(255, 210, 75)
local BLOCKER_ACTIVE_COLOR = Color3.fromRGB(255, 115, 50)
local RETURN_SPEED = 4.5 -- smooth glide back to HomeCFrame when a tier turns off

local entries = {}
local connections = {}
local stopped = false

local function reflectFrame(cf)
	local function reflect(v)
		return Vector3.new(-v.X, v.Y, v.Z)
	end
	return CFrame.fromMatrix(
		Vector3.new(2 * centerX - cf.X, cf.Y, cf.Z),
		-reflect(cf.RightVector),
		reflect(cf.UpVector),
		reflect(cf.ZVector)
	)
end

local function motionTier()
	if obstacles:GetAttribute("MotionEnabled") == false then
		return 0
	end
	return obstacles:GetAttribute("MotionTier") or 0
end

local function pairAllowed(entry)
	local tier = motionTier()
	return tier >= 2 or (tier == 1 and entry.vertical)
end

local function collectDecorChildren(rootPart)
	local list = {}
	for _, child in rootPart:GetChildren() do
		if child:IsA("BasePart") then
			child.Anchored = true
			child.CanCollide = false
			child.CanTouch = false
			child.CanQuery = false
			table.insert(list, {
				part = child,
				rel = rootPart.CFrame:ToObjectSpace(child.CFrame),
				isStrip = child.Name == "MotionStrip",
			})
		end
	end
	return list
end

local function applyCFrame(part, decorList, cf, velocity)
	part.CFrame = cf
	part.AssemblyLinearVelocity = velocity
	part.AssemblyAngularVelocity = Vector3.zero
	for _, item in decorList do
		if item.part.Parent then
			item.part.CFrame = cf * item.rel
		end
	end
end

local function setStripVisual(entry, active)
	if entry.stripActive == active then
		return
	end
	entry.stripActive = active
	local targetColor = if active
		then (if entry.vertical then VERTICAL_ACTIVE_COLOR else BLOCKER_ACTIVE_COLOR)
		else IDLE_STRIP_COLOR
	local targetMat = if active then Enum.Material.Neon else Enum.Material.SmoothPlastic
	for _, list in { entry.blueDecor, entry.redDecor } do
		for _, item in list do
			if item.isStrip and item.part.Parent then
				item.part.Color = targetColor
				item.part.Material = targetMat
			end
		end
	end
end

local function cleanup()
	if stopped then
		return
	end
	stopped = true
	for _, conn in connections do
		conn:Disconnect()
	end
	table.clear(connections)
end

for _, blue in blueSide:GetChildren() do
	local red = redSide:FindFirstChild(blue.Name)
	local home = blue:GetAttribute("HomeCFrame")
	local offset = blue:GetAttribute("TweenOffset")
	local seconds = blue:GetAttribute("TweenSeconds")
	local delay = blue:GetAttribute("TweenStartDelay") or 0
	if blue:IsA("BasePart")
		and red
		and red:IsA("BasePart")
		and typeof(home) == "CFrame"
		and typeof(offset) == "Vector3"
		and typeof(seconds) == "number"
		and seconds >= 1
		and typeof(delay) == "number"
		and delay >= 0
	then
		blue.Anchored, red.Anchored = true, true
		-- Collect decorative child offsets relative to current part CFrame before snapping to home
		local blueDecor = collectDecorChildren(blue)
		local redDecor = collectDecorChildren(red)
		local vertical = math.abs(offset.Y) >= math.abs(offset.X) and math.abs(offset.Y) >= math.abs(offset.Z)
		local entry = {
			active = true,
			vertical = vertical,
			home = home,
			offset = offset,
			halfPeriod = seconds, -- full sine back-and-forth cycle = 2 * seconds (matches original TweenInfo)
			staggerDelay = math.min(delay, 2.0),
			delayLeft = 0,
			phase = 0,
			wasAllowed = false,
			currentOffset = Vector3.zero,
			blue = blue,
			red = red,
			blueDecor = blueDecor,
			redDecor = redDecor,
			stripActive = nil,
		}
		applyCFrame(blue, blueDecor, home, Vector3.zero)
		applyCFrame(red, redDecor, reflectFrame(home), Vector3.zero)
		setStripVisual(entry, false)
		table.insert(entries, entry)
	else
		warn("AerialObstacles: skipped incomplete pair " .. blue.Name)
	end
end

local function refreshCounts()
	local activeCount = 0
	for _, entry in entries do
		if entry.active and pairAllowed(entry) then
			activeCount += 1
		end
	end
	obstacles:SetAttribute("MovingPairCount", #entries)
	obstacles:SetAttribute("MovingPartCount", #entries * 2)
	obstacles:SetAttribute("ActivePairCount", activeCount)
end

refreshCounts()

table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	if stopped or dt <= 0 then
		return
	end
	local safeDt = math.min(dt, 0.1)

	for _, entry in entries do
		if not entry.active then
			continue
		end
		if not (entry.blue:IsDescendantOf(obstacles) and entry.red:IsDescendantOf(obstacles)) then
			entry.active = false
			continue
		end

		local allowed = pairAllowed(entry)
		if allowed and not entry.wasAllowed then
			entry.wasAllowed = true
			entry.delayLeft = entry.staggerDelay
		elseif not allowed and entry.wasAllowed then
			entry.wasAllowed = false
			entry.delayLeft = 0
		end

		setStripVisual(entry, allowed)

		local prevOffset = entry.currentOffset
		local nextOffset = prevOffset

		if allowed then
			if entry.delayLeft > 0 then
				entry.delayLeft = math.max(0, entry.delayLeft - safeDt)
			else
				entry.phase += (math.pi / entry.halfPeriod) * safeDt
				nextOffset = entry.offset * (0.5 * math.sin(entry.phase))
			end
		else
			-- Smoothly return to exact HomeCFrame when deactivated (e.g., new match Round 1)
			if prevOffset.Magnitude > 0.02 then
				local alpha = math.min(1, RETURN_SPEED * safeDt)
				nextOffset = prevOffset:Lerp(Vector3.zero, alpha)
			else
				nextOffset = Vector3.zero
				entry.phase = 0
			end
		end

		entry.currentOffset = nextOffset
		local blueFrame = entry.home + nextOffset
		local redFrame = reflectFrame(blueFrame)
		local blueVel = (nextOffset - prevOffset) / safeDt
		local redVel = Vector3.new(-blueVel.X, blueVel.Y, blueVel.Z)

		applyCFrame(entry.blue, entry.blueDecor, blueFrame, blueVel)
		applyCFrame(entry.red, entry.redDecor, redFrame, redVel)
	end
end))

table.insert(connections, obstacles:GetAttributeChangedSignal("MotionTier"):Connect(refreshCounts))
table.insert(connections, obstacles:GetAttributeChangedSignal("MotionEnabled"):Connect(refreshCounts))
table.insert(connections, obstacles.Destroying:Connect(cleanup))
table.insert(connections, script.Destroying:Connect(cleanup))
