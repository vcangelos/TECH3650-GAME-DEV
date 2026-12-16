local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local instructions = script.Parent
local level2 = workspace:WaitForChild("Level2")

local displaySeconds = 4
local fadeSeconds = 0.6
local messageId = 0
local lastMessage
local activeFade

local requiredTasks = {
	"PowerRestored",
	"CoolantRefilled",
	"CourseSet",
	"FuelRefilled",
}

local function showInstructions(message)
	if message == lastMessage then
		return
	end

	lastMessage = message
	messageId += 1
	local currentMessageId = messageId

	if activeFade then
		activeFade:Cancel()
		activeFade = nil
	end

	instructions.Text = message
	instructions.TextTransparency = 0
	instructions.BackgroundTransparency = 0.3
	instructions.Visible = true

	task.delay(displaySeconds, function()
		if currentMessageId ~= messageId then
			return
		end

		local fade = TweenService:Create(instructions, TweenInfo.new(fadeSeconds), {
			TextTransparency = 1,
			BackgroundTransparency = 1,
		})

		activeFade = fade
		fade:Play()
		fade.Completed:Wait()

		if currentMessageId == messageId then
			instructions.Visible = false
			activeFade = nil
		end
	end)
end

local function shipIsReady()
	for _, taskName in ipairs(requiredTasks) do
		if level2:GetAttribute(taskName) ~= true then
			return false
		end
	end

	return true
end

local function updateInstructions()
	local level = player:GetAttribute("CurrentLevel") or 1

	if level == 1 then
		showInstructions("Collect all 5 orbs, avoid lava, and reach the portal!")
	elseif level == 2 then
		if shipIsReady() then
			showInstructions("Ship ready! Go to the green exit and press E.")
		else
			showInstructions(
				"Prepare the ship for launch!\n"
					.. "Restore power • Return 2 coolant tanks\n"
					.. "Set the home course • Refuel the ship"
			)
		end
	elseif level == 3 then
		showInstructions("Steer through 3 rings, dodge asteroids, and reach the home beacon!")
	end
end

instructions.TextWrapped = true
player:GetAttributeChangedSignal("CurrentLevel"):Connect(updateInstructions)

for _, taskName in ipairs(requiredTasks) do
	level2:GetAttributeChangedSignal(taskName):Connect(updateInstructions)
end

updateInstructions()
