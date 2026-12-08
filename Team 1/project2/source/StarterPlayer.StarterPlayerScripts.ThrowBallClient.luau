-- ThrowBallClient (StarterPlayer > StarterPlayerScripts, LocalScript)
--
-- Charged throws: hold E (or Left Click when unarmed) to charge, release to throw.
-- Right Click or Q cancels a charge without throwing.
--
-- Daylight-proof high-contrast trajectory preview:
--   * Adds a natural upward lob lift (Config.THROW_LOB_LIFT) so you aim AT the
--     hoop instead of awkwardly pointing into empty sky, and so the full arc is
--     clearly visible in third-person.
--   * Opaque vivid CoreBeam (low LightEmission so it never washes out against
--     bright sky) backed by a solid dark obsidian BackBeam outline + animated
--     marching beads readable at any distance.
--   * Real Spherecast collision matching the server's ball radius, gravity scale,
--     and live moving obstacles, plus exact enemy ScoreZone lock-on ("SWISH!").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local throwBall = ReplicatedStorage:WaitForChild("ThrowBall")
local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local ringsFolder = workspace:WaitForChild("Rings")

-- Preview tuning
local STEP_TIME = 0.042 -- smooth curve resolution
local MAX_STEPS = 56 -- up to ~2.35s of flight (covers full cross-arena lobs)
local BALL_CAST_RADIUS = 1.35 -- matches 3-stud BallTemplate with forgiving edge
local BEAD_COUNT = 16 -- animated marching orbs flowing along the arc
local BEAD_SPEED = 26 -- studs/second flow from player toward target
local BOUNCE_STEPS = 7 -- post-impact ricochet preview
local RING_SEGMENTS = 16
local LOB_LIFT = Config.THROW_LOB_LIFT or 0.22

-- High-contrast daylight colors (vivid & saturated, zero pastel washout)
local OUTLINE_DARK = Color3.fromRGB(10, 14, 22)
local COLOR_1PT_START = Color3.fromRGB(255, 185, 30)
local COLOR_1PT_END = Color3.fromRGB(255, 92, 24)
local COLOR_2PT_START = Color3.fromRGB(255, 218, 32)
local COLOR_2PT_END = Color3.fromRGB(255, 140, 16)
local COLOR_ON_TARGET = Color3.fromRGB(34, 245, 118)
local COLOR_BLOCKED = Color3.fromRGB(255, 68, 68)

local charging = false
local chargeStart = 0
local activeInput = nil

local arcFolder = Instance.new("Folder")
arcFolder.Name = "ThrowArcPreview"
arcFolder.Parent = workspace

local beamHost = Instance.new("Part")
beamHost.Name = "BeamHost"
beamHost.Anchored = true
beamHost.CanCollide = false
beamHost.CanTouch = false
beamHost.CanQuery = false
beamHost.CastShadow = false
beamHost.Transparency = 1
beamHost.Size = Vector3.new(0.2, 0.2, 0.2)
beamHost.CFrame = CFrame.new(0, 0, 0)
beamHost.Parent = arcFolder

local attachments = {}
local backBeams = {}
local coreBeams = {}
for i = 1, MAX_STEPS + 1 do
	local att = Instance.new("Attachment")
	att.Name = "Node_" .. i
	att.Parent = beamHost
	attachments[i] = att
end

