local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local level2 = workspace:WaitForChild("Level2")
local connectWire = ReplicatedStorage:WaitForChild("ConnectWire")

local colors = {
	Color3.fromRGB(239, 89, 106),
	Color3.fromRGB(75, 156, 255),
	Color3.fromRGB(239, 184, 62),
	Color3.fromRGB(174, 113, 245),
	Color3.fromRGB(48, 201, 174),
}
local labels = {"A", "B", "C", "D", "E"}
local socketOrder = {3, 5, 1, 2, 4}
local leftButtons = {}
local rightSockets = {}
local connected = {}
local count = 0
local drag

local gui = Instance.new("ScreenGui")
gui.Name = "WiringPuzzleGui"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 10
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = playerGui

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromScale(0.62, 0.65)
panel.BackgroundColor3 = Color3.fromRGB(20, 28, 44)
panel.BorderSizePixel = 0
panel.Parent = gui

local function addText(className, text, x, y, width, height)
	local item = Instance.new(className)
	item.Text = text
	item.Position = UDim2.fromScale(x, y)
	item.Size = UDim2.fromScale(width, height)
	item.TextColor3 = Color3.new(1, 1, 1)
	item.TextScaled = true
	item.Font = Enum.Font.GothamBold
	item.BorderSizePixel = 0
	item.BackgroundTransparency = 1
	item.ZIndex = 3
	item.Parent = panel
	return item
end

addText("TextLabel", "RESTORE POWER", 0.08, 0.04, 0.74, 0.1)
local status = addText("TextLabel", "Drag each wire to its matching letter.",
	0.08, 0.16, 0.84, 0.1)
local close = addText("TextButton", "×", 0.86, 0.04, 0.1, 0.1)

local function isActive()
	return player:GetAttribute("CurrentLevel") == 2
		and level2:GetAttribute("PrepActive") == true
		and workspace:GetServerTimeNow() < (level2:GetAttribute("PrepDeadline") or 0)
end

local function center(item)
	return item.AbsolutePosition + item.AbsoluteSize / 2
end

local function pointerPosition(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		return Vector2.new(input.Position.X, input.Position.Y)
	end
	return UserInputService:GetMouseLocation()
end

local function drawWire(wire, from, to)
	local delta = to - from
	local middle = (from + to) / 2 - panel.AbsolutePosition
	wire.Position = UDim2.fromOffset(middle.X, middle.Y)
	wire.Size = UDim2.fromOffset(delta.Magnitude, 6)
	wire.Rotation = math.deg(math.atan2(delta.Y, delta.X))
end

local function cancelDrag()
	if drag then
		drag.wire:Destroy()
		drag = nil
	end
end

local function closePuzzle()
	cancelDrag()
	gui.Enabled = false
end

local function resetWires()
	for wireId, wire in pairs(connected) do
		wire:Destroy()
		leftButtons[wireId].Text = labels[wireId]
		rightSockets[wireId].Text = labels[wireId]
	end
	table.clear(connected)
	count = 0
	status.Text = "Drag each wire to its matching letter."
end

close.Activated:Connect(closePuzzle)
player.CharacterAdded:Connect(function()
	closePuzzle()
	if not level2:GetAttribute("PowerRestored") then
		resetWires()
	end
end)
UserInputService.WindowFocusReleased:Connect(cancelDrag)

for id, label in ipairs(labels) do
	local y = 0.29 + (id - 1) * 0.13
	local button = addText("TextButton", label, 0.12, y, 0.16, 0.1)
	button.BackgroundTransparency = 0
	button.BackgroundColor3 = colors[id]
	button.TextColor3 = panel.BackgroundColor3
	button.AutoButtonColor = false
	leftButtons[id] = button

	button.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		local isMouse = kind == Enum.UserInputType.MouseButton1
		if not isMouse and kind ~= Enum.UserInputType.Touch then
			return
		end
		if drag or connected[id] or not gui.Enabled or not isActive() then
			return
		end

		local wire = Instance.new("Frame")
		wire.AnchorPoint = Vector2.new(0.5, 0.5)
		wire.BackgroundColor3 = colors[id]
		wire.BorderSizePixel = 0
		wire.ZIndex = 2
		wire.Parent = panel

		drag = {id = id, input = input, isMouse = isMouse, wire = wire}
		drawWire(wire, center(button), pointerPosition(input))
	end)
end

for row, id in ipairs(socketOrder) do
	local y = 0.29 + (row - 1) * 0.13
	local socket = addText("TextLabel", labels[id], 0.72, y, 0.16, 0.1)
	socket.BackgroundTransparency = 0
	socket.BackgroundColor3 = colors[id]
	socket.TextColor3 = panel.BackgroundColor3
	rightSockets[id] = socket
end

UserInputService.InputChanged:Connect(function(input)
	if not drag then
		return
	end
	if input == drag.input or
		(drag.isMouse and input.UserInputType == Enum.UserInputType.MouseMovement) then
		drawWire(drag.wire, center(leftButtons[drag.id]), pointerPosition(input))
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if not drag then
		return
	end
	if input ~= drag.input and not
		(drag.isMouse and input.UserInputType == Enum.UserInputType.MouseButton1) then
		return
	end

	local id = drag.id
	local socket = rightSockets[id]
	local point = pointerPosition(input)
	local minimum = socket.AbsolutePosition
	local maximum = minimum + socket.AbsoluteSize

	if not isActive() or point.X < minimum.X or point.X > maximum.X
		or point.Y < minimum.Y or point.Y > maximum.Y then
		cancelDrag()
		status.Text = "Try again. Match the letter on the socket."
		return
	end

	local wire = drag.wire
	drag = nil
	connected[id] = wire
	count += 1
	drawWire(wire, center(leftButtons[id]), center(socket))
	leftButtons[id].Text = "✓ " .. labels[id]
	socket.Text = "✓ " .. labels[id]
	connectWire:FireServer(id, id)
	status.Text = string.format("%d/5 wires connected.", count)
end)

panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	cancelDrag()
	for id, wire in pairs(connected) do
		drawWire(wire, center(leftButtons[id]), center(rightSockets[id]))
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "ConnectWiresPrompt" and isActive()
		and not level2:GetAttribute("PowerRestored") then
		gui.Enabled = true
	end
end)

level2:GetAttributeChangedSignal("PowerRestored"):Connect(function()
	if level2:GetAttribute("PowerRestored") then
		cancelDrag()
		status.Text = "Power restored! 5/5 wires connected."
	end
end)

level2:GetAttributeChangedSignal("PrepActive"):Connect(function()
	if level2:GetAttribute("PrepActive") == true then
		return
	end

	closePuzzle()
	if not level2:GetAttribute("PowerRestored") then
		resetWires()
	end

	for _, name in ipairs({"CoursePuzzleGui", "FuelPuzzleGui"}) do
		local puzzleGui = playerGui:FindFirstChild(name)
		if puzzleGui and puzzleGui:IsA("ScreenGui") then
			puzzleGui.Enabled = false
		end
	end
end)
