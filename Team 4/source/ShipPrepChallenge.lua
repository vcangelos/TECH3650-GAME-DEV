local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local level2 = workspace:WaitForChild("Level2")
local entrance = level2:WaitForChild("Level2Start")
local droneStart = level2:WaitForChild("DroneStart")
local prepConsole = level2:WaitForChild("PrepConsole")
local button = prepConsole:FindFirstChild("PrepButton", true)

assert(button and button:IsA("BasePart"), "PrepButton must be a Part inside PrepConsole")

local template = ServerStorage:WaitForChild("SecurityRobot", 10)
assert(template and template:IsA("Model"), "Put the SecurityRobot model in ServerStorage")

local robot = template:Clone()

for _, object in ipairs(robot:GetDescendants()) do
	if object:IsA("BaseScript") then
		object.Enabled = false
	elseif object:IsA("BasePart") then
		object.Anchored = true
		object.CanCollide = false
		object.CanTouch = false
		object.CanQuery = false
	end
end

local robotHumanoid = robot:FindFirstChildWhichIsA("Humanoid", true)
if robotHumanoid then
	robotHumanoid:Destroy()
end

local bounds = robot:GetBoundingBox()
local centerToPivot = bounds:ToObjectSpace(robot:GetPivot())
local robotRotation = bounds.Rotation
local robotPosition = droneStart.Position

local ROUND_SECONDS = 240
local ROBOT_SPEED = 14
local CHARGE_SPEED = 23
local CHARGE_RANGE = 8
local HIT_RANGE = 2.6
local MAX_HIT_HEIGHT = 6
local FOLLOW_GAP = 3
local TAG_PENALTY = 10
local TAG_COOLDOWN = 3.5
local HIT_DAMAGE = 10
local RESET_SECONDS = 1.75
local FINAL_CHARGE_SECONDS = 1.5

local PROTECTED_RADIUS = 5
local CONFUSION_DISTANCE = 8
local CONFUSION_DURATION = 6
local CONFUSION_COOLDOWN = 12

local requiredTasks = {
	"PowerRestored",
	"CoolantRefilled",
	"CourseSet",
	"FuelRefilled",
}

local protectedParts = {}

local function addProtectedStation(container, name)
	local object = container and container:FindFirstChild(name, true)

	if object and object:IsA("ProximityPrompt") then
		object = object.Parent
	end

	if object and object:IsA("BasePart") then
		table.insert(protectedParts, object)
	else
		warn("ShipPrepChallenge couldn't find protected station " .. name)
	end
end

addProtectedStation(level2, "ConnectWiresPrompt")
addProtectedStation(level2:FindFirstChild("NavigationTask"), "CourseConsole")
addProtectedStation(level2:FindFirstChild("FuelTask"), "FuelConsole")

local function isAtProtectedStation(position)
	for _, part in ipairs(protectedParts) do
		if (part.Position - position).Magnitude <= PROTECTED_RADIUS then
			return true
		end
	end

	return false
end

local prompt = button:FindFirstChildOfClass("ProximityPrompt")
	or Instance.new("ProximityPrompt")
prompt.ObjectText = "Ship Prep"
prompt.ActionText = "Begin Countdown"
prompt.KeyboardKeyCode = Enum.KeyCode.E
prompt.MaxActivationDistance = 8
prompt.RequiresLineOfSight = false
prompt.HoldDuration = 0
prompt.Enabled = true
prompt.Parent = button

local deadline = 0
local messageUntil = 0
local confusedUntil = 0
local nextConfusionAt = 0
local resettingUntil = 0
local finalChargeUntil = 0
local taggedUntil = {}
local lightsBeforeBlackout = {}

level2:SetAttribute("PrepActive", false)
level2:SetAttribute("PrepDeadline", 0)
level2:SetAttribute("PrepBlackout", false)
level2:SetAttribute("PrepMessage", "Press E at Ship Prep to start.")

local function shipIsReady()
	for _, name in ipairs(requiredTasks) do
		if level2:GetAttribute(name) ~= true then
			return false
		end
	end

	return true
end

local function getPlayerRoot(player)
	if player:GetAttribute("CurrentLevel") ~= 2 then
		return nil
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if humanoid and humanoid.Health > 0 then
		return character:FindFirstChild("HumanoidRootPart"), humanoid
	end

	return nil
end

local function placeRobot()
	robot:PivotTo(CFrame.new(robotPosition) * robotRotation * centerToPivot)
end

local function moveToward(target, speed, deltaTime, gap)
	local direction = target - robotPosition
	local distance = direction.Magnitude
	local remaining = distance - gap

	if remaining > 0.01 then
		robotPosition += direction.Unit * math.min(remaining, speed * deltaTime)
		placeRobot()
	end
end

local function atHoverHeight(position)
	return Vector3.new(position.X, droneStart.Position.Y, position.Z)
end

local function nearestPlayer(eligible)
	local closestPlayer
	local closestRoot
	local closestHumanoid
	local closestDistance = math.huge

	for _, player in ipairs(Players:GetPlayers()) do
		local root, humanoid = getPlayerRoot(player)

		if root and (not eligible or eligible(player, root)) then
			local distance = (atHoverHeight(root.Position) - robotPosition).Magnitude

			if distance < closestDistance then
				closestPlayer = player
				closestRoot = root
				closestHumanoid = humanoid
				closestDistance = distance
			end
		end
	end

	return closestPlayer, closestRoot, closestHumanoid, closestDistance
end

