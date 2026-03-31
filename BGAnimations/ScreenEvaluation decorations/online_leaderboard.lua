local player = GAMESTATE:GetEnabledPlayers()[1]
local song = GAMESTATE:GetCurrentSong()
local profile = GetPlayerOrMachineProfile(player)
local steps = GAMESTATE:GetCurrentSteps()
local hsTable = getScoreTable(player, getCurRate())
local pss = STATSMAN:GetCurStageStats():GetPlayerStageStats()
local score = pss:GetHighScore()
local scoreIndex = getHighScoreIndex(hsTable, score)
local newScoreboardInitialLocalIndex = scoreIndex
local newScoreboardInitialLocalIndex2 = scoreIndex

local lbActor
local offsetScoreID
local currentCountry = "Global"
local scoresPerPage = 5
local maxPages = math.ceil(#hsTable/scoresPerPage)
local curPage = 1
local alreadyPulled = false
local scoreList = {}

local function updateLeaderBoardForCurrentChart()
    alreadyPulled = true
    if steps then
        DLMAN:RequestChartLeaderBoardFromOnline(
            steps:GetChartKey(),
            function(leaderboard)
                if lbActor then
                    lbActor:queuecommand("SetFromLeaderboard", leaderboard)
                end
            end
        )
    else
        if lbActor then
            lbActor:queuecommand("SetFromLeaderboard", {})
        end
    end
end

local function movePage(n)
    if maxPages <= 1 then
        return
    end

    if n > 0 then 
        curPage = ((curPage+n-1) % maxPages + 1)
    else
        curPage = ((curPage+n+maxPages-1) % maxPages+1)
    end
    MESSAGEMAN:Broadcast("UpdateList")
end

local function scoreboardInput(event)
    if event.type == "InputEventType_FirstPress" then
        if maxPages <= 1 then
            return
        end
        if event.button == "MenuLeft" then
            movePage(-1)
        end
        if event.button == "MenuRight" then
            movePage(1)
        end
    end
end

local function boardOfScores()
    -- These metrics should match Fatigue's scoreboard box if possible
    local frameWidth = capWideScale(160, 260)
    local frameHeight = 150
    local frameX = SCREEN_WIDTH - frameWidth - WideScale(get43size(40),40)/2
    local frameY = 165
    local spacing = 1
    local isLocal = true
    local topScoresOnly = true
    local loggedIn = DLMAN:IsLoggedIn()

    local scoreItemWidth = frameWidth / 1.7
    local scoreItemHeight = frameHeight / 8
    local scoreItemX = frameWidth / 6 + 3 + 2 
    local scoreItemY = 8
    local scoreItemSpacing = spacing

    local t = Def.ActorFrame {
        Name = "ScoreBoardContainer",
        InitCommand = function(self)
            lbActor = self
            self:xy(frameX, frameY)
        end,
        OnCommand = function(self)
            self:addy(-25)
            self:bouncy(0.2)
            self:addy(25)
            SCREENMAN:GetTopScreen():AddInputCallback(scoreboardInput)
            self:queuecommand("UpdateScores")
        end,
        OffCommand = function(self)
            self:stoptweening()
            self:bouncy(0.2)
            self:diffusealpha(0)
        end,
        UpdateScoresMessageCommand = function(self, params)
            if isLocal then
                scoreList = getScoreTable(player, getCurRate())
            else
                scoreList = DLMAN:GetChartLeaderBoard(steps:GetChartKey(), currentCountry)
                if scoreList ~= nil and #scoreList == 0 and not alreadyPulled then
                    updateLeaderBoardForCurrentChart()
                end
            end
            curPage = 1
            if scoreList ~= nil then
                maxPages = math.ceil(#scoreList / scoresPerPage)
            else
                maxPages = 1
            end
            if isLocal or (scoreList ~= nil and #scoreList ~= 0) then
                self:queuecommand("Set")
            elseif scoreList == nil or #scoreList == 0 then
                self:queuecommand("ListEmpty")
            end
        end,
        SetFromLeaderboardCommand = function(self, leaderboard)
            self:queuecommand("UpdateScores")
        end,

        Def.Quad {
            InitCommand = function(self)
                self:zoomto(frameWidth, frameHeight)
                self:halign(0):valign(0)
                self:diffuse(getMainColor("frame")):diffusealpha(0.8)
            end,
            WheelUpSlowMessageCommand = function(self)
                if self:isOver() and maxPages > 1 then
                    movePage(-1)
                end
            end,
            WheelDownSlowMessageCommand = function(self)
                if self:isOver() and maxPages > 1 then
                    movePage(1)
                end
            end
        },

        Def.Quad {
            InitCommand = function(self)
                self:y(frameHeight - 1)
                self:zoomto(frameWidth,1)
                self:halign(0):valign(0)
                self:diffuse(color(colorConfig:get_data().evaluation.ScoreCardDivider)):diffusealpha(0.8)
            end
        },

        Def.Quad {
            InitCommand = function(self)
                self:xy(frameWidth/6, 5)
                self:zoomto(2,frameHeight - 10)
                self:halign(0):valign(0)
                self:diffuse(color(colorConfig:get_data().evaluation.ScoreCardDivider)):diffusealpha(0.8)
            end
        },

        LoadFont("Common Normal") .. {
            InitCommand = function(self)
                self:zoom(0.35)
                self:xy((frameWidth - (frameWidth/6))/2 + frameWidth/6, frameHeight - 25)
            end,
            SetCommand = function(self)
                if scoreList then
                    self:settextf("Showing %d - %d of %d scores", (curPage-1) * scoresPerPage + 1, math.min((curPage) * scoresPerPage,#scoreList), #scoreList)
                end
            end,
            UpdateListMessageCommand = function(self)
                self:playcommand("Set")
            end,
            ListEmptyCommand = function(self)
                self:settext("Showing 0 - 0 of 0 scores")
            end
        },

        LoadFont("Common Normal") .. {
            InitCommand = function(self)
                self:zoom(0.35)
                self:xy((frameWidth - (frameWidth/6))/2 + frameWidth/6, frameHeight - 15)
            end,
            SetCommand = function(self)
                if isLocal then
                    self:settext("Highest local scores for this rate")
                else
                    local allRates = not DLMAN:GetCurrentRateFilter()
                    local allScores = not DLMAN:GetTopScoresOnlyFilter()
                    if allRates and allScores then
                        self:settext("All online scores for all rates")
                    elseif allRates and not allScores then
                        self:settext("Highest online scores for all rates")
                    elseif not allRates and allScores then
                        self:settext("All online scores for this rate")
                    else
                        self:settext("Highest online scores for this rate")
                    end
                end
            end,
            ListEmptyCommand = function(self)
                self:settext("No scores found")
            end
        },

        -- Buttons
        quadButton(6) .. {
            Name = "LocalTab",
            InitCommand = function(self)
                self:xy(3, 8)
                self:zoomto(frameWidth/6 - 6, frameHeight / 8)
                self:halign(0):valign(0)
                self:diffusealpha(0.1)
            end,
            SetCommand = function(self)
                if not loggedIn then self:diffusealpha(0.05) return end
                self:diffusealpha(isLocal and 0.4 or 0.1)
            end,
            MouseDownCommand = function(self)
                if not isLocal and loggedIn then
                    isLocal = true
                    self:GetParent():queuecommand("UpdateScores")
                end
            end
        },
        LoadFont("Common Bold") .. {
            InitCommand = function(self)
                self:settext("Local")
                self:zoom(0.3)
                self:xy(3 + (frameWidth/6 - 6)/2, 8 + (frameHeight / 8)/2)
            end
        },

        quadButton(6) .. {
            Name = "OnlineTab",
            InitCommand = function(self)
                self:xy(3, 8 + (frameHeight / 8) + spacing)
                self:zoomto(frameWidth/6 - 6, frameHeight / 8)
                self:halign(0):valign(0)
                self:diffusealpha(0.1)
            end,
            SetCommand = function(self)
                if not loggedIn then self:diffusealpha(0.05) return end
                self:diffusealpha(not isLocal and 0.4 or 0.1)
            end,
            MouseDownCommand = function(self)
                if isLocal and loggedIn then
                    isLocal = false
                    self:GetParent():queuecommand("UpdateScores")
                end
            end
        },
        LoadFont("Common Bold") .. {
            InitCommand = function(self)
                self:settext("Online")
                self:zoom(0.3)
                self:xy(3 + (frameWidth/6 - 6)/2, 8 + (frameHeight / 8) + spacing + (frameHeight / 8)/2)
            end
        }
    }

    local function scoreItem(i)
        local scoreIndex = (curPage - 1) * scoresPerPage + i
        local d = Def.ActorFrame {
            InitCommand = function(self)
                self:xy(scoreItemX, scoreItemY + (i-1) * (scoreItemHeight + scoreItemSpacing))
                self:diffusealpha(0)
            end,
            ShowCommand = function(self)
                self:y(scoreItemY + (i-1)*(scoreItemHeight + scoreItemSpacing)-10)
                self:diffusealpha(0)
                self:finishtweening()
                self:sleep(math.max(0.01, (i-1)*0.03))
                self:easeOut(1)
                self:y(scoreItemY + (i-1)*(scoreItemHeight + scoreItemSpacing))
                self:diffusealpha(1)
            end,
            HideCommand = function(self)
                self:stoptweening()
                self:easeOut(0.5)
                self:diffusealpha(0)
                self:y(SCREEN_HEIGHT*10)
            end,
            UpdateScoresMessageCommand = function(self)
                scoreIndex = (curPage - 1) * scoresPerPage + i
                if scoreList ~= nil and scoreList[scoreIndex] ~= nil then
                    self:playcommand("Show")
                else
                    self:playcommand("Hide")
                end
                if scoreList ~= nil then
                    self:RunCommandsOnChildren(function(self) self:playcommand("Set") end)
                end
            end
        }

        d[#d+1] = quadButton(6) .. {
            InitCommand = function(self)
                self:halign(0):valign(0)
                self:diffusealpha(0.1)
                self:zoomto(scoreItemWidth, scoreItemHeight)
            end,
            SetCommand = function(self)
                if scoreList and scoreList[scoreIndex] ~= nil and ((isLocal and scoreIndex == newScoreboardInitialLocalIndex) or (not isLocal and scoreList[scoreIndex]:GetScoreid() == offsetScoreID)) then
                    self:diffusealpha(0.3)
                else
                    self:diffusealpha(0.1)
                end
            end,
            MouseDownCommand = function(self)
                if scoreList == nil or scoreList[scoreIndex] == nil or not scoreList[scoreIndex]:HasReplayData() then
                    return
                end
                offsetScoreID = scoreList[scoreIndex]:GetScoreid()
                MESSAGEMAN:Broadcast("ShowScoreOffset", {index = scoreIndex, isLocal = isLocal})
                self:GetParent():GetParent():playcommand("Set")
            end
        }

        d[#d+1] = LoadFont("Common Normal") .. {
            InitCommand = function(self)
                self:xy(5,scoreItemHeight/2)
                self:zoom(0.3)
                self:halign(0)
            end,
            SetCommand = function(self)
                if scoreList == nil or scoreList[scoreIndex] == nil then return end
                local s = scoreList[scoreIndex]
                local p = s:GetWifeScore()
                self:settextf("%s %.2f%%", THEME:GetString("Grade",ToEnumShortString(s:GetWifeGrade())), p*100)
                self:diffuse(getGradeColor(s:GetWifeGrade()))
            end
        }

        d[#d+1] = LoadFont("Common Normal") .. {
            InitCommand = function(self)
                self:xy(scoreItemWidth - 5, scoreItemHeight/2)
                self:zoom(0.3)
                self:halign(1)
            end,
            SetCommand = function(self)
                if scoreList == nil or scoreList[scoreIndex] == nil then return end
                local s = scoreList[scoreIndex]
                local name = isLocal and profile:GetDisplayName() or s:GetDisplayName()
                self:settext(name)
            end
        }

        return d
    end

    for i=1, scoresPerPage do
        t[#t+1] = scoreItem(i)
    end

    return t
end

return boardOfScores()
