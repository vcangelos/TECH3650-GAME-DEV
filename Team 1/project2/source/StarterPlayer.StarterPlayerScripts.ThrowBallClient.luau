-- ThrowBallClient (StarterPlayer > StarterPlayerScripts, LocalScript)
--
-- Charged throws: hold E (or Left Click) to charge, release to throw. The longer
-- the hold, the farther the throw (MIN_THROW_POWER to MAX_THROW_POWER over
-- CHARGE_TIME seconds). While charging, a solid neon arc previews the ball's flight
-- path and stretches as the charge grows. The arc is drawn with local parts, so
-- only the thrower sees it and the server pays nothing. The server
-- (BreakBricksServer) validates and clamps everything: this script just reports
-- input.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local throwBall = ReplicatedStorage:WaitForChild("ThrowBall")
local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))

local THROW_INPUTS = {
	[Enum.KeyCode.E] = true,
	[Enum.UserInputType.MouseButton1] = true,
}

local charging = false
local chargeStart = 0

-- All preview dots live in one folder so cleanup is a single call
local arcFolder = Instance.new("Folder")
arcFolder.Name = "ThrowArcPreview"
arcFolder.Parent = workspace

-- Current charge as throw power, plus the 0-1 charge fraction for coloring
local function currentPower()
	local held = os.clock() - chargeStart
	local t = math.clamp(held / Config.CHARGE_TIME, 0, 1)
	return Config.MIN_THROW_POWER + (Config.MAX_THROW_POWER - Config.MIN_THROW_POWER) * t, t
end

-- The camera's full look direction (including vertical), so the ball can be
-- aimed upward, downward or anywhere in between. The camera LookVector is
-- already unit length.
local function aimDirection()
	return workspace.CurrentCamera.CFrame.LookVector
end

local function clearArc()
	arcFolder:ClearAllChildren()
end

-- Draw the solid trajectory line for the current charge level: a simple projectile
-- simulation (p = p0 + v0*t - 0.5*g*t^2) sampled every STEP_TIME seconds, then
-- joined into one continuous neon line. The gravity matches the ball's reduced
-- in-flight gravity (BALL_GRAVITY_SCALE), so the preview stays true to the throw.
local function drawArc()
	clearArc()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local power, charge = currentPower()
	local aim = aimDirection()
	local start = root.Position + Vector3.new(0, 3, 0) + aim * 2 -- matches the server's throw origin
	local v0 = aim * power -- straight along the camera aim: the player controls the arc
	local gravity = workspace.Gravity * Config.BALL_GRAVITY_SCALE

	-- Gold at low charge, hot red at full charge
	local color = Config.TRAJECTORY.COLOR_START:Lerp(Config.TRAJECTORY.COLOR_END, charge)
	local groundY = root.Position.Y - 2 -- the arc ends once it passes the thrower's feet

	-- Sample the flight path, then bridge each pair of points with a solid segment
	local points = {start}
	for index = 1, Config.TRAJECTORY.MAX_DOTS do
		local time = index * Config.TRAJECTORY.STEP_TIME
		local pos = start + v0 * time - Vector3.new(0, 0.5 * gravity * time * time, 0)
		if pos.Y < groundY then
			break
		end
		table.insert(points, pos)
	end

	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local segment = Instance.new("Part")
		segment.Name = "ArcSegment"
		segment.Size = Vector3.new(
			Config.TRAJECTORY.LINE_WIDTH,
			Config.TRAJECTORY.LINE_WIDTH,
			(b - a).Magnitude
		)
		segment.CFrame = CFrame.lookAt((a + b) / 2, b) -- oriented from a to b
		segment.Color = color
		segment.Material = Enum.Material.Neon
		segment.Anchored = true
		segment.CanCollide = false
		segment.CanTouch = false
		segment.CanQuery = false
		segment.CastShadow = false
		segment.Transparency = 0.1
		segment.Parent = arcFolder
	end
end

local function stopCharge(threw)
	if not charging then
		return
	end
	charging = false
	clearArc()
	if threw and player:GetAttribute("HasBall") == true then
		local power = currentPower()
		throwBall:FireServer(aimDirection(), power)
	end
end

RunService.RenderStepped:Connect(function()
	if not charging then
		return
	end
	if player:GetAttribute("HasBall") ~= true then
		stopCharge(false) -- lost the ball mid-charge, cancel
	else
		drawArc()
	end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return -- the click went to a GUI, not the game
	end
	if THROW_INPUTS[input.KeyCode] or THROW_INPUTS[input.UserInputType] then
		if player:GetAttribute("HasBall") == true and not charging then
			charging = true
			chargeStart = os.clock()
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if THROW_INPUTS[input.KeyCode] or THROW_INPUTS[input.UserInputType] then
		stopCharge(true)
	end
end)

-- Respawn clears any in-progress charge
player.CharacterAdded:Connect(function()
	stopCharge(false)
end)

script.Destroying:Connect(function()
	arcFolder:Destroy()
end)