for i = 1, MAX_STEPS do
	local frac0 = (i - 1) / MAX_STEPS
	local frac1 = i / MAX_STEPS
	-- Bold ribbon that scales gently wider with distance so it stays super visible 100+ studs out!
	local wCore0 = 0.72 + frac0 * 0.75
	local wCore1 = 0.72 + frac1 * 0.75
	local wBack0 = wCore0 + 0.72
	local wBack1 = wCore1 + 0.72
	-- Gentle fade-in right next to player's head so it never blocks your immediate view
	local fadeIn = if i == 1 then 0.55 elseif i == 2 then 0.18 else 0.0

	local back = Instance.new("Beam")
	back.Name = "BackBeam_" .. i
	back.Attachment0 = attachments[i]
	back.Attachment1 = attachments[i + 1]
	back.FaceCamera = true
	back.Segments = 1
	back.LightEmission = 0
	back.LightInfluence = 0
	back.Color = ColorSequence.new(OUTLINE_DARK)
	back.Width0 = wBack0
	back.Width1 = wBack1
	back.ZOffset = -0.35
	back.Transparency = NumberSequence.new(math.min(1, 0.06 + fadeIn * 0.75))
	back.Enabled = false
	back.Parent = beamHost
	backBeams[i] = back

	local core = Instance.new("Beam")
	core.Name = "CoreBeam_" .. i
	core.Attachment0 = attachments[i]
	core.Attachment1 = attachments[i + 1]
	core.FaceCamera = true
	core.Segments = 1
	-- Low LightEmission keeps the ribbon opaque & vividly saturated against bright daytime sky!
	core.LightEmission = 0.22
	core.LightInfluence = 0
	core.Width0 = wCore0
	core.Width1 = wCore1
	core.ZOffset = 0.08
	core.Transparency = NumberSequence.new(math.min(1, fadeIn * 0.8))
	core.Enabled = false
	core.Parent = beamHost
	coreBeams[i] = core
end

-- Short post-impact bounce preview tail
local bounceAttachments = {}
local bounceBeams = {}
for i = 1, BOUNCE_STEPS + 1 do
	local att = Instance.new("Attachment")
	att.Name = "BounceNode_" .. i
	att.Parent = beamHost
	bounceAttachments[i] = att
end
for i = 1, BOUNCE_STEPS do
	local frac = (i - 1) / BOUNCE_STEPS
	local b = Instance.new("Beam")
	b.Name = "BounceBeam_" .. i
	b.Attachment0 = bounceAttachments[i]
	b.Attachment1 = bounceAttachments[i + 1]
	b.FaceCamera = true
	b.Segments = 1
	b.LightEmission = 0.2
	b.LightInfluence = 0
	b.Width0 = 0.48 * (1 - frac * 0.45)
	b.Width1 = 0.48 * (1 - ((i / BOUNCE_STEPS) * 0.45))
	b.Transparency = NumberSequence.new(0.28 + frac * 0.6)
	b.Enabled = false
	b.Parent = beamHost
	bounceBeams[i] = b
end

-- Crisp marching orbs flowing forward along the arc (screen-pixel sized -> always easy to spot!)
local beads = {}
for i = 1, BEAD_COUNT do
	local holder = Instance.new("Part")
	holder.Name = "ArcBead_" .. i
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.new(0, -500, 0)
	holder.Parent = arcFolder

	local bg = Instance.new("BillboardGui")
	bg.Name = "BeadGui"
	bg.Size = UDim2.fromOffset(18, 18)
	bg.AlwaysOnTop = false
	bg.LightInfluence = 0
	bg.Enabled = false
	bg.Parent = holder

	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(12, 12)
	dot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	dot.BorderSizePixel = 0
	dot.Parent = bg

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = dot

	local stroke = Instance.new("UIStroke")
	stroke.Color = OUTLINE_DARK
	stroke.Thickness = 2.6
	stroke.Parent = dot

	beads[i] = { part = holder, gui = bg, dot = dot }
end

-- Bold 3D Target / Impact Ring (16 neon segments) + center bullseye
local targetRingSegments = {}
for i = 1, RING_SEGMENTS do
	local seg = Instance.new("Part")
	seg.Name = "TargetRingSeg_" .. i
	seg.Material = Enum.Material.Neon
	seg.Anchored = true
	seg.CanCollide = false
	seg.CanTouch = false
	seg.CanQuery = false
	seg.CastShadow = false
	seg.Transparency = 1
	seg.Size = Vector3.new(0.45, 0.45, 1)
	seg.CFrame = CFrame.new(0, -500, 0)
	seg.Parent = arcFolder
	targetRingSegments[i] = seg
end

local bullseye = Instance.new("Part")
bullseye.Name = "TargetBullseye"
bullseye.Shape = Enum.PartType.Ball
bullseye.Material = Enum.Material.Neon
bullseye.Anchored = true
bullseye.CanCollide = false
bullseye.CanTouch = false
bullseye.CanQuery = false
bullseye.CastShadow = false
bullseye.Transparency = 1
bullseye.Size = Vector3.new(2.0, 2.0, 2.0)
bullseye.CFrame = CFrame.new(0, -500, 0)
bullseye.Parent = arcFolder

