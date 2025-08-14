--Random helper functions that don't really belong anywhere else.

-- Performance optimization utilities
local FontCache = {}
local function GetCachedFont(fontName)
    if not FontCache[fontName] then
        FontCache[fontName] = LoadFont(fontName)
    end
    return FontCache[fontName]
end

-- Table pooling to reduce garbage collection
local TablePool = {}
local function GetTableFromPool()
    if #TablePool > 0 then
        return table.remove(TablePool)
    end
    return {}
end

local function ReturnTableToPool(t)
    if t then
        for k in pairs(t) do
            t[k] = nil
        end
        table.insert(TablePool, t)
    end
end

-- Optimized math functions
local math_round = math.round
local math_floor = math.floor
local math_abs = math.abs

-- check for correctness later.
function getCommonBPM(bpms,lastBeat)
	local BPMtable = {}
	local curBPM = math_round(bpms[1][2])
	local curBeat = bpms[1][1]
	for _,v in ipairs(bpms) do
		if BPMtable[tostring(curBPM)] == nil then
			BPMtable[tostring(curBPM)] = (v[1] - curBeat)/curBPM
		else
			BPMtable[tostring(curBPM)] = BPMtable[tostring(curBPM)] + (v[1] - curBeat)/curBPM
		end
		curBPM = math_round(v[2])
		curBeat = v[1]
	end

	if BPMtable[tostring(curBPM)] == nil then
		BPMtable[tostring(curBPM)] = (lastBeat - curBeat)/curBPM
	else
		BPMtable[tostring(curBPM)] = BPMtable[tostring(curBPM)] + (lastBeat - curBeat)/curBPM
	end

	local maxBPM = 0
	local maxDur = 0
	for k,v in pairs(BPMtable) do
		if v > maxDur then
			maxDur = v
			maxBPM = tonumber(k)
		end
	end
	return maxBPM * GAMESTATE:GetSongOptionsObject('ModsLevel_Current'):MusicRate()
end

-- from profile.lua in til death
function easyInputStringWithParams(question, maxLength, isPassword, f, params)
	SCREENMAN:AddNewScreenToTop("ScreenTextEntry")
	local settings = {
		Question = question,
		MaxInputLength = maxLength,
		Password = isPassword,
		OnOK = function(answer)
			f(answer, params)
		end
	}
	SCREENMAN:GetTopScreen():Load(settings)
end

function easyInputStringWithFunction(question, maxLength, isPassword, f)
	easyInputStringWithParams(question, maxLength, isPassword, function(answer, params) f(answer) end, {})
end

function easyInputString(question, maxLength, isPassword, tablewithvalue)
	easyInputStringWithParams(question, maxLength, isPassword, function(answer, params) tablewithvalue.inputString=answer end, {})
end

-- Overload the function in 02 Utilities.lua with the one in the current SM repository.
-- Because the one currently in etterna is dumb.
function IsUsingWideScreen()
	local curAspect = GetScreenAspectRatio()
	if math.abs(curAspect-16/9) <= .044 or math.abs(curAspect - 16/10) <= .044 then
		return true
	else
		return false
	end
end

-- Export optimization utilities
_G.FontCache = FontCache
_G.GetCachedFont = GetCachedFont
_G.GetTableFromPool = GetTableFromPool
_G.ReturnTableToPool = ReturnTableToPool

-- Performance monitoring utilities
local PerformanceStats = {
    fontCacheHits = 0,
    fontCacheMisses = 0,
    tablePoolHits = 0,
    tablePoolMisses = 0,
    startTime = os.clock()
}

function GetPerformanceStats()
    local currentTime = os.clock()
    local runtime = currentTime - PerformanceStats.startTime
    
    return {
        runtime = runtime,
        fontCacheHitRate = PerformanceStats.fontCacheHits / (PerformanceStats.fontCacheHits + PerformanceStats.fontCacheMisses),
        tablePoolHitRate = PerformanceStats.tablePoolHits / (PerformanceStats.tablePoolHits + PerformanceStats.tablePoolMisses),
        fontCacheHits = PerformanceStats.fontCacheHits,
        fontCacheMisses = PerformanceStats.fontCacheMisses,
        tablePoolHits = PerformanceStats.tablePoolHits,
        tablePoolMisses = PerformanceStats.tablePoolMisses
    }
end

function ResetPerformanceStats()
    PerformanceStats.fontCacheHits = 0
    PerformanceStats.fontCacheMisses = 0
    PerformanceStats.tablePoolHits = 0
    PerformanceStats.tablePoolMisses = 0
    PerformanceStats.startTime = os.clock()
end

-- Enhanced font cache with hit tracking
local function GetCachedFontWithStats(fontName)
    if FontCache[fontName] then
        PerformanceStats.fontCacheHits = PerformanceStats.fontCacheHits + 1
        return FontCache[fontName]
    else
        PerformanceStats.fontCacheMisses = PerformanceStats.fontCacheMisses + 1
        FontCache[fontName] = LoadFont(fontName)
        return FontCache[fontName]
    end
end

-- Enhanced table pool with hit tracking
local function GetTableFromPoolWithStats()
    if #TablePool > 0 then
        PerformanceStats.tablePoolHits = PerformanceStats.tablePoolHits + 1
        return table.remove(TablePool)
    end
    PerformanceStats.tablePoolMisses = PerformanceStats.tablePoolMisses + 1
    return {}
end

-- Memory cleanup function
function CleanupPerformanceCache()
    -- Clear font cache
    for k in pairs(FontCache) do
        FontCache[k] = nil
    end
    
    -- Clear table pool
    for i = #TablePool, 1, -1 do
        table.remove(TablePool, i)
    end
    
    -- Force garbage collection
    collectgarbage("collect")
end

-- Export enhanced utilities
_G.GetCachedFontWithStats = GetCachedFontWithStats
_G.GetTableFromPoolWithStats = GetTableFromPoolWithStats
_G.GetPerformanceStats = GetPerformanceStats
_G.ResetPerformanceStats = ResetPerformanceStats
_G.CleanupPerformanceCache = CleanupPerformanceCache