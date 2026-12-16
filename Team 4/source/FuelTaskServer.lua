local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local level2 = workspace:WaitForChild("Level2")
local fuelTask = level2:WaitForChild("FuelTask")
local console = fuelTask:FindFirstChild("FuelConsole", true)
assert(console and console:IsA("BasePart"), "FuelConsole Part is missing from FuelTask")

local event = Instance.new("RemoteEvent")
event.Name = "FuelPuzzleEvent"
event.Parent = ReplicatedStorage

local prompt = console:FindFirstChildOfClass("ProximityPrompt")
if not prompt then
	prompt = Instance.new("ProximityPrompt")
	prompt.Parent = console
end

prompt.ActionText = "Refuel Ship"
prompt.ObjectText = "Fuel Dispenser"
prompt.KeyboardKeyCode = Enum.KeyCode.E
prompt.MaxActivationDistance = 8
prompt.RequiresLineOfSight = false
prompt.HoldDuration = 0
prompt.Enabled = level2:GetAttribute("FuelRefilled") ~= true

local fillTime = 4
local greenStart = 0.72
local greenEnd = 0.88
local attempts = {}

local function canRefuel(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	return player:GetAttribute("CurrentLevel") == 2
		and root and humanoid and humanoid.Health > 0
		and (root.Position - console.Position).Magnitude <= 10
end

prompt.Triggered:Connect(function(player)
	if not canRefuel(player) or level2:GetAttribute("FuelRefilled") then
		return
	end

	local startTime = workspace:GetServerTimeNow() + 0.5
	attempts[player] = {
		startTime = startTime,
		character = player.Character,
	}

	event:FireClient(player, "Start", startTime, fillTime, greenStart, greenEnd)
end)

event.OnServerEvent:Connect(function(player)
	local attempt = attempts[player]
	if not attempt then
		return
	end
	attempts[player] = nil

	if level2:GetAttribute("FuelRefilled") then
		return
	end

	if attempt.character ~= player.Character or not canRefuel(player) then
		event:FireClient(player, "Return")
		return
	end

	local progress = (workspace:GetServerTimeNow() - attempt.startTime) / fillTime
	if progress < greenStart then
		event:FireClient(player, "Early")
		return
	end
	if progress > greenEnd then
		event:FireClient(player, "Late")
		return
	end

	level2:SetAttribute("FuelRefilled", true)
	prompt.Enabled = false
	console.Color = Color3.fromRGB(65, 220, 130)
	console.Material = Enum.Material.Neon

	event:FireClient(player, "Done")
	for crewmate in pairs(attempts) do
		event:FireClient(crewmate, "Done")
	end
	table.clear(attempts)
end)

Players.PlayerRemoving:Connect(function(player)
	attempts[player] = nil
end)
