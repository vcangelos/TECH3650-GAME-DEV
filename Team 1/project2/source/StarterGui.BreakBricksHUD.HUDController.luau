-- HUDController (StarterGui > BreakBricksHUD, LocalScript)
--
-- Runs the BreakBricks V2 interface for one player. It only DISPLAYS information;
-- the rules live on the server (ServerScriptService > BreakBricksServer), which
-- publishes the match as Attributes on ReplicatedStorage > MatchState.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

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
	Red = Color3.fromRGB(255, 86, 86),
	Blue = Color3.fromRGB(86, 162, 255),
}
local BALL_COLOR = Color3.fromRGB(255, 208, 64)
local TWO_PT_COLOR = Color3.fromRGB(96, 232, 255)
local ON_TARGET_COLOR = Color3.fromRGB(46, 255, 128)
local BLOCKED_COLOR = Color3.fromRGB(255, 82, 82)
local NEUTRAL = Color3.fromRGB(238, 241, 247)
local WARNING = Color3.fromRGB(255, 168, 60)
local HAZARD_AMBER = Color3.fromRGB(255, 126, 58)
local MUTED_TIER = Color3.fromRGB(162, 174, 196)
local PIP_ON_COLOR = Color3.fromRGB(255, 215, 72)
local PIP_OFF_COLOR = Color3.fromRGB(18, 24, 38)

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

local tierBadge = timerBox:FindFirstChild("TierBadge")
local chargeBar = statusPanel:FindFirstChild("ChargeBar")
local chargeFill = chargeBar and chargeBar:FindFirstChild("Fill")
local aimReticle = gui:FindFirstChild("AimReticle")

-- World marker templates copied into PlayerGui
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
local lastRedScore = nil
local lastBlueScore = nil

-- HELPERS --------------------------------------------------------------------

local function myTeam()
	local team = player.Team
	if team and TEAM_COLORS[team.Name] then
		return team.Name
	end
	return nil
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
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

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

local function distanceStuds(part)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and part) then
		return nil
	end
	return math.floor((part.Position - root.Position).Magnitude + 0.5)
end

local function distanceText(part)
	if not UI.SHOW_MARKER_DISTANCE then
		return ""
	end
	local d = distanceStuds(part)
	if not d then
		return ""
	end
	return tostring(d) .. " studs"
end

local function bumpLabel(label)
	if not label then
		return
	end
	local baseSize = label:GetAttribute("BaseTextSize") or label.TextSize
	label:SetAttribute("BaseTextSize", baseSize)
	label.TextSize = baseSize + 6
	TweenService:Create(
		label,
		TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ TextSize = baseSize }
	):Play()
end

-- 1) SCORE BAR ---------------------------------------------------------------

local function updateRoundPips(teamBox, wins, totalNeeded)
	local pipsFolder = teamBox:FindFirstChild("RoundPips")
	if not pipsFolder then
		return
	end
	for i = 1, 5 do
		local pip = pipsFolder:FindFirstChild("Pip" .. i)
		if pip then
			pip.Visible = i <= totalNeeded
			if i <= wins then
				pip.BackgroundColor3 = PIP_ON_COLOR
				pip.BackgroundTransparency = 0
				local stroke = pip:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Color = Color3.new(1, 1, 1)
					stroke.Transparency = 0.1
				end
			else
				pip.BackgroundColor3 = PIP_OFF_COLOR
				pip.BackgroundTransparency = 0.35
				local stroke = pip:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Color = Color3.new(1, 1, 1)
					stroke.Transparency = 0.65
				end
			end
		end
	end
end