-- World-space AlwaysOnTop callout pill ("SWISH! +2 PTS" / "BLOCKED")
local calloutGui = Instance.new("BillboardGui")
calloutGui.Name = "ThrowCallout"
calloutGui.Size = UDim2.fromOffset(176, 36)
calloutGui.StudsOffset = Vector3.new(0, 4.5, 0)
calloutGui.AlwaysOnTop = true
calloutGui.LightInfluence = 0
calloutGui.Enabled = false
calloutGui.Parent = bullseye

local calloutFrame = Instance.new("Frame")
calloutFrame.Size = UDim2.fromScale(1, 1)
calloutFrame.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
calloutFrame.BackgroundTransparency = 0.06
calloutFrame.BorderSizePixel = 0
calloutFrame.Parent = calloutGui
local cCorner = Instance.new("UICorner")
cCorner.CornerRadius = UDim.new(0, 8)
cCorner.Parent = calloutFrame
local cStroke = Instance.new("UIStroke")
cStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
cStroke.Thickness = 2.4
cStroke.Color = COLOR_ON_TARGET
cStroke.Parent = calloutFrame
local calloutLabel = Instance.new("TextLabel")
calloutLabel.Size = UDim2.new(1, -10, 1, 0)
calloutLabel.Position = UDim2.fromOffset(5, 0)
calloutLabel.BackgroundTransparency = 1
calloutLabel.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
calloutLabel.TextSize = 16
calloutLabel.TextColor3 = COLOR_ON_TARGET
calloutLabel.Text = "SWISH! +2 PTS"
calloutLabel.Parent = calloutFrame

-- HELPERS --------------------------------------------------------------------

local function enemyRingZone()
	local team = player.Team
	if not team then
		return nil
	end
	local targetName = if team.Name == "Red" then "BlueRing" elseif team.Name == "Blue" then "RedRing" else nil
	if not targetName then
		return nil
	end
	local ringModel = ringsFolder:FindFirstChild(targetName)
	return ringModel and ringModel:FindFirstChild("ScoreZone")
end

-- Exact same cylinder check as BreakBricksServer.insideRing()
local function insideRing(zone, position)
	local offset = zone.CFrame:PointToObjectSpace(position)
	local depth = zone.Size.X / 2 + 2
	local radius = zone.Size.Y / 2 + 1
	return math.abs(offset.X) <= depth and Vector2.new(offset.Y, offset.Z).Magnitude <= radius
end

local function segmentHitsRing(zone, fromPos, toPos)
	if not zone then
		return nil
	end
	for _, t in { 0.25, 0.5, 0.75, 1.0 } do
		local pt = fromPos:Lerp(toPos, t)
		if insideRing(zone, pt) then
			return pt
		end
	end
	return nil
end

local function currentPower()
	local held = os.clock() - chargeStart
	local t = math.clamp(held / Config.CHARGE_TIME, 0, 1)
	return Config.MIN_THROW_POWER + (Config.MAX_THROW_POWER - Config.MIN_THROW_POWER) * t, t
end

-- Natural upward lob lift so aiming AT the hoop throws a clean arc into it,
-- and the full curve is clearly visible in third-person instead of hidden behind your head.
local function aimDirection()
	local cam = workspace.CurrentCamera
	local look = if cam then cam.CFrame.LookVector else Vector3.new(0, 0.3, -1).Unit
	local lifted = look + Vector3.new(0, LOB_LIFT, 0)
	if lifted.Magnitude < 0.05 then
		return look.Unit
	end
	return lifted.Unit
end

local function clearArc()
	for i = 1, MAX_STEPS do
		backBeams[i].Enabled = false
		coreBeams[i].Enabled = false
	end
	for i = 1, BOUNCE_STEPS do
		bounceBeams[i].Enabled = false
	end
	for i = 1, BEAD_COUNT do
		beads[i].gui.Enabled = false
	end
	for i = 1, RING_SEGMENTS do
		targetRingSegments[i].Transparency = 1
	end
	bullseye.Transparency = 1
	calloutGui.Enabled = false
