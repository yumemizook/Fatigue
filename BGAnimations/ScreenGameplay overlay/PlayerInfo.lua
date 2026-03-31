-- Various player and stage info, more text = fps drop so we should be sparing
local profileP1 = GetPlayerOrMachineProfile(PLAYER_1)
local PlayerFrameX = 0
local PlayerFrameY = SCREEN_HEIGHT - 50
local bgalpha = PREFSMAN:GetPreference("BGBrightness")

local translated_info = {
	Judge = THEME:GetString("ScreenGameplay", "ScoringJudge"),
	Scoring = THEME:GetString("ScreenGameplay", "ScoringType")
}

local t = Def.ActorFrame {
	Def.Quad {
		InitCommand = function(self)
			self:xy(0, SCREEN_HEIGHT):align(0,1):zoomto(150,61)
			self:diffuse(0,0,0,bgalpha*0.4)
		end,
	},
	Def.Quad {
		InitCommand = function(self)
			self:xy(150, SCREEN_HEIGHT):align(0,1):zoomto((SCREEN_WIDTH*.44)-150,18)
			self:diffuse(0,0,0,bgalpha*0.4)
			self:faderight(0.7)
		end,
	},
	Def.Sprite {
		InitCommand = function(self)
			self:halign(0):valign(0):xy(PlayerFrameX, PlayerFrameY)
		end,
		BeginCommand = function(self)
			self:finishtweening()
			self:Load(getAvatarPath(PLAYER_1))
			self:zoomto(50, 50)
		end
	},
	LoadFont("Common Large") .. {
		InitCommand = function(self)
			self:xy(PlayerFrameX + 90, PlayerFrameY + 24.5):halign(0):zoom(0.4):maxwidth(140):diffuse(getMainColor("positive"))
		end,
		SetCommand = function(self)
			self:settext(getDifficulty(GAMESTATE:GetCurrentSteps():GetDifficulty()))
			self:diffuse(
				getDifficultyColor(
					GetCustomDifficulty(
						GAMESTATE:GetCurrentSteps():GetStepsType(),
						GAMESTATE:GetCurrentSteps():GetDifficulty()
					)
				)
			)
		end,
		DoneLoadingNextSongMessageCommand = function(self)
			self:queuecommand("Set")
		end
	},
	LoadFont("Common Large") .. {
		InitCommand = function(self)
			self:xy(PlayerFrameX + 52, PlayerFrameY + 30):halign(0):zoom(0.75):maxwidth(50)
		end,
		SetCommand = function(self)
			local meter = GAMESTATE:GetCurrentSteps():GetMSD(getCurRateValue(), 1)
			self:settextf("%05.2f", meter)
			self:diffuse(byMSD(meter))
		end,
		DoneLoadingNextSongMessageCommand = function(self)
			self:queuecommand("Set")
		end,
		CurrentRateChangedMessageCommand = function(self)
			self:queuecommand("Set")
		end,
		PracticeModeReloadMessageCommand = function(self)
			self:queuecommand("Set")
		end
	},
	LoadFont("Common Normal") .. {
		InitCommand = function(self)
			self:xy(PlayerFrameX + 91, PlayerFrameY + 40):halign(0):zoom(0.4):maxwidth(SCREEN_WIDTH * 0.8)
		end,
		BeginCommand = function(self)
			self:settext(getModifierTranslations(GAMESTATE:GetPlayerState():GetPlayerOptionsString("ModsLevel_Current")))
		end
	},
	LoadFont("Common Normal") .. {
		InitCommand = function(self)
			self:xy(PlayerFrameX + 53, PlayerFrameY - 4):halign(0):zoom(0.45)
		end,
		BeginCommand = function(self)
			self:settextf("%s: %d", translated_info["Judge"], GetTimingDifficulty())
		end
	},
	LoadFont("Common Normal") .. {
		InitCommand = function(self)
			self:xy(PlayerFrameX + 53, PlayerFrameY + 9):halign(0):zoom(0.45)
		end,
		BeginCommand = function(self)
			self:settextf("%s: %s", translated_info["Scoring"], scoringToText(4))
		end
	},
	LoadFont("Common Normal") .. {
		InitCommand = function(self)
			self:xy(PlayerFrameX + 53, PlayerFrameY + 22):halign(0):zoom(0.45)
			self:settext("DP: 0 (0.00%)")
		end,
		JudgmentMessageCommand = function(self, msg)
			local pss = STATSMAN:GetCurStageStats():GetPlayerStageStats()
			local max_dp = GAMESTATE:GetCurrentSteps(PLAYER_1):GetRadarValues(PLAYER_1):GetValue("RadarCategory_Notes") * 2
			
			local current_dp = msg.WifeScore
			if not current_dp then
				local total_taps = pss:GetTapNoteScores("TapNoteScore_W1") + pss:GetTapNoteScores("TapNoteScore_W2") + pss:GetTapNoteScores("TapNoteScore_W3") + pss:GetTapNoteScores("TapNoteScore_W4") + pss:GetTapNoteScores("TapNoteScore_W5") + pss:GetTapNoteScores("TapNoteScore_Miss")
				current_dp = msg.WifePercent * total_taps * 2
			end
			
			local inc_perc = 0
			if max_dp > 0 then
				inc_perc = (current_dp / max_dp) * 100
			end
			
			self:settextf("DP: %.2f (%.2f%%)", current_dp, inc_perc)
		end
	}
}
return t
