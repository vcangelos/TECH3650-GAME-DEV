-- GameConfig (ReplicatedStorage > GameConfig, ModuleScript)
--
-- One place for the BreakBricks V2 settings. The server rules (BreakBricksServer)
-- and the HUD (StarterGui > BreakBricksHUD) both read this module, so the numbers
-- shown on screen always match the real rules.

local Config = {}

-- MATCH RULES ----------------------------------------------------------------
Config.SCORE_TO_WIN = 6 -- first team to this many points wins the round
Config.ROUND_TIME = 300 -- seconds (5 minutes)
Config.INTERMISSION = 10 -- seconds between rounds (everyone gets a ForceField)
Config.DROP_RESET = 10 -- seconds before a dropped or thrown ball returns to center
Config.RESPAWN_PICKUP_DELAY = 5 -- both teams wait after a score or an idle ball reset

-- MATCH FORMAT -----------------------------------------------------------------
Config.ROUNDS_TO_WIN = 3 -- round wins needed to take the match (best 3 of 5)
Config.MAX_ROUNDS = 5 -- the match ends after this many rounds at the latest

-- SCORING ----------------------------------------------------------------------
Config.THROW_SCORE_DISTANCE = 40 -- a thrown goal from at least this many studs away scores 2 points instead of 1

-- BALL -----------------------------------------------------------------------
Config.PICKUP_RANGE = 5 -- studs between a player and the ball to grab it
Config.CARRY_HEIGHT = 4.2 -- how far above the carrier's HumanoidRootPart the ball floats

-- THROWING --------------------------------------------------------------------
Config.MIN_THROW_POWER = 40 -- studs/second at a quick tap
Config.MAX_THROW_POWER = 110 -- studs/second at a full charge
Config.CHARGE_TIME = 1.2 -- seconds of holding to reach full power
Config.REGRAB_COOLDOWN = 1.5 -- seconds before the thrower can pick their own throw back up
Config.THROW_LOB_LIFT = 0.22 -- natural upward arc added to camera aim so you aim AT the hoop instead of empty sky

-- TRAJECTORY PREVIEW (client-side solid arc while charging) ----------------------
Config.TRAJECTORY = {
	STEP_TIME = 0.07, -- seconds of flight between line samples
	MAX_DOTS = 40, -- arc length cap so a maxed throw can't paint the whole map
	LINE_WIDTH = 0.3, -- stud thickness of the solid line
	COLOR_START = Color3.fromRGB(255, 220, 90), -- gold at low charge...
	COLOR_END = Color3.fromRGB(255, 90, 60), -- ...shifting to hot red at full charge (1-pt range)
	COLOR_LONG_START = Color3.fromRGB(120, 235, 255), -- bright sky cyan at low charge in 2-pt range...
	COLOR_LONG_END = Color3.fromRGB(255, 215, 65), -- ...shifting to blazing gold at full charge (2-pt range)
}

-- BALL PHYSICS (basketball-like bounce) ----------------------------------------
Config.BALL_ELASTICITY = 0.6 -- how much energy the ball keeps when it bounces
Config.BALL_FRICTION = 0.3 -- how much the ball slides/rolls on surfaces
Config.BALL_DENSITY = 0.4 -- how heavy the ball feels (low = easy to launch far)
Config.BALL_GRAVITY_SCALE = 0.6 -- fraction of normal gravity the ball feels in flight (lower = higher, floatier throws)

-- UI / UX (Unit 10) ------------------------------------------------------------
-- Timing and wording for the interface. Sizes, colors and screen positions live
-- on the GUI objects themselves (StarterGui), so they can be changed in the
-- Properties window when revising after a playtest.
Config.UI = {
	ONBOARDING_SECONDS = 10, -- how long the title card stays up after joining
	ONBOARDING_FADE_SECONDS = 0.8, -- length of the fade-out
	TITLE = "BREAKBRICKS",
	TAGLINE = "Slam the ball into the enemy ring (1 pt), or hold E / Click to sink a long throw (2 pts)!",
	TOAST_SECONDS = 3, -- how long pop-up messages like "BLUE SCORED!" stay up
	SHOW_MARKER_DISTANCE = true, -- show "42 studs" under the ball/ring markers
}

return Config