end

local function clearChargeAttrs()
	player:SetAttribute("ThrowCharging", false)
	player:SetAttribute("ThrowCharge", 0)
	player:SetAttribute("ThrowDistance", 0)
	player:SetAttribute("ThrowInTwoPointRange", false)
	player:SetAttribute("ThrowOnTarget", false)
	player:SetAttribute("ThrowBlocked", false)
end

clearChargeAttrs()

local function placeTargetRing(centerPos, normal, radius, color, thickness)
	local up = if math.abs(normal.Y) < 0.95 then Vector3.new(0, 1, 0) else Vector3.new(1, 0, 0)
	local basis = CFrame.lookAt(centerPos, centerPos + normal, up)
	local segLen = (2 * math.pi * radius / RING_SEGMENTS) + 0.3
	for i = 1, RING_SEGMENTS do
		local angle = (i - 1) * (2 * math.pi / RING_SEGMENTS)
		local nextAngle = angle + (2 * math.pi / RING_SEGMENTS)
		local seg = targetRingSegments[i]
		local worldPos = basis:PointToWorldSpace(Vector3.new(math.cos(angle) * radius, math.sin(angle) * radius, 0))
		local nextWorld = basis:PointToWorldSpace(Vector3.new(math.cos(nextAngle) * radius, math.sin(nextAngle) * radius, 0))
		local mid = (worldPos + nextWorld) / 2
		seg.Size = Vector3.new(thickness, thickness, segLen)
		seg.CFrame = CFrame.lookAt(mid, nextWorld, normal)
		seg.Color = color
		seg.Transparency = 0.04
	end
end

