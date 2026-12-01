-- HUDController (StarterGui > BreakBricksHUD, LocalScript)
--
-- Runs the BreakBricks V2 interface for one player. It only DISPLAYS information;
-- the rules live on the server (ServerScriptService > BreakBricksServer), which
-- publishes the match as Attributes on ReplicatedStorage > MatchState.
--
-- What the player sees:
--   1. Onboarding card (center): title, one-line goal, rules and which ring to
--      attack. Stays ONBOARDING_SECONDS (10 s) with a countdown bar, then fades.
--      "GOT IT" closes it early.
--   2. Score bar (top center, always on): Blue score, timer, Red score. The
--      player's own team box gets a white outline and "YOU".
--   3. Ball status (under the score bar, after onboarding): where the ball is and
--      what to do about it (grab it / protect your carrier / stop theirs / reset timer).
--   4. World markers (after onboarding): "BALL" above the ball and "SCORE HERE"
--      above the enemy ring, with distances. "DEFEND!" appears over your own ring
--      only while the enemy has the ball, to keep the screen uncluttered.
--   5. Toasts: short pop-ups for goals, drops and round results.
--
-- Sizes, colors and positions are set on the GUI objects in StarterGui so they
-- can be tuned in the Properties window. Timing and wording come from
-- ReplicatedStorage > GameConfig (Config.UI).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")

local Config = require(ReplicatedStorage:WaitForChild("GameConfig"))
local UI = Config.UI

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local gui = script.Parent
local matchState = ReplicatedStorage:WaitForChild("MatchState")
local announce = ReplicatedStorage:WaitForChild("Announce")
local ringsFolder = workspace:WaitForChild("Rings")
local rings = {
	Red = ringsFolder:WaitForChild("RedRing"):WaitForChild("ScoreZone"),
	Blue = ringsFolder:WaitForChild("BlueRing"):WaitForChild("ScoreZone"),
}

local TEAM_COLORS = {
	Red = Color3.fromRGB(255, 80, 80),
	Blue = Color3.fromRGB(80, 150, 255),
}
local BALL_COLOR = Color3.fromRGB(255, 205, 60)
local NEUTRAL = Color3.fromRGB(235, 235, 240)
local WARNING = Color3.fromRGB(255, 170, 60)

-- GUI objects (built in StarterGui > BreakBricksHUD)
local scoreBar = gui:WaitForChild("ScoreBar")
local blueBox = scoreBar:WaitForChild("BlueBox")
local redBox = scoreBar:WaitForChild("RedBox")
local timerBox = scoreBar:WaitForChild("TimerBox")
local ballStatus = gui:WaitForChild("BallStatus")
local statusPanel = ballStatus:WaitForChild("Panel")
local toast = gui:WaitForChild("Toast")
local card = gui:WaitForChild("OnboardingCard")
local cardPanel = card:WaitForChild("Panel")

-- The marker templates are copied into PlayerGui, where BillboardGuis render
local templates = gui:WaitForChild("MarkerTemplates")
local function makeMarker(name)
	local marker = templates:WaitForChild(name):Clone()
	marker.Enabled = false
	marker.Parent = playerGui
	return marker
end
local ballMarker = makeMarker("BallMarker")
local enemyMarker = makeMarker("EnemyRingMarker")
local ownMarker = makeMarker("OwnRingMarker")

local onboardingDone = false

-- HELPERS --------------------------------------------------------------------

local function myTeam()
	local team = player.Team
	if team and TEAM_COLORS[team.Name] then
		return team.Name
	end
	return nil -- spectator / not assigned yet
end

local function enemyTeam()
	local me = myTeam()
	if me == "Red" then
		return "Blue"
	elseif me == "Blue" then
		return "Red"
	end
	return nil
end

local function toHex(color)
	return string.format("#%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

-- Wraps text in a RichText color tag
local function colored(text, color)
	return '<font color="' .. toHex(color) .. '">' .. text .. "</font>"
end

local function formatTime(seconds)
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function secondsUntil(serverTime)
	return math.max(0, math.ceil((serverTime or 0) - workspace:GetServerTimeNow()))
end

local function distanceText(part)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and part and UI.SHOW_MARKER_DISTANCE) then
		return ""
	end
	return math.floor((part.Position - root.Position).Magnitude) .. " studs"
end

-- 1) SCORE BAR ---------------------------------------------------------------