local function updateScoreBar()
	local me = myTeam()
	local blueScore = matchState:GetAttribute("BlueScore") or 0
	local redScore = matchState:GetAttribute("RedScore") or 0
	local roundsToWin = matchState:GetAttribute("RoundsToWin") or Config.ROUNDS_TO_WIN
	local maxRounds = matchState:GetAttribute("MaxRounds") or Config.MAX_ROUNDS
	local blueWins = matchState:GetAttribute("BlueRoundWins") or 0
	local redWins = matchState:GetAttribute("RedRoundWins") or 0

	blueBox.Score.Text = tostring(blueScore)
	redBox.Score.Text = tostring(redScore)
	if lastBlueScore ~= nil and blueScore > lastBlueScore then
		bumpLabel(blueBox.Score)
	end
	if lastRedScore ~= nil and redScore > lastRedScore then
		bumpLabel(redBox.Score)
	end
	lastBlueScore = blueScore
	lastRedScore = redScore

	blueBox.TeamName.Text = if me == "Blue" then "BLUE \u{2022} YOU" else "BLUE"
	redBox.TeamName.Text = if me == "Red" then "RED \u{2022} YOU" else "RED"
	blueBox.YouStroke.Enabled = me == "Blue"
	redBox.YouStroke.Enabled = me == "Red"
	updateRoundPips(blueBox, blueWins, roundsToWin)
	updateRoundPips(redBox, redWins, roundsToWin)

	local timeLeft = matchState:GetAttribute("TimeLeft") or 0
	local playing = matchState:GetAttribute("Phase") == "Playing"
	timerBox.Time.Text = formatTime(timeLeft)
	timerBox.Time.TextColor3 = if playing and timeLeft <= 30 then WARNING else NEUTRAL

	local roundNum = math.max(1, matchState:GetAttribute("Round") or 1)
	local scoreToWin = matchState:GetAttribute("ScoreToWin") or Config.SCORE_TO_WIN
	timerBox.Goal.Text = "ROUND " .. tostring(roundNum) .. "/" .. tostring(maxRounds) .. " \u{2022} FIRST TO " .. tostring(scoreToWin)

	if tierBadge then
		local tier = matchState:GetAttribute("MotionTier") or 0
		if tier <= 0 then
			tierBadge.Text = "ARENA: STATIC"
			tierBadge.TextColor3 = MUTED_TIER
		elseif tier == 1 then
			tierBadge.Text = "PLATFORMS MOVING"
			tierBadge.TextColor3 = BALL_COLOR
		else
			tierBadge.Text = "ALL HAZARDS ACTIVE"
			tierBadge.TextColor3 = HAZARD_AMBER
		end
	end
end

-- 2) BALL STATUS -------------------------------------------------------------

