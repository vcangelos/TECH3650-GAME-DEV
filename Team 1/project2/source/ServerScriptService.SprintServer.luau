-- Only the server sets sprint speed and tracks stamina. The client sends
-- changes in button state, never a speed, duration or stamina value.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Storage = game:GetService("ReplicatedStorage")
local Rules = require(Storage:WaitForChild("MovementRules"))

local input = Instance.new("RemoteEvent")
input.Name = "SprintInput"
local records = {}

local function publish(r)
    local state, human = r.state, r.human
    local percent = math.round(100 * state.left / Rules.duration)
    if r.lastPercent ~= percent then
        human:SetAttribute("SprintPercent", percent)
        r.lastPercent = percent
    end
    if r.running ~= state.active then
        if state.active then
            r.walk = human.WalkSpeed
            human.WalkSpeed = Rules.speed
        elseif r.running and human.WalkSpeed == Rules.speed then
            human.WalkSpeed = r.walk
        end
        r.running = state.active
        human:SetAttribute("Sprinting", state.active)
    end
    if r.lock ~= state.exhausted then
        r.lock = state.exhausted
        human:SetAttribute("SprintReadyAt", r.lock and workspace:GetServerTimeNow() + Rules.recovery or 0)
    end
end

local function attach(player, character)
    local human = character:WaitForChild("Humanoid", 10)
    local root = character:WaitForChild("HumanoidRootPart", 10)
    if player.Character ~= character or not human or not root or not player.Parent then return end
    local record = {
        character = character, human = human, root = root, state = Rules.newSprint(), held = false,
    }
    records[player] = record
    publish(record)
end

local function join(player)
    player.CharacterAdded:Connect(function(char) attach(player, char) end)
    player.CharacterRemoving:Connect(function(char)
        local r = records[player]
        if r and r.character == char then records[player] = nil end
    end)
    if player.Character then task.spawn(attach, player, player.Character) end
end

input.OnServerEvent:Connect(function(player, character, held)
    local r = records[player]
    if r and character == r.character and typeof(held) == "boolean" then
        r.held = held
    end
end)
Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(player) records[player] = nil end)
for _, player in Players:GetPlayers() do join(player) end
input.Parent = Storage

local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
    elapsed += dt
    if elapsed < 1 / 20 then return end
    local step = elapsed
    elapsed = 0
    for player, r in records do
        local human, root = r.human, r.root
        if not human.Parent or not root.Parent or human.Health <= 0 or player.Character ~= r.character then
            records[player] = nil
            continue
        end
        if not r.held and not r.running and r.state.left == Rules.duration then continue end
        -- MoveDirection is local to the controlling client. Check horizontal
        -- motion on the server so holding Shift at rest costs no stamina.
        local v = root.AssemblyLinearVelocity
        local kind = human:GetState()
        local canRun = not human.Sit and not human.PlatformStand and not root.Anchored
            and (kind == Enum.HumanoidStateType.Running or kind == Enum.HumanoidStateType.Jumping
                or kind == Enum.HumanoidStateType.Freefall or kind == Enum.HumanoidStateType.Landed)
        Rules.step(r.state, step, r.held, canRun and v.X * v.X + v.Z * v.Z > 1)
        publish(r)
    end
end)
