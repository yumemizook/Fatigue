-- Live osu!mania ScoreV1 display.
-- Judgment messages provide offsets in seconds; ScoreV1 timing windows are
-- read from the same preferences used by the rest of the theme.
local pn = PLAYER_1
local steps = GAMESTATE:GetCurrentSteps(pn)
local radar = steps and steps:GetRadarValues(pn)
local totalNotes = radar and radar:GetValue("RadarCategory_Notes") or 0
local totalHolds = radar and (radar:GetValue("RadarCategory_Holds") + radar:GetValue("RadarCategory_Rolls")) or 0
totalNotes = math.max(1, totalNotes + totalHolds)

local targetScore = 0
local displayedScore = 0
local bonus = 100
local baseScore = 0
local bonusScoreTotal = 0
local tapEvents = 0
local holdEvents = 0

local judgments = {
	TapNoteScore_W1 = {320, 32, 2},
	TapNoteScore_W2 = {300, 32, 1},
	TapNoteScore_W3 = {200, 16, -8},
	TapNoteScore_W4 = {100, 8, -24},
	TapNoteScore_W5 = {50, 4, -44},
	TapNoteScore_Miss = {0, 0, -10000},
	HoldNoteScore_Held = {320, 32, 2},
	HoldNoteScore_LetGo = {0, 0, -10000},
}

local function scoreJudgment(judgment, offset)
	local value = judgments[judgment]
	if not value then return end

	-- A hold can generate more than one engine message (and some builds also
	-- repeat a tap message when a hold is resolved). Score each chart object
	-- only once; otherwise the two 500,000 halves can exceed their note budget.
	local isHold = judgment == "HoldNoteScore_Held" or judgment == "HoldNoteScore_LetGo"
	if isHold then
		if holdEvents >= totalHolds then return end
		holdEvents = holdEvents + 1
	else
		local tapLimit = math.max(0, totalNotes - totalHolds)
		if tapEvents >= tapLimit then return end
		tapEvents = tapEvents + 1
	end

	-- Prefer the actual judgment from the engine, but use the offset to
	-- classify ordinary tap events when one is available.
	if offset ~= nil and judgment ~= "TapNoteScore_Miss" then
		local scale = PREFSMAN:GetPreference("TimingWindowScale")
		local absoluteOffset = math.abs(offset)
		if absoluteOffset <= scale * PREFSMAN:GetPreference("TimingWindowSecondsW1") then value = judgments.TapNoteScore_W1
		elseif absoluteOffset <= scale * PREFSMAN:GetPreference("TimingWindowSecondsW2") then value = judgments.TapNoteScore_W2
		elseif absoluteOffset <= scale * PREFSMAN:GetPreference("TimingWindowSecondsW3") then value = judgments.TapNoteScore_W3
		elseif absoluteOffset <= scale * PREFSMAN:GetPreference("TimingWindowSecondsW4") then value = judgments.TapNoteScore_W4
		elseif absoluteOffset <= math.max(scale * PREFSMAN:GetPreference("TimingWindowSecondsW5"), 0.180) then value = judgments.TapNoteScore_W5
		else value = judgments.TapNoteScore_Miss end
	end

	local hitValue, hitBonus, bonusChange = value[1], value[2], value[3]
	baseScore = baseScore + 500000 / totalNotes * (hitValue / 320)
	bonusScoreTotal = bonusScoreTotal + 500000 / totalNotes * (hitBonus * math.sqrt(bonus) / 320)
	targetScore = math.max(0, math.min(1000000, baseScore + bonusScoreTotal))
	bonus = math.max(0, math.min(100, bonus + bonusChange))
end

local function updateDisplay(self)
	local scoreActor = self:GetChild("ScoreV1")
	local delta = targetScore - displayedScore
	if math.abs(delta) < 0.5 then displayedScore = targetScore
	else displayedScore = displayedScore + delta * 0.22 end
	scoreActor:settextf("%06d", math.floor(displayedScore + 0.5))
end

local t = Def.ActorFrame {
	InitCommand = function(self)
		self:SetUpdateFunction(updateDisplay)
	end,
	BeginCommand = function(self)
		self:queuecommand("Reset")
	end,
	CurrentSongChangedMessageCommand = function(self)
		self:queuecommand("Reset")
	end,
	ResetCommand = function(self)
		targetScore, displayedScore, bonus, baseScore, bonusScoreTotal = 0, 0, 100, 0, 0
		tapEvents, holdEvents = 0, 0
	end,
	JudgmentMessageCommand = function(self, params)
		if params.PlayerNumber and params.PlayerNumber ~= pn then return end
		if params.TapNoteScore then scoreJudgment(params.TapNoteScore, params.TapNoteOffset) end
		if params.HoldNoteScore then scoreJudgment(params.HoldNoteScore, nil) end
	end,
}

t[#t + 1] = LoadFont("Common Large") .. {
	Name = "ScoreV1",
	InitCommand = function(self)
		self:xy(24, 40):halign(0):zoom(0.42)
		self:settext("000000")
	end,
}

return t