local function updateBallStatus()
	local phase = matchState:GetAttribute("Phase")
	local state = matchState:GetAttribute("BallState")
	local carrierName = matchState:GetAttribute("BallCarrier") or ""
	local carrierTeam = matchState:GetAttribute("BallTeam") or ""
	local me, enemy = myTeam(), enemyTeam()
	local enemyName = if enemy then string.upper(enemy) else "ENEMY"
	local status, hint, accent
	local showCharge = false

	if phase == "MatchOver" then
		local matchWinner = matchState:GetAttribute("MatchWinner") or ""
		local rWins = matchState:GetAttribute("RedRoundWins") or 0
		local bWins = matchState:GetAttribute("BlueRoundWins") or 0
		local series = tostring(bWins) .. "-" .. tostring(rWins)
		status = if matchWinner == "Tie"
			then "MATCH TIED (" .. series .. ")"
			else string.upper(matchWinner) .. " WINS THE MATCH!"
		local secs = secondsUntil(matchState:GetAttribute("NextRoundAt"))
		hint = if secs > 0 then "New match starting in " .. secs .. "s" else "Starting a new match..."
		accent = TEAM_COLORS[matchWinner] or BALL_COLOR
	elseif phase == "RoundOver" then
		local winner = matchState:GetAttribute("Winner") or ""
		status = if winner == "Tie" then "ROUND TIED" else string.upper(winner) .. " WINS THE ROUND"
		hint = "Next round in " .. secondsUntil(matchState:GetAttribute("NextRoundAt")) .. "s"
		accent = TEAM_COLORS[winner] or NEUTRAL
	elseif state == "Center" then
		local secs = secondsUntil(matchState:GetAttribute("BallPickupAt"))
		if secs > 0 then
			status = "BALL LOCKED FOR " .. secs .. "s"
			hint = "Get to center. Pickup opens for both teams."
			accent = WARNING
		else
			status = "BALL AT CENTER"
			hint = "Grab it — slam for 1 pt or shoot from " .. Config.THROW_SCORE_DISTANCE .. "+ studs for 2 pts"
			accent = BALL_COLOR
		end
	elseif state == "Thrown" then
		local secs = secondsUntil(matchState:GetAttribute("BallResetAt"))
		status = "BALL IN FLIGHT"
		hint = if secs > 0
			then "Track the shot or intercept! Resets in " .. secs .. "s"
			else "Track the shot or intercept!"
		accent = TEAM_COLORS[carrierTeam] or BALL_COLOR
	elseif state == "Dropped" then
		status = "BALL DROPPED"
		hint = "Grab it! Back to center in " .. secondsUntil(matchState:GetAttribute("BallResetAt")) .. "s"
		accent = BALL_COLOR
	elseif state == "Carried" and carrierName == player.Name then
		local isCharging = player:GetAttribute("ThrowCharging") == true
		local enemyZone = if enemy then rings[enemy] else nil
		local dist = if enemyZone then distanceStuds(enemyZone) else nil
		local inTwoPt = dist ~= nil and dist >= Config.THROW_SCORE_DISTANCE
		if isCharging then
			showCharge = true
			local pct = math.floor((player:GetAttribute("ThrowCharge") or 0) * 100 + 0.5)
			local onTarget = player:GetAttribute("ThrowOnTarget") == true
			local blocked = player:GetAttribute("ThrowBlocked") == true
			if onTarget then
				status = if inTwoPt
					then "ON TARGET! RELEASE FOR +2 PTS!"
					else "ON TARGET! RELEASE FOR +1 PT!"
				hint = "Locked onto enemy ring (" .. tostring(dist or 0) .. " studs)  \u{2022}  Power: " .. tostring(pct) .. "%"
				accent = ON_TARGET_COLOR
			elseif blocked then
				status = "SHOT BLOCKED — AIM HIGHER!"
				hint = "Obstacle in path  \u{2022}  Power: " .. tostring(pct) .. "%  \u{2022}  RMB / Q to cancel"
				accent = BLOCKED_COLOR
			elseif inTwoPt then
				status = "CHARGING 2-PT SHOT (" .. tostring(dist) .. " STUDS)"
				hint = "Aim until arc turns green  \u{2022}  " .. tostring(pct) .. "%  \u{2022}  RMB / Q to cancel"
				accent = BALL_COLOR
			else
				status = "CHARGING SHOT (" .. tostring(dist or 0) .. " STUDS)"
				hint = "1-pt range (" .. Config.THROW_SCORE_DISTANCE .. "+ studs = 2 pts)  \u{2022}  " .. tostring(pct) .. "%  \u{2022}  RMB / Q cancel"
				accent = WARNING
			end
		else
			status = if inTwoPt
				then "YOU HAVE THE BALL  \u{2022}  2-PT RANGE"
				else "YOU HAVE THE BALL"
			hint = if inTwoPt
				then "Hold E / Click to shoot for 2 pts (" .. tostring(dist) .. " studs), or slam into " .. enemyName .. " ring!"
				else "Slam into the " .. enemyName .. " ring (1 pt), or hold E / Click to throw!"
			accent = if inTwoPt then TWO_PT_COLOR else (TEAM_COLORS[carrierTeam] or BALL_COLOR)
		end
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

	if chargeBar and chargeFill then
		chargeBar.Visible = showCharge
		if showCharge then
			local t = math.clamp(player:GetAttribute("ThrowCharge") or 0, 0, 1)
			chargeFill.Size = UDim2.fromScale(math.max(0.03, t), 1)
			chargeFill.BackgroundColor3 = accent
		end
	end

	if aimReticle then
		local isChargingNow = player:GetAttribute("ThrowCharging") == true
		local showReticle = onboardingDone
			and phase == "Playing"
			and state == "Carried"
			and carrierName == player.Name
			and isChargingNow
		aimReticle.Visible = showReticle
		if showReticle then
			local outer = aimReticle:FindFirstChild("OuterRing")
			local badge = aimReticle:FindFirstChild("Badge")
			local cancelHint = aimReticle:FindFirstChild("CancelHint")
			local dot = aimReticle:FindFirstChild("CenterDot")
			local onTargetNow = player:GetAttribute("ThrowOnTarget") == true
			local blockedNow = player:GetAttribute("ThrowBlocked") == true
			local inTwoPtNow = player:GetAttribute("ThrowInTwoPointRange") == true
			local pct = math.floor((player:GetAttribute("ThrowCharge") or 0) * 100 + 0.5)
			local rColor = if onTargetNow
				then ON_TARGET_COLOR
				elseif blockedNow then BLOCKED_COLOR
				elseif inTwoPtNow then BALL_COLOR
				else WARNING
			if dot then
				dot.BackgroundColor3 = rColor
			end
			if outer then
				outer.Visible = true
				local sz = if onTargetNow then 29 else math.floor(20 + (pct / 100) * 7)
				outer.Size = UDim2.fromOffset(sz, sz)
				local st = outer:FindFirstChild("RingStroke")
				if st then st.Color = rColor end
			end
			if badge then
				badge.Visible = true
				badge.TextColor3 = rColor
				local bs = badge:FindFirstChild("BadgeStroke")
				if bs then bs.Color = rColor end
				if onTargetNow then
					badge.Text = if inTwoPtNow then "SWISH! +2" else "SWISH! +1"
				elseif blockedNow then
					badge.Text = "BLOCKED (" .. pct .. "%)"
				else
					badge.Text = pct .. "% \u{2022} " .. (if inTwoPtNow then "2-PT" else "1-PT")
				end
			end
			if cancelHint then
				cancelHint.Visible = true
			end
		end
	end
