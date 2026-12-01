
local button = script.Parent
local panel = button.Parent

-- Hide instructions when START GAME is clicked
button.Activated:Connect(function()
	panel.Visible = false
end)
