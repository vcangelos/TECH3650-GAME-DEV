local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local requestOpenDoor = ReplicatedStorage:WaitForChild("RequestOpenDoor")
local door = workspace:WaitForChild("MultiplayerDoor")
local panel = workspace:WaitForChild("DoorPanel")
local prompt = panel:WaitForChild("ProximityPrompt")
local spawnPoint = workspace:WaitForChild("Player2SpawnPoint")

local rescuer
local crewmate
local waitingCharacter
local doorIsOpen = false

prompt.Enabled = false
prompt.ActionText = "Rescue Crewmate"

local function openAirlock()
	doorIsOpen = true
	door.Transparency = 1
	door.CanCollide = false
	door.CanTouch = false
	prompt.Enabled = false
end

local function placeCrewmate(character)
	waitingCharacter = nil
	prompt.Enabled = false

	if not crewmate or (crewmate:GetAttribute("CurrentLevel") or 1) ~= 1 then
		return
	end

	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or doorIsOpen or not crewmate or crewmate.Character ~= character
		or (crewmate:GetAttribute("CurrentLevel") or 1) ~= 1 then
		return
	end

	-- The marker sits on the floor, so place the avatar above it.
	local height = spawnPoint.Size.Y / 2 + 3
	character:PivotTo(spawnPoint.CFrame * CFrame.new(0, height, 0))
	waitingCharacter = character
	prompt.Enabled = true
end

local function assignRole(player)
	if doorIsOpen or player == rescuer or player == crewmate then
		return
	end

	if not rescuer then
		rescuer = player
	elseif not crewmate then
		crewmate = player
		player.CharacterAdded:Connect(placeCrewmate)

		if player.Character then
			task.spawn(placeCrewmate, player.Character)
		end
	end
end

requestOpenDoor.OnServerEvent:Connect(function(player)
	if doorIsOpen or player ~= rescuer or not crewmate or not waitingCharacter then
		return
	end

	if crewmate.Character ~= waitingCharacter then
		return
	end

	local crewHumanoid = waitingCharacter:FindFirstChildOfClass("Humanoid")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")

	if not crewHumanoid or crewHumanoid.Health <= 0 or not root then
		return
	end

	if (root.Position - panel.Position).Magnitude > prompt.MaxActivationDistance then
		return
	end

	openAirlock()
	print(player.Name .. " rescued " .. crewmate.Name)
end)

Players.PlayerRemoving:Connect(function(player)
	if player == rescuer then
		if crewmate and not doorIsOpen then
			-- Let the trapped player out if their rescuer leaves.
			openAirlock()
		end
		rescuer = nil
	elseif player == crewmate then
		crewmate = nil
		waitingCharacter = nil
		prompt.Enabled = false
	end
end)

Players.PlayerAdded:Connect(assignRole)
for _, player in Players:GetPlayers() do
	assignRole(player)
end
