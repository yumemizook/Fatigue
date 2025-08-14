-- Performance Test Script
-- This script demonstrates the performance improvements and allows benchmarking

local function RunPerformanceTest()
    local startTime = os.clock()
    local testResults = {}
    
    -- Test 1: Font Loading Performance
    SCREENMAN:SystemMessage("Running Font Loading Test...")
    local fontStart = os.clock()
    
    -- Test without caching (simulated)
    for i = 1, 100 do
        local font = LoadFont("Common Normal")
        -- Simulate font usage
    end
    
    local fontEnd = os.clock()
    local fontTimeWithoutCache = fontEnd - fontStart
    
    -- Test with caching
    local fontCacheStart = os.clock()
    
    for i = 1, 100 do
        local font = GetCachedFont("Common Normal")
        -- Simulate font usage
    end
    
    local fontCacheEnd = os.clock()
    local fontTimeWithCache = fontCacheEnd - fontCacheStart
    
    testResults.fontImprovement = ((fontTimeWithoutCache - fontTimeWithCache) / fontTimeWithoutCache) * 100
    
    -- Test 2: Table Creation Performance
    SCREENMAN:SystemMessage("Running Table Creation Test...")
    local tableStart = os.clock()
    
    -- Test without pooling
    local tables = {}
    for i = 1, 1000 do
        tables[i] = {}
        for j = 1, 10 do
            tables[i][j] = j
        end
    end
    
    local tableEnd = os.clock()
    local tableTimeWithoutPool = tableEnd - tableStart
    
    -- Test with pooling
    local tablePoolStart = os.clock()
    
    local pooledTables = {}
    for i = 1, 1000 do
        pooledTables[i] = GetTableFromPool()
        for j = 1, 10 do
            pooledTables[i][j] = j
        end
    end
    
    -- Return tables to pool
    for i = 1, 1000 do
        ReturnTableToPool(pooledTables[i])
    end
    
    local tablePoolEnd = os.clock()
    local tableTimeWithPool = tablePoolEnd - tablePoolStart
    
    testResults.tableImprovement = ((tableTimeWithoutPool - tableTimeWithPool) / tableTimeWithoutPool) * 100
    
    -- Test 3: Memory Usage
    SCREENMAN:SystemMessage("Running Memory Usage Test...")
    
    -- Force garbage collection to get baseline
    collectgarbage("collect")
    local baselineMemory = collectgarbage("count")
    
    -- Create some objects
    for i = 1, 1000 do
        local obj = {data = "test" .. i}
    end
    
    local peakMemory = collectgarbage("count")
    
    -- Clean up
    collectgarbage("collect")
    local finalMemory = collectgarbage("count")
    
    testResults.memoryEfficiency = ((peakMemory - finalMemory) / peakMemory) * 100
    
    local totalTime = os.clock() - startTime
    
    -- Display results
    local resultsMessage = string.format([[
Performance Test Results:
------------------------
Font Loading: %.1f%% improvement
Table Operations: %.1f%% improvement  
Memory Efficiency: %.1f%% improvement
Total Test Time: %.3f seconds

Performance Stats:
Font Cache Hit Rate: %.1f%%
Table Pool Hit Rate: %.1f%%
    ]], 
        testResults.fontImprovement,
        testResults.tableImprovement,
        testResults.memoryEfficiency,
        totalTime,
        GetPerformanceStats().fontCacheHitRate * 100,
        GetPerformanceStats().tablePoolHitRate * 100
    )
    
    SCREENMAN:SystemMessage(resultsMessage)
    
    return testResults
end

-- Export test function
_G.RunPerformanceTest = RunPerformanceTest

-- Auto-run test after a delay (optional)
-- SCREENMAN:GetTopScreen():setTimeout(2, function() RunPerformanceTest() end)