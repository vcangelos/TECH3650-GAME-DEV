-- ThrowBallClient (StarterPlayer > StarterPlayerScripts, LocalScript)
--
-- Charged throws: hold E (or Left Click when unarmed) to charge, release to throw.
-- While charging, a pooled neon trajectory arc previews the flight path and shifts
-- color when you're in 2-point long-shot range (30+ studs from the enemy ring).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local throwBall = ReplicatedStorage:WaitForChild("ThrowBall")
local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local ringsFolder = workspace:WaitForChild("Rings")
local rings = {
	Red = ringsFolder:WaitForChild("RedRing"):WaitForChild("ScoreZone"),
	Blue = ringsFolder:WaitForChild("BlueRing"):WaitForChild("ScoreZone"),
}

local charging = false
local chargeStart = 0
local activeInput = nil

local arcFolder = Instance.new("Folder")
arcFolder.Name = "ThrowArcPreview"
arcFolder.Parent = workspace

-- Pre-allocate reusable arc segments + landing dot (zero per-frame allocations)
local segmentPool = {}
for index = 1, Config.TRAJECTORY.MAX_DOTS do
	local segment = Instance.new("Part")
	segment.Name = "ArcSegment_" .. index
	segment.Material = Enum.Material.Neon
	segment.Anchored = true
	segment.CanCollide = false
	segment.CanTouch = false
	segment.CanQuery = false
	segment.CastShadow = false
	segment.Transparency = 1
	segment.Size = Vector3.new(Config.TRAJECTORY.LINE_WIDTH, Config.TRAJECTORY.LINE_WIDTH, 1)
	segment.CFrame = CFrame.new(0, -500, 0)
	segment.Parent = arcFolder
	segmentPool[index] = segment
end

local endDot = Instance.new("Part")
endDot.Name = "ArcLandingDot"
endDot.Shape = Enum.PartType.Ball
endDot.Material = Enum.Material.Neon
endDot.Anchored = true
endDot.CanCollide = false
endDot.CanTouch = false
endDot.CanQuery = false
endDot.CastShadow = false
endDot.Transparency = 1
endDot.Size = Vector3.new(1.1, 1.1, 1.1)
endDot.CFrame = CFrame.new(0, -500, 0)
endDot.Parent = arcFolder

local function enemyRingZone()
	local team = player.Team
	if not team then
		return nil
	end
	if team.Name == "Red" then
		return rings.Blue
	elseif team.Name == "Blue" then
		return rings.Red
	end
	return nil
end

local function currentPower()
	local held = os.clock() - chargeStart
	local t = math.clamp(held / Config.CHARGE_TIME, 0, 1)
	return Config.MIN_THROW_POWER + (Config.MAX_THROW_POWER - Config.MIN_THROW_POWER) * t, t
end

local function aimDirection()
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.LookVector else Vector3.new(0, 0.3, -1).Unit
end

local function clearArc()
	for _, segment in segmentPool do
		segment.Transparency = 1
	end
	endDot.Transparency = 1
end

local function clearChargeAttrs()
	player:SetAttribute("ThrowCharging", false)
	player:SetAttribute("ThrowCharge", 0)
	player:SetAttribute("ThrowDistance", 0)
	player:SetAttribute("ThrowInTwoPointRange", false)
end

clearChargeAttrs()

local function drawArc()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		clearArc()
		return
	end
	local power, charge = currentPower()
	local aim = aimDirection()
	local start = root.Position + Vector3.new(0, 3, 0) + aim * 2
	local v0 = aim * power
	local gravity = workspace.Gravity * Config.BALL_GRAVITY_SCALE

	local zone = enemyRingZone()
	local distToRing = if zone then math.floor((root.Position - zone.Position).Magnitude + 0.5) else 0
	local inTwoPoint = distToRing >= Config.THROW_SCORE_DISTANCE

	player:SetAttribute("ThrowCharging", true)
	player:SetAttribute("ThrowCharge", charge)
	player:SetAttribute("ThrowDistance", distToRing)
	player:SetAttribute("ThrowInTwoPointRange", inTwoPoint)

	local cStart = if inTwoPoint and Config.TRAJECTORY.COLOR_LONG_START
		then Config.TRAJECTORY.COLOR_LONG_START
		else Config.TRAJECTORY.COLOR_START
	local cEnd = if inTwoPoint and Config.TRAJECTORY.COLOR_LONG_END
		then Config.TRAJECTORY.COLOR_LONG_END
		else Config.TRAJECTORY.COLOR_END
	local color = cStart:Lerp(cEnd, charge)
	local groundY = root.Position.Y - 2

	local points = { start }
	for index = 1, Config.TRAJECTORY.MAX_DOTS do
		local t = index * Config.TRAJECTORY.STEP_TIME
		local pos = start + v0 * t - Vector3.new(0, 0.5 * gravity * t * t, 0)
		if pos.Y < groundY then
			break
		end
		table.insert(points, pos)
	end

	local used = 0
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local len = (b - a).Magnitude
		if len > 0.01 then
			used += 1
			local segment = segmentPool[used]
			if segment then
				segment.Size = Vector3.new(Config.TRAJECTORY.LINE_WIDTH, Config.TRAJECTORY.LINE_WIDTH, len)
				segment.CFrame = CFrame.lookAt((a + b) / 2, b)
				segment.Color = color
				segment.Transparency = 0.08 + (used / Config.TRAJECTORY.MAX_DOTS) * 0.35
			end
		end
	end

	for index = used + 1, #segmentPool do
		segmentPool[index].Transparency = 1
	end

	if #points >= 2 then
		endDot.CFrame = CFrame.new(points[#points])
		endDot.Color = color
		endDot.Transparency = 0.15
	else
		endDot.Transparency = 1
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