local function drawArc()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		clearArc()
		return
	end

	local power, charge = currentPower()
	local aim = aimDirection()
	local start = root.Position + Vector3.new(0, 3, 0) + aim * 2
	local v0 = aim * power
	local gravity = workspace.Gravity * Config.BALL_GRAVITY_SCALE
	local gVec = Vector3.new(0, -gravity, 0)

	local zone = enemyRingZone()
	local distToRing = if zone then math.floor((root.Position - zone.Position).Magnitude + 0.5) else 0
	local inTwoPoint = distToRing >= Config.THROW_SCORE_DISTANCE

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.RespectCanCollide = true
	local exclude = { character, arcFolder }
	local existingBall = workspace:FindFirstChild("Ball")
	if existingBall then
		table.insert(exclude, existingBall)
	end
	rayParams.FilterDescendantsInstances = exclude

	local points = { start }
	local cumDist = { 0 }
	local totalLen = 0
	local onTarget = false
	local hitResult = nil
	local hitVel = nil
	local prevPos = start

	for step = 1, MAX_STEPS do
		local t = step * STEP_TIME
		local nextPos = start + v0 * t + 0.5 * gVec * (t * t)
		if nextPos.Y < -20 then
			break
		end

		local delta = nextPos - prevPos
		local castRes = nil
		if delta.Magnitude > 0.01 then
			castRes = workspace:Spherecast(prevPos, BALL_CAST_RADIUS, delta, rayParams)
		end

		local segEnd = if castRes then (castRes.Position + castRes.Normal * BALL_CAST_RADIUS) else nextPos
		local ringHit = segmentHitsRing(zone, prevPos, segEnd)
		if ringHit then
			onTarget = true
			totalLen += (ringHit - prevPos).Magnitude
			table.insert(points, ringHit)
			table.insert(cumDist, totalLen)
			break
		end

		if castRes then
			hitResult = castRes
			local hitFrac = math.clamp((segEnd - prevPos).Magnitude / math.max(0.01, delta.Magnitude), 0, 1)
			local tHit = (step - 1 + hitFrac) * STEP_TIME
			hitVel = v0 + gVec * tHit
			totalLen += (segEnd - prevPos).Magnitude
			table.insert(points, segEnd)
			table.insert(cumDist, totalLen)
			break
		end

		totalLen += delta.Magnitude
		table.insert(points, nextPos)
		table.insert(cumDist, totalLen)
		prevPos = nextPos
	end

	-- Post-impact bounce preview (+ bank-shot ring check!)
	local bouncePoints = {}
	if not onTarget and hitResult and hitVel then
		local n = hitResult.Normal
		local vDotN = hitVel:Dot(n)
		local reflected = hitVel - 2 * vDotN * n
		local bounceVel = reflected * Config.BALL_ELASTICITY
		if bounceVel.Magnitude > 8 then
			local bStart = points[#points]
			bouncePoints[1] = bStart
			local bPrev = bStart
			for bStep = 1, BOUNCE_STEPS do
				local bt = bStep * STEP_TIME
				local bNext = bStart + bounceVel * bt + 0.5 * gVec * (bt * bt)
				local bDelta = bNext - bPrev
				local bCast = if bDelta.Magnitude > 0.01 then workspace:Spherecast(bPrev, BALL_CAST_RADIUS, bDelta, rayParams) else nil
				local bEnd = if bCast then (bCast.Position + bCast.Normal * BALL_CAST_RADIUS) else bNext
				local bankHit = segmentHitsRing(zone, bPrev, bEnd)
				if bankHit then
					onTarget = true
					table.insert(bouncePoints, bankHit)
					break
				end
				table.insert(bouncePoints, bEnd)
				if bCast then
					break
				end
				bPrev = bNext
			end
		end
	end

	local blocked = false
	if not onTarget and hitResult and hitResult.Normal.Y < 0.55 then
		if zone then
			local toRing = (zone.Position - start).Unit
			if aim:Dot(toRing) > 0.35 then
				blocked = true
			end
		end
	end

	player:SetAttribute("ThrowCharging", true)
	player:SetAttribute("ThrowCharge", charge)
	player:SetAttribute("ThrowDistance", distToRing)
	player:SetAttribute("ThrowInTwoPointRange", inTwoPoint)
	player:SetAttribute("ThrowOnTarget", onTarget)
	player:SetAttribute("ThrowBlocked", blocked)

	local arcColor
	if onTarget then
		arcColor = COLOR_ON_TARGET
	elseif blocked then
		arcColor = COLOR_BLOCKED
	elseif inTwoPoint then
		arcColor = COLOR_2PT_START:Lerp(COLOR_2PT_END, charge)
	else
		arcColor = COLOR_1PT_START:Lerp(COLOR_1PT_END, charge)
	end

	local numPts = #points
	for i = 1, numPts do
		attachments[i].WorldPosition = points[i]
	end
	local colorSeq = ColorSequence.new(arcColor)
	for i = 1, MAX_STEPS do
		if i < numPts then
			backBeams[i].Enabled = true
			coreBeams[i].Color = colorSeq
			coreBeams[i].Enabled = true
		else
			backBeams[i].Enabled = false
			coreBeams[i].Enabled = false
		end
	end

	local bCount = #bouncePoints
	for i = 1, bCount do
		bounceAttachments[i].WorldPosition = bouncePoints[i]
	end
	for i = 1, BOUNCE_STEPS do
		if i < bCount then
			bounceBeams[i].Color = if onTarget then ColorSequence.new(COLOR_ON_TARGET) else ColorSequence.new(arcColor)
			bounceBeams[i].Enabled = true
		else
			bounceBeams[i].Enabled = false
		end
	end

	-- Animated high-contrast marching beads flowing along the curve
	if totalLen > 5 and numPts >= 2 then
		local spacing = math.max(6.5, totalLen / BEAD_COUNT)
		local phaseOffset = (os.clock() * BEAD_SPEED) % spacing
		local beadIndex = 0
		local distCursor = math.max(5.0, phaseOffset)
		local segIdx = 1
		while distCursor < totalLen - 1.2 and beadIndex < BEAD_COUNT do
			while segIdx < numPts - 1 and cumDist[segIdx + 1] < distCursor do
				segIdx += 1
			end
			local d0, d1 = cumDist[segIdx], cumDist[segIdx + 1]
			local span = math.max(0.001, d1 - d0)
			local alpha = math.clamp((distCursor - d0) / span, 0, 1)
			local pos = points[segIdx]:Lerp(points[segIdx + 1], alpha)
			beadIndex += 1
			local b = beads[beadIndex]
			b.part.CFrame = CFrame.new(pos)
			b.dot.BackgroundColor3 = if onTarget then COLOR_ON_TARGET else Color3.fromRGB(255, 255, 255)
			b.gui.Enabled = true
			distCursor += spacing
		end
		for i = beadIndex + 1, BEAD_COUNT do
			beads[i].gui.Enabled = false
		end
	else
		for i = 1, BEAD_COUNT do
			beads[i].gui.Enabled = false
		end
	end

	local endPos = if onTarget and #bouncePoints >= 2 then bouncePoints[#bouncePoints] else points[numPts]
	if endPos then
		local pulse = 1 + 0.12 * math.sin(os.clock() * 10)
		bullseye.CFrame = CFrame.new(endPos)
		bullseye.Color = arcColor
		bullseye.Transparency = 0.04

		if onTarget and zone then
			local ringNormal = zone.CFrame.RightVector
			placeTargetRing(endPos, ringNormal, 4.8 * pulse, COLOR_ON_TARGET, 0.58)
			bullseye.Size = Vector3.new(2.4 * pulse, 2.4 * pulse, 2.4 * pulse)
			cStroke.Color = COLOR_ON_TARGET
			calloutLabel.TextColor3 = COLOR_ON_TARGET
			calloutLabel.Text = if inTwoPoint then "SWISH! +2 PTS" else "SWISH! +1 PT"
			calloutGui.Enabled = true
		elseif hitResult then
			local n = hitResult.Normal
			local ringPos = hitResult.Position + n * 0.25
			placeTargetRing(ringPos, n, if blocked then 3.8 * pulse else 3.2, arcColor, 0.48)
			bullseye.CFrame = CFrame.new(ringPos)
			bullseye.Size = Vector3.new(1.7, 1.7, 1.7)
			if blocked then
				cStroke.Color = COLOR_BLOCKED
				calloutLabel.TextColor3 = COLOR_BLOCKED
				calloutLabel.Text = "BLOCKED"
				calloutGui.Enabled = true
			else
				calloutGui.Enabled = false
			end
		else
			local cam = workspace.CurrentCamera
			local n = if cam then -cam.CFrame.LookVector else Vector3.new(0, 1, 0)
			placeTargetRing(endPos, n, 2.8, arcColor, 0.42)
			bullseye.Size = Vector3.new(1.6, 1.6, 1.6)
			calloutGui.Enabled = false
		end
	end
end

local function stopCharge(threw)
	if not charging then
		return
	end
	charging = false
	activeInput = nil
	clearArc()
	clearChargeAttrs()
	if threw and player:GetAttribute("HasBall") == true then
		local power = currentPower()
		throwBall:FireServer(aimDirection(), power)
	end
end

local function isToolEquipped()
	local character = player.Character
	return character ~= nil and character:FindFirstChildOfClass("Tool") ~= nil
end

RunService.RenderStepped:Connect(function()
	if not charging then
		return
	end
	if player:GetAttribute("HasBall") ~= true then
		stopCharge(false)
	else
		drawArc()
	end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if charging and (input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.Q) then
		stopCharge(false)
		return
	end
	local isE = input.KeyCode == Enum.KeyCode.E
	local isClick = input.UserInputType == Enum.UserInputType.MouseButton1 and not isToolEquipped()
	if (isE or isClick) and player:GetAttribute("HasBall") == true and not charging then
		charging = true
		chargeStart = os.clock()
		activeInput = if isE then Enum.KeyCode.E else Enum.UserInputType.MouseButton1
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if not charging then
		return
	end
	if (activeInput == Enum.KeyCode.E and input.KeyCode == Enum.KeyCode.E)
		or (activeInput == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)
	then
		stopCharge(true)
	end
end)

UserInputService.WindowFocusReleased:Connect(function()
	stopCharge(false)
end)

player.CharacterAdded:Connect(function()
	stopCharge(false)
end)

script.Destroying:Connect(function()
	clearChargeAttrs()
	arcFolder:Destroy()
end)
