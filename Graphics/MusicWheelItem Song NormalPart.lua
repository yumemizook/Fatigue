local curFolder = ""
local top
local wheelItemW = 337

local function getCurrentChart(song)
	local current = GAMESTATE:GetCurrentSteps()
	if not song or not current then return nil end
	local steps = song.GetChartsOfCurrentGameType and song:GetChartsOfCurrentGameType()
	if not steps and song.GetStepsByStepsType and GAMESTATE:GetCurrentStyle() then
		steps = song:GetStepsByStepsType(GAMESTATE:GetCurrentStyle():GetStepsType())
	end
	if steps then
		for _, st in ipairs(steps) do
			if st:GetDifficulty() == current:GetDifficulty() then return st end
		end
	end
	return nil
end
local t =  Def.ActorFrame{
	OnCommand = function(self)
		top = SCREENMAN:GetTopScreen()
	end,
	SetCommand = function(self,params)
		self:name(tostring(params.Index))
	end
}


t[#t+1] = Def.Quad{
	InitCommand= function(self) 
		self:x(0)
		self:zoomto(337,35)
		self:halign(0)
		self:zwrite(true):clearzbuffer(true):blend('BlendMode_NoEffect')
	end
}
t[#t+1] = Def.Quad{
	InitCommand= function(self) 
		self:x(0)
		self:zoomto(337,35)
		self:halign(0)
	end,
	SetCommand = function(self)
		self:name("Wheel"..tostring(self:GetParent():GetName()))
		self:diffuse(ColorLightTone(getMainColor("frame")))
		self:diffusealpha(0.8)
	end,
	BeginCommand = function(self) self:queuecommand('Set') end,
	OffCommand = function(self) self:visible(false) end
}

if themeConfig:get_data().global.BannerWheel then
	t[#t+1] = Def.Sprite {
		InitCommand = function(self)
			self:fadeleft(1)
			self:halign(1)
			self:x(capWideScale(get43size(340),340))
		 	self:diffusealpha(0.3)
		 	self:ztest(true):ztestmode('ZTestMode_WriteOnFail')
		end,
		SetMessageCommand = function(self,params)
			local song = params.Song
			local bnpath = nil
			if song then
				bnpath = params.Song:GetBannerPath()
				if not bnpath then
					bnpath = THEME:GetPathG("Common", "fallback banner")
				end
				self:LoadBackground(bnpath)
				self:scaletocover(0,-22,capWideScale(get43size(340),340),22)
			end
		end
	}
end

t[#t+1] = LoadFont("Common Normal") .. {
	InitCommand = function(self)
		self:xy(340-5,-22+8)
		self:halign(1)
		self:zoom(0.3)
	end,
	SetMessageCommand = function(self,params)
		local song = params.Song

		if song then
			local seconds = song:GetStepsSeconds()
			self:visible(true)
			if seconds > PREFSMAN:GetPreference("MarathonVerSongSeconds") then
				self:settext("Marathon")
			elseif seconds > PREFSMAN:GetPreference("LongVerSongSeconds") then
				self:settext("Long")
			else
				self:visible(false)
			end
			self:diffuse(getSongLengthColor(seconds))
		end
	end
}

t[#t+1] = LoadActor("round_star") .. {
	InitCommand = function(self)
		self:xy(3,-16)
		self:zoom(0.25)
		self:wag()
		self:diffuse(Color.Yellow)
	end,
	SetMessageCommand = function(self,params)
		local song = params.Song
		self:visible(false)
		if song then
			if song:IsFavorited() then
				self:visible(true)
			end
		end
	end
}

-- MSD on wheels
t[#t+1] = LoadFont("Common Normal") .. {
	Name = "MSDDisplay",
	InitCommand = function(self) self:halign(0):x(0):y(-12):zoom(0.40) end,
	SetMessageCommand = function(self, params)
		local song = params and params.Song
		self.hv_lastSong = song or self.hv_lastSong
		local st = getCurrentChart(self.hv_lastSong)
		if not st then self:settext(""); return end
		local msd = st:GetMSD(getCurRateValue(), 1) or 0
		if msd > 0 then
			self:settextf("%.2f", msd):diffuse(getMSDColor(msd))
		else
			self:settext("-"):diffuse(color("0.45,0.45,0.45,1"))
		end
	end,
	CurrentStepsChangedMessageCommand = function(self) self:playcommand("Set", {Song = self.hv_lastSong}) end,
	CurrentRateChangedMessageCommand = function(self) self:playcommand("Set", {Song = self.hv_lastSong}) end
}

t[#t+1] = LoadFont("Common Normal") .. {
	Name = "GradeDisplay",
	InitCommand = function(self) self:halign(1):x(wheelItemW-7):y(8):zoom(0.30):diffuse(color("0.45,0.45,0.45,1")) end,
	SetMessageCommand = function(self, params)
		local song = params and params.Song
		self.hv_lastSong = song or self.hv_lastSong
		local st = getCurrentChart(self.hv_lastSong)
		if not st then self:settext(""); return end
		local key = st.GetChartKey and st:GetChartKey()
		local profile = PROFILEMAN:GetProfile(PLAYER_1)
		if not key or not profile then self:settext(""); return end
		local scores = SCOREMAN:GetScoresByKey(key)
		local best, grade = -1, nil
		if scores then for _, byRate in pairs(scores) do
			for _, score in ipairs(byRate:GetScores() or {}) do
				if score:GetWifeScore() > best then best, grade = score:GetWifeScore(), score:GetWifeGrade() end
			end
		end end
		if grade and grade ~= "Grade_Failed" then self:settext(ToEnumShortString(grade)); self:diffuse(getGradeColor(grade)) else self:settext("") end
	end,
	CurrentStepsChangedMessageCommand = function(self) self:playcommand("Set", {Song = self.hv_lastSong}) end
}

t[#t+1] = LoadFont("Common Normal") .. {
	Name = "ArtistSubtitle",
	InitCommand = function(self) self:halign(0.5):x(170):y(11):zoom(0.30):diffuse(color("0.5,0.5,0.5,1")):maxwidth(900) end,
	SetMessageCommand = function(self, params)
		local song = params and params.Song
		self:settext(song and (song:GetDisplayArtist() or "") or "")
	end
}



return t
