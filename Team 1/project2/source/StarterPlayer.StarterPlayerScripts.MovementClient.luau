-- The character owner handles jump input just like the normal Roblox controller.
-- Sprint speed, exhaustion, and recovery are replicated from SprintServer.
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local Rules = require(Storage:WaitForChild("MovementRules"))
local Music = require(script:WaitForChild("BreakBricksMusic"))
local hud = require(script:WaitForChild("MovementHUD"))(gui)
local sprintInput = Storage:WaitForChild("SprintInput")
local State = Enum.HumanoidStateType

local character, human, root
local jumpReady, inAirSince = false, nil
local landed, nextAirJump = false, 0
local muted, toggled, requested = false, false, false
local held = {}
local bindings = {}
local jumpBurst

-- Local cues follow the confirmed sprint state and the actual second takeoff.
-- Parenting everything to the character keeps effects out of the next life.
local function attachEffects(part, humanoid)
    local function cue(name, id, volume)
        local sound = Instance.new("Sound")
        sound.Name = name
        sound.SoundId = "rbxassetid://" .. id
        sound.Volume = volume
        sound.RollOffMinDistance = 24
        sound.Parent = part
        return sound
    end
    local dash = cue("SprintWhoosh", "9120704709", 0.32)
    local boost = cue("AirJumpWhoosh", "9126014962", 0.42)
    boost.PlaybackSpeed = 1.25
    local function point(name, x, y, z)
        local a = Instance.new("Attachment")
        a.Name = name
        a.Position = Vector3.new(x, y, z)
        a.Parent = part
        return a
    end

    local trails = {}
    for _, side in {-1, 1} do
        local trail = Instance.new("Trail")
        trail.Name = "SprintTrail"
        trail.Enabled = false
        trail.Attachment0 = point("SprintOuter", side * 1.08, 0.34, 0.42)
        trail.Attachment1 = point("SprintInner", side * 0.93, 0.06, 0.42)
        trail.Color = ColorSequence.new(Color3.fromRGB(255, 248, 175), Color3.fromRGB(255, 160, 34))
        trail.LightEmission = 0.65
        trail.FaceCamera = true
        trail.Lifetime = 0.19
        trail.MaxLength = 6
        trail.Transparency = NumberSequence.new(0.08, 1)
        trail.WidthScale = NumberSequence.new(1, 0)
        trail.Parent = part
        table.insert(trails, trail)
    end
    local lastDash = -math.huge
    local function showSprint()
        local running = humanoid:GetAttribute("Sprinting") == true and humanoid.Health > 0
        for _, trail in trails do trail.Enabled = running end
        if running and os.clock() - lastDash >= 0.65 then
            lastDash = os.clock()
            dash:Play()
        end
    end
    table.insert(bindings, humanoid:GetAttributeChangedSignal("Sprinting"):Connect(showSprint))
    showSprint()

    local foot = point("AirJumpBurst", 0, -2.5, 0)
    local ring = Instance.new("ParticleEmitter")
    ring.Name = "Pulse"
    ring.Enabled = false
    ring.Texture = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
    ring.Color = ColorSequence.new(Color3.fromRGB(154, 255, 255), Color3.fromRGB(21, 174, 255))
    ring.LightEmission = 0.8
    ring.Brightness = 2
    ring.EmissionDirection = Enum.NormalId.Bottom
    ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
    ring.Speed = NumberRange.new(2)
    ring.Lifetime = NumberRange.new(0.38)
    ring.Size = NumberSequence.new(3, 15)
    ring.Transparency = NumberSequence.new(0, 1)
    ring.Parent = foot
    local sparks = ring:Clone()
    sparks.Name = "Sparks"
    sparks.Texture = "rbxasset://textures/particles/SquareParticle.png"
    sparks.Orientation = Enum.ParticleOrientation.FacingCamera
    sparks.SpreadAngle = Vector2.new(72, 72)
    sparks.Speed = NumberRange.new(6, 15)
    sparks.Rotation = NumberRange.new(0, 90)
    sparks.RotSpeed = NumberRange.new(-160, 160)
    sparks.Lifetime = NumberRange.new(0.22, 0.46)
    sparks.Size = NumberSequence.new(0.36, 0)
    sparks.Parent = foot
    return function()
        ring:Emit(5)
        sparks:Emit(18)
        boost:Play()
    end
end

local function updateSprint()
    local readyAt = human and human:GetAttribute("SprintReadyAt") or 0
    local rest = if readyAt > 0 then math.max(0, readyAt - workspace:GetServerTimeNow()) else 0
    hud.setSprint(human and human:GetAttribute("SprintPercent") or 0,
        rest, human and human:GetAttribute("Sprinting"), toggled)
end

local function sendSprint()
    local wanted = toggled or next(held) ~= nil
    if wanted ~= requested and human and human:GetAttribute("SprintPercent") ~= nil then
        sprintInput:FireServer(character, wanted)
        requested = wanted
    end
    updateSprint()
end

local function release()
    table.clear(held)
    toggled = false
    sendSprint()
end

local function toggleSprint()
    toggled = not toggled
    sendSprint()
end

local function toggleMusic()
    muted = not muted
    Music.setMuted(muted)
    hud.setMuted(muted)
end

