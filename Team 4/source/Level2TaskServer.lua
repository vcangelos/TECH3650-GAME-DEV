local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local level2 = workspace:WaitForChild("Level2")

local function getEvent(name)
	local event = ReplicatedStorage:FindFirstChild(name)
	if not event then
		event = Instance.new("RemoteEvent")
		event.Name = name
		event.Parent = ReplicatedStorage
	end

	assert(event:IsA("RemoteEvent"), name .. " must be a RemoteEvent")
	return event
end

local connectWire = getEvent("ConnectWire")
local courseEvent = getEvent("CoursePuzzleEvent")
local fuelEvent = getEvent("FuelPuzzleEvent")

local function prepIsActive()
	return level2:GetAttribute("PrepActive") == true
		and workspace:GetServerTimeNow() < (level2:GetAttribute("PrepDeadline") or 0)
end

local function getRoot(player)
	if player:GetAttribute("CurrentLevel") ~= 2 then
		return nil
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return character:FindFirstChild("HumanoidRootPart")
	end
	return nil
end

local function canUse(player, prompt)
	if not prepIsActive() or not prompt.Enabled then
		return nil
	end

	local root = getRoot(player)
	if root and (root.Position - prompt.Parent.Position).Magnitude
		<= prompt.MaxActivationDistance + 2 then
		return root
	end
	return nil
end

local function findPart(container, name)
	local part = container:FindFirstChild(name, true)
	assert(part and part:IsA("BasePart"), "Missing Part: " .. name)
	return part
end

local function findPrompt(container)
	local prompt = container:FindFirstChildWhichIsA("ProximityPrompt", true)
	assert(prompt and prompt.Parent:IsA("BasePart"),
		"Put a ProximityPrompt inside a physical Part of " .. container.Name)
	return prompt
end

local function makePrompt(part, action, object)
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
		or Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Parent = part
	return prompt
end

local function markGreen(part)
	part.Color = Color3.fromRGB(65, 220, 130)
	part.Material = Enum.Material.Neon
end

-- Restore Power
local wirePrompt = level2:FindFirstChild("ConnectWiresPrompt", true)
assert(wirePrompt and wirePrompt:IsA("ProximityPrompt")
	and wirePrompt.Parent:IsA("BasePart"),
	"Put ConnectWiresPrompt directly inside the wiring switch Part")

local wireMatches = {}

connectWire.OnServerEvent:Connect(function(player, wireId, socketId)
	if not canUse(player, wirePrompt) or level2:GetAttribute("PowerRestored") then
		return
	end

	if typeof(wireId) ~= "number" or wireId % 1 ~= 0
		or wireId < 1 or wireId > 5 or wireId ~= socketId then
		return
	end

	local matches = wireMatches[player]
	if not matches then
		matches = {}
		wireMatches[player] = matches
	end

	matches[wireId] = true
	for id = 1, 5 do
		if not matches[id] then
			return
		end
	end

	local lights = level2:FindFirstChild("ShipLights")
	if lights then
		for _, object in ipairs(lights:GetDescendants()) do
			if object:IsA("Light") then
				object.Enabled = true
			end
		end
	end

	level2:SetAttribute("PowerRestored", true)
	table.clear(wireMatches)
end)

-- Refill Coolant
local coolant = level2:WaitForChild("CoolantTask")
local rackPrompt = findPrompt(coolant:WaitForChild("CoolantRecycler"))
local slots = {
	coolant:WaitForChild("TankSlot1"),
	coolant:WaitForChild("TankSlot2"),
}

local tanks = {}
local carrying = {}
local placedCount = 0

local function placeTank(tank, target)
	local center = tank.model:GetBoundingBox()
	local centerToPivot = center:ToObjectSpace(tank.model:GetPivot())
	tank.model:PivotTo(target * centerToPivot)
end

local function detachTank(player)
	local tank = carrying[player]
	carrying[player] = nil

	for _, weld in ipairs(tank.welds) do
		weld:Destroy()
	end
	table.clear(tank.welds)

	for _, part in ipairs(tank.parts) do
		part.Anchored = true
	end
	return tank
end

local function returnTank(player)
	if carrying[player] then
		local tank = detachTank(player)
		tank.model:PivotTo(tank.originalPivot)
		tank.state = "Available"
	end
end

for index = 1, #slots do
	local model = coolant:WaitForChild("CoolantCanister" .. index)
	local prompt = findPrompt(model)
	local tank = {
		model = model,
		prompt = prompt,
		originalPivot = model:GetPivot(),
		parts = {},
		welds = {},
		state = "Available",
	}
	tanks[index] = tank

	prompt.ActionText = "Pick Up Tank"
	prompt.ObjectText = "Coolant Canister"

	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.Massless = true
			table.insert(tank.parts, part)
		end
	end

	prompt.Triggered:Connect(function(player)
		local root = canUse(player, prompt)
		if not root or carrying[player] or tank.state ~= "Available" then
			return
		end

		tank.state = "Carried"
		carrying[player] = tank
		prompt.Enabled = false
		placeTank(tank, root.CFrame * CFrame.new(0, 0, -2))

		for _, part in ipairs(tank.parts) do
			part.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = part
			table.insert(tank.welds, weld)
		end
	end)
end

