-- One persistent lower-left panel, sized around BreakBricks' centered ball HUD.
local Input = game:GetService("UserInputService")
local cyan = Color3.fromRGB(96, 232, 255)
local gold = Color3.fromRGB(255, 212, 81)
local white = Color3.fromRGB(245, 248, 255)
local subdued = Color3.fromRGB(174, 191, 216)
local muted = Color3.fromRGB(50, 65, 88)

local function box(parent, kind, name, x, y, w, h, color, radius)
    local obj = Instance.new(kind)
    obj.Name = name
    obj.Position = UDim2.fromOffset(x, y)
    obj.Size = UDim2.fromOffset(w, h)
    obj.BorderSizePixel = 0
    obj.BackgroundTransparency = if color then 0 else 1
    if color then obj.BackgroundColor3 = color end
    if radius then
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, radius)
        corner.Parent = obj
    end
    if obj:IsA("TextButton") then
        obj.Text = ""
        obj.Selectable = false
        obj.AutoButtonColor = false
    end
    obj.Parent = parent
    return obj
end

local function label(parent, name, text, x, y, w, h, color, size, align)
    local l = box(parent, "TextLabel", name, x, y, w, h)
    l.Font = Enum.Font.GothamBold
    l.Text = text
    l.TextColor3 = color
    l.TextSize = size
    l.TextXAlignment = align or Enum.TextXAlignment.Left
    return l
end

local function new(playerGui)
    local gui = Instance.new("ScreenGui")
    gui.Name = "BreakBricksMovement"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = playerGui
    local panel = box(gui, "Frame", "Controls", 0, 0, 232, 122, Color3.fromRGB(14, 22, 38), 12)
    panel.BackgroundTransparency = 0.07
    panel.AnchorPoint = Vector2.new(0, 1)
    local outline = Instance.new("UIStroke")
    outline.Color = Color3.fromRGB(104, 135, 172)
    outline.Transparency = 0.32
    outline.Thickness = 1.3
    outline.Parent = panel
    local scale = Instance.new("UIScale")
    scale.Parent = panel
    local function row(name, title, top, keyText, accent, readout)
        local button = box(panel, "TextButton", name, 0, top, 232, 39)
        local cap = box(button, "Frame", "KeyCap", 12, 8, 51, 23, muted, 5)
        local key = label(cap, "Key", keyText, 0, 0, 51, 23, white, 11, Enum.TextXAlignment.Center)
        local titleLabel = label(button, "Title", title, 74, 7, 86, 25, white, 13)
        local value = label(button, "Value", readout, 155, 7, 64, 25, accent, 14, Enum.TextXAlignment.Right)
        return button, key, value, titleLabel
    end

    local jump, jumpKey, count = row("AirJump", "AIR JUMP", 0, "SPACE", cyan, "1 / 1")
    local sprint, sprintKey, amount, sprintTitle = row("Sprint", "SPRINT", 35, "SHIFT", gold, "100%")
    local track = box(panel, "Frame", "Stamina", 13, 72, 206, 6, muted, 3)
    local fill = box(track, "Frame", "Fill", 0, 0, 206, 6, gold, 3)
    local music, musicKey, on = row("Music", "MUSIC", 81, "M", subdued, "ON")

    local existing = playerGui:WaitForChild("BreakBricksHUD")
    local intro = existing:WaitForChild("OnboardingCard")
    local score = existing:WaitForChild("ScoreBar")
    local ball = existing:WaitForChild("BallStatus")
    local toast = existing:WaitForChild("Toast")
    local function fit(object)
        local scaler = Instance.new("UIScale")
        scaler.Name = "FitViewport"
        scaler.Parent = object
        return scaler
    end
    local introScale, scoreScale, ballScale, toastScale = fit(intro), fit(score), fit(ball), fit(toast)
    local toastOrigin = toast.Position
    local function adjust()
        local size = gui.AbsoluteSize
        if size.X <= 0 or size.Y <= 0 then return end
        local touch = Input.PreferredInput == Enum.PreferredInput.Touch
        local pad = Input.PreferredInput == Enum.PreferredInput.Gamepad
        jumpKey.Text = if touch then "TAP" elseif pad then "A" else "SPACE"
        sprintKey.Text = if touch then "TAP" elseif pad then "L3" else "SHIFT"
        musicKey.Text = if touch then "TAP" elseif pad then "Y" else "M"
        introScale.Scale = math.min(1, (size.X - 18) / 664, (size.Y - 20) / 360)
        scoreScale.Scale = math.min(1, (size.X - 16) / 476, size.Y / 420)
        ballScale.Scale = math.min(1, (size.X - 16) / 496, size.Y / 415)
        toastScale.Scale = math.min(1, (size.X - 16) / 760)
        local compact = size.X < 1030 or touch
        local strip = compact and size.Y < 560
        panel.Visible = not intro.Visible or (not compact and size.Y > 560)
        if strip then
            -- Landscape phones: one strip below the score, away from both thumbs.
            panel.AnchorPoint = Vector2.new(0.5, 0)
            panel.Size = UDim2.fromOffset(696, 49)
            scale.Scale = math.min(1, (size.X - 16) / 696)
            local y = 13 + 68 * scoreScale.Scale
            panel.Position = UDim2.new(0.5, 0, 0, y)
            jump.Position = UDim2.fromOffset(0, 5)
            sprint.Position = UDim2.fromOffset(232, 0)
            music.Position = UDim2.fromOffset(464, 5)
            track.Position = UDim2.fromOffset(245, 35)
            toast.Position = UDim2.new(0.5, 0, 0, y + 50 * scale.Scale)
            return
        end
        panel.Size = UDim2.fromOffset(232, 122)
        jump.Position = UDim2.fromOffset(0, 0)
        sprint.Position = UDim2.fromOffset(0, 35)
        music.Position = UDim2.fromOffset(0, 81)
        track.Position = UDim2.fromOffset(13, 72)
        toast.Position = toastOrigin
        scale.Scale = if compact then 0.88 else 1
        if touch or size.X < 650 then
            panel.AnchorPoint = Vector2.new(0, 0)
            panel.Position = UDim2.fromOffset(9, if size.X >= 940 then 12 else 142)
        else
            panel.AnchorPoint = Vector2.new(0, 1)
            panel.Position = UDim2.new(0, 16, 1, if size.X < 970 then -164 else -20)
        end
    end
    intro:GetPropertyChangedSignal("Visible"):Connect(adjust)
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(adjust)
    Input:GetPropertyChangedSignal("PreferredInput"):Connect(adjust)
    adjust()

    local view = { jump = jump, sprint = sprint, music = music }
    function view.setJump(ready, remaining)
        count.Text = if remaining > 0 then string.format("%.1fs", math.ceil(remaining * 10) / 10)
            elseif ready then "1 / 1" else "0 / 1"
        count.TextColor3 = if ready then cyan else subdued
    end
    function view.setSprint(percent, remaining, active, toggled)
        local locked = remaining > 0
        local color = if locked then subdued elseif active then cyan else gold
        sprintTitle.Text = if locked then "REST" elseif active then "SPRINTING" elseif toggled then "SPRINT ON" else "SPRINT"
        amount.Text = if locked then string.format("%.1fs", math.ceil(remaining * 10) / 10) else percent .. "%"
        amount.TextColor3 = color
        fill.Size = UDim2.fromScale(percent / 100, 1)
        fill.BackgroundColor3 = color
    end
    function view.setMuted(off)
        on.Text = if off then "OFF" else "ON"
        on.TextColor3 = if off then subdued else cyan
    end
    return view
end

return new
