local Players = game:GetService("Players")

local player = Players.LocalPlayer
local label = script.Parent
local level2 = workspace:WaitForChild("Level2")

local taskAttributes = {
	"PowerRestored",
	"CoolantRefilled",
	"CourseSet",
	"FuelRefilled",
}

local function updateCounter()
	local completed = 0
	for _, attribute in ipairs(taskAttributes) do
		if level2:GetAttribute(attribute) == true then
			completed += 1
		end
	end

	label.Text = string.format("Ship systems ready: %d/%d", completed, #taskAttributes)
	label.Visible = player:GetAttribute("CurrentLevel") == 2
end

player:GetAttributeChangedSignal("CurrentLevel"):Connect(updateCounter)

for _, attribute in ipairs(taskAttributes) do
	level2:GetAttributeChangedSignal(attribute):Connect(updateCounter)
end

updateCounter()
