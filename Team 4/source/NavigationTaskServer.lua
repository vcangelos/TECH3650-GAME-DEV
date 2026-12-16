local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local level2 = workspace:WaitForChild("Level2")
local navigation = level2:WaitForChild("NavigationTask")
local console = navigation:FindFirstChild("CourseConsole", true)

assert(console and console:IsA("BasePart"),
	"CourseConsole must be a Part inside NavigationTask")

local event = Instance.new("RemoteEvent")
event.Name = "CoursePuzzleEvent"
event.Parent = ReplicatedStorage

local prompt = console:FindFirstChildOfClass("ProximityPrompt")
if not prompt then
	prompt = Instance.new("ProximityPrompt")
	prompt.Parent = console
end

prompt.ActionText = "Plot Home Course"
prompt.ObjectText = "Navigation Console"
prompt.KeyboardKeyCode = Enum.KeyCode.E
prompt.MaxActivationDistance = 8
prompt.RequiresLineOfSight = false
prompt.HoldDuration = 0
prompt.Enabled = level2:GetAttribute("CourseSet") ~= true

-- Launch point, three checkpoints, then the dock.
local route = {
	Vector2.new(0.10, 0.76),
	Vector2.new(0.28, 0.26),
	Vector2.new(0.49, 0.67),
	Vector2.new(0.72, 0.33),
	Vector2.new(0.90, 0.58),
}

local attempts = {}

local function canUseConsole(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	return player:GetAttribute("CurrentLevel") == 2
		and root and humanoid and humanoid.Health > 0
		and (root.Position - console.Position).Magnitude <= prompt.MaxActivationDistance + 2
end

prompt.Triggered:Connect(function(player)
	if level2:GetAttribute("CourseSet") or not canUseConsole(player) then
		return
	end

	attempts[player] = {
		character = player.Character,
		nextPoint = 2,
	}

	event:FireClient(player, "Open", route)
end)

event.OnServerEvent:Connect(function(player, pointIndex)
	local attempt = attempts[player]
	if not attempt then
		return
	end

	if level2:GetAttribute("CourseSet") then
		attempts[player] = nil
		event:FireClient(player, "Complete")
		return
	end

	if attempt.character ~= player.Character or not canUseConsole(player) then
		attempts[player] = nil
		event:FireClient(player, "Return")
		return
	end

	if pointIndex ~= attempt.nextPoint then
		return
	end

	if pointIndex < #route then
		attempt.nextPoint += 1
		return
	end

	level2:SetAttribute("CourseSet", true)
	console.Color = Color3.fromRGB(65, 220, 130)
	console.Material = Enum.Material.Neon
	prompt.Enabled = false

	for crewmate in pairs(attempts) do
		event:FireClient(crewmate, "Complete")
	end
	table.clear(attempts)

	print("Home course set")
end)

Players.PlayerRemoving:Connect(function(player)
	attempts[player] = nil
end)
