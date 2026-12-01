
local star = script.Parent
local Players = game:GetService("Players")

-- Sound effect
local powerUpSound = star:FindFirstChild("PowerUpSound")

local NORMAL_JUMP = 50
local SUPER_JUMP = 120

local collected = false
local collectedBy = nil

-- Player touches the star
star.Touched:Connect(function(hit)
	if collected then
		return
	end

	local character = hit.Parent
	local humanoid = character:FindFirstChild("Humanoid")
	local player = Players:GetPlayerFromCharacter(character)

	if humanoid and player then
		collected = true
		collectedBy = player

		-- Give player Super Jump
		humanoid.UseJumpPower = true
		humanoid.JumpPower = SUPER_JUMP

		-- Play sound effect
		if powerUpSound then
			powerUpSound:Play()
		else
			warn("PowerUpSound was not found!")
		end

		-- Make star disappear
		star.Transparency = 1
		star.CanTouch = false

		print(player.Name .. " collected the Super Jump Star!")
	end
end)

-- Reset star when player respawns
Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		if player == collectedBy then
			local humanoid = character:WaitForChild("Humanoid")

			-- Reset jump
			humanoid.UseJumpPower = true
			humanoid.JumpPower = NORMAL_JUMP

			-- Make star appear again
			star.Transparency = 0
			star.CanTouch = true

			collected = false
			collectedBy = nil
		end
	end)
end)
