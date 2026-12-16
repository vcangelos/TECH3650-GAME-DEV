local Players = game:GetService("Players")

local level2 = workspace:WaitForChild("Level2")
local taskFolder = level2:WaitForChild("CoolantTask")

local function getPrompt(model)
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	assert(prompt, "Add a ProximityPrompt inside " .. model.Name)
	return prompt
end

local rackPrompt = getPrompt(taskFolder:WaitForChild("CoolantRecycler"))
local slots = {
	taskFolder:WaitForChild("TankSlot1"),
	taskFolder:WaitForChild("TankSlot2"),
}

local carrying = {}
local placedCount = 0

local function updateRackPrompt()
	rackPrompt.ObjectText = string.format("Coolant Rack (%d/2)", placedCount)
	rackPrompt.ActionText = "Place Tank"
	rackPrompt.Enabled = placedCount < #slots
end

local function placeModelAt(tank, target)
	-- Line up the center of the tank with the marker.
	local bounds = tank:GetBoundingBox()
	local centerToPivot = bounds:ToObjectSpace(tank:GetPivot())
	tank:PivotTo(target * centerToPivot)
end

local function releaseTank(player)
	local held = carrying[player]
	carrying[player] = nil

	for _, part in ipairs(held.parts) do
		part.Anchored = true
	end

	for _, weld in ipairs(held.welds) do
		weld:Destroy()
	end

	return held
end

for index = 1, #slots do
	local tank = taskFolder:WaitForChild("CoolantCanister" .. index)
	local prompt = getPrompt(tank)
	local originalPivot = tank:GetPivot()
	local parts = {}

	for _, object in ipairs(tank:GetDescendants()) do
		if object:IsA("BasePart") then
			object.Anchored = true
			object.CanCollide = false
			object.Massless = true
			table.insert(parts, object)
		end
	end

	prompt.ObjectText = "Coolant Canister"
	prompt.ActionText = "Pick Up Tank"

	prompt.Triggered:Connect(function(player)
		if player:GetAttribute("CurrentLevel") ~= 2
			or carrying[player] or not prompt.Enabled then
			return
		end

		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 then
			return
		end

		prompt.Enabled = false
		placeModelAt(tank, root.CFrame * CFrame.new(0, 0, -2))

		local welds = {}
		for _, part in ipairs(parts) do
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = part
			table.insert(welds, weld)
			part.Anchored = false
		end

		carrying[player] = {
			tank = tank,
			prompt = prompt,
			parts = parts,
			welds = welds,
			originalPivot = originalPivot,
		}
	end)
end

rackPrompt.Triggered:Connect(function(player)
	if player:GetAttribute("CurrentLevel") ~= 2
		or not carrying[player] or placedCount >= #slots then
		return
	end

	local held = releaseTank(player)
	placedCount += 1
	placeModelAt(held.tank, slots[placedCount].CFrame)
	updateRackPrompt()

	if placedCount == #slots then
		level2:SetAttribute("CoolantRefilled", true)
	end
end)

local function returnUnplacedTank(player)
	if carrying[player] then
		local held = releaseTank(player)
		held.tank:PivotTo(held.originalPivot)
		held.prompt.Enabled = true
	end
end

local function watchPlayer(player)
	player.CharacterRemoving:Connect(function()
		returnUnplacedTank(player)
	end)
end

Players.PlayerAdded:Connect(watchPlayer)
Players.PlayerRemoving:Connect(returnUnplacedTank)

for _, player in ipairs(Players:GetPlayers()) do
	watchPlayer(player)
end

updateRackPrompt()
