local Players = game:GetService("Players")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local level2 = workspace:WaitForChild("Level2")

local CARD_SECONDS = 7
local DARK_PURPLE = Color3.fromRGB(30, 24, 57)
local BRIGHT_PURPLE = Color3.fromRGB(123, 80, 215)
local TEXT_COLOR = Color3.fromRGB(245, 240, 255)

local guides = {
	[2] = {
		title = "LEVEL 2  •  PREP THE SHIP",
		lines = {
			"Press E at Ship Prep to start the countdown.",
			"Restore power and return the coolant tanks.",
			"Plot the home course and refuel the ship.",
			"Dodge the drone. A hit costs time.",
			"When all 4 systems are ready, launch from the pilot's chair.",
		},
		button = "GOT IT",
	},
	[3] = {
		title = "LEVEL 3  •  FLY HOME",
		lines = {
			"The ship moves forward automatically.",
			"Use WASD or the arrow keys to steer.",
			"Dodge moving asteroids and fly through all 3 rings.",
			"A hit sends you back to your last checkpoint.",
			"Fly through the glowing portal to finish.",
		},
		button = "START FLIGHT",
	},
}

local gui = Instance.new("ScreenGui")
gui.Name = "LevelGuideGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 30
gui.Enabled = false
gui.Parent = playerGui

local card = Instance.new("Frame")
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.fromScale(0.88, 0.72)
card.BackgroundColor3 = DARK_PURPLE
card.BorderSizePixel = 0
card.Parent = gui

local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(580, 365)
limit.Parent = card

local function roundCorners(object, pixels)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, pixels)
	corner.Parent = object
end

roundCorners(card, 20)

local function makeLabel(parent, position, size, maxTextSize)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = TEXT_COLOR
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = parent

	local textLimit = Instance.new("UITextSizeConstraint")
	textLimit.MaxTextSize = maxTextSize
	textLimit.Parent = label

	return label
end

local title = makeLabel(
	card, UDim2.fromScale(0.06, 0.07), UDim2.fromScale(0.88, 0.17), 34
)

local rows = {}

for index = 1, 5 do
	local row = makeLabel(
		card,
		UDim2.fromScale(0.08, 0.26 + (index - 1) * 0.10),
		UDim2.fromScale(0.84, 0.09),
		19
	)
	row.TextXAlignment = Enum.TextXAlignment.Left
	rows[index] = row
end

local button = Instance.new("TextButton")
button.AnchorPoint = Vector2.new(0.5, 0)
button.Position = UDim2.fromScale(0.5, 0.81)
button.Size = UDim2.fromScale(0.64, 0.13)
button.BackgroundColor3 = BRIGHT_PURPLE
button.Font = Enum.Font.GothamBold
button.TextColor3 = TEXT_COLOR
button.TextScaled = true
button.Parent = card
roundCorners(button, 12)

local buttonLimit = Instance.new("UITextSizeConstraint")
buttonLimit.MaxTextSize = 24
buttonLimit.Parent = button

local openLevel
local cardVersion = 0
local signs = {}

local function closeCard()
	local closingLevel = openLevel
	openLevel = nil
	gui.Enabled = false

	if closingLevel == 3 and player:GetAttribute("CurrentLevel") == 3 then
		player:SetAttribute("FlightGuideDismissed", true)
	end
end

local function updateLevel()
	local level = player:GetAttribute("CurrentLevel")
	local guide = guides[level]

	cardVersion += 1
	local version = cardVersion
	openLevel = nil
	gui.Enabled = false

	for _, sign in pairs(signs) do
		sign.Enabled = level == 2
	end

	if not guide then
		return
	end

	if level == 3 then
		player:SetAttribute("FlightGuideDismissed", false)
	end

	openLevel = level
	title.Text = guide.title
	button.Text = guide.button

	for index, row in ipairs(rows) do
		row.Text = "•  " .. guide.lines[index]
	end

	gui.Enabled = true

	task.delay(CARD_SECONDS, function()
		if cardVersion == version and openLevel == level then
			closeCard()
		end
	end)
end

local function addSign(part)
	if not part:IsA("BasePart") or signs[part] then
		return
	end

	local text = part:GetAttribute("TaskSign")
	if typeof(text) ~= "string" or text == "" then
		return
	end

	local height = part:GetAttribute("TaskSignHeight")
	if typeof(height) ~= "number" then
		height = 3
	end

	local sign = Instance.new("BillboardGui")
	sign.Name = "TaskStationSign"
	sign.Adornee = part
	sign.Size = UDim2.fromOffset(175, 34)
	sign.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	sign.MaxDistance = 45
	sign.Enabled = player:GetAttribute("CurrentLevel") == 2
	sign.Parent = playerGui

	local label = makeLabel(
		sign, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 14
	)
	label.BackgroundTransparency = 0.1
	label.BackgroundColor3 = DARK_PURPLE
	label.Text = text
	roundCorners(label, 8)

	signs[part] = sign
end

for _, object in ipairs(level2:GetDescendants()) do
	addSign(object)
end

level2.DescendantAdded:Connect(addSign)
level2.DescendantRemoving:Connect(function(object)
	local sign = signs[object]
	if sign then
		sign:Destroy()
		signs[object] = nil
	end
end)

button.Activated:Connect(closeCard)
player:GetAttributeChangedSignal("CurrentLevel"):Connect(updateLevel)
updateLevel()
