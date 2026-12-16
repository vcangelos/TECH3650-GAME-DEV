
local player = game.Players.LocalPlayer
local coinText = script.Parent

local coins = player:WaitForChild("leaderstats"):WaitForChild("Orbs")

-- Make text fit inside the pink box
coinText.TextScaled = true
coinText.TextWrapped = true
coinText.TextXAlignment = Enum.TextXAlignment.Center
coinText.TextYAlignment = Enum.TextYAlignment.Center

local function updateText()

	if coins.Value >= 5 then
		coinText.Text = "YOU CAN ESCAPE NOW!\nYou collected all 5 Energy Orbs!"
	else
		coinText.Text = "Orbs: " .. coins.Value .. " / 5"
	end

end

coins:GetPropertyChangedSignal("Value"):Connect(updateText)

updateText()