local function updateRackText()
	rackPrompt.ActionText = "Place Tank"
	rackPrompt.ObjectText = string.format("Coolant Rack (%d/%d)", placedCount, #slots)
end

rackPrompt.Triggered:Connect(function(player)
	if not canUse(player, rackPrompt) or not carrying[player] or placedCount >= #slots then
		return
	end

	local tank = detachTank(player)
	placedCount += 1
	tank.state = "Installed"
	placeTank(tank, slots[placedCount].CFrame)
	updateRackText()

	if placedCount == #slots then
		level2:SetAttribute("CoolantRefilled", true)
	end
end)

updateRackText()

-- Plot the Home Course
local courseConsole = findPart(level2:WaitForChild("NavigationTask"), "CourseConsole")
local coursePrompt = makePrompt(courseConsole, "Plot Home Course", "Navigation Console")

local route = {
	Vector2.new(0.10, 0.76),
	Vector2.new(0.28, 0.26),
	Vector2.new(0.49, 0.67),
	Vector2.new(0.72, 0.33),
	Vector2.new(0.90, 0.58),
}

local courseAttempts = {}

coursePrompt.Triggered:Connect(function(player)
	if not canUse(player, coursePrompt) or level2:GetAttribute("CourseSet") then
		return
	end

	courseAttempts[player] = {character = player.Character, nextPoint = 2}
	courseEvent:FireClient(player, "Open", route)
end)

courseEvent.OnServerEvent:Connect(function(player, pointIndex)
	if not prepIsActive() or level2:GetAttribute("CourseSet") then
		return
	end

	local attempt = courseAttempts[player]
	if not attempt or pointIndex ~= attempt.nextPoint then
		return
	end

	if attempt.character ~= player.Character or not canUse(player, coursePrompt) then
		courseAttempts[player] = nil
		courseEvent:FireClient(player, "Return")
		return
	end

	if pointIndex < #route then
		attempt.nextPoint += 1
		return
	end

	markGreen(courseConsole)
	for crewmate in pairs(courseAttempts) do
		courseEvent:FireClient(crewmate, "Complete")
	end
	table.clear(courseAttempts)
	level2:SetAttribute("CourseSet", true)
end)

-- Refuel the Ship
local fuelConsole = findPart(level2:WaitForChild("FuelTask"), "FuelConsole")
local fuelPrompt = makePrompt(fuelConsole, "Refuel Ship", "Fuel Dispenser")

local fillTime = 4
local greenStart = 0.72
local greenEnd = 0.88
local fuelAttempts = {}

fuelPrompt.Triggered:Connect(function(player)
	if not canUse(player, fuelPrompt) or level2:GetAttribute("FuelRefilled") then
		return
	end

	local startTime = workspace:GetServerTimeNow() + 0.5
	fuelAttempts[player] = {character = player.Character, startTime = startTime}
	fuelEvent:FireClient(player, "Start", startTime, fillTime, greenStart, greenEnd)
end)

fuelEvent.OnServerEvent:Connect(function(player)
	if not prepIsActive() or level2:GetAttribute("FuelRefilled") then
		return
	end

	local attempt = fuelAttempts[player]
	if not attempt then
		return
	end
	fuelAttempts[player] = nil

	if attempt.character ~= player.Character or not canUse(player, fuelPrompt) then
		fuelEvent:FireClient(player, "Return")
		return
	end

	local progress = (workspace:GetServerTimeNow() - attempt.startTime) / fillTime
	if progress < greenStart then
		fuelEvent:FireClient(player, "Early")
		return
	end
	if progress > greenEnd then
		fuelEvent:FireClient(player, "Late")
		return
	end

	markGreen(fuelConsole)
	fuelEvent:FireClient(player, "Done")
	for crewmate in pairs(fuelAttempts) do
		fuelEvent:FireClient(crewmate, "Done")
	end
	table.clear(fuelAttempts)
	level2:SetAttribute("FuelRefilled", true)
end)

-- Hide repair prompts before the countdown and after it ends.
local function updatePrompts()
	local active = prepIsActive()
	wirePrompt.Enabled = active and level2:GetAttribute("PowerRestored") ~= true
	rackPrompt.Enabled = active and placedCount < #slots
	coursePrompt.Enabled = active and level2:GetAttribute("CourseSet") ~= true
	fuelPrompt.Enabled = active and level2:GetAttribute("FuelRefilled") ~= true

	for _, tank in ipairs(tanks) do
		tank.prompt.Enabled = active and tank.state == "Available"
	end
end

level2:GetAttributeChangedSignal("PrepActive"):Connect(function()
	if not prepIsActive() then
		table.clear(wireMatches)
		table.clear(courseAttempts)
		table.clear(fuelAttempts)

		for _, player in ipairs(Players:GetPlayers()) do
			returnTank(player)
		end
	end
	updatePrompts()
end)

for _, name in ipairs({"PowerRestored", "CoolantRefilled", "CourseSet", "FuelRefilled"}) do
	level2:GetAttributeChangedSignal(name):Connect(updatePrompts)
end

local function watchPlayer(player)
	player.CharacterRemoving:Connect(function()
		returnTank(player)
		wireMatches[player] = nil
		courseAttempts[player] = nil
		fuelAttempts[player] = nil
		updatePrompts()
	end)
end

Players.PlayerAdded:Connect(watchPlayer)
Players.PlayerRemoving:Connect(function(player)
	returnTank(player)
	wireMatches[player] = nil
	courseAttempts[player] = nil
	fuelAttempts[player] = nil
	updatePrompts()
end)

for _, player in ipairs(Players:GetPlayers()) do
	watchPlayer(player)
end

updatePrompts()