end

-- 3) WORLD MARKERS -----------------------------------------------------------

local function updateMarkers()
	local me, enemy = myTeam(), enemyTeam()
	local show = onboardingDone and matchState:GetAttribute("Phase") == "Playing"
	local state = matchState:GetAttribute("BallState")
	local carrierTeam = matchState:GetAttribute("BallTeam") or ""
	local iCarry = state == "Carried" and matchState:GetAttribute("BallCarrier") == player.Name
	local ball = workspace:FindFirstChild("Ball")

	ballMarker.Adornee = ball
	ballMarker.Enabled = show and ball ~= nil and not iCarry
	local secs = secondsUntil(matchState:GetAttribute("BallPickupAt"))
	if state == "Center" and secs > 0 then
		ballMarker.Label.Text = "LOCKED " .. secs .. "s"
		ballMarker.Label.TextColor3 = WARNING
	elseif state == "Thrown" then
		ballMarker.Label.Text = "IN FLIGHT"
		ballMarker.Label.TextColor3 = TEAM_COLORS[carrierTeam] or BALL_COLOR
	elseif state == "Carried" then
		ballMarker.Label.Text = "CARRIER"
		ballMarker.Label.TextColor3 = TEAM_COLORS[carrierTeam] or BALL_COLOR
	elseif state == "Dropped" then
		ballMarker.Label.Text = "LOOSE BALL"
		ballMarker.Label.TextColor3 = BALL_COLOR
	else
		ballMarker.Label.Text = "BALL"
		ballMarker.Label.TextColor3 = BALL_COLOR
	end
	ballMarker.Distance.Text = distanceText(ball)

	enemyMarker.Adornee = if enemy then rings[enemy] else nil
	enemyMarker.Enabled = show and enemy ~= nil
	if enemy then
		local dist = distanceStuds(rings[enemy])
		enemyMarker.Label.TextColor3 = TEAM_COLORS[enemy]
		if iCarry and dist and dist >= Config.THROW_SCORE_DISTANCE then
			enemyMarker.Label.Text = "2-PT TARGET!"
			enemyMarker.Label.TextColor3 = TWO_PT_COLOR
		elseif iCarry then
			enemyMarker.Label.Text = "SCORE HERE!"
		else
			enemyMarker.Label.Text = "SCORE HERE"
		end
		enemyMarker.Distance.Text = distanceText(rings[enemy])
	end

	ownMarker.Adornee = if me then rings[me] else nil
	ownMarker.Enabled = show and me ~= nil and (state == "Carried" or state == "Thrown") and carrierTeam == enemy
	if me then
		ownMarker.Label.TextColor3 = TEAM_COLORS[me]
		ownMarker.Distance.Text = distanceText(rings[me])
	end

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
		return
	end
	toastCount += 1
	local thisToast = toastCount
	toast.Text = text
	toast.TextColor3 = color or NEUTRAL
	toast.TextTransparency = 0
	toast.TextOutline.Transparency = 0.15
	toast.Visible = true
	toast.TextSize = 40
	TweenService:Create(
		toast,
		TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ TextSize = 34 }
	):Play()

	task.delay(UI.TOAST_SECONDS, function()
		if toastCount ~= thisToast then
			return
		end
		local info = TweenInfo.new(0.4)
		TweenService:Create(toast, info, { TextTransparency = 1 }):Play()
		TweenService:Create(toast.TextOutline, info, { Transparency = 1 }):Play()
	end)
end

