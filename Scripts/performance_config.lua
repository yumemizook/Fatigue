-- Performance Configuration File
-- This file controls various performance optimizations for the theme

local PerformanceConfig = {
    -- Font caching settings
    EnableFontCache = true,
    MaxFontCacheSize = 50, -- Maximum number of fonts to cache
    
    -- Table pooling settings
    EnableTablePool = true,
    MaxTablePoolSize = 100, -- Maximum number of tables in pool
    
    -- Memory management
    EnableGarbageCollection = true,
    GarbageCollectionInterval = 60, -- Seconds between forced GC
    
    -- Wheel optimization
    EnableWheelOptimization = true,
    MaxWheelItems = 1000, -- Maximum items to process in wheel
    
    -- Debug and monitoring
    EnablePerformanceMonitoring = true,
    LogPerformanceStats = false,
    
    -- Interval cleanup
    EnableIntervalCleanup = true,
    MaxIntervalAge = 300 -- Maximum age of intervals in seconds
}

-- Performance optimization functions
local function ApplyPerformanceSettings()
    if PerformanceConfig.EnableFontCache and FontCache then
        -- Limit font cache size
        local fontCount = 0
        for _ in pairs(FontCache) do
            fontCount = fontCount + 1
            if fontCount > PerformanceConfig.MaxFontCacheSize then
                -- Remove oldest fonts (simple implementation)
                break
            end
        end
    end
    
    if PerformanceConfig.EnableTablePool and TablePool then
        -- Limit table pool size
        while #TablePool > PerformanceConfig.MaxTablePoolSize do
            table.remove(TablePool)
        end
    end
    
    if PerformanceConfig.EnableGarbageCollection then
        -- Schedule periodic garbage collection
        if not PerformanceConfig._gcTimer then
            PerformanceConfig._gcTimer = 0
        end
    end
end

-- Performance monitoring
local function UpdatePerformanceMonitoring(deltaTime)
    if not PerformanceConfig.EnablePerformanceMonitoring then
        return
    end
    
    if PerformanceConfig.EnableGarbageCollection then
        PerformanceConfig._gcTimer = PerformanceConfig._gcTimer + deltaTime
        if PerformanceConfig._gcTimer >= PerformanceConfig.GarbageCollectionInterval then
            collectgarbage("collect")
            PerformanceConfig._gcTimer = 0
        end
    end
    
    -- Log performance stats if enabled
    if PerformanceConfig.LogPerformanceStats then
        local stats = GetPerformanceStats()
        if stats.runtime > 0 then
            SCREENMAN:SystemMessage(string.format(
                "Performance: Font Cache %.1f%%, Table Pool %.1f%%", 
                stats.fontCacheHitRate * 100, 
                stats.tablePoolHitRate * 100
            ))
        end
    end
end

-- Export configuration
_G.PerformanceConfig = PerformanceConfig
_G.ApplyPerformanceSettings = ApplyPerformanceSettings
_G.UpdatePerformanceMonitoring = UpdatePerformanceMonitoring

-- Initialize performance settings
ApplyPerformanceSettings()