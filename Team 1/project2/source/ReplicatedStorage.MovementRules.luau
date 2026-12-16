-- Shared movement tuning. Stamina is measured in seconds at full sprint.
local Rules = {
    speed = 26,
    duration = 3.5,
    recovery = 3,
    restDelay = 0.65,
    jumpDelay = 0.08,
    airJumpCooldown = 1.75, -- seconds from the second jump, independent of normal jumps
    airJumpHeightScale = 1.6, -- rise from the second takeoff only
}

function Rules.newSprint()
    return { left = Rules.duration, delay = 0, exhausted = false, active = false }
end

function Rules.step(state, dt, wantsSprint, moving)
    state.active = wantsSprint and moving and not state.exhausted
    if state.active then
        state.left = math.max(0, state.left - dt)
        state.delay = Rules.restDelay
        if state.left <= 1e-6 then
            state.left = 0
            state.exhausted = true
            state.active = false
            state.delay = 0
        end
    else
        local paused = math.min(state.delay, dt)
        state.delay -= paused
        state.left = math.min(Rules.duration, state.left + (dt - paused) * Rules.duration / Rules.recovery)
        if state.left >= Rules.duration - 1e-6 then
            state.left = Rules.duration
            state.exhausted = false
        end
    end
end

return table.freeze(Rules)
