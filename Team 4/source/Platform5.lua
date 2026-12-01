local platform = script.Parent

local startPosition = platform.Position
local endPosition = startPosition + Vector3.new(0, 0, 15)


local TweenService = game:GetService("TweenService")

local tweenInfo = TweenInfo.new(
	3, -- takes 3 seconds
	Enum.EasingStyle.Sine,
	Enum.EasingDirection.InOut,
	-1, -- repeats forever
	true -- moves back and forth
)

local tween = TweenService:Create(
	platform,
	tweenInfo,
	{Position = endPosition}
)

tween:Play()
