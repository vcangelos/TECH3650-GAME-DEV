local player = game:GetService("Players").LocalPlayer
local label = script.Parent
local level2 = workspace:WaitForChild("Level2")

while true do
	label.Visible = player:GetAttribute("CurrentLevel") == 2

	if label.Visible then
		local message = level2:GetAttribute("PrepMessage") or ""

		if level2:GetAttribute("PrepActive") then
			local deadline = level2:GetAttribute("PrepDeadline") or 0
			local seconds = math.max(0, math.ceil(deadline - workspace:GetServerTimeNow()))
			local timer = string.format("Time left: %d:%02d", math.floor(seconds / 60), seconds % 60)
			label.Text = message == "" and timer or timer .. "\n" .. message
		else
			label.Text = message
		end
	end

	task.wait(0.2)
end
