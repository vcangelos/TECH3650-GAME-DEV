local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local level2 = workspace:WaitForChild("Level2")
local backgroundMusic = SoundService:WaitForChild("BackgroundMusic")

local musicSounds = {}
if backgroundMusic:IsA("Sound") then
	table.insert(musicSounds, backgroundMusic)
end

for _, object in ipairs(backgroundMusic:GetDescendants()) do
	if object:IsA("Sound") then
		table.insert(musicSounds, object)
	end
end

local savedVolumes = {}

local function updateMusic()
	local blackedOut = player:GetAttribute("CurrentLevel") == 2
		and level2:GetAttribute("PrepBlackout") == true

	if blackedOut then
		for _, sound in ipairs(musicSounds) do
			if savedVolumes[sound] == nil then
				savedVolumes[sound] = sound.Volume
			end
			sound.Volume = 0
		end
	else
		for sound, volume in pairs(savedVolumes) do
			sound.Volume = volume
		end
		table.clear(savedVolumes)
	end
end

player:GetAttributeChangedSignal("CurrentLevel"):Connect(updateMusic)
level2:GetAttributeChangedSignal("PrepBlackout"):Connect(updateMusic)
updateMusic()
