return (function()
--[[
    ================================================================================
    DEXECHUB - UNIVERSAL DIAGNOSTIC & DEBUG LOGGER (V1.0)
    Captures every action, button click, runtime error, stack trace, and executor API.
    ================================================================================
]]

local Logger = {
    Logs = {},
    MaxLogs = 500,
    Listeners = {},
    Initialized = false,
}

local function getTimestamp()
    local t = os.time()
    local ms = math.floor((tick() % 1) * 1000)
    return string.format("%s.%03d", os.date("%H:%M:%S", t), ms)
end

function Logger:Log(level, category, message, details)
    level = level or "INFO"
    category = category or "General"
    local timestamp = getTimestamp()
    
    local entry = {
        Time = timestamp,
        Level = level,
        Category = category,
        Message = tostring(message),
        Details = details and tostring(details) or nil,
        FullText = string.format("[%s] [%s] [%s] %s%s",
            timestamp, level, category, tostring(message),
            details and ("\n  -> Details / Stack: " .. tostring(details)) or ""
        )
    }
    
    table.insert(self.Logs, entry)
    while #self.Logs > self.MaxLogs do
        table.remove(self.Logs, 1)
    end
    
    -- Print to Roblox client output (F9 console)
    local consoleTag = string.format("[DexecHub][%s][%s]", level, category)
    if level == "ERROR" then
        warn(consoleTag .. " " .. tostring(message) .. (details and ("\n" .. tostring(details)) or ""))
    elseif level == "WARN" then
        warn(consoleTag .. " " .. tostring(message))
    end
    
    -- Dispatch to live listeners (UI terminal)
    for _, listener in ipairs(self.Listeners) do
        pcall(listener, entry)
    end
    
    -- Auto-save continuously to DexecHub_Log.txt in executor workspace
    pcall(function()
        if appendfile then
            appendfile("DexecHub_Log.txt", entry.FullText .. "\n")
        elseif writefile and (#self.Logs % 5 == 0) then
            writefile("DexecHub_Log.txt", self:Dump())
        end
    end)
    
    return entry
end

function Logger:OnLog(callback)
    table.insert(self.Listeners, callback)
end

function Logger:Dump()
    local lines = {}
    for _, e in ipairs(self.Logs) do
        table.insert(lines, e.FullText)
    end
    return table.concat(lines, "\n")
end

function Logger:Clear()
    self.Logs = {}
    for _, listener in ipairs(self.Listeners) do
        pcall(listener, nil)
    end
    self:Log("INFO", "Logger", "Log console cleared successfully.")
end

function Logger:Copy()
    local text = self:Dump()
    local copied = false
    
    pcall(function()
        local clipFn = rawget(_G, "setclipboard") or rawget(_G, "toclipboard")
        if clipFn then
            clipFn(text)
            copied = true
        else
            local synTable = rawget(_G, "syn") or rawget(_G, "Syn")
            local synClip = synTable and typeof(synTable) == "table" and rawget(synTable, "set_clipboard")
            if synClip then
                synClip(text)
                copied = true
            end
        end
    end)
    
    if copied then
        self:Log("SUCCESS", "Clipboard", "Logs copied to clipboard successfully!")
        return true
    else
        self:Log("WARN", "Clipboard", "setclipboard function not supported by current executor.")
        return false, text
    end
end

function Logger:SaveToFile(filename)
    filename = filename or "DexecHub_Debug.log"
    local text = self:Dump()
    local saved = false
    
    pcall(function()
        if writefile then
            writefile(filename, text)
            saved = true
        end
    end)
    
    if saved then
        self:Log("SUCCESS", "FileSystem", "Logs saved to file: " .. filename)
        return true
    else
        self:Log("WARN", "FileSystem", "writefile not supported by current executor.")
        return false
    end
end

function Logger:WrapCallback(elemType, elemName, fn)
    if typeof(fn) ~= "function" then return fn end
    
    -- Extract function metadata via debug.info / debug.getinfo if possible
    local meta = "unknown"
    pcall(function()
        if debug and debug.info then
            local s, l, n = debug.info(fn, "sln")
            meta = string.format("src=%s line=%s name=%s", tostring(s), tostring(l), tostring(n))
        elseif debug and debug.getinfo then
            local info = debug.getinfo(fn)
            meta = string.format("src=%s line=%s name=%s", tostring(info.source), tostring(info.currentline), tostring(info.name))
        end
    end)
    
    return function(...)
        local args = {...}
        Logger:Log("ACTION", elemType, string.format("Triggered [%s] | %s", elemName, meta))
        local t0 = tick()
        
        local success, result = xpcall(function()
            return fn(unpack(args))
        end, function(err)
            local trace = ""
            pcall(function()
                trace = debug.traceback and debug.traceback("", 2) or ""
            end)
            return tostring(err) .. "\n" .. trace
        end)
        
        local elapsed = math.floor((tick() - t0) * 1000)
        
        if success then
            Logger:Log("SUCCESS", elemType, string.format("[%s] OK (%dms)", elemName, elapsed))
            return result
        else
            Logger:Log("ERROR", elemType, string.format("[%s] FAILED (%dms): %s", elemName, elapsed, tostring(result)))
            return nil
        end
    end
end

function Logger:ScanEnvironment()
    self:Log("ENV", "Diagnostic", "================ START DEXECHUB DIAGNOSTIC ================")
    
    -- 1. Identify Executor
    local execName = "Unknown"
    pcall(function()
        local _idexec1 = rawget(_G, "identifyexecutor") or (getfenv and rawget(getfenv(), "identifyexecutor"))
        local _getexec = rawget(_G, "getexecutorname") or (getfenv and rawget(getfenv(), "getexecutorname"))
        local _idexec2 = rawget(_G, "identify_executor") or (getfenv and rawget(getfenv(), "identify_executor"))
        if typeof(_idexec1) == "function" then
            local r1, r2 = _idexec1()
            if typeof(r1) == "string" and r1 ~= "" then
                execName = r1 .. (r2 and (" " .. tostring(r2)) or "")
            end
        elseif typeof(_getexec) == "function" then
            local r = _getexec()
            if typeof(r) == "string" and r ~= "" then execName = r end
        elseif typeof(_idexec2) == "function" then
            local r = _idexec2()
            if typeof(r) == "string" and r ~= "" then execName = r end
        end
    end)
    if execName == "Unknown" or execName == "" then
        if rawget(_G, "syn") then execName = "Synapse X"
        elseif rawget(_G, "KRNL_LOADED") then execName = "Krnl"
        elseif rawget(_G, "fluxus") then execName = "Fluxus"
        elseif rawget(_G, "delta") then execName = "Delta"
        elseif rawget(_G, "is_sirhurt_closure") then execName = "SirHurt"
        elseif rawget(_G, "pebc_create") then execName = "ProtoSmasher"
        elseif rawget(_G, "SENTINEL_LOADED") then execName = "Sentinel"
        elseif rawget(_G, "getrenv") then execName = "Level 7/8 Executor"
        else execName = "Standard Executor"
        end
    end
    self:Log("ENV", "Executor", "Detected Executor: " .. execName)
    
    -- 2. Verify Executor APIs
    local apis = {
        {"hookfunction", typeof(hookfunction) == "function"},
        {"hookmetamethod", typeof(hookmetamethod) == "function"},
        {"newcclosure", typeof(newcclosure) == "function"},
        {"getgc", typeof(getgc) == "function"},
        {"getrenv", typeof(getrenv) == "function"},
        {"getgenv", typeof(getgenv) == "function"},
        {"getrawmetatable", typeof(getrawmetatable) == "function"},
        {"setreadonly", typeof(setreadonly) == "function"},
        {"debug.info", debug and typeof(debug.info) == "function"},
        {"debug.getinfo", debug and typeof(debug.getinfo) == "function"},
        {"writefile", typeof(writefile) == "function"},
        {"readfile", typeof(readfile) == "function"},
        {"setclipboard", typeof(setclipboard) == "function" or typeof(toclipboard) == "function"},
        {"firetouchinterest", typeof(firetouchinterest) == "function"},
        {"fireclickdetector", typeof(fireclickdetector) == "function"},
        {"Drawing", typeof(Drawing) == "table" and typeof(Drawing.new) == "function"},
        {"HttpGet", game and typeof(game.HttpGet) == "function"},
        {"request", typeof(request) == "function" or (syn and typeof(syn.request) == "function")},
    }
    
    local apiLines = {}
    for _, item in ipairs(apis) do
        local okStr = item[2] and "[OK] Supported" or "[!] Missing"
        table.insert(apiLines, string.format("%s: %s", item[1], okStr))
    end
    self:Log("ENV", "APIs", "Executor APIs Status:\n  - " .. table.concat(apiLines, "\n  - "))
    
    -- 3. Memory & getgc Inspection
    pcall(function()
        local mem = gcinfo and gcinfo() or 0
        self:Log("ENV", "Memory", string.format("Current RAM usage: %.2f MB", mem / 1024))
        
        if getgc then
            local gcCount = 0
            local funcCount = 0
            local tblCount = 0
            local gc = getgc(true)
            for _, item in ipairs(gc) do
                gcCount = gcCount + 1
                if typeof(item) == "function" then funcCount = funcCount + 1
                elseif typeof(item) == "table" then tblCount = tblCount + 1 end
            end
            self:Log("ENV", "getgc", string.format("getgc scan: %d objects (%d functions, %d tables)", gcCount, funcCount, tblCount))
        else
            self:Log("WARN", "getgc", "getgc not available on this executor.")
        end
    end)
    
    -- 4. Game & LocalPlayer Context
    pcall(function()
        local Players = game:GetService("Players")
        local lp = Players.LocalPlayer
        local char = lp and lp.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        
        local gameInfo = string.format("PlaceId: %s | JobId: %s | Players on Server: %d",
            tostring(game.PlaceId), tostring(game.JobId), #Players:GetPlayers())
        self:Log("ENV", "Game", gameInfo)
        
        local playerInfo = string.format("Player: %s (Id: %d) | Char loaded: %s | RootPart: %s | Humanoid: %s",
            lp and lp.Name or "N/A", lp and lp.UserId or 0,
            char and "YES" or "NO",
            root and ("YES @ " .. tostring(math.floor(root.Position.X)) .. ", " .. tostring(math.floor(root.Position.Y)) .. ", " .. tostring(math.floor(root.Position.Z))) or "NO",
            hum and ("YES (HP: " .. tostring(hum.Health) .. "/" .. tostring(hum.MaxHealth) .. ", WalkSpeed: " .. tostring(hum.WalkSpeed) .. ", Sit: " .. tostring(hum.Sit) .. ")") or "NO"
        )
        self:Log("ENV", "Character", playerInfo)
        
        local backpack = lp and lp:FindFirstChildOfClass("Backpack")
        if backpack then
            local tools = {}
            for _, item in ipairs(backpack:GetChildren()) do
                table.insert(tools, item.Name)
            end
            self:Log("ENV", "Backpack", string.format("Backpack items (%d): %s", #tools, #tools > 0 and table.concat(tools, ", ") or "Empty"))
        end
    end)
    
    self:Log("ENV", "Diagnostic", "================ END DEXECHUB DIAGNOSTIC ================")
    return self:Dump()
end

-- Initialize first log
Logger:Log("INFO", "System", "DexecHub Diagnostic & Debug Engine initialized.")

return Logger

end)()
