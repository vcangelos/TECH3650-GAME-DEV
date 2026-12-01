
local coin = script.Parent
local collected = false
local orbSound = coin:WaitForChild("OrbSound")

local function collectCoin(hit)
	if collected then
		return
	end

	local character = hit.Parent
	local humanoid = character:FindFirstChild("Humanoid")

	if humanoid then
		local player = game.Players:GetPlayerFromCharacter(character)

		if player then
			collected = true

			player.leaderstats.Orbs.Value += 1

			print(player.Name .. " collected an orb!")
			print("Orbs: " .. player.leaderstats.Orbs.Value)

			-- Play the collection sound
			orbSound:Play()

			-- Hide the orb immediately
			coin.Transparency = 1
			coin.CanTouch = false
			coin.CanCollide = false

			-- Wait for sound to finish
			orbSound.Ended:Wait()
			coin:Destroy()
		end
	end
end

-- Makes the energy orb spin
task.spawn(function()
	while coin.Parent do
		coin.CFrame = coin.CFrame * CFrame.Angles(0, math.rad(2), 0)
		task.wait(0.03)
	end
end)

coin.Touched:Connect(collectCoin)
