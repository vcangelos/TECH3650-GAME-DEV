local instructions = script.Parent

-- Show instructions when the game starts
instructions.Visible = true
instructions.TextTransparency = 0
instructions.BackgroundTransparency = 0.3

-- Keep them on screen for 4 seconds
task.wait(4)

-- Slowly fade the text away
for i = 0, 1, 0.05 do
	instructions.TextTransparency = i
	task.wait(0.03)
end

-- Hide completely
instructions.Visible = false