local function canHit(root)
	local heightDifference = math.abs(root.Position.Y - robotPosition.Y)
	local horizontalDistance = (atHoverHeight(root.Position) - robotPosition).Magnitude

	return heightDifference <= MAX_HIT_HEIGHT and horizontalDistance <= HIT_RANGE
end

local function blackOutShip()
	local shipLights = level2:FindFirstChild("ShipLights")

	if shipLights then
		for _, object in ipairs(shipLights:GetDescendants()) do
			if object:IsA("Light") then
				lightsBeforeBlackout[object] = object.Enabled
				object.Enabled = false
			end
		end
	end

	level2:SetAttribute("PrepBlackout", true)
end

local function restoreShipLights()
	for light, enabled in pairs(lightsBeforeBlackout) do
		if light:IsDescendantOf(level2) then
			light.Enabled = enabled
		end
	end

	table.clear(lightsBeforeBlackout)
	level2:SetAttribute("PrepBlackout", false)
end

local function stopRound(success)
	finalChargeUntil = 0
	resettingUntil = 0
	level2:SetAttribute("PrepActive", false)
	level2:SetAttribute("PrepDeadline", 0)
	robot.Parent = nil
	prompt.Enabled = not success

	if success then
		level2:SetAttribute("PrepMessage", "Ship ready! Launch from the pilot's chair.")
		return
	end

	blackOutShip()
	prompt.ActionText = "Retry Countdown"
	level2:SetAttribute(
		"PrepMessage",
		"You're stranded! You won't make it home.\nPress E at Ship Prep to retry."
	)

	for _, player in ipairs(Players:GetPlayers()) do
		local root = getPlayerRoot(player)

		if root then
			player.Character:PivotTo(entrance.CFrame + Vector3.new(0, 4, 0))
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

local function startFinalCharge(now)
	level2:SetAttribute("PrepActive", false)
	level2:SetAttribute("PrepDeadline", 0)
	level2:SetAttribute("PrepMessage", "Time's up! Robot charging!")
	finalChargeUntil = now + FINAL_CHARGE_SECONDS
end

prompt.Triggered:Connect(function(player)
	local root = getPlayerRoot(player)

	if not root or not prompt.Enabled or level2:GetAttribute("PrepActive")
		or finalChargeUntil > 0 or shipIsReady() then
		return
	end

	if (root.Position - button.Position).Magnitude > 10 then
		return
	end

	restoreShipLights()
	deadline = workspace:GetServerTimeNow() + ROUND_SECONDS
	messageUntil = 0
	confusedUntil = 0
	nextConfusionAt = 0
	resettingUntil = 0
	table.clear(taggedUntil)

	prompt.Enabled = false
	robotPosition = droneStart.Position
	placeRobot()
	robot.Parent = level2

	level2:SetAttribute("PrepDeadline", deadline)
	level2:SetAttribute("PrepMessage", "")
	level2:SetAttribute("PrepActive", true)
end)

for _, name in ipairs(requiredTasks) do
	level2:GetAttributeChangedSignal(name):Connect(function()
		if level2:GetAttribute("PrepActive") and shipIsReady() then
			stopRound(true)
		end
	end)
end

RunService.Heartbeat:Connect(function(deltaTime)
	local now = workspace:GetServerTimeNow()

	if finalChargeUntil > 0 then
		local _, root, humanoid = nearestPlayer()

		if now >= finalChargeUntil or not root then
			stopRound(false)
			return
		end

		moveToward(atHoverHeight(root.Position), CHARGE_SPEED, deltaTime, 0)

		if canHit(root) then
			humanoid:TakeDamage(HIT_DAMAGE)
			stopRound(false)
		end

		return
	end

	if not level2:GetAttribute("PrepActive") then
		return
	end

	if now >= deadline then
		startFinalCharge(now)
		return
	end

	if messageUntil > 0 and now >= messageUntil then
		messageUntil = 0
		level2:SetAttribute("PrepMessage", "")
	end

	if now < resettingUntil or now < confusedUntil then
		return
	end

	local _, closestRoot, _, closestDistance = nearestPlayer()

	if closestRoot and closestDistance <= CONFUSION_DISTANCE
		and now >= nextConfusionAt and isAtProtectedStation(closestRoot.Position) then
		confusedUntil = now + CONFUSION_DURATION
		nextConfusionAt = now + CONFUSION_COOLDOWN
		messageUntil = confusedUntil
		level2:SetAttribute("PrepMessage", "Robot lost your signal!")
		return
	end

	local player, root, humanoid, distance = nearestPlayer(function(_, candidateRoot)
		return not isAtProtectedStation(candidateRoot.Position)
	end)

	if not root then
		return
	end

	local readyToHit = now >= (taggedUntil[player] or 0)
	local charging = readyToHit and distance <= CHARGE_RANGE
	local speed = charging and CHARGE_SPEED or ROBOT_SPEED
	local gap = readyToHit and 0 or FOLLOW_GAP

	moveToward(atHoverHeight(root.Position), speed, deltaTime, gap)

	if not readyToHit or not canHit(root) then
		return
	end

	taggedUntil[player] = now + TAG_COOLDOWN
	deadline -= TAG_PENALTY
	humanoid:TakeDamage(HIT_DAMAGE)

	if deadline <= now then
		startFinalCharge(now)
		return
	end

	resettingUntil = now + RESET_SECONDS
	messageUntil = resettingUntil
	level2:SetAttribute("PrepDeadline", deadline)
	level2:SetAttribute(
		"PrepMessage",
		string.format("Robot resetting… -%d seconds and -%d HP", TAG_PENALTY, HIT_DAMAGE)
	)
end)

Players.PlayerRemoving:Connect(function(player)
	taggedUntil[player] = nil
end)
