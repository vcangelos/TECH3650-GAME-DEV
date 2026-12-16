local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local level3 = workspace:WaitForChild("Level3")
local flightStart = level3:WaitForChild("FlightStart")
local shipTemplate = level3:WaitForChild("FlightShip")
local obstacleFolder = level3:WaitForChild("FlightObstacles")

local launchSound = script:FindFirstChild("LaunchSound")
local victorySound = script:FindFirstChild("VictorySound")

local checkpoints = {
	level3:WaitForChild("Ring1Center"),
	level3:WaitForChild("Ring2Center"),
	level3:WaitForChild("Ring3Center"),
	level3:WaitForChild("HomeBeacon"),
}

local FORWARD_SPEED = 30
local STEER_SPEED = 24
local RING_RADIUS = 10
local PORTAL_RADIUS = 14
local SHIP_YAW_OFFSET = 0

local DARK_PURPLE = Color3.fromRGB(30, 24, 57)
local LIGHT_PURPLE = Color3.fromRGB(215, 192, 255)

local castFilter = RaycastParams.new()
castFilter.FilterType = Enum.RaycastFilterType.Include
castFilter.FilterDescendantsInstances = { obstacleFolder }

local overlapFilter = OverlapParams.new()
overlapFilter.FilterType = Enum.RaycastFilterType.Include
overlapFilter.FilterDescendantsInstances = { obstacleFolder }
overlapFilter.MaxParts = 1

local asteroids = {}

for _, rock in ipairs(obstacleFolder:GetChildren()) do
	if rock:IsA("BasePart") or rock:IsA("Model") then
		table.insert(asteroids, {
			object = rock,
			startPivot = rock:GetPivot(),
		})
	end
end

table.sort(asteroids, function(first, second)
	return math.abs(first.startPivot.Position.Z - flightStart.Position.Z)
		< math.abs(second.startPivot.Position.Z - flightStart.Position.Z)
end)

local ship
local hud
local status
local position
local retryPosition
local checkpointIndex
local forward
local right
local startedAt
local messageUntil
local originalShipVisibility
local finished = false

local function playSound(sound)
	if sound and sound:IsA("Sound") then
		sound.TimePosition = 0
		sound:Play()
	end
end

local function roundCorners(object, pixels)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, pixels)
	corner.Parent = object
end

local function makeLabel(parent, text, labelPosition, size, maxTextSize)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = labelPosition
	label.Size = size
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.TextWrapped = true
	label.Text = text
	label.Parent = parent

	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxTextSize
	limit.Parent = label

	return label
end

local function createHud()
	hud = Instance.new("ScreenGui")
	hud.Name = "FlightHud"
	hud.ResetOnSpawn = false
	hud.DisplayOrder = 20
	hud.Parent = playerGui

	status = makeLabel(
		hud, "Use WASD or arrow keys to steer.",
		UDim2.fromScale(0.175, 0.12), UDim2.fromScale(0.65, 0.09), 28
	)
	status.BackgroundColor3 = DARK_PURPLE
	status.BackgroundTransparency = 0
	roundCorners(status, 12)
end

local function showVictoryCard()
	status.Visible = false

	local card = Instance.new("Frame")
	card.Name = "FlightVictoryCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromScale(0.85, 0.55)
	card.BackgroundColor3 = DARK_PURPLE
	card.BorderSizePixel = 0
	card.Parent = hud
	roundCorners(card, 20)

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(540, 280)
	limit.Parent = card

	makeLabel(
		card, "MISSION COMPLETE",
		UDim2.fromScale(0.06, 0.08), UDim2.fromScale(0.88, 0.20), 36
	)

	local subtitle = makeLabel(
		card, "You made it home!",
		UDim2.fromScale(0.08, 0.30), UDim2.fromScale(0.84, 0.14), 24
	)
	subtitle.TextColor3 = LIGHT_PURPLE

	makeLabel(
		card,
		"5 energy orbs collected\n4 ship systems ready\n3 flight rings cleared",
		UDim2.fromScale(0.08, 0.49), UDim2.fromScale(0.84, 0.38), 20
	)
end

local function moveAsteroids(elapsed)
	for index, asteroid in ipairs(asteroids) do
		local phase = (index - 1) * 1.5
		local offset = math.sin(elapsed * 1.25 + phase)
		local travel = right * 12

		if index % 2 == 0 then
			travel = right * 7 + Vector3.yAxis * 8
		end

		asteroid.object:PivotTo(asteroid.startPivot + travel * offset)
	end
end

local function shipFrame(atPosition)
	return CFrame.lookAt(atPosition, atPosition + forward)
		* CFrame.Angles(0, math.rad(SHIP_YAW_OFFSET), 0)
end