local function updateScoreBar()
	local me = myTeam()
	blueBox.Score.Text = tostring(matchState:GetAttribute("BlueScore") or 0)
	redBox.Score.Text = tostring(matchState:GetAttribute("RedScore") or 0)
	blueBox.TeamName.Text = if me == "Blue" then "BLUE \u{2022} YOU" else "BLUE"
	redBox.TeamName.Text = if me == "Red" then "RED \u{2022} YOU" else "RED"
	blueBox.YouStroke.Enabled = me == "Blue"
	redBox.YouStroke.Enabled = me == "Red"

	local timeLeft = matchState:GetAttribute("TimeLeft") or 0
	local playing = matchState:GetAttribute("Phase") == "Playing"
	timerBox.Time.Text = formatTime(timeLeft)
	-- last 30 seconds turn orange so the deadline is noticeable
	timerBox.Time.TextColor3 = if playing and timeLeft <= 30 then WARNING else NEUTRAL
	timerBox.Goal.Text = "FIRST TO " .. tostring(matchState:GetAttribute("ScoreToWin") or Config.SCORE_TO_WIN)
end

-- 2) BALL STATUS -------------------------------------------------------------

local function updateBallStatus()
	local state = matchState:GetAttribute("BallState")
	local carrierName = matchState:GetAttribute("BallCarrier") or ""
	local carrierTeam = matchState:GetAttribute("BallTeam") or ""
	local me, enemy = myTeam(), enemyTeam()
	local enemyName = if enemy then string.upper(enemy) else "ENEMY"
	local status, hint, accent

	if matchState:GetAttribute("Phase") == "RoundOver" then
		local winner = matchState:GetAttribute("Winner") or ""
		status = if winner == "Tie" then "ROUND TIED" else string.upper(winner) .. " WINS THE ROUND"
		hint = "Next round in " .. secondsUntil(matchState:GetAttribute("NextRoundAt")) .. "s"
		accent = TEAM_COLORS[winner] or NEUTRAL
	elseif state == "Center" then
		status = "BALL AT CENTER"
		hint = "Grab it and carry it into the " .. enemyName .. " ring"
		accent = BALL_COLOR
	elseif state == "Dropped" then
		status = "BALL DROPPED"
		hint = "Grab it! Back to center in " .. secondsUntil(matchState:GetAttribute("BallResetAt")) .. "s"
		accent = BALL_COLOR
	elseif state == "Carried" and carrierName == player.Name then
		status = "YOU HAVE THE BALL"
		hint = "Climb the " .. enemyName .. " tower and jump into the ring!"
		accent = TEAM_COLORS[carrierTeam] or BALL_COLOR
	elseif state == "Carried" and carrierTeam == me then
		status = string.upper(carrierTeam) .. " HAS THE BALL"
		hint = "Protect " .. carrierName .. " on the way to the " .. enemyName .. " ring"
		accent = TEAM_COLORS[carrierTeam] or NEUTRAL
	elseif state == "Carried" then
		status = string.upper(carrierTeam) .. " HAS THE BALL"
		hint = "Stop " .. carrierName .. " before they reach your ring!"
		accent = TEAM_COLORS[carrierTeam] or NEUTRAL
	else
		status = "GET READY"
		hint = "The ball spawns on the center pad"
		accent = NEUTRAL
	end

	statusPanel.StatusText.Text = status
	statusPanel.HintText.Text = hint
	statusPanel.Icon.BackgroundColor3 = accent
	statusPanel.Accent.Color = accent
end

-- 3) WORLD MARKERS -----------------------------------------------------------

local function updateMarkers()
	local me, enemy = myTeam(), enemyTeam()
	local show = onboardingDone and matchState:GetAttribute("Phase") == "Playing"
	local state = matchState:GetAttribute("BallState")
	local carrierTeam = matchState:GetAttribute("BallTeam") or ""
	local iCarry = state == "Carried" and matchState:GetAttribute("BallCarrier") == player.Name
	local ball = workspace:FindFirstChild("Ball")

	-- Ball: hidden while you carry it (it's already above your head)
	ballMarker.Adornee = ball
	ballMarker.Enabled = show and ball ~= nil and not iCarry
	ballMarker.Label.TextColor3 = if state == "Carried" then (TEAM_COLORS[carrierTeam] or BALL_COLOR) else BALL_COLOR
	ballMarker.Distance.Text = distanceText(ball)

	-- Enemy ring: always shown during play, because it's where you score
	enemyMarker.Adornee = if enemy then rings[enemy] else nil
	enemyMarker.Enabled = show and enemy ~= nil
	if enemy then
		enemyMarker.Label.TextColor3 = TEAM_COLORS[enemy]
		enemyMarker.Label.Text = if iCarry then "SCORE HERE!" else "SCORE HERE"
		enemyMarker.Distance.Text = distanceText(rings[enemy])
	end

	-- Own ring: only while the enemy has the ball
	ownMarker.Adornee = if me then rings[me] else nil
	ownMarker.Enabled = show and me ~= nil and state == "Carried" and carrierTeam == enemy
	if me then
		ownMarker.Label.TextColor3 = TEAM_COLORS[me]
		ownMarker.Distance.Text = distanceText(rings[me])
	end

	-- Outline the ball so it can be seen through walls (one Highlight per ball)
	if ball and not ball:FindFirstChild("BallHighlight") then
		local highlight = Instance.new("Highlight")
		highlight.Name = "BallHighlight"
		highlight.FillColor = BALL_COLOR
		highlight.FillTransparency = 0.6
		highlight.OutlineColor = Color3.new(1, 1, 1)
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Parent = ball
	end
end

local function refreshAll()
	updateScoreBar()
	updateBallStatus()
	updateMarkers()
end

-- 4) TOASTS ------------------------------------------------------------------

