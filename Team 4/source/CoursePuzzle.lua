local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local event = ReplicatedStorage:WaitForChild("CoursePuzzleEvent")

local routeWidth = 48
local checkpointRadius = 18
local dockRadius = 12

local gui = Instance.new("ScreenGui")
gui.Name = "CoursePuzzleGui"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 10
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromScale(0.65, 0.63)
panel.BackgroundColor3 = Color3.fromRGB(20, 28, 44)
panel.BorderSizePixel = 0
panel.Parent = gui

local function makeText(className, text, x, y, width, height)
	local item = Instance.new(className)
	item.Text = text
	item.TextScaled = true
	item.TextColor3 = Color3.new(1, 1, 1)
	item.Font = Enum.Font.GothamBold
	item.BackgroundTransparency = 1
	item.Position = UDim2.fromScale(x, y)
	item.Size = UDim2.fromScale(width, height)
	item.Parent = panel
	return item
end

makeText("TextLabel", "PLOT THE HOME COURSE", 0.06, 0.04, 0.80, 0.11)
local close = makeText("TextButton", "×", 0.88, 0.04, 0.08, 0.11)
local status = makeText("TextLabel", "", 0.06, 0.17, 0.88, 0.08)

local map = Instance.new("Frame")
map.Position = UDim2.fromScale(0.06, 0.29)
map.Size = UDim2.fromScale(0.88, 0.64)
map.BackgroundColor3 = Color3.fromRGB(8, 15, 29)
map.BorderSizePixel = 0
map.ClipsDescendants = true
map.Parent = panel

local graphics = Instance.new("Frame")
graphics.BackgroundTransparency = 1
graphics.Size = UDim2.fromScale(1, 1)
graphics.Parent = map

local ship = Instance.new("TextButton")
ship.Name = "Ship"
ship.AnchorPoint = Vector2.new(0.5, 0.5)
ship.Size = UDim2.fromOffset(38, 38)
ship.BackgroundColor3 = Color3.fromRGB(57, 133, 191)
ship.BorderSizePixel = 0
ship.Text = "▲"
ship.TextScaled = true
ship.TextColor3 = Color3.new(1, 1, 1)
ship.AutoButtonColor = false
ship.ZIndex = 4
ship.Parent = map

local route
local nextPoint
local activeDrag
local puzzleActive = false

local function mapPixels(point)
	return Vector2.new(point.X * map.AbsoluteSize.X, point.Y * map.AbsoluteSize.Y)
end

local function positionShip(point)
	ship.Position = UDim2.fromScale(point.X, point.Y)
end

local function pointerPosition(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		return Vector2.new(input.Position.X, input.Position.Y)
	end
	return UserInputService:GetMouseLocation()
end

local function redrawRoute()
	if not route then
		return
	end

	graphics:ClearAllChildren()

	for index = 2, #route do
		local start = mapPixels(route[index - 1])
		local finish = mapPixels(route[index])
		local middle = (start + finish) / 2
		local direction = finish - start

		local path = Instance.new("Frame")
		path.AnchorPoint = Vector2.new(0.5, 0.5)
		path.Position = UDim2.fromOffset(middle.X, middle.Y)
		path.Size = UDim2.fromOffset(direction.Magnitude, routeWidth)
		path.Rotation = math.deg(math.atan2(direction.Y, direction.X))
		path.BackgroundColor3 = Color3.fromRGB(39, 72, 103)
		path.BorderSizePixel = 0
		path.Parent = graphics
	end

	for index = 2, #route do
		local point = route[index]
		local marker = Instance.new("TextLabel")
		marker.AnchorPoint = Vector2.new(0.5, 0.5)
		marker.Position = UDim2.fromScale(point.X, point.Y)
		marker.Size = UDim2.fromOffset(28, 28)
		marker.BackgroundColor3 = index < nextPoint
			and Color3.fromRGB(45, 146, 101)
			or Color3.fromRGB(47, 64, 88)
		marker.BorderSizePixel = 0
		marker.Text = index == #route and "D" or tostring(index - 1)
		marker.TextColor3 = Color3.new(1, 1, 1)
		marker.TextScaled = true
		marker.ZIndex = 3
		marker.Parent = graphics
	end
end

local function returnToCheckpoint()
	activeDrag = nil
	if puzzleActive then
		positionShip(route[nextPoint - 1])
	end
end

local function closePuzzle()
	activeDrag = nil
	puzzleActive = false
	gui.Enabled = false
end

close.Activated:Connect(closePuzzle)
player.CharacterAdded:Connect(closePuzzle)
UserInputService.WindowFocusReleased:Connect(returnToCheckpoint)

map:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	returnToCheckpoint()
	redrawRoute()
end)

ship.InputBegan:Connect(function(input)
	if not puzzleActive or activeDrag then
		return
	end

	local kind = input.UserInputType
	if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
		return
	end

	activeDrag = {
		input = input,
		isMouse = kind == Enum.UserInputType.MouseButton1,
		startPointer = pointerPosition(input),
		startShip = ship.AbsolutePosition + ship.AbsoluteSize / 2 - map.AbsolutePosition,
	}
end)

UserInputService.InputChanged:Connect(function(input)
	local drag = activeDrag
	if not drag or not puzzleActive then
		return
	end

	local mouseMoved = drag.isMouse
		and input.UserInputType == Enum.UserInputType.MouseMovement

	if not mouseMoved and input ~= drag.input then
		return
	end

	local pointer = pointerPosition(input)
	local point = drag.startShip + (pointer - drag.startPointer)
	local start = mapPixels(route[nextPoint - 1])
	local target = mapPixels(route[nextPoint])
	local direction = target - start
	local lengthSquared = direction:Dot(direction)

	if lengthSquared == 0 then
		return
	end

	local fraction = math.clamp((point - start):Dot(direction) / lengthSquared, 0, 1)
	local nearest = start + direction * fraction

	if (point - nearest).Magnitude > routeWidth / 2 then
		returnToCheckpoint()
		status.Text = "Off course! Grab the ship again at the last checkpoint."
		return
	end

	ship.Position = UDim2.fromOffset(point.X, point.Y)

	local reach = nextPoint == #route and dockRadius or checkpointRadius
	if (point - target).Magnitude > reach then
		return
	end

	event:FireServer(nextPoint)
	positionShip(route[nextPoint])
	nextPoint += 1
	redrawRoute()

	if nextPoint > #route then
		puzzleActive = false
		activeDrag = nil
		status.Text = "Docking..."
	else
		-- Start the next leg from the snapped checkpoint without a pointer jump.
		drag.startPointer = pointer
		drag.startShip = target
		status.Text = string.format("Checkpoints: %d/3", nextPoint - 2)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	local drag = activeDrag
	if not drag then
		return
	end

	local mouseReleased = drag.isMouse
		and input.UserInputType == Enum.UserInputType.MouseButton1

	if input == drag.input or mouseReleased then
		returnToCheckpoint()
	end
end)

event.OnClientEvent:Connect(function(action, points)
	if action == "Open" then
		route = points
		nextPoint = 2
		activeDrag = nil
		puzzleActive = true
		gui.Enabled = true
		status.Text = "Hold and drag the ship through 1, 2, 3, then dock at D."
		positionShip(route[1])
		redrawRoute()
	elseif action == "Complete" then
		puzzleActive = false
		activeDrag = nil
		status.Text = "Home course set!"
	elseif action == "Return" then
		puzzleActive = false
		activeDrag = nil
		status.Text = "Close this and return to the navigation console."
	end
end)