announce.OnClientEvent:Connect(function(kind, a, b, c, d)
	if kind == "Score" then
		local points = tonumber(c) or 1
		local scoreType = tostring(d or "")
		local who = if a == player.Name then "YOU" else string.upper(tostring(b or ""))
		if points >= 2 or scoreType == "Throw2" then
			showToast("LONG SHOT! " .. who .. " SCORED +" .. points .. "!", TWO_PT_COLOR)
		elseif scoreType == "Slam" then
			showToast("SLAM DUNK! " .. who .. " SCORED +1!", TEAM_COLORS[b])
		else
			showToast(who .. " SCORED +" .. points .. "!", TEAM_COLORS[b])
		end
	elseif kind == "Pickup" and a == player.Name then
		showToast("YOU HAVE THE BALL!", BALL_COLOR)
	elseif kind == "Drop" then
		showToast("BALL DROPPED!", BALL_COLOR)
	elseif kind == "RoundStart" then
		local roundNum = tonumber(a) or 1
		local tier = tonumber(b) or (if roundNum <= 1 then 0 elseif roundNum == 2 then 1 else 2)
		if tier == 1 then
			showToast("ROUND " .. roundNum .. " \u{2014} PLATFORMS MOVING!", BALL_COLOR)
		elseif tier >= 2 then
			showToast("ROUND " .. roundNum .. " \u{2014} ALL HAZARDS ACTIVE!", HAZARD_AMBER)
		else
			showToast("ROUND " .. roundNum .. " \u{2014} GO!", NEUTRAL)
		end
	elseif kind == "RoundOver" then
		if a == "Tie" then
			showToast("ROUND TIED", NEUTRAL)
		else
			showToast(string.upper(tostring(a)) .. " WINS THE ROUND!", TEAM_COLORS[a])
		end
	elseif kind == "MatchOver" then
		if a == "Tie" then
			showToast("MATCH TIED!", BALL_COLOR)
		else
			showToast(string.upper(tostring(a)) .. " WINS THE MATCH!", TEAM_COLORS[a])
		end
	end
	refreshAll()
end)

-- 5) ONBOARDING --------------------------------------------------------------

local function updateTeamLine()
	local me, enemy = myTeam(), enemyTeam()
	if me and enemy then
		cardPanel.TeamLine.Text = "You're on "
			.. colored(string.upper(me), TEAM_COLORS[me])
			.. ". Score in the "
			.. colored(string.upper(enemy), TEAM_COLORS[enemy])
			.. " ring (follow its beacon)."
	else
		cardPanel.TeamLine.Text = "You're spectating this round."
	end
end

local function finishOnboarding()
	if onboardingDone then
		return
	end
	onboardingDone = true
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
	end)
	local fade = TweenService:Create(card, TweenInfo.new(UI.ONBOARDING_FADE_SECONDS), { GroupTransparency = 1 })
	fade.Completed:Connect(function()
		card.Visible = false
	end)
	fade:Play()

	ballStatus.GroupTransparency = 1
	ballStatus.Visible = true
	TweenService:Create(ballStatus, TweenInfo.new(0.45), { GroupTransparency = 0 }):Play()
	refreshAll()
end

local function startOnboarding()
	cardPanel.Title.Text = UI.TITLE
	cardPanel.Tagline.Text = UI.TAGLINE
	cardPanel.Rules.Text = "First to "
		.. Config.SCORE_TO_WIN
		.. " pts wins the round  \u{2022}  Best "
		.. Config.ROUNDS_TO_WIN
		.. " of "
		.. Config.MAX_ROUNDS
		.. " rounds\nThrows from "
		.. Config.THROW_SCORE_DISTANCE
		.. "+ studs score 2 pts  \u{2022}  Moving hazards unlock each round"
	updateTeamLine()
	card.GroupTransparency = 0
	card.Visible = true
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
for _, attr in { "ThrowCharging", "ThrowCharge", "ThrowDistance", "ThrowInTwoPointRange", "ThrowOnTarget", "ThrowBlocked" } do
	player:GetAttributeChangedSignal(attr):Connect(updateBallStatus)
end

if aimReticle then
	RunService.RenderStepped:Connect(function()
		if not aimReticle.Visible then
			return
		end
		local mousePos = UserInputService:GetMouseLocation()
		local inset = GuiService:GetGuiInset()
		aimReticle.Position = UDim2.fromOffset(mousePos.X - inset.X, mousePos.Y - inset.Y)
	end)
end

startOnboarding()
refreshAll()

while true do
	task.wait(0.15)
	updateBallStatus()
	updateMarkers()
end
