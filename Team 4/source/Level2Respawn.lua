local Players = game:GetService("Players")

local level2 = workspace:WaitForChild("Level2")
local entrance = level2:WaitForChild("Level2Start")

local function watchPlayer(player)
	player.CharacterAdded:Connect(function(character)
		if player:GetAttribute("CurrentLevel") ~= 2 then
			return
		end

		local root = character:WaitForChild("HumanoidRootPart", 10)

		if not root or player.Character ~= character
			or player:GetAttribute("CurrentLevel") ~= 2 then
			return
		end

		character:PivotTo(entrance.CFrame * CFrame.new(0, 4, 0))
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)
end

Players.PlayerAdded:Connect(watchPlayer)

for _, player in ipairs(Players:GetPlayers()) do
	watchPlayer(player)
end
