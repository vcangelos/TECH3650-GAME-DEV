
local portal = script.Parent
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local originalSize = portal.Size

local victorySound = portal:WaitForChild("VictorySound")

local debounce = {}

portal.Touched:Connect(function(hit)
	local character = hit.Parent
	local player = Players:GetPlayerFromCharacter(character)

	if player and not debounce[player] then
		debounce[player] = true
		
		victorySound:Play()
		
		
		-- Portal victory animation
		task.spawn(function()
			local beams = {}

			-- Find all active beams in the portal
			for _, obj in ipairs(portal:GetChildren()) do
				if obj:IsA("Beam") and obj.Enabled then
					table.insert(beams, obj)
				end
			end

			-- Flash the portal 3 times
			for i = 1, 3 do
				for _, beam in ipairs(beams) do
					beam.Enabled = false
				end

				task.wait(0.3)

				for _, beam in ipairs(beams) do
					beam.Enabled = true
				end

				task.wait(0.3)
			end
		end)

		local humanoid = character:FindFirstChild("Humanoid")
		local playerGui = player:WaitForChild("PlayerGui")


		-- Make character disappear
		for _, part in pairs(character:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Transparency = 1
			elseif part:IsA("Decal") then
				part.Transparency = 1
			end
		end

		-- Stop character from moving
		if humanoid then
			humanoid.WalkSpeed = 0
			humanoid.JumpPower = 0
			humanoid.JumpHeight = 0
		end

		-- Display victory message
		local screenGui = Instance.new("ScreenGui")
		screenGui.Name = "LevelCompleteGui"
		screenGui.ResetOnSpawn = false
		screenGui.Parent = playerGui

		local message = Instance.new("TextLabel")
		message.Size = UDim2.new(0.7, 0, 0.25, 0)
		message.Position = UDim2.new(0.15, 0, 0.35, 0)
		message.BackgroundTransparency = 1
		message.Text = "🚀LEVEL 1 COMPLETE!🚀\nNow for the next adventure!"
		message.TextColor3 = Color3.fromRGB(255, 230, 80)
		message.TextScaled = true
		message.Font = Enum.Font.GothamBold
		message.Parent = screenGui

		task.wait(5)
		screenGui:Destroy()
	end
end)
