local ReplicatedStorage = game:GetService("ReplicatedStorage")

local requestOpenDoor = ReplicatedStorage:WaitForChild("RequestOpenDoor")
local panel = workspace:WaitForChild("DoorPanel")
local prompt = panel:WaitForChild("ProximityPrompt")

prompt.Triggered:Connect(function()
	requestOpenDoor:FireServer()
end)