local function refreshJump()
    local remaining = math.max(0, nextAirJump - os.clock())
    if remaining == 0 then nextAirJump = 0 end
    jumpReady = landed and remaining == 0
    hud.setJump(jumpReady, remaining)
end

local function trackState(_, state)
    if state == State.Jumping or state == State.Freefall then
        inAirSince = inAirSince or os.clock()
    elseif state == State.Landed or (state == State.Running and human.FloorMaterial ~= Enum.Material.Air) then
        inAirSince = nil
        landed = true
        refreshJump()
    else
        inAirSince = nil
    end
end

local function airJump()
    if nextAirJump > 0 then refreshJump() end
    if not jumpReady or not inAirSince or os.clock() - inAirSince < Rules.jumpDelay then return end
    if not human or human.Health <= 0 or human.Sit or human.PlatformStand or root.Anchored then return end
    local state = human:GetState()
    if (state ~= State.Freefall and state ~= State.Jumping) or human.FloorMaterial ~= Enum.Material.Air then return end
    if not human:GetStateEnabled(State.Jumping) then return end
    local speed = if human.UseJumpPower then human.JumpPower else math.sqrt(2 * workspace.Gravity * human.JumpHeight)
    if speed <= 0 then return end
    landed = false
    nextAirJump = os.clock() + Rules.airJumpCooldown
    refreshJump()
    local velocity = root.AssemblyLinearVelocity
    human:ChangeState(State.Jumping)
    -- Height is proportional to launch speed squared. Preserve horizontal travel.
    local boost = speed * math.sqrt(Rules.airJumpHeightScale)
    root.AssemblyLinearVelocity = Vector3.new(velocity.X, boost, velocity.Z)
    if jumpBurst then jumpBurst() end
end

local function detach()
    release()
    for _, connection in bindings do connection:Disconnect() end
    table.clear(bindings)
    jumpBurst = nil
    character, human, root, inAirSince = nil, nil, nil, nil
    requested = false
    landed, nextAirJump = false, 0
    refreshJump()
    updateSprint()
end

local function attach(char)
    detach()
    character = char
    local humanoid = char:WaitForChild("Humanoid", 10)
    local part = char:WaitForChild("HumanoidRootPart", 10)
    if character ~= char or not humanoid or not part then return end
    human, root = humanoid, part
    jumpBurst = attachEffects(part, humanoid)
    landed = true
    refreshJump()
    trackState(nil, human:GetState())
    table.insert(bindings, human.StateChanged:Connect(trackState))
    table.insert(bindings, human.Died:Connect(detach))
    table.insert(bindings, human:GetAttributeChangedSignal("SprintPercent"):Connect(sendSprint))
    for _, key in {"Sprinting", "SprintReadyAt"} do
        table.insert(bindings, human:GetAttributeChangedSignal(key):Connect(updateSprint))
    end
    sendSprint()
end

player.CharacterRemoving:Connect(function(char)
    if character == char then detach() end
end)
player.CharacterAdded:Connect(attach)
if player.Character then task.spawn(attach, player.Character) end

-- InputBegan fires once per press. JumpRequest can repeat while Space is held,
-- which would spend the second jump without a second press.
local function began(input, processed)
    if Input:GetFocusedTextBox() or GuiService.MenuIsOpen then return end
    local key = input.KeyCode
    if input.UserInputType == Enum.UserInputType.Touch then
        local p = input.Position
        for _, object in gui:GetGuiObjectsAtPosition(p.X, p.Y) do
            if object.Name == "JumpButton" and object:FindFirstAncestor("TouchGui") then
                airJump()
                break
            end
        end
    elseif key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonA then
        if not processed or not GuiService.SelectedObject then airJump() end
    elseif not processed then
        if key == Enum.KeyCode.LeftShift or key == Enum.KeyCode.RightShift then
            held[key] = true
            toggled = false
            sendSprint()
        elseif key == Enum.KeyCode.ButtonL3 then
            toggleSprint()
        elseif key == Enum.KeyCode.M or key == Enum.KeyCode.ButtonY then
            toggleMusic()
        end
    end
end

local function ended(input)
    if held[input.KeyCode] then
        held[input.KeyCode] = nil
        sendSprint()
    end
end

Input.InputBegan:Connect(began)
Input.InputEnded:Connect(ended)
Input.WindowFocusReleased:Connect(release)
Input.TextBoxFocused:Connect(release)
GuiService.MenuOpened:Connect(release)
hud.sprint.Activated:Connect(toggleSprint)
hud.music.Activated:Connect(toggleMusic)
local function pressJumpButton()
    if not human or human.Health <= 0 or human.Sit or human.PlatformStand then return end
    if human.FloorMaterial == Enum.Material.Air then
        airJump()
    elseif human:GetStateEnabled(State.Jumping) then
        -- The default controller writes Humanoid.Jump every frame.
        human:ChangeState(State.Jumping)
    end
end
hud.jump.Activated:Connect(pressJumpButton)

-- Refresh the countdown between server snapshots, even when stamina is rounded.
local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
    elapsed += dt
    if elapsed < 0.05 then return end
    elapsed = 0
    if nextAirJump > 0 then refreshJump() end
    if human and (human:GetAttribute("SprintReadyAt") or 0) > 0 then updateSprint() end
end)
hud.setMuted(false)
Music.start()
