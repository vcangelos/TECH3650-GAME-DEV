local Players = game:GetService("Players")

local NORMAL_JUMP_POWER = 50

local function resetJumpForLevel(player, character)
	local level = player:GetAttribute("CurrentLevel")

	if level ~= 2 and level ~= 3 then
		return
	end

	local humanoid = character:WaitForChild("Humanoid", 5)

	-- The player may have changed levels or respawned while we waited.
	level = player:GetAttribute("CurrentLevel")
	if humanoid and player.Character == character and (level == 2 or level == 3) then
		humanoid.JumpPower = NORMAL_JUMP_POWER
	end
end

local function watchPlayer(player)
	player.CharacterAdded:Connect(function(character)
		resetJumpForLevel(player, character)
	end)

	local function resetCurrentCharacter()
		local character = player.Character
		if character then
			resetJumpForLevel(player, character)
		end
	end

	player:GetAttributeChangedSignal("CurrentLevel"):Connect(resetCurrentCharacter)
	resetCurrentCharacter()
end

Players.PlayerAdded:Connect(watchPlayer)

for _, player in ipairs(Players:GetPlayers()) do
	watchPlayer(player)
end
