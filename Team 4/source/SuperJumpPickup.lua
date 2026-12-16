local Players = game:GetService("Players")

local star = script.Parent
local powerUpSound = star:FindFirstChild("PowerUpSound")
local light = star:FindFirstChildOfClass("PointLight")

local SUPER_JUMP_POWER = 120
local visibleTransparency = star.Transparency
local lightStartsEnabled = light and light.Enabled

local collector
local collectorConnections = {}

local function restoreStar()
	for _, connection in ipairs(collectorConnections) do
		connection:Disconnect()
	end
	table.clear(collectorConnections)

	collector = nil
	star.Transparency = visibleTransparency

	if light then
		light.Enabled = lightStartsEnabled
	end
end

Players.PlayerRemoving:Connect(function(player)
	if player == collector then
		restoreStar()
	end
end)

star.Touched:Connect(function(hit)
	if collector then
		return
	end

	local character = hit:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if not player or not humanoid or humanoid.Health <= 0 then
		return
	end

	local level = player:GetAttribute("CurrentLevel")
	if level ~= nil and level ~= 1 then
		return
	end

	local previousJumpPower = humanoid.JumpPower
	local previousJumpMode = humanoid.UseJumpPower

	collector = player

	table.insert(collectorConnections, humanoid.Died:Connect(restoreStar))
	table.insert(collectorConnections, player.CharacterRemoving:Connect(function(removingCharacter)
		if removingCharacter == character then
			restoreStar()
		end
	end))

	table.insert(collectorConnections, player:GetAttributeChangedSignal("CurrentLevel"):Connect(function()
		local currentLevel = player:GetAttribute("CurrentLevel")
		if currentLevel == nil or currentLevel == 1 then
			return
		end

		humanoid.JumpPower = previousJumpPower
		humanoid.UseJumpPower = previousJumpMode
		restoreStar()
	end))

	humanoid.UseJumpPower = true
	humanoid.JumpPower = SUPER_JUMP_POWER

	if powerUpSound and powerUpSound:IsA("Sound") then
		powerUpSound:Play()
	end

	star.Transparency = 1
	if light then
		light.Enabled = false
	end
end)
