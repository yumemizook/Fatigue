local t = Def.ActorFrame {}
local inMulti = Var("LoadingScreen") == "ScreenNetEvaluation"
local pn = GAMESTATE:GetEnabledPlayers()[1]
local steps = GAMESTATE:GetCurrentSteps()
local notes = steps:GetRadarValues(pn):GetValue("RadarCategory_Notes")
local pss = STATSMAN:GetCurStageStats():GetPlayerStageStats()
local score = SCOREMAN:GetMostRecentScore()
if not score then
	score = SCOREMAN:GetTempReplayScore()
end
if not score and pss then
	score = pss:GetHighScore()
end
local rate = getCurRate()
local clearType = getClearType(pn,steps,score)

if GAMESTATE:GetNumPlayersEnabled() == 1 then
	if inMulti then
		t[#t + 1] = LoadActor("MPscoreboard")
	else
		t[#t + 1] = LoadActor("scoreboard")
	end
end

--[[
	This needs a rewrite so that there is a single point of entry for choosing the displayed score, rescoring it, and changing its judge.
	We "accidentally" started using inconsistent methods of communicating between actors and files due to lack of code design.
	The primary rescore function is hiding in the function responsible for displaying the graphs, which may or may not be called by random code everywhere.
]]

	local hsTable = getScoreTable(pn, rate)
	local profile = PROFILEMAN:GetProfile(pn)
	local index
	if hsTable == nil then
		index = 1
	else
		index = getHighScoreIndex(hsTable, pss:GetHighScore())
	end
	local recScore = getBestScore(pn, index, rate, true)
	local curScore = pss:GetHighScore()
local translated_info = {
	CCOn = THEME:GetString("ScreenEvaluation", "ChordCohesionOn"),
	MAPARatio = THEME:GetString("ScreenEvaluation", "MAPARatio")
}

-- im going to cry
local aboutToForceWindowSettings = false

local function scaleToJudge(scale)
	scale = notShit.round(scale, 2)
	local scales = ms.JudgeScalers
	local out = 4
	for k,v in pairs(scales) do
		if v == scale then
			out = k
		end
	end
	return out
end

local judge = PREFSMAN:GetPreference("SortBySSRNormPercent") and 4 or GetTimingDifficulty()
local judge2 = judge
local score = SCOREMAN:GetMostRecentScore()
if not score then
	score = SCOREMAN:GetTempReplayScore()
end
local dvt = {}
local totalTaps = 0
local pss = STATSMAN:GetCurStageStats():GetPlayerStageStats()

local frameX = 20
local frameY = 140
local frameWidth = SCREEN_CENTER_X - 120


-- dont default to using custom windows and dont persist that state
-- custom windows are meant to be used as a thing you occasionally check, not the primary way to play the game
local usingCustomWindows = false

-- Keep the displayed grade in sync with the judge currently selected on the
-- evaluation screen.  score:GetWifeGrade() is the grade stored on the
-- original score and does not change when the replay is rescored.
local function gradeFromWifePercent(percent)
	-- Use the theme's authoritative Wife grade thresholds, including the
	-- lower tiers and the user's mid-grade preference.  The old local table
	-- skipped three tiers, which made the displayed grade too high.
	if percent < 50 then return "Grade_Failed" end
	return getWifeGradeTier(percent)
end

--ScoreBoard
local judges = {
	"TapNoteScore_W1",
	"TapNoteScore_W2",
	"TapNoteScore_W3",
	"TapNoteScore_W4",
	"TapNoteScore_W5",
	"TapNoteScore_Miss"
}

t[#t+1] = Def.ActorFrame {
	Name = "SongInfo",

	LoadFont("Common Large") .. {
		Name = "SongTitle",
		InitCommand = function(self)
			self:xy(SCREEN_CENTER_X, capWideScale(124, 150))
			self:zoom(0.25)
			self:maxwidth(capWideScale(250 / 0.25, 180 / 0.25))
		end,
		BeginCommand = function(self)
			self:queuecommand("Set")
		end,
		SetCommand = function(self)
			self:settext(GAMESTATE:GetCurrentSong():GetDisplayMainTitle())
		end,
	},
	LoadFont("Common Large") .. {
		Name = "SongArtist",
		InitCommand = function(self)
			self:xy(SCREEN_CENTER_X, capWideScale(139, 165))
			self:zoom(0.25)
			self:maxwidth(180 / 0.25)
		end,
		BeginCommand = function(self)
			self:queuecommand("Set")
		end,
		SetCommand = function(self)
			self:settext(GAMESTATE:GetCurrentSong():GetDisplayArtist())
		end,
	},
	LoadFont("Common Large") .. {
		Name = "RateString",
		InitCommand = function(self)
			self:xy(SCREEN_CENTER_X, capWideScale(154, 180))
			self:zoom(0.25)
			self:halign(0.5)
			self:queuecommand("Set")
		end,
		ScoreChangedMessageCommand = function(self)
			self:queuecommand("Set")
		end,
		SetCommand = function(self)
			local top = SCREENMAN:GetTopScreen()
			local rate
			if top:GetName() == "ScreenNetEvaluation" then
				rate = score:GetMusicRate()
			else
				rate = top:GetReplayRate()
				if not rate then rate = getCurRateValue() end
			end
			rate = notShit.round(rate,3)
			local ratestr = getRateString(rate)
			if ratestr == "1x" then
				self:settext("")
			else
				self:settext(ratestr)
			end
		end,
	},
}



t[#t+1] = LoadFont("Common Normal")..{
	InitCommand = function(self)
		self:xy(100,107)
		self:zoom(0.5)
		self:halign(1):valign(1)
	end,
	SetCommand = function(self)
		self:settext(getClearTypeText(clearType))
		self:diffuse(getClearTypeColor(clearType))
	end
}


-- a helper to get the radar value for a score and fall back to playerstagestats if that fails
local function gatherRadarValue(radar, score)
    local n = score:GetRadarValues():GetValue(radar)
    if n == -1 then
        return pss:GetRadarActual():GetValue(radar)
    end
    return n
end

local function getRescoreElements(score)
	local o = {}
	o["dvt"] = dvt
    o["totalHolds"] = pss:GetRadarPossible():GetValue("RadarCategory_Holds") + pss:GetRadarPossible():GetValue("RadarCategory_Rolls")
	o["holdsHit"] = gatherRadarValue("RadarCategory_Holds", score) + gatherRadarValue("RadarCategory_Rolls", score)
	o["holdsMissed"] = o["totalHolds"] - o["holdsHit"]
    o["minesHit"] = pss:GetRadarPossible():GetValue("RadarCategory_Mines") - gatherRadarValue("RadarCategory_Mines", score)
	o["totalTaps"] = notes
	return o
end
local lastSnapshot = nil

local function scoreBoard(pn, position)
	-- Re-fetch score and pss fresh - the file-scope references may be garbage collected userdata.
	pss = STATSMAN:GetCurStageStats():GetPlayerStageStats()
	score = SCOREMAN:GetMostRecentScore()
	if not score then score = SCOREMAN:GetTempReplayScore() end
	if not score and pss then score = pss:GetHighScore() end

	-- Re-add hsTable/index needed for scoreboard displays
	local hsTable = getScoreTable(pn, rate) or {}
	local index = 1
	if #hsTable > 0 and pss then
		local ok, idx = pcall(function() return getHighScoreIndex(hsTable, pss:GetHighScore()) end)
		if ok and idx then index = idx end
	end

	local dvtTmp = {}
	local tvt = {}
	dvt = {}
	tapNoteTypes = {}
	totalTaps = 0

	local function setupNewScoreData(scoreIn)
		local ok = pcall(function()
			local curScore = scoreIn
			if not curScore and pss then curScore = pss:GetHighScore() end

			local replay = REPLAYS:GetActiveReplay()
			local loaded = false
			if replay then
				local ok1, rOffset = pcall(function() return replay:GetOffsetVector() end)
				local ok2, rType = pcall(function() return replay:GetTapNoteTypeVector() end)
				if ok1 and ok2 and rOffset and rType then
					dvtTmp = rOffset
					tvt = rType
					loaded = true
				end
			end
			
			if not loaded and curScore then
				local ok1, sOffset = pcall(function() return curScore:GetOffsetVector() end)
				local ok2, sType = pcall(function() return curScore:GetTapNoteTypeVector() end)
				if ok1 and sOffset then dvtTmp = sOffset end
				if ok2 and sType then tvt = sType end
			end

			if (not dvtTmp or #dvtTmp == 0) and pss then
				local ok1, pOffset = pcall(function() return pss:GetOffsetVector() end)
				local ok2, pType = pcall(function() return pss:GetTapNoteTypeVector() end)
				if ok1 and pOffset then dvtTmp = pOffset end
				if ok2 and pType then tvt = pType end
			end

			if not dvtTmp then dvtTmp = {} end
			if not tvt then tvt = {} end

			-- filter out non taps from the deviation list
			if tvt ~= nil and #tvt > 0 then
				dvt = {}
				tapNoteTypes = {}
				for i, d in ipairs(dvtTmp) do
					local ty = tvt[i]
					if ty == "TapNoteType_Tap" or ty == "TapNoteType_HoldHead" or ty == "TapNoteType_Lift" then
						dvt[#dvt+1] = d
						tapNoteTypes[#tapNoteTypes+1] = ty
					end
				end
			else
				dvt = dvtTmp
				tapNoteTypes = {}
			end

			if curScore then
				totalTaps = 0
				for k, v in ipairs(judges) do
					totalTaps = totalTaps + curScore:GetTapNoteScore(v)
				end
			elseif pss then
				totalTaps = pss:GetTotalTaps() or 0
			end
		end)
		if not ok then
			if not dvt or type(dvt) ~= "table" then dvt = {} end
		end
	end
	setupNewScoreData(score)

	-- we removed j1-3 so uhhh this stops things lazily
	local function clampJudge()
		if judge < 4 then judge = 4 end
		if judge > 9 then judge = 9 end
	end
	clampJudge()

	local t = Def.ActorFrame {
		Name = "ScoreDisplay",
		BeginCommand = function(self)
			if position == 1 then
				self:x(SCREEN_WIDTH - (frameX * 2) - frameWidth)
			end
			if PREFSMAN:GetPreference("SortBySSRNormPercent") then
				judge = 4
				judge2 = judge
				-- you ever hack something so hard?
				aboutToForceWindowSettings = true
				MESSAGEMAN:Broadcast("ForceWindow", {judge=4})
				MESSAGEMAN:Broadcast("RecalculateGraphs", {judge=4})
			else
				judge = scaleToJudge(SCREENMAN:GetTopScreen():GetReplayJudge())
				clampJudge()
				judge2 = judge
				MESSAGEMAN:Broadcast("ForceWindow", {judge=judge})
				MESSAGEMAN:Broadcast("RecalculateGraphs", {judge=judge})
			end
		end,
		ChangeScoreCommand = function(self, params)
			if params.score then
				score = params.score
				if usingCustomWindows then
					-- this is done very carefully to rescore a newly selected score once for wife3 and once for custom rescoring
					unloadCustomWindowConfig()
					usingCustomWindows = false
					setupNewScoreData(score)
					MESSAGEMAN:Broadcast("ScoreChanged")
					usingCustomWindows = true
					loadCurrentCustomWindowConfig()
					setupNewScoreData(score)
				else
					setupNewScoreData(score)
				end
			end

			if usingCustomWindows then
				lastSnapshot = REPLAYS:GetActiveReplay():GetLastReplaySnapshot()
				self:playcommand("MoveCustomWindowIndex", {direction = 0})
			else
				MESSAGEMAN:Broadcast("ScoreChanged")
			end
		end,
		UpdateNetEvalStatsMessageCommand = function(self)
			local s = SCREENMAN:GetTopScreen():GetHighScore()
			if s then
				score = s
			end
			local dvtTmp = score:GetOffsetVector()
			local tvt = score:GetTapNoteTypeVector()
			-- if available, filter out non taps from the deviation list
			-- (hitting mines directly without filtering would make them appear here)
			if tvt ~= nil and #tvt > 0 then
				dvt = {}
				tapNoteTypes = {}
				for i, d in ipairs(dvtTmp) do
					local ty = tvt[i]
					if ty == "TapNoteType_Tap" or ty == "TapNoteType_HoldHead" or ty == "TapNoteType_Lift" then
						dvt[#dvt+1] = d
						tapNoteTypes[#tapNoteTypes+1] = ty
					end
				end
			else
				dvt = dvtTmp
				tapNoteTypes = {}
			end
			totalTaps = 0
			for k, v in ipairs(judges) do
				totalTaps = totalTaps + score:GetTapNoteScore(v)
			end
			MESSAGEMAN:Broadcast("ScoreChanged")
		end,

		Def.Quad {
			Name = "DisplayBG",
			InitCommand = function(self)
				self:xy(frameX - 5, frameY + 5)
				self:zoomto(frameWidth + 10, 217)
				self:halign(0):valign(0)
				self:diffuse(color("#111111aa"))
			end,
		},
		Def.ActorFrame {
			Name = "CustomScoringDisplay",
			InitCommand = function(self)
				self:xy(frameX - 5, frameY + 5)
				self:visible(usingCustomWindows)
			end,
			ToggleCustomWindowsMessageCommand = function(self)
				if inMulti then return end
				usingCustomWindows = not usingCustomWindows

				self:visible(usingCustomWindows)
				if not usingCustomWindows then
					unloadCustomWindowConfig()
					MESSAGEMAN:Broadcast("UnloadedCustomWindow")
					MESSAGEMAN:Broadcast("RecalculateGraphs", {judge=judge})
					self:GetParent():playcommand("ChangeScore", {score = score})
					MESSAGEMAN:Broadcast("SetFromDisplay", {score = score})
					MESSAGEMAN:Broadcast("ForceWindow", {judge=judge})
				else
					loadCurrentCustomWindowConfig()
					MESSAGEMAN:Broadcast("RecalculateGraphs", {judge=judge})
					lastSnapshot = REPLAYS:GetActiveReplay():GetLastReplaySnapshot()
					self:playcommand("Set")
					MESSAGEMAN:Broadcast("LoadedCustomWindow")
				end
			end,
			EndCommand = function(self)
				unloadCustomWindowConfig()
			end,
			MoveCustomWindowIndexMessageCommand = function(self, params)
				if not usingCustomWindows then return end
				moveCustomWindowConfigIndex(params.direction)
				loadCurrentCustomWindowConfig()
				MESSAGEMAN:Broadcast("RecalculateGraphs", {judge=judge})
				lastSnapshot = REPLAYS:GetActiveReplay():GetLastReplaySnapshot()
				self:playcommand("Set")
				MESSAGEMAN:Broadcast("LoadedCustomWindow")
			end,
			CodeMessageCommand = function(self, params)
				if inMulti then return end
				if params.Name == "Coin" then
					self:playcommand("ToggleCustomWindows")
				end
				if not usingCustomWindows then return end
				if params.Name == "PrevJudge" then
					MESSAGEMAN:Broadcast("MoveCustomWindowIndex", {direction=-1})
				elseif params.Name == "NextJudge" then
					MESSAGEMAN:Broadcast("MoveCustomWindowIndex", {direction=1})
				end
			end,

			UIElements.QuadButton(1, 1) .. {
				Name = "BG",
				InitCommand = function(self)
					self:zoomto(capWideScale(get43size(235),235), 25)
					self:halign(0):valign(1)
					self:diffuse(color("#111111aa"))
				end,
				MouseClickCommand = function(self, params)
					if self:IsVisible() and usingCustomWindows then
						if params.event ~= "DeviceButton_left mouse button" then
							moveCustomWindowConfigIndex(1)
						else
							moveCustomWindowConfigIndex(-1)
						end
						loadCurrentCustomWindowConfig()
						MESSAGEMAN:Broadcast("RecalculateGraphs", {judge=judge})
						lastSnapshot = REPLAYS:GetActiveReplay():GetLastReplaySnapshot()
						self:GetParent():playcommand("Set")
						MESSAGEMAN:Broadcast("LoadedCustomWindow")
					end
				end,
			},
			LoadFont("Common Large") .. {
				Name = "CustomPercent",
				InitCommand = function(self)
					self:xy(8, -4)
					self:zoom(0.45)
					self:halign(0):valign(1)
					self:maxwidth(capWideScale(320, 500))
				end,
				SetCommand = function(self)
					self:diffuse(getGradeColor(score:GetWifeGrade()))
					-- 2 billion should be the last noterow always. just interested in the final score.
					local wife = lastSnapshot:GetWifePercent() * 100
					if wife >= 99.9 then
						self:settextf(
							"%05.4f%% (%s)",
							notShit.floor(wife, 4), getCurrentCustomWindowConfigName()
						)
					else
						self:settextf(
							"%05.2f%% (%s)",
							notShit.floor(wife, 2), getCurrentCustomWindowConfigName()
						)
					end
				end,
			},
		},
		LoadFont("Common Large") .. {
			Name = "MSDDisplay",
			InitCommand = function(self)
				self:xy(frameX +2, frameY +32)
				self:zoom(0.5)
				self:halign(0):valign(0)
				self:maxwidth(500)
			end,
			BeginCommand = function(self)
				self:queuecommand("Set")
			end,
			ScoreChangedMessageCommand = function(self)
				self:queuecommand("Set")
			end,
			SetCommand = function(self)
				local top = SCREENMAN:GetTopScreen()
				local rate
				if top:GetName() == "ScreenNetEvaluation" then
					rate = score:GetMusicRate()
				else
					rate = top:GetReplayRate()
					if not rate then rate = getCurRateValue() end
				end
				rate = notShit.round(rate,3)
				local meter = GAMESTATE:GetCurrentSteps():GetMSD(rate, 1)
				if meter < 10 then
					self:settextf("%4.2f", meter)
				else
					self:settextf("%5.2f", meter)
				end
				self:diffuse(getMSDColor(meter))
			end,
		},
		LoadFont("Common Large") .. {
			Name = "SSRDisplay",
			InitCommand = function(self)
				self:xy(frameWidth + frameX -155, frameY + 32)
				self:zoom(0.5)
				self:halign(1):valign(0)
				self:maxwidth(200)
			end,
			BeginCommand = function(self)
				self:queuecommand("Set")
			end,
			ScoreChangedMessageCommand = function(self)
				self:queuecommand("Set")
			end,
			SetCommand = function(self)
				local meter = score:GetSkillsetSSR("Overall")
				self:settextf("%5.2f", meter)
				self:diffuse(getMSDColor(meter))
			end,
		},
		LoadFont("Common Large") .. {
			Name = "DifficultyName",
			InitCommand = function(self)
				self:xy(frameWidth + frameX - 3, frameY + 32)
				self:zoom(0.5)
				self:halign(1):valign(0)
				self:maxwidth(200)
			end,
			BeginCommand = function(self)
				self:queuecommand("Set")
			end,
			SetCommand = function(self)
				local steps = GAMESTATE:GetCurrentSteps()
				local diff = getDifficulty(steps:GetDifficulty())
				self:settextf(getShortDifficulty(diff))
				self:diffuse(getDifficultyColor(GetCustomDifficulty(steps:GetStepsType(), steps:GetDifficulty())))
			end,
		},
		Def.ActorFrame {
			Name = "WifeDisplay",
			ForceWindowMessageCommand = function(self, params)
				self:playcommand("Set")
			end,
			UIElements.QuadButton(1, 1) .. {
				Name = "MouseHoverBG",
				InitCommand = function(self)
					self:xy(frameX + 3, frameY + 9)
					self:zoomto(capWideScale(320,490)/2.2,20)
					self:halign(0):valign(0)
					self:diffusealpha(0)
				end,
				MouseOverCommand = function(self)
					if self:IsVisible() then
						self:GetParent():GetChild("NormalText"):visible(false)
						self:GetParent():GetChild("LongerText"):visible(true)
					end
				end,
				MouseOutCommand = function(self)
					if self:IsVisible() then
						self:GetParent():GetChild("NormalText"):visible(true)
						self:GetParent():GetChild("LongerText"):visible(false)
					end
				end,
				MouseClickCommand = function(self)
					if inMulti then return end
					if self:IsVisible() then
						MESSAGEMAN:Broadcast("ToggleCustomWindows")
					end
				end,
			},
			LoadFont("Common Large") .. {
				Name = "NormalText",
				InitCommand = function(self)
					self:xy(frameX + 3, frameY + 9)
					self:zoom(0.45)
					self:halign(0):valign(0)
					self:maxwidth(capWideScale(320, 500))
					self:visible(true)
				end,
				BeginCommand = function(self)
					self:queuecommand("Set")
				end,
				SetCommand = function(self)
					local wv = score:GetWifeVers()
					local js = judge ~= 9 and judge or "ustice"
					local rescoretable = getRescoreElements(score)
					local rescorepercent = getRescoredWife3Judge(3, judge, rescoretable)
					wv = 3 -- this should really only be applicable if we can convert the score
					local ws = "Wife" .. wv .. " J"
					self:diffuse(color("#888888"))
					self:settextf(
						"%05.2f%% (%s)",
						notShit.floor(rescorepercent, 2), ws .. js
					)
				end,
				ScoreChangedMessageCommand = function(self)
					self:queuecommand("Set")
				end,
				CodeMessageCommand = function(self, params)
					if usingCustomWindows then
						return
					end

					local rescoretable = getRescoreElements(score)
					local rescorepercent = 0
					local ws = "Wife3" .. " J"
					if params.Name == "PrevJudge" and judge > 4 then
						judge = judge - 1
						clampJudge()
						rescorepercent = getRescoredWife3Judge(3, judge, rescoretable)
						self:settextf(
							"%05.2f%% (%s)", notShit.floor(rescorepercent, 2), ws .. judge
						)
						MESSAGEMAN:Broadcast("RecalculateGraphs", {judge = judge})
					elseif params.Name == "NextJudge" and judge < 9 then
						judge = judge + 1
						clampJudge()
						rescorepercent = getRescoredWife3Judge(3, judge, rescoretable)
						local js = judge ~= 9 and judge or "ustice"
							self:settextf(
								"%05.2f%% (%s)", notShit.floor(rescorepercent, 2), ws .. js
						)
						MESSAGEMAN:Broadcast("RecalculateGraphs", {judge = judge})
					end
					if params.Name == "ResetJudge" then
						judge = GetTimingDifficulty()
						clampJudge()
						self:playcommand("Set")
						MESSAGEMAN:Broadcast("RecalculateGraphs", {judge = judge})
					end
				end,
			},
			LoadFont("Common Large") .. {
				Name = "Grade",
				InitCommand = function(self)
					self:halign(1):valign(1)
					self:xy(frameX +301,frameY +26)
					self:zoom(0.5)
					-- allow 1/4 of the area (opposite of the title maxwidth)
					self:settext(getGradeStrings(score:GetWifeGrade()))
					self:diffuse(getGradeColor(score:GetWifeGrade()))
				end,
				ScoreChangedMessageCommand = function(self)
					self:queuecommand("Set")
				end,
				SetCommand = function(self)
					if not score then return end
					local ok, grade = pcall(function()
						if usingCustomWindows then
							return score:GetWifeGrade()
						end
						return gradeFromWifePercent(getRescoredWife3Judge(3, judge, getRescoreElements(score)))
					end)
					if ok and grade then
						self:settext(getGradeStrings(grade))
						self:diffuse(getGradeColor(grade))
					end
				end,
				CodeMessageCommand = function(self, params)
					if usingCustomWindows then return end
					if params.Name == "PrevJudge" or params.Name == "NextJudge" or params.Name == "ResetJudge" then
						local rescoretable = getRescoreElements(score)
						local rescorepercent = getRescoredWife3Judge(3, judge, rescoretable)
						local grade = gradeFromWifePercent(rescorepercent)
						self:settext(getGradeStrings(grade))
						self:diffuse(getGradeColor(grade))
					end
				end,
			},
			LoadFont("Common Large") .. {
				Name = "Scorelabel",
				InitCommand = function(self)
					self:xy(frameWidth + frameX -136, frameY *2 +49)
					self:zoom(0.25)
					self:halign(0)
					self:settextf("Score")
				end,
			},
			LoadFont("Common Large") .. {
				Name = "Permil",
				InitCommand = function(self)
					self:xy(frameWidth + frameX +1, frameY *2 +63)
					self:zoom(0.2)
					self:halign(1)
					self:settextf("/ 1000000")
				end,
			},
			LoadFont("Common Large") .. {
				Name = "Scorequestionmark",
				InitCommand = function(self)
					self:xy(frameWidth + frameX +3, frameY *2 +42)
					self:zoom(0.35)
					self:halign(1):valign(0)
				end,
				BeginCommand = function(self)
					self:queuecommand("Set")
				end,
				ScoreChangedMessageCommand = function(self)
					self:queuecommand("Set")
				end,
				SetCommand = function(self)
					if not score then
						self:settextf("%06d", 0)
						return
					end

					-- osu!mania ScoreV1 formula.
					-- Keep these values in the same units as the wiki: a MAX is 320
					-- base points and 32 bonus points, with each half worth 500,000.
					local maxScore = 1000000
					local baseScoreWeight = 0.5
					local bonusScoreWeight = 0.5
					
					-- Extract hit counts (for tap notes)
					local w1 = score:GetTapNoteScore("TapNoteScore_W1")
					local w2 = score:GetTapNoteScore("TapNoteScore_W2")
					local w3 = score:GetTapNoteScore("TapNoteScore_W3")
					local w4 = score:GetTapNoteScore("TapNoteScore_W4")
					local w5 = score:GetTapNoteScore("TapNoteScore_W5")
					local miss = score:GetTapNoteScore("TapNoteScore_Miss")
					local letGos = score:GetHoldNoteScore("HoldNoteScore_LetGo")
					local helds = score:GetHoldNoteScore("HoldNoteScore_Held")
					
					-- osu!mania treats holds as an additional judgment at the tail
					local totalTapHits = notes
					local actualTaps = w1 + w2 + w3 + w4 + w5 + miss
					local unaccountedTaps = totalTapHits - actualTaps
					if unaccountedTaps < 0 then unaccountedTaps = 0 end

					local totalHoldTails = letGos + helds
					if pss then
						totalHoldTails = pss:GetRadarPossible():GetValue("RadarCategory_Holds") + pss:GetRadarPossible():GetValue("RadarCategory_Rolls")
					end
					
					local unaccountedTails = totalHoldTails - (letGos + helds)
					if unaccountedTails < 0 then unaccountedTails = 0 end
					
					local totalNotes = totalTapHits + totalHoldTails
					if totalNotes == 0 then totalNotes = 1 end

					local trueMisses = miss + letGos + unaccountedTaps + unaccountedTails

					-- 1. Base Score calculation
					-- using the formula BaseScore = (MaxScore * 0.5 / TotalNotes) * (HitValue / 320)
					local totalBaseValue = (w1 * 320) + (w2 * 300) + (w3 * 200) + (w4 * 100) + (w5 * 50) + (helds * 320)
					local baseScoreTotal = (maxScore * baseScoreWeight / totalNotes) * (totalBaseValue / 320)

					-- 2. Bonus Score calculation
					-- Uses exact chronologic replay data via Snapshots to natively locate Misses
					local simulatedTotalBonusValue = 0
					local currentBonus = 100
					local prevMisses = 0

					local usedFallback = false
					local calculatedFromOffsets = false

					-- Rebuild the bonus stream from the replay offsets.  The replay
					-- vector is already chronological, so this avoids reconstructing
					-- the score from aggregate judgment counts or snapshots.
					local function addScoreV1Judgment(hitValue, hitBonusValue, hitBonus, hitPunishment)
						simulatedTotalBonusValue = simulatedTotalBonusValue + hitBonusValue * math.sqrt(currentBonus) / 320
						currentBonus = math.max(0, math.min(100, currentBonus + hitBonus - hitPunishment))
					end
					local function judgmentFromOffset(offset)
						local scale = PREFSMAN:GetPreference("TimingWindowScale")
						-- Replay offset vectors are milliseconds; timing-window
						-- preferences are expressed in seconds.
						local absoluteOffset = math.abs(offset or math.huge) / 1000
						if absoluteOffset <= scale * PREFSMAN:GetPreference("TimingWindowSecondsW1") then return 320, 32, 2 end
						if absoluteOffset <= scale * PREFSMAN:GetPreference("TimingWindowSecondsW2") then return 300, 32, 1 end
						if absoluteOffset <= scale * PREFSMAN:GetPreference("TimingWindowSecondsW3") then return 200, 16, -8 end
						if absoluteOffset <= scale * PREFSMAN:GetPreference("TimingWindowSecondsW4") then return 100, 8, -24 end
						if absoluteOffset <= math.max(scale * PREFSMAN:GetPreference("TimingWindowSecondsW5"), 0.180) then return 50, 4, -44 end
						return 0, 0, -10000
					end
					local replay = REPLAYS:GetActiveReplay()
					if dvt and #dvt > 0 and tapNoteTypes and #tapNoteTypes == #dvt then
						for i, offset in ipairs(dvt) do
							local hitValue, hitBonusValue, hitBonus = judgmentFromOffset(offset)
							if hitValue == 0 then
								currentBonus = 0
							else
								addScoreV1Judgment(hitValue, hitBonusValue, hitBonus, 0)
							end
						end
						-- Offset vectors contain hit notes; misses have no offset.
						-- Apply their zero-bonus/infinite-punishment transition after
						-- the known events so the aggregate count remains exact.
						local offsetMisses = 0
						for i, offset in ipairs(dvt) do
							if judgmentFromOffset(offset) == 0 then offsetMisses = offsetMisses + 1 end
						end
						local missingMisses = math.max(0, trueMisses - offsetMisses)
						for i = 1, helds do
							addScoreV1Judgment(320, 32, 2, 0)
						end
						for i = 1, missingMisses do currentBonus = 0 end
						calculatedFromOffsets = true
					end
					if false and replay then
						local ok, dvt = pcall(function() return replay:GetOffsetVector() end)
						local ok2, nrt = pcall(function() return replay:GetNoteRowVector() end)
						if ok and ok2 and dvt and nrt and #dvt > 0 and #nrt == #dvt then
							
							local ts = ms.JudgeScalers[PREFSMAN:GetPreference("TimingWindowScale")]

							local prevW1, prevW2, prevW3, prevW4, prevW5 = 0, 0, 0, 0, 0
							local lastRow = -1

							for i = 1, #nrt do
								local row = nrt[i]
								if row ~= lastRow then
									local snap = replay:GetReplaySnapshotForNoterow(row)
									if snap then
										local jdg = snap:GetJudgments()
										local curW1 = jdg["W1"] or 0
										local curW2 = jdg["W2"] or 0
										local curW3 = jdg["W3"] or 0
										local curW4 = jdg["W4"] or 0
										local curW5 = jdg["W5"] or 0
										local curMiss = jdg["Miss"] or 0
										
										-- Chronologically process Misses first to drop score early
										local newMisses = curMiss - prevMisses
										if newMisses > 0 then
											for m = 1, newMisses do
												currentBonus = 0
											end
											prevMisses = curMiss
										end
										
										-- Process W1
										local newW1 = curW1 - prevW1
										if newW1 > 0 then
											for n = 1, newW1 do
												simulatedTotalBonusValue = simulatedTotalBonusValue + (32 * math.sqrt(currentBonus) / 320)
												currentBonus = currentBonus + 2
												if currentBonus > 100 then currentBonus = 100 end
											end
											prevW1 = curW1
										end
										
										-- Process W2
										local newW2 = curW2 - prevW2
										if newW2 > 0 then
											for n = 1, newW2 do
												simulatedTotalBonusValue = simulatedTotalBonusValue + (32 * math.sqrt(currentBonus) / 320)
												currentBonus = currentBonus + 1
												if currentBonus > 100 then currentBonus = 100 end
											end
											prevW2 = curW2
										end
										
										-- Process W3
										local newW3 = curW3 - prevW3
										if newW3 > 0 then
											for n = 1, newW3 do
												simulatedTotalBonusValue = simulatedTotalBonusValue + (16 * math.sqrt(currentBonus) / 320)
												currentBonus = currentBonus - 8
												if currentBonus < 0 then currentBonus = 0 end
											end
											prevW3 = curW3
										end
										
										-- Process W4
										local newW4 = curW4 - prevW4
										if newW4 > 0 then
											for n = 1, newW4 do
												simulatedTotalBonusValue = simulatedTotalBonusValue + (8 * math.sqrt(currentBonus) / 320)
												currentBonus = currentBonus - 24
												if currentBonus < 0 then currentBonus = 0 end
											end
											prevW4 = curW4
										end
										
										-- Process W5
										local newW5 = curW5 - prevW5
										if newW5 > 0 then
											for n = 1, newW5 do
												simulatedTotalBonusValue = simulatedTotalBonusValue + (4 * math.sqrt(currentBonus) / 320)
												currentBonus = currentBonus - 44
												if currentBonus < 0 then currentBonus = 0 end
											end
											prevW5 = curW5
										end

										lastRow = row
									end
								end
							end
							
							-- Account for misses after the final hit or LetGos
							local remainingMisses = miss - prevMisses
							if remainingMisses < 0 then remainingMisses = 0 end
							local totalEndDrops = remainingMisses + letGos + unaccountedTaps + unaccountedTails
							for m = 1, totalEndDrops do
								currentBonus = 0
							end
							
							-- Assume Held holds granted max points evenly (since they don't break combo)
							for h = 1, helds do
								simulatedTotalBonusValue = simulatedTotalBonusValue + (32 * math.sqrt(currentBonus) / 320)
								currentBonus = currentBonus + 2
								if currentBonus > 100 then currentBonus = 100 end
							end

						else
							usedFallback = true
						end
					else
						usedFallback = not calculatedFromOffsets
					end
					
					if usedFallback or not calculatedFromOffsets then
						-- Fallback generic simulation if no replay was found
						local w_counts = {w1 + helds, w2, w3, w4, w5, trueMisses}
						local orig_counts = {w1 + helds, w2, w3, w4, w5, trueMisses}
						local w_vals = {
							{32, 2, 0}, -- W1 / Held
							{32, 1, 0}, -- W2
							{16, 0, 8}, -- W3
							{8, 0, 24}, -- W4
							{4, 0, 44}, -- W5
							{0, 0, 10000} -- Miss / LetGo / Unaccounted
						}
						
						local totalPool = 0
						for i=1, 6 do totalPool = totalPool + orig_counts[i] end
						if totalPool == 0 then totalPool = 1 end

						local accumulators = {0,0,0,0,0,0}
						
						for i = 1, totalPool do
							local picked = 0
							local maxAccum = -1
							for b = 1, 6 do
								if w_counts[b] > 0 then
									accumulators[b] = accumulators[b] + orig_counts[b]
									if accumulators[b] > maxAccum then
										maxAccum = accumulators[b]
										picked = b
									end
								end
							end
							
							if picked > 0 then
								local hitBonusValue = w_vals[picked][1]
								local hitBonus = w_vals[picked][2]
								local hitPunishment = w_vals[picked][3]
								
								simulatedTotalBonusValue = simulatedTotalBonusValue + (hitBonusValue * math.sqrt(currentBonus) / 320)
								currentBonus = currentBonus + hitBonus - hitPunishment
								if currentBonus < 0 then currentBonus = 0 end
								if currentBonus > 100 then currentBonus = 100 end
								
								accumulators[picked] = accumulators[picked] - totalPool
								w_counts[picked] = w_counts[picked] - 1
							end
						end
					end

					local bonusScoreTotal = (maxScore * bonusScoreWeight / totalNotes) * simulatedTotalBonusValue

					-- 3. Final Score
					local finalScoreV1 = baseScoreTotal + bonusScoreTotal
					-- ScoreV1 is displayed as an integer. Clamp tiny floating-point
					-- errors so a full-combo MAX is still shown as exactly 1,000,000.
					local displayedScoreV1 = math.floor(finalScoreV1 + 0.5)
					if displayedScoreV1 < 0 then displayedScoreV1 = 0 end
					if displayedScoreV1 > maxScore then displayedScoreV1 = maxScore end

					self:settextf("%06d", displayedScoreV1)
					
					if displayedScoreV1 == maxScore then
						self:diffuseshift()
						self:effectcolor1(0.5,1,1,1)
						self:effectcolor2(1,1,1,1)
						self:effectperiod(2.5)
					elseif displayedScoreV1 >= 950000 then
						self:diffuseshift()
						self:effectcolor1(1,1,0.45,1)
						self:effectcolor2(1,1,1,1)
						self:effectperiod(2.5)
					elseif displayedScoreV1 >= 900000 then
						self:diffuseshift()
						self:effectcolor1(0.5,1,0.55,1)
						self:effectcolor2(1,1,1,1)
						self:effectperiod(2.5)
					elseif displayedScoreV1 <= 600000 then
						self:diffuseshift()
						self:effectcolor1(1,0,0,1)
						self:effectcolor2(1,1,1,1)
						self:effectperiod(2.5)
					else
						self:diffuse(color("#FFFFFF"))
					end
				end
			},
			LoadFont("Common Large") .. {
				Name = "WifeDPScorelabel",
				InitCommand = function(self)
					self:xy(frameWidth + frameX -137, frameY *2 +14)
					self:zoom(0.25)
					self:halign(0)
					self:settextf("Wife3 DP")
				end,
			},
			LoadFont("Common Large") .. {
				Name = "maxwifedp",
				InitCommand = function(self)
					local maxScorewife = notes *2
					self:xy(frameWidth + frameX +2, frameY *2 +27)
					self:zoom(0.2)
					self:halign(1)
					self:settextf("/%s",maxScorewife)
				end,
			},
			LoadFont("Common Large") .. {
				Name = "WifeDPScorequestionmark",
				InitCommand = function(self)
					self:xy(frameWidth + frameX +3, frameY *2.05)
					self:zoom(0.35):maxwidth(160)
					self:halign(1):valign(0)
				end,
				BeginCommand = function(self)
					self:queuecommand("Set")
				end,
				ScoreChangedMessageCommand = function(self)
					self:queuecommand("Set")
				end,
				SetCommand = function(self)
					if not score then self:settext("") return end
					
					-- To get the actual DP given for this run considering the rest as misses:
					local ok, result = pcall(function()
						local rescoretable = getRescoreElements(score)
						-- getRescoredWife3Judge returns the percentage out of 100
						local rescorepercent = getRescoredWife3Judge(3, judge, rescoretable)
						-- DP is that percent of max DP
						return rescorepercent / 100 * (notes * 2)
					end)
					
					if ok and result then
						self:settextf("%.2f", result)
					else
						self:settext("")
					end
					self:diffuse(color("#FFFFFF")) 
				end,
				ForceWindowMessageCommand = function(self)
					self:queuecommand("Set")
				end,
				CodeMessageCommand = function(self, params)
					if not usingCustomWindows and (params.Name == "PrevJudge" or params.Name == "NextJudge" or params.Name == "ResetJudge") then
						self:queuecommand("Set")
					end
				end
					},
			LoadFont("Common Large") .. {
				Name = "DPScorelabel",
				InitCommand = function(self)
					self:xy(frameWidth + frameX -137, frameY *2 -16)
					self:zoom(0.25)
					self:halign(0)
					self:settextf("DP Score")
				end,
			},
			LoadFont("Common Large") .. {
				Name = "max",
				InitCommand = function(self)
					local maxScore = notes *2
					self:xy(frameWidth + frameX +2, frameY *2 -2)
					self:zoom(0.2)
					self:halign(1)
					self:settextf("/%s",maxScore)
				end,
			},
			LoadFont("Common Large") .. {
				Name = "DPScorequestionmark",
				InitCommand = function(self)
					self:xy(frameWidth + frameX +3, frameY *1.85 -2)
					self:zoom(0.35)
					self:halign(1):valign(0)
				end,
				BeginCommand = function(self)
					self:queuecommand("Set")
				end,
				ScoreChangedMessageCommand = function(self)
					self:queuecommand("Set")
				end,
				ForceWindowMessageCommand = function(self)
					self:queuecommand("Set")
				end,
				CodeMessageCommand = function(self, params)
					if not usingCustomWindows and (params.Name == "PrevJudge" or params.Name == "NextJudge" or params.Name == "ResetJudge") then
						self:queuecommand("Set")
					end
				end,
				SetCommand = function(self)
					if not score then self:settext("") return end
					local dpw1 = 2
					local dpw2 = 2
					local dpw3 = 1
					local dpw4 = 0
					local dpw5 = -4
					local dpmiss = -8
					local dpscore = dpw1*getRescoredJudge(dvt, judge, 1)+dpw2*getRescoredJudge(dvt, judge, 2)+dpw3*getRescoredJudge(dvt, judge, 3)+dpw4*getRescoredJudge(dvt, judge, 4)+dpw5*getRescoredJudge(dvt, judge, 5)+dpmiss*getRescoredJudge(dvt, judge, 6)
					self:settextf("%s",dpscore)
						if dpscore == notes *2 then
							self:diffuseshift()
							self:effectcolor1(1,1,0.45,1)
							self:effectcolor2(1,1,1,1)
							self:effectperiod(2.5)
						else
						self:diffuse(color("#FFFFFF"))
				end
			end
			},

			LoadFont("Common Large") ..	{-- high precision rollover
				Name = "LongerText",
				InitCommand = function(self)
					self:xy(frameX + 3, frameY + 9)
					self:zoom(0.45)
					self:halign(0):valign(0)
					self:maxwidth(capWideScale(320, 500))
					self:visible(false)
				end,
				BeginCommand = function(self)
					self:queuecommand("Set")
				end,
				SetCommand = function(self)
					local wv = score:GetWifeVers()
					local js = judge ~= 9 and judge or "ustice"
					local rescoretable = getRescoreElements(score)
					local rescorepercent = getRescoredWife3Judge(3, judge, rescoretable)
					wv = 3 -- this should really only be applicable if we can convert the score
					local ws = "Wife" .. wv .. " J"
					self:diffuse(getGradeColor(score:GetWifeGrade()))
					self:settextf(
						"%05.4f%% (%s)",
						notShit.floor(rescorepercent, 4), ws .. js
					)
				end,
				ScoreChangedMessageCommand = function(self)
					self:queuecommand("Set")
				end,
				CodeMessageCommand = function(self, params)
					if usingCustomWindows then
						return
					end

					local rescoretable = getRescoreElements(score)
					local rescorepercent = 0
					local wv = score:GetWifeVers()
					local ws = "Wife3" .. " J"
					if params.Name == "PrevJudge" and judge2 > 4 then
						judge2 = judge2 - 1
						rescorepercent = getRescoredWife3Judge(3, judge2, rescoretable)
						self:settextf(
							"%05.4f%% (%s)", notShit.floor(rescorepercent, 4), ws .. judge2
						)
					elseif params.Name == "NextJudge" and judge2 < 9 then
						judge2 = judge2 + 1
						rescorepercent = getRescoredWife3Judge(3, judge2, rescoretable)
						local js = judge2 ~= 9 and judge2 or "ustice"
						self:settextf(
						"%05.4f%% (%s)", notShit.floor(rescorepercent, 4), ws .. js
					)
					end
					if params.Name == "ResetJudge" then
						judge2 = GetTimingDifficulty()
						self:playcommand("Set")
					end
				end,
			},
		},
		LoadFont("Common Normal") .. {
			Name = "ModString",
			InitCommand = function(self)
				self:xy(frameX + 2.4, frameY + 214)
				self:zoom(0.40)
				self:halign(0)
				self:maxwidth(frameWidth / 0.41)
			end,
			BeginCommand = function(self)
				self:queuecommand("Set")
			end,
			SetCommand = function(self)
				local mstring = GAMESTATE:GetPlayerState():GetPlayerOptionsString("ModsLevel_Current")
				local ss = SCREENMAN:GetTopScreen():GetStageStats()
				if not ss:GetLivePlay() then
					mstring = SCREENMAN:GetTopScreen():GetReplayModifiers()
				end
				self:settext(getModifierTranslations(mstring))
			end,
			ScoreChangedMessageCommand = function(self)
				local mstring = score:GetModifiers()
				self:settext(getModifierTranslations(mstring))
			end,
		},
		LoadFont("Common Large") .. {
			Name = "ChordCohesionIndicator",
			InitCommand = function(self)
				self:xy(frameWidth +440, frameY -16)
				self:zoom(0.25)
				self:halign(0.5)
				self:maxwidth(capWideScale(get43size(100), 160)/0.25)
				self:settext(translated_info["CCOn"])
				self:visible(false)
				self:diffuseshift()
			self:effectcolor1(1,0,0,1)
			self:effectcolor2(0,0,0,0)
			self:effectperiod(1.5)

			end,
			BeginCommand = function(self)
				self:queuecommand("Set")
			end,
			ScoreChangedMessageCommand = function(self)
				self:queuecommand("Set")
			end,
			SetCommand = function(self)
				if score:GetChordCohesion() then
					self:visible(true)
				else
					self:visible(false)
				end
			end,
		},
	}

	-- Timing/Judge Difficulty
t[#t+1] = LoadFont("Common Normal")..{
	InitCommand = function(self)
		self:xy(25,200)
		self:zoom(0.4)
		self:halign(0)
		self:diffuse(color("#FFFFFF")):diffusealpha(0.8)
		self:queuecommand("Set")
	end,
	SetCommand = function(self)
		self:settextf("Timing Difficulty: %d",judge)
	end,
	SetJudgeCommand = function(self)
		self:queuecommand("Set")
	end,
	ResetJudgeCommand = function(self)
		self:queuecommand("Set")
	end
}

-- Life Difficulty
t[#t+1] = LoadFont("Common Normal")..{
	InitCommand = function(self)
		self:xy(38,211)
		self:zoom(0.4)
		self:halign(0)
		self:diffuse(color("#FFFFFF")):diffusealpha(0.8)
		self:settextf("Life Difficulty: %d",GetLifeDifficulty())
	end
}
	local function judgmentBar(judgmentIndex, judgmentName)
		local t = Def.ActorFrame {

			LoadFont("Common Large") .. {
				Name = "Name",
				InitCommand = function(self)
					self:xy(frameX + 10, frameY + 79.3 + ((judgmentIndex - 1) * 22))
					self:zoom(0.25)
					self:halign(0)
					self:diffuse(byJudgment(judgmentName))
				end,
				BeginCommand = function(self)
					self:glowshift()
					self:effectcolor1(color("1,1,1," .. tostring(score:GetTapNoteScore(judgmentName) / totalTaps * 0.4)))
					self:effectcolor2(color("1,1,1,0"))

					if aboutToForceWindowSettings then return end
					self:queuecommand("Set")
				end,
				SetCommand = function(self)
					if usingCustomWindows then
						self:queuecommand("LoadedCustomWindow")
					else
						self:settext(getJudgeStrings(judgmentName))
					end
				end,
				ForceWindowMessageCommand = function(self, params)
					self:playcommand("Set")
				end,
				LoadedCustomWindowMessageCommand = function(self)
					self:settext(getCustomWindowConfigJudgmentName(judgmentName))
				end,
				CodeMessageCommand = function(self, params)
					if usingCustomWindows then
						return
					end

					if params.Name == "ResetJudge" then
						self:playcommand("Set")
					end
				end
			},
			LoadFont("Common Large") .. {
				Name = "Count",
				InitCommand = function(self)
					self:xy(frameX + frameWidth -175, frameY + 79.3 + ((judgmentIndex - 1) * 22))
					self:zoom(0.25)
					self:halign(1)
					self:diffuse(byJudgment(judgmentName))
					
				end,
				BeginCommand = function(self)
					if aboutToForceWindowSettings then return end
					self:queuecommand("Set")
				end,
				SetCommand = function(self)
					self:settext(score:GetTapNoteScore(judgmentName))
				end,
				ScoreChangedMessageCommand = function(self)
					if not usingCustomWindows then
						self:queuecommand("Set")
					else
						self:queuecommand("LoadedCustomWindow")
					end
				end,
				ForceWindowMessageCommand = function(self, params)
					self:settext(getRescoredJudge(dvt, judge, judgmentIndex))
				end,
				LoadedCustomWindowMessageCommand = function(self)
					local newjudgecount = lastSnapshot:GetJudgments()[judgmentName:gsub("TapNoteScore_", "")]
					self:settext(newjudgecount)
				end,
				CodeMessageCommand = function(self, params)
					if usingCustomWindows then
						return
					end

					if params.Name == "PrevJudge" or params.Name == "NextJudge" then
						self:settext(getRescoredJudge(dvt, judge, judgmentIndex))
					end
					if params.Name == "ResetJudge" then
						self:playcommand("Set")
					end
				end
			},
			LoadFont("Common Normal") .. {
				Name = "Percentage",
				InitCommand = function(self)
					self:xy(frameX + frameWidth -172, frameY + 80 + ((judgmentIndex - 1) * 22))
					self:zoom(0.3)
					self:halign(0)
					self:diffuse(byJudgment(judgmentName)):diffusealpha(0.7)
				end,
				BeginCommand = function(self)
					if aboutToForceWindowSettings then return end
					self:queuecommand("Set")
				end,
				SetCommand = function(self)
					self:settextf("(%03.2f%%)", score:GetTapNoteScore(judgmentName) / totalTaps * 100)
				end,
				ScoreChangedMessageCommand = function(self)
					if not usingCustomWindows then
						self:queuecommand("Set")
					else
						self:queuecommand("LoadedCustomWindow")
					end
				end,
				ForceWindowMessageCommand = function(self, params)
					local rescoredJudge = getRescoredJudge(dvt, params.judge, judgmentIndex)
					self:settextf("(%03.2f%%)", rescoredJudge / notes * 100)
				end,
				LoadedCustomWindowMessageCommand = function(self)
					local newjudgecount = lastSnapshot:GetJudgments()[judgmentName:gsub("TapNoteScore_", "")]
					self:settextf("(%03.2f%%)", newjudgecount / notes * 100)
				end,
				CodeMessageCommand = function(self, params)
					if usingCustomWindows then
						return
					end

					if params.Name == "PrevJudge" or params.Name == "NextJudge" then

						local rescoredJudge = getRescoredJudge(dvt, judge, judgmentIndex)
						self:settextf("(%03.2f%%)", rescoredJudge / totalTaps * 100)
					end
					if params.Name == "ResetJudge" then
						self:playcommand("Set")
					end
				end
			},
		}
		return t
	end

	local jc = Def.ActorFrame {
		Name = "JudgmentBars",
	}
	for i, v in ipairs(judges) do
		jc[#jc+1] = judgmentBar(i, v)
	end
	t[#t+1] = jc

	--[[
	The following section first adds the ratioText and the maRatio. Then the paRatio is added and positioned. The right
	values for maRatio and paRatio are then filled in. Finally ratioText and maRatio are aligned to paRatio.
	--]]
	local ratioText, maRatio, paRatio, marvelousTaps, perfectTaps, greatTaps
	t[#t+1] = Def.ActorFrame {
		Name = "MAPARatioContainer",

		LoadFont("Common Large") .. {
			Name = "MAText",
			InitCommand = function(self)
				maratioText = self
				self:settextf("Marv Atk.")
				self:zoom(0.25):halign(1)
			end
		},
		LoadFont("Common Large") .. {
			Name = "PAText",
			InitCommand = function(self)
				paratioText = self
				self:settextf("Perf Atk.")
				self:zoom(0.25):halign(1)
			end
		},
		LoadFont("Common Large") .. {
			Name = "MAText",
			InitCommand = function(self)
				maRatio = self
				self:xy(frameWidth + frameX, frameY + 100)
				self:zoom(0.25):halign(1):diffuse(byJudgment(judges[1]))
			end
		},
		LoadFont("Common Large") .. {
			Name = "PAText",
			InitCommand = function(self)
				paRatio = self
				self:xy(frameWidth + frameX, frameY + 210)
				self:zoom(0.25)
				self:halign(1)
				self:diffuse(byJudgment(judges[2]))

				marvelousTaps = score:GetTapNoteScore(judges[1])
				perfectTaps = score:GetTapNoteScore(judges[2])
				greatTaps = score:GetTapNoteScore(judges[3])
				self:playcommand("Set")
			end,
			SetCommand = function(self)

				-- Fill in maRatio and paRatio
				maRatio:settextf("%.2f:1", marvelousTaps / perfectTaps)
				paRatio:settextf("%.2f:1", perfectTaps / greatTaps)
				maRatio:xy(frameWidth +20, frameY +79)
				paRatio:xy(frameWidth + 20, frameY +102)
				paratioText:xy(frameWidth - 55, frameY +102)
				maratioText:xy(frameWidth - 55, frameY +79)

				end,
			CodeMessageCommand = function(self, params)
				if usingCustomWindows then
					return
				end

				if params.Name == "PrevJudge" or params.Name == "NextJudge" then
						marvelousTaps = getRescoredJudge(dvt, judge, 1)
						perfectTaps = getRescoredJudge(dvt, judge, 2)
						greatTaps = getRescoredJudge(dvt, judge, 3)
					self:playcommand("Set")
				end
				if params.Name == "ResetJudge" then
					marvelousTaps = score:GetTapNoteScore(judges[1])
					perfectTaps = score:GetTapNoteScore(judges[2])
					greatTaps = score:GetTapNoteScore(judges[3])
					self:playcommand("Set")
				end
			end,
			ForceWindowMessageCommand = function(self)
				marvelousTaps = getRescoredJudge(dvt, judge, 1)
				perfectTaps = getRescoredJudge(dvt, judge, 2)
				greatTaps = getRescoredJudge(dvt, judge, 3)
				self:playcommand("Set")
			end,
			ScoreChangedMessageCommand = function(self)
				self:playcommand("ForceWindow")
			end,
		},
	}

	local radars = {"Holds", "Mines", "Rolls", "Lifts", "Fakes"}
	local radars_translated = {
		Holds = THEME:GetString("RadarCategory", "Holds"),
		Mines = THEME:GetString("RadarCategory", "Mines"),
		Rolls = THEME:GetString("RadarCategory", "Rolls"),
		Lifts = THEME:GetString("RadarCategory", "Lifts"),
		Fakes = THEME:GetString("RadarCategory", "Fakes")
	}
	local function radarEntry(i)
		return Def.ActorFrame {
			Name = "Radar"..radars[i],

			LoadFont("Common Normal") .. {
				InitCommand = function(self)
					self:xy(frameX, frameY + 224 + 10 * i)
					self:zoom(0.4)
					self:halign(0)
					self:settext(radars_translated[radars[i]])
				end,
			},
			LoadFont("Common Normal") .. {
				InitCommand = function(self)
					self:xy(frameWidth / 2, frameY + 224 + 10 * i)
					self:zoom(0.4)
					self:halign(1)
				end,
				BeginCommand = function(self)
					self:queuecommand("Set")
				end,
				SetCommand = function(self)
					self:settextf(
						"%03d/%03d",
						gatherRadarValue("RadarCategory_" .. radars[i], score),
						score:GetRadarPossible():GetValue("RadarCategory_" .. radars[i])
					)
				end,
				ScoreChangedMessageCommand = function(self)
					self:queuecommand("Set")
				end,
			},
		}
	end
	local rb = Def.ActorFrame {
		Name = "RadarContainer",
		Def.Quad {
			Name = "BG",
			InitCommand = function(self)
				self:xy(frameX - 5, frameY + 226):zoomto(frameWidth / 2 + 164, 56.5)
				self:halign(0):valign(0)
				self:diffuse(color("#111111aa"))
			end,
		},
	}
	for i = 1, #radars do
		rb[#rb+1] = radarEntry(i)
	end
	t[#t+1] = rb

	local function scoreStatistics(score)
		local replay = REPLAYS:GetActiveReplay()
		local stracks, sdeviance
		if usingCustomWindows and replay then
			local s1, v1 = pcall(function() return replay:GetTrackVector() end)
			stracks = s1 and v1 or {}
			local s2, v2 = pcall(function() return replay:GetOffsetVector() end)
			sdeviance = s2 and v2 or {}
		elseif score then
			local s1, v1 = pcall(function() return score:GetTrackVector() end)
			stracks = s1 and v1 or {}
			local s2, v2 = pcall(function() return score:GetOffsetVector() end)
			sdeviance = s2 and v2 or dvt or {}
		else
			stracks = {}
			sdeviance = dvt or {}
		end
		local tracks = stracks
		local devianceTable = sdeviance

		local cbl = 0
		local cbr = 0
		local cbm = 0
		local tst = ms.JudgeScalers
		local tso = tst[judge]
		local ncol = GAMESTATE:GetCurrentSteps():GetNumColumns() - 1
		local middleCol = ncol/2

		for i = 1, #devianceTable do
			if tracks[i] then
				if math.abs(devianceTable[i]) > tso * 90 then
					if tracks[i] < middleCol then
						cbl = cbl + 1
					elseif tracks[i] > middleCol then
						cbr = cbr + 1
					else
						cbm = cbm + 1
					end
				end
			end
		end
		local smallest, largest = wifeRange(devianceTable)

		-- this needs to match the statValues table below
		return {
			wifeMean(devianceTable),
			wifeSd(devianceTable),
			largest,
			cbl,
			cbr,
			cbm
		}
	end

	-- stats stuff - use active replay as primary data source (most reliable in 0.74.4)
	local tracks = {}
	local devianceTable = dvt or {}
	do
		local replay = REPLAYS:GetActiveReplay()
		if replay then
			pcall(function()
				local rt = replay:GetTrackVector()
				if rt and #rt > 0 then
					tracks = rt
					local rd = replay:GetOffsetVector()
					if rd and #rd > 0 then devianceTable = rd end
				end
			end)
		end
		-- Fallback to score
		if #tracks == 0 and score then
			local ok1, t1 = pcall(function() return score:GetTrackVector() end)
			if ok1 and t1 then tracks = t1 end
			local ok2, d2 = pcall(function() return score:GetOffsetVector() end)
			if ok2 and d2 then devianceTable = d2 end
		end
	end
	local cbl = 0
	local cbr = 0
	local cbm = 0

	-- basic per-hand stats to be expanded on later
	local tst = ms.JudgeScalers
	local tso = tst[judge]
	local ncol = GAMESTATE:GetCurrentSteps():GetNumColumns() - 1 -- cpp indexing -mina
	local middleCol = ncol/2

	if devianceTable ~= nil then
		for i = 1, #devianceTable do
			if tracks[i] then	-- we dont load track data when reconstructing eval screen apparently so we have to nil check -mina
				if math.abs(devianceTable[i]) > tso * 90 then
					if tracks[i] < middleCol then
						cbl = cbl + 1
					elseif tracks[i] > middleCol then
						cbr = cbr + 1
					else
						cbm = cbm + 1
					end
				end
			end
		end

		local smallest, largest = wifeRange(devianceTable)
		local statNames = {
			THEME:GetString("ScreenEvaluation", "Mean"),
			THEME:GetString("ScreenEvaluation", "StandardDev"),
			THEME:GetString("ScreenEvaluation", "LargestDev"),
			THEME:GetString("ScreenEvaluation", "LeftCB"),
			THEME:GetString("ScreenEvaluation", "RightCB"),
			THEME:GetString("ScreenEvaluation", "MiddleCB")
		}
		local statValues = {
			wifeMean(devianceTable),
			wifeSd(devianceTable),
			largest,
			cbl,
			cbr,
			cbm
		}
		-- if theres a middle lane, display its cbs too
		local lines = ((ncol+1) % 2 == 0) and #statNames-1  or #statNames
		local tzoom = lines == 5 and 0.4 or 0.3
		local ySpacing = lines == 5 and 10 or 8.5
		local function statsLine(i)
			return Def.ActorFrame {
				Name = "StatLine"..statNames[i],

				LoadFont("Common Normal") .. {
					Name = "StatText",
					InitCommand = function(self)
						self:xy(frameX + capWideScale(get43size(130), 153), frameY + 224 + ySpacing * i)
						self:zoom(tzoom)
						self:halign(0)
						self:settext(statNames[i])
					end,
				},
				LoadFont("Common Normal") .. {
					Name=i,
					InitCommand = function(self)
						if i < 4 then
							self:xy(frameWidth + 20, frameY + 224 + ySpacing * i)
							self:zoom(tzoom)
							self:halign(1)
							self:settextf("%5.2fms", statValues[i])
						else
							self:xy(frameWidth + 20, frameY + 224 + ySpacing * i)
							self:zoom(tzoom)
							self:halign(1)
							self:settext(statValues[i])
						end
					end,
					ChangeScoreCommand = function(self, params)
						local statValues = scoreStatistics(params.score)
						if i < 4 then
							self:xy(frameWidth + 20, frameY + 224 + ySpacing * i)
							self:zoom(tzoom)
							self:halign(1)
							self:settextf("%5.2fms", statValues[i])
						else
							self:xy(frameWidth + 20, frameY + 224 + ySpacing * i)
							self:zoom(tzoom)
							self:halign(1)
							self:settext(statValues[i])
						end
					end,
					LoadedCustomWindowMessageCommand = function(self)
						local statValues = scoreStatistics(score)
						if i < 4 then
							self:xy(frameWidth + 20, frameY + 224 + ySpacing * i)
							self:zoom(tzoom)
							self:halign(1)
							self:settextf("%5.2fms", statValues[i])
						else
							self:xy(frameWidth + 20, frameY + 224 + ySpacing * i)
							self:zoom(tzoom)
							self:halign(1)
							self:settext(statValues[i])
						end
					end,
					CodeMessageCommand = function(self, params)
						if usingCustomWindows then
							return
						end

						local j = tonumber(self:GetName())
						if j > 3 and (params.Name == "PrevJudge" or params.Name == "NextJudge") then
							if j == 4 then
								local tso = tst[judge]
								statValues[j] = 0
								statValues[j+1] = 0
								for i = 1, #devianceTable do
									if tracks[i] then	-- it would probably make sense to move all this to c++
										if math.abs(devianceTable[i]) > tso * 90 then
											if tracks[i] <= math.floor(ncol/2) then
												statValues[j] = statValues[j] + 1
											else
												statValues[j+1] = statValues[j+1] + 1
											end
										end
									end
								end
							end
							self:xy(frameWidth + 20, frameY + 224 + 10 * j)
							self:zoom(0.4)
							self:halign(1)
							self:settext(statValues[j])
						end
					end,
					ForceWindowMessageCommand = function(self)
						local j = tonumber(self:GetName())
						if j > 3 then
							if j == 4 then
								local tso = tst[judge]
								statValues[j] = 0
								statValues[j+1] = 0
								for i = 1, #devianceTable do
									if tracks[i] then	-- it would probably make sense to move all this to c++
										if math.abs(devianceTable[i]) > tso * 90 then
											if tracks[i] <= math.floor(ncol/2) then
												statValues[j] = statValues[j] + 1
											else
												statValues[j+1] = statValues[j+1] + 1
											end
										end
									end
								end
							end
							self:xy(frameWidth + 20, frameY + 224 + 10 * j)
							self:zoom(0.4)
							self:halign(1)
							self:settext(statValues[j])
						end
					end,
				},
			}
		end

		local sl = Def.ActorFrame {
			Name = "ScoreStatsContainer",
			Def.Quad {
				Name = "BG",
				InitCommand = function(self)
					self:diffuse(color("#111111aa"))
					self:xy(frameWidth + 25, frameY + 226)
					self:zoomto(frameWidth / 2 + 10, 56.5)
					self:halign(1):valign(0)
				end,
			},
		}
		for i = 1, lines do
			sl[#sl+1] = statsLine(i)
		end
		t[#t+1] = sl
	end

	-- life graph
	local function GraphDisplay()
		return Def.ActorFrame {
			Def.GraphDisplay {
				InitCommand = function(self)
					self:Load("GraphDisplay")
				end,
				BeginCommand = function(self)
					if pss then
						self:Set(SCREENMAN:GetTopScreen():GetStageStats(), pss)
						self:diffusealpha(0.7)
						local line = self:GetChild("Line")
						if line then line:diffusealpha(0) end
						self:zoom(0.8)
						self:xy(590,0)
					end
				end,
				ScoreChangedMessageCommand = function(self)
					if score and judge then
						self:playcommand("RecalculateGraphs", {judge=judge})
					end
				end,
				RecalculateGraphsMessageCommand = function(self, params)
					-- called by the end of a codemessagecommand somewhere else
					if not ms.JudgeScalers[params.judge] or not pss or not score then return end
					local success = SCREENMAN:GetTopScreen():RescoreReplay(pss, ms.JudgeScalers[params.judge], score, usingCustomWindows and currentCustomWindowConfigUsesOldestNoteFirst())
					if not success then ms.ok("Failed to recalculate score for some reason...") return end
					self:playcommand("Begin")
					MESSAGEMAN:Broadcast("SetComboGraph")
				end,
			},
		}
	end

	-- combo graph
	local function ComboGraph()
		return Def.ActorFrame {
			Def.ComboGraph {
				InitCommand = function(self)
					self:Load("ComboGraph")
				end,
				BeginCommand = function(self)
					if pss then
						self:Set(SCREENMAN:GetTopScreen():GetStageStats(), pss)
						self:zoom(0.8)
						self:xy(590,-12)
					end
				end,
				SetComboGraphMessageCommand = function(self)
					self:Clear()
					self:Load("ComboGraph")
					self:playcommand("Begin")
				end,
			},
		}
	end

	t[#t + 1] = GraphDisplay()
	t[#t + 1] = ComboGraph()

	return t
end


if GAMESTATE:IsPlayerEnabled() then
	t[#t + 1] = scoreBoard(PLAYER_1, 0)
end

t[#t + 1] = LoadActor("../offsetplot")

return t