local function startFlight()
	if ship then
		return
	end

	position = flightStart.Position
	retryPosition = position
	checkpointIndex = 1
	finished = false
	startedAt = time()
	messageUntil = startedAt + 4

	local forwardSign = checkpoints[1].Position.Z >= position.Z and 1 or -1
	forward = Vector3.new(0, 0, forwardSign)
	right = forward:Cross(Vector3.yAxis)

	originalShipVisibility = shipTemplate.LocalTransparencyModifier
	ship = shipTemplate:Clone()
	ship.Name = "LocalFlightShip"
	ship.Anchored = true
	ship.CanCollide = false
	ship.LocalTransparencyModifier = 0
	ship.CFrame = shipFrame(position)
	ship.Parent = workspace
	shipTemplate.LocalTransparencyModifier = 1

	createHud()
	playSound(launchSound)
end

local function stopFlight()
	if not ship then
		return
	end

	local oldShip = ship
	ship = nil
	oldShip:Destroy()
	hud:Destroy()

	for _, asteroid in ipairs(asteroids) do
		asteroid.object:PivotTo(asteroid.startPivot)
	end

	shipTemplate.LocalTransparencyModifier = originalShipVisibility

	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
end

local function updateLevel()
	if player:GetAttribute("CurrentLevel") == 3
		and player:GetAttribute("FlightGuideDismissed") == true then
		startFlight()
	else
		stopFlight()
	end
end

local function keyDown(first, second)
	return (UserInputService:IsKeyDown(first) or UserInputService:IsKeyDown(second))
		and 1 or 0
end

local function retry(message, now)
	position = retryPosition
	status.Text = message
	messageUntil = now + 2
end

local function finishFlight(crossing)
	position = crossing
	finished = true
	status.Text = "You made it home! Mission complete."
	playSound(victorySound)

	local arrivingShip = ship
	local fade = TweenService:Create(
		arrivingShip,
		TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1 }
	)

	fade.Completed:Once(function(playbackState)
		if playbackState == Enum.PlaybackState.Completed and ship == arrivingShip then
			showVictoryCard()
		end
	end)

	fade:Play()
end

local function advanceFlight(dt, now)
	local steering = Vector3.zero

	if not UserInputService:GetFocusedTextBox() then
		local horizontal = keyDown(Enum.KeyCode.D, Enum.KeyCode.Right)
		- keyDown(Enum.KeyCode.A, Enum.KeyCode.Left)
		local vertical = keyDown(Enum.KeyCode.W, Enum.KeyCode.Up)
		- keyDown(Enum.KeyCode.S, Enum.KeyCode.Down)

		steering = right * horizontal + Vector3.yAxis * vertical
	end

	local previousPosition = position
	local movement = (forward * FORWARD_SPEED + steering * STEER_SPEED) * dt
	position += movement

	local hitbox = ship.Size * 0.8
	local crossedRock = movement.Magnitude > 0
		and workspace:Blockcast(shipFrame(previousPosition), hitbox, movement, castFilter)
	local touchingRock = #workspace:GetPartBoundsInBox(
		shipFrame(position), hitbox, overlapFilter
	) > 0

	if crossedRock or touchingRock then
		retry("Asteroid hit! Try again.", now)
		return
	end

	local target = checkpoints[checkpointIndex].Position
	local atPortal = checkpointIndex == #checkpoints
	local forwardDistance = movement:Dot(forward)
	local distanceToTarget = (target - previousPosition):Dot(forward)

	if forwardDistance > 0 and distanceToTarget <= forwardDistance then
		local fraction = math.clamp(distanceToTarget / forwardDistance, 0, 1)
		local crossing = previousPosition:Lerp(position, fraction)
		local radius = atPortal and PORTAL_RADIUS or RING_RADIUS

		if (crossing - target).Magnitude > radius then
			local message = atPortal and "Missed the portal. Try again!"
				or "Missed the ring. Try again!"
			retry(message, now)
			return
		end

		if atPortal then
			finishFlight(crossing)
			return
		end

		retryPosition = target
		checkpointIndex += 1
		messageUntil = 0
	end

	if now >= messageUntil then
		status.Text = checkpointIndex == #checkpoints
			and "Fly through the home portal"
			or string.format("Fly through ring %d / 3", checkpointIndex)
	end
end

RunService:BindToRenderStep(
	"StarboundFlight",
	Enum.RenderPriority.Camera.Value + 1,
	function(dt)
		if not ship then
			return
		end

		local now = time()
		if not finished then
			moveAsteroids(now - startedAt)
			advanceFlight(dt, now)
		end

		ship.CFrame = shipFrame(position)

		local camera = workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = CFrame.lookAt(
				position - forward * 30 + Vector3.new(0, 10, 0),
				position + forward * 14
			)
		end
	end
)

player:GetAttributeChangedSignal("CurrentLevel"):Connect(updateLevel)
player:GetAttributeChangedSignal("FlightGuideDismissed"):Connect(updateLevel)
updateLevel()
