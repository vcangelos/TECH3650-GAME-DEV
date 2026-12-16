-- Full Creator Store tracks. Each player controls the music independently of effects.
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local Music = {}
local LEVEL = 0.23
local playlist = {
    { "Moshi", "rbxassetid://7024340270" }, -- Pegboard Nerds & Tokyo Machine
    { "Future Funk A", "rbxassetid://1846493013" }, -- Lars Kurz
}
local group
local muted = false

function Music.setMuted(value)
    muted = value == true
    if group then group.Volume = if muted then 0 else LEVEL end
end

function Music.start()
    if group then return end
    local channel = Instance.new("SoundGroup")
    channel.Name = "BreakBricksMusic"
    channel.Volume = if muted then 0 else LEVEL
    channel.Parent = SoundService
    group = channel

    local tracks, current = {}, nil
    local function playNext()
        if group ~= channel then return end
        for offset = 1, #tracks do
            local index = ((current or 0) + offset - 1) % #tracks + 1
            local song = tracks[index]
            if song.IsLoaded then
                current = index
                song.TimePosition = 0
                song:Play()
                return
            end
        end
        current = nil
    end

    for index, entry in playlist do
        local song = Instance.new("Sound")
        song.Name = entry[1]
        song.SoundId = entry[2]
        song.Volume = 1
        song.SoundGroup = channel
        tracks[index] = song
        song.Ended:Connect(playNext)
        song.Loaded:Connect(function()
            if not current then playNext() end
        end)
        song.Parent = channel
    end
    -- Start cached audio immediately. A slow or unavailable track never blocks gameplay.
    if not current then playNext() end
    task.spawn(function()
        local ok, err = pcall(function() ContentProvider:PreloadAsync(tracks) end)
        if group ~= channel then return end
        if not ok then warn("BreakBricks music preload failed", err) end
        if not current then playNext() end
        if not current then warn("BreakBricks could not load either music track") end
    end)
end

function Music.stop()
    if group then group:Destroy() end
    group = nil
end

script.Destroying:Connect(Music.stop)
return Music
