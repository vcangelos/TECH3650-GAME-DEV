-- Aerial obstacles share one server tween per mirrored pair.
-- Tune each BlueSide part's HomeCFrame, TweenOffset, TweenSeconds and TweenStartDelay.
-- MotionEnabled on FloatingObstacles pauses/resumes every pair without resetting it.
local TweenService = game:GetService("TweenService")
local arena = workspace:WaitForChild("Arena", 10)
local obstacles = arena and arena:WaitForChild("FloatingObstacles", 10)
if not obstacles then warn("AerialObstacles: missing obstacle folder"); return end
local blueSide = obstacles:WaitForChild("BlueSide", 10)
local redSide = obstacles:WaitForChild("RedSide", 10)
if not (blueSide and redSide) then warn("AerialObstacles: missing mirrored sides"); return end
local centerX = arena:GetAttribute("CenterX")
assert(typeof(centerX) == "number", "Arena.CenterX must be a number")

local entries = {}
local connections = {}
local stopped = false
local function reflectFrame(cf)
 local function reflect(v) return Vector3.new(-v.X, v.Y, v.Z) end
 return CFrame.fromMatrix(
  Vector3.new(2 * centerX - cf.X, cf.Y, cf.Z),
  -reflect(cf.RightVector), reflect(cf.UpVector), reflect(cf.ZVector)
 )
end
local function motionEnabled()
 return obstacles:GetAttribute("MotionEnabled") ~= false
end
local function retire(entry)
 if not entry.active then return end
 entry.active = false
 if entry.pending then task.cancel(entry.pending); entry.pending = nil end
 entry.tween:Cancel()
 entry.changed:Disconnect()
 entry.alpha:Destroy()
end
local function cleanup()
 if stopped then return end
 stopped = true
 for _, entry in entries do retire(entry) end
 for _, connection in connections do connection:Disconnect() end
end

for _, blue in blueSide:GetChildren() do
 local red = redSide:FindFirstChild(blue.Name)
 local home = blue:GetAttribute("HomeCFrame")
 local offset = blue:GetAttribute("TweenOffset")
 local seconds = blue:GetAttribute("TweenSeconds")
 local delay = blue:GetAttribute("TweenStartDelay") or 0
 if blue:IsA("BasePart") and red and red:IsA("BasePart")
  and typeof(home) == "CFrame" and typeof(offset) == "Vector3"
  and typeof(seconds) == "number" and seconds >= 1
  and typeof(delay) == "number" and delay >= 0 then
  blue.Anchored, red.Anchored = true, true
  local from = home - offset / 2
  local to = home + offset / 2
  local alpha = Instance.new("NumberValue")
  alpha.Name = blue.Name .. "Progress"
  alpha.Parent = script -- server-only progress; only physical parts replicate
  local tween = TweenService:Create(alpha,
   TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
   {Value = 1})
  local entry = {alpha = alpha, tween = tween, active = true, ready = false}
  local function update()
   if not (blue:IsDescendantOf(obstacles) and red:IsDescendantOf(obstacles)) then
    retire(entry)
    return
   end
   local frame = from:Lerp(to, alpha.Value)
   blue.CFrame = frame
   red.CFrame = reflectFrame(frame)
  end
  entry.changed = alpha:GetPropertyChangedSignal("Value"):Connect(update)
  table.insert(entries, entry)
  update()
  entry.pending = task.delay(delay, function()
   entry.pending = nil
   if stopped or not entry.active then return end
   entry.ready = true
   if motionEnabled() then tween:Play() end
  end)
 else
  warn("AerialObstacles: skipped incomplete pair " .. blue.Name)
 end
end

obstacles:SetAttribute("MovingPairCount", #entries)
obstacles:SetAttribute("MovingPartCount", #entries * 2)
table.insert(connections, obstacles:GetAttributeChangedSignal("MotionEnabled"):Connect(function()
 for _, entry in entries do
  if entry.active and entry.ready then
   if motionEnabled() then entry.tween:Play() else entry.tween:Pause() end
  end
 end
end))
table.insert(connections, obstacles.Destroying:Connect(cleanup))
table.insert(connections, script.Destroying:Connect(cleanup))