local toastCount = 0
local function showToast(text, color)
	if not onboardingDone then
		return -- don't stack pop-ups on top of the onboarding card
	end
	toastCount += 1
	local thisToast = toastCount
	toast.Text = text
	toast.TextColor3 = color or NEUTRAL
	toast.TextTransparency = 0
	toast.TextOutline.Transparency = 0.2
	toast.Visible = true
	task.delay(UI.TOAST_SECONDS, function()
		if toastCount ~= thisToast then
			return -- a newer toast replaced this one
		end
		local info = TweenInfo.new(0.4)
		TweenService:Create(toast, info, { TextTransparency = 1 }):Play()
		TweenService:Create(toast.TextOutline, info, { Transparency = 1 }):Play()
	end)
end

announce.OnClientEvent:Connect(function(kind, a, b)
	if kind == "Score" then
		local text = if a == player.Name then "YOU SCORED!" else string.upper(b) .. " SCORED!"
		showToast(text, TEAM_COLORS[b])
	elseif kind == "Pickup" and a == player.Name then
		showToast("YOU HAVE THE BALL!", BALL_COLOR)
	elseif kind == "Drop" then
		showToast("BALL DROPPED!", BALL_COLOR)
	elseif kind == "RoundStart" then
		showToast("ROUND " .. tostring(a) .. " \u{2014} GO!", NEUTRAL)
	elseif kind == "RoundOver" then
		if a == "Tie" then
			showToast("ROUND TIED", NEUTRAL)
		else
			showToast(string.upper(a) .. " WINS THE ROUND!", TEAM_COLORS[a])
		end
	end
	refreshAll()
end)

-- 5) ONBOARDING --------------------------------------------------------------

local function updateTeamLine()
	local me, enemy = myTeam(), enemyTeam()
	if me and enemy then
		cardPanel.TeamLine.Text = "You're on " .. colored(string.upper(me), TEAM_COLORS[me])
			.. ". Score in the " .. colored(string.upper(enemy), TEAM_COLORS[enemy]) .. " ring (follow its beacon)."
	else
		cardPanel.TeamLine.Text = "You're spectating this round."
	end
end

local function finishOnboarding()
	if onboardingDone then
		return
	end
	onboardingDone = true
	-- REVISION B: bring the Roblox player list back once the card is gone
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
	end)
	local fade = TweenService:Create(card, TweenInfo.new(UI.ONBOARDING_FADE_SECONDS), { GroupTransparency = 1 })
	fade.Completed:Connect(function()
		card.Visible = false
	end)
	fade:Play()

	-- Bring in the ball status and markers once the instructions are gone
	ballStatus.GroupTransparency = 1
	ballStatus.Visible = true
	TweenService:Create(ballStatus, TweenInfo.new(0.5), { GroupTransparency = 0 }):Play()
	refreshAll()
end

local function startOnboarding()
	cardPanel.Title.Text = UI.TITLE
	cardPanel.Tagline.Text = UI.TAGLINE
	cardPanel.Rules.Text = "First to " .. Config.SCORE_TO_WIN .. " points wins  \u{2022}  "
		.. math.floor(Config.ROUND_TIME / 60) .. "-minute match"
	updateTeamLine()
	card.GroupTransparency = 0
	card.Visible = true
	-- REVISION B: hide the Roblox player list while the card is up (it covered the card)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	ballStatus.Visible = false
	toast.Visible = false

	local fill = cardPanel.TimerBar.Fill
	fill.Size = UDim2.fromScale(1, 1)
	TweenService:Create(fill, TweenInfo.new(UI.ONBOARDING_SECONDS, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()
	task.delay(UI.ONBOARDING_SECONDS, finishOnboarding)
end

cardPanel.GotItButton.Activated:Connect(finishOnboarding)

-- UPDATES --------------------------------------------------------------------

matchState.AttributeChanged:Connect(refreshAll)
player:GetPropertyChangedSignal("Team"):Connect(function()
	updateTeamLine()
	refreshAll()
end)

startOnboarding()
refreshAll()

-- Countdowns ("resets in 7s") and marker distances tick a few times a second
while true do
	task.wait(0.2)
	updateBallStatus()
	updateMarkers()
end
