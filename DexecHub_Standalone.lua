--[[
    DexecHub | Modular Edition (Matcha UI + Universal External + 380+ Games)
    Modules live in modules/ (loaded locally or via GitHub cloud fallback)
]]

local function getCloudBase()
    local base = (getgenv and getgenv().__DexecCloudBase) or rawget(_G, "__DexecCloudBase")
    if type(base) == "string" and base ~= "" and not base:find("SEU_USUARIO") then
        return base
    end
    return nil
end

local function resolveScriptFile(subDir, fileName, fallbackUrls)
    local paths = {
        subDir .. "/" .. fileName,
        "workspace/" .. subDir .. "/" .. fileName,
        "DexecHub/" .. subDir .. "/" .. fileName,
        "DexecHub_Launch/" .. subDir .. "/" .. fileName,
    }
    local lastLoadError = nil
    for _, p in ipairs(paths) do
        local fn
        if loadfile then
            pcall(function()
                local f, err = loadfile(p)
                if f then fn = f elseif err then lastLoadError = err end
            end)
        end
        if not fn and readfile and loadstring then
            pcall(function()
                local content = readfile(p)
                if type(content) == "string" and #content > 0 then
                    local f, err = loadstring(content)
                    if f then fn = f elseif err then lastLoadError = err end
                end
            end)
        end
        if fn and typeof(fn) == "function" then
            return fn, p, nil
        end
    end

    local cloudBase = getCloudBase()
    if cloudBase and game.HttpGet then
        local safeName = fileName:gsub(" ", "%%20"):gsub("%[", "%%5B"):gsub("%]", "%%5D")
        local cloudUrl = cloudBase .. subDir .. "/" .. safeName
        local okReq, body = pcall(game.HttpGet, game, cloudUrl)
        if okReq and type(body) == "string" and #body > 50 then
            local okParse, fn = pcall(loadstring, body)
            if okParse and typeof(fn) == "function" then
                return fn, cloudUrl, nil
            end
        end
    end

    if fallbackUrls and type(fallbackUrls) == "table" and game.HttpGet then
        for _, url in ipairs(fallbackUrls) do
            local okReq, body = pcall(game.HttpGet, game, url)
            if okReq and type(body) == "string" and #body > 0 then
                local okParse, fn = pcall(loadstring, body)
                if okParse and typeof(fn) == "function" then
                    return fn, url, nil
                end
            end
        end
    end

    return nil, nil, lastLoadError
end

local function loadModule(fileName)
    local fn, src, err = resolveScriptFile("modules", fileName)
    if not fn then
        warn("[DexecHub] Failed to load module modules/" .. tostring(fileName) .. (err and (": " .. tostring(err)) or ""))
        return nil
    end
    local ok, res = pcall(fn)
    if not ok then
        warn("[DexecHub] Error running module modules/" .. tostring(fileName) .. ": " .. tostring(res))
        return nil
    end
    return res
end

local Logger  = ((function()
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

end)())
local Bypass  = ((function()
--[[
    ================================================================================
    DEXECHUB - SECURITY & ANTI-CHEAT BYPASS MODULE (V2.0 Enhanced)
    Extracted and refined from Sealix Protection Engine
    ================================================================================
]]

local Bypass = {
    Initialized = false,
    Hooks = {},
    ScanAttempts = 0,
    KicksBlocked = 0,
    LastScanTime = 0,
    Protections = {
        AdonisGC = false,
        DebugGuard = false,
        AntiKick = false,
    }
}

function Bypass:Init(force)
    if self.Initialized and not force then return self:GetStatus() end
    self.Initialized = true
    self.ScanAttempts = self.ScanAttempts + 1
    self.LastScanTime = os.time()
    
    local detectedHooked = 0
    local killHooked = 0
    local tablesChecked = 0

    -- 1. Adonis Anti-Cheat Hook (getgc scanner)
    pcall(function()
        if hookfunction and newcclosure and getgc then
            local gc = getgc(true)
            for _, tbl in ipairs(gc) do
                if typeof(tbl) == "table" then
                    tablesChecked = tablesChecked + 1
                    local detected = rawget(tbl, "Detected")
                    local kill = rawget(tbl, "Kill")
                    
                    if typeof(detected) == "function" then
                        local alreadyHooked = false
                        for _, h in ipairs(self.Hooks) do
                            if h == detected then alreadyHooked = true break end
                        end
                        if not alreadyHooked then
                            hookfunction(detected, newcclosure(function(...)
                                return true
                            end))
                            table.insert(self.Hooks, detected)
                            detectedHooked = detectedHooked + 1
                        end
                    end
                    
                    if typeof(kill) == "function" and rawget(tbl, "Process") then
                        local alreadyHooked = false
                        for _, h in ipairs(self.Hooks) do
                            if h == kill then alreadyHooked = true break end
                        end
                        if not alreadyHooked then
                            hookfunction(kill, newcclosure(function(...)
                                return nil
                            end))
                            table.insert(self.Hooks, kill)
                            killHooked = killHooked + 1
                        end
                    end
                end
            end
            self.Protections.AdonisGC = true
        end
    end)

    -- 2. Debug Information Stack Guard (prevents anti-cheat from inspecting hooks)
    pcall(function()
        if getrenv and getrenv().debug and getrenv().debug.info and hookfunction and newcclosure then
            local originalInfo = getrenv().debug.info
            local alreadyGuarded = false
            for _, h in ipairs(self.Hooks) do
                if h == originalInfo then alreadyGuarded = true break end
            end
            if not alreadyGuarded then
                hookfunction(originalInfo, newcclosure(function(...)
                    local target = ...
                    for _, hookedFn in ipairs(self.Hooks) do
                        if target == hookedFn then
                            return coroutine.yield(coroutine.running())
                        end
                    end
                    return originalInfo(...)
                end))
                table.insert(self.Hooks, originalInfo)
                self.Protections.DebugGuard = true
            end
        end
    end)

    -- 3. Teleport & Kick Interception
    pcall(function()
        local gmt = getrawmetatable and getrawmetatable(game)
        if gmt and setreadonly and hookfunction and not self.Protections.AntiKick then
            setreadonly(gmt, false)
            local oldNamecall = gmt.__namecall
            gmt.__namecall = newcclosure(function(selfObj, ...)
                local method = getnamecallmethod()
                if (method == "Kick" or method == "kick") and selfObj == game:GetService("Players").LocalPlayer then
                    Bypass.KicksBlocked = Bypass.KicksBlocked + 1
                    warn("[DexecHub Bypass] Blocked malicious Kick attempt! Total blocked: " .. tostring(Bypass.KicksBlocked))
                    return nil
                end
                return oldNamecall(selfObj, ...)
            end)
            setreadonly(gmt, true)
            self.Protections.AntiKick = true
        end
    end)

    return self:GetStatus()
end

function Bypass:Reapply()
    return self:Init(true)
end


function Bypass:GetStatus()
    local mem = 0
    pcall(function()
        mem = gcinfo and gcinfo() or 0
    end)
    local exec = "Unknown"
    pcall(function()
        local _idexec1 = rawget(_G, "identifyexecutor") or (getfenv and rawget(getfenv(), "identifyexecutor"))
        local _getexec = rawget(_G, "getexecutorname") or (getfenv and rawget(getfenv(), "getexecutorname"))
        local _idexec2 = rawget(_G, "identify_executor") or (getfenv and rawget(getfenv(), "identify_executor"))
        if typeof(_idexec1) == "function" then
            local r1, r2 = _idexec1()
            if typeof(r1) == "string" and r1 ~= "" then
                exec = r1 .. (r2 and (" " .. tostring(r2)) or "")
            end
        elseif typeof(_getexec) == "function" then
            local r = _getexec()
            if typeof(r) == "string" and r ~= "" then exec = r end
        elseif typeof(_idexec2) == "function" then
            local r = _idexec2()
            if typeof(r) == "string" and r ~= "" then exec = r end
        end
    end)
    if exec == "Unknown" or exec == "" then
        if rawget(_G, "syn") then exec = "Synapse X"
        elseif rawget(_G, "KRNL_LOADED") then exec = "Krnl"
        elseif rawget(_G, "fluxus") then exec = "Fluxus"
        elseif rawget(_G, "delta") then exec = "Delta"
        elseif rawget(_G, "is_sirhurt_closure") then exec = "SirHurt"
        elseif rawget(_G, "pebc_create") then exec = "ProtoSmasher"
        elseif rawget(_G, "SENTINEL_LOADED") then exec = "Sentinel"
        elseif rawget(_G, "getrenv") then exec = "Level 7/8 Executor"
        else exec = "Standard Executor"
        end
    end
    return {
        Initialized = self.Initialized,
        TotalHooks = #self.Hooks,
        KicksBlocked = self.KicksBlocked,
        ScanAttempts = self.ScanAttempts,
        Protections = self.Protections,
        MemoryMB = math.floor((mem / 1024) * 100) / 100,
        Executor = exec,
    }
end

-- Auto-initialize asynchronously so getgc(true) never blocks UI startup
task.spawn(function()
    Bypass:Init()
end)

return Bypass

end)())
local Library = ((function()
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")

local Library = { Version = "3.0-ImGui", _ActiveWindow = nil }

local THEMES = {
	["Matcha"]                  = { Accent = Color3.fromRGB(158, 228, 147), AccentText = Color3.fromRGB(14, 22, 14) },
	["Monochrome"]              = { Accent = Color3.fromRGB(244, 244, 245), AccentText = Color3.fromRGB(17, 17, 19) },
	["Purple & Black (Default)"]= { Accent = Color3.fromRGB(244, 244, 245), AccentText = Color3.fromRGB(17, 17, 19) },
	["Cyan & Black"]            = { Accent = Color3.fromRGB(56, 189, 248),  AccentText = Color3.fromRGB(12, 16, 22) },
	["Red & Black"]             = { Accent = Color3.fromRGB(248, 113, 113), AccentText = Color3.fromRGB(18, 12, 12) },
	["Midnight"]                = { Accent = Color3.fromRGB(129, 140, 248), AccentText = Color3.fromRGB(14, 14, 22) },
	["OLED"]                    = { Accent = Color3.fromRGB(255, 255, 255), AccentText = Color3.fromRGB(0, 0, 0) },
	["Neon"]                    = { Accent = Color3.fromRGB(74, 222, 128),  AccentText = Color3.fromRGB(10, 18, 12) },
	["Forest"]                  = { Accent = Color3.fromRGB(52, 211, 153),  AccentText = Color3.fromRGB(10, 18, 14) },
	["Gold"]                    = { Accent = Color3.fromRGB(250, 204, 21),  AccentText = Color3.fromRGB(18, 16, 10) },
	["Light Theme"]             = { Accent = Color3.fromRGB(228, 228, 231), AccentText = Color3.fromRGB(24, 24, 27) },
}

local C = {
	Card       = Color3.fromRGB(17, 17, 20),
	CardAlt    = Color3.fromRGB(28, 28, 32),
	CardHover  = Color3.fromRGB(36, 36, 41),
	Border     = Color3.fromRGB(40, 40, 46),
	Text       = Color3.fromRGB(244, 244, 245),
	TextMuted  = Color3.fromRGB(156, 163, 175),
	TextDim    = Color3.fromRGB(107, 114, 128),
	SwitchOff  = Color3.fromRGB(45, 45, 52),
	Accent     = Color3.fromRGB(158, 228, 147),
	AccentText = Color3.fromRGB(14, 22, 14),
}

local ICON_GLYPHS = {
	speed = "", gps_fixed = "", build = "", settings = "",
	visibility = "", shield = "", terminal = "", flash_on = "",
	home = "", check = "", bell = "", info = "",
	file_download = "", settings_applications = "", folder = "",
}

local function tw(obj, dur, props)
	local ok, t = pcall(TweenService.Create, TweenService, obj, TweenInfo.new(dur or 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	if ok and t then t:Play() end
	return t
end

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = parent
	return c
end

local function stroke(parent, col, th, tr)
	local s = Instance.new("UIStroke")
	s.Color = col or C.Border
	s.Thickness = th or 1
	s.Transparency = tr or 0.25
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function pad(parent, t, b, l, r)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, t or 0)
	p.PaddingBottom = UDim.new(0, b or 0)
	p.PaddingLeft = UDim.new(0, l or 0)
	p.PaddingRight = UDim.new(0, r or 0)
	p.Parent = parent
	return p
end

local function listLayout(parent, gap, dir, hAlign, vAlign)
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, gap or 6)
	l.FillDirection = dir or Enum.FillDirection.Vertical
	l.HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left
	l.VerticalAlignment = vAlign or Enum.VerticalAlignment.Top
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

function Library:CreateWindow(cfg)
	cfg = cfg or {}
	local W = {
		Tabs = {},
		Logger = cfg.Logger,
		Theme = "Matcha",
		_toggleKey = cfg.Keybind or Enum.KeyCode.RightShift,
		_visible = true,
		_accentListeners = {},
		_conns = {},
	}

	local parentGui = nil
	pcall(function()
		if gethui then parentGui = gethui() end
	end)
	if not parentGui then
		pcall(function() parentGui = CoreGui end)
	end
	if not parentGui then
		parentGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	end

	pcall(function()
		local old = parentGui:FindFirstChild("DexecHub_ImGui")
		if old then old:Destroy() end
	end)

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "DexecHub_ImGui"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.IgnoreGuiInset = true
	screenGui.Parent = parentGui

	-- Root container (centered, draggable via top navbar)
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.new(0.5, 0, 0, 26)
	root.Size = UDim2.new(0, 760, 0, 600)
	root.Parent = screenGui

	-- Top Floating Pill Navbar
	local topRow = Instance.new("Frame")
	topRow.Name = "TopRow"
	topRow.BackgroundTransparency = 1
	topRow.AnchorPoint = Vector2.new(0.5, 0)
	topRow.Position = UDim2.new(0.5, 0, 0, 0)
	topRow.Size = UDim2.new(1, 0, 0, 36)
	topRow.Parent = root

	local navPill = Instance.new("Frame")
	navPill.Name = "NavPill"
	navPill.AnchorPoint = Vector2.new(0.5, 0.5)
	navPill.Position = UDim2.new(0.5, 0, 0.5, 0)
	navPill.Size = UDim2.new(0, 0, 0, 34)
	navPill.AutomaticSize = Enum.AutomaticSize.X
	navPill.BackgroundColor3 = C.Card
	navPill.BackgroundTransparency = 0.06
	navPill.Parent = topRow
	corner(navPill, 17)
	stroke(navPill, C.Border, 1, 0.2)
	pad(navPill, 4, 4, 8, 8)
	listLayout(navPill, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)

	-- Dragging by navPill
	do
		local dragging, dragStart, startPos = false, nil, nil
		navPill.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = true
				dragStart = inp.Position
				startPos = root.Position
			end
		end)
		table.insert(W._conns, UserInputService.InputChanged:Connect(function(inp)
			if dragging and inp.UserInputType == Enum.UserInputType.MouseMovement then
				local delta = inp.Position - dragStart
				root.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end))
		table.insert(W._conns, UserInputService.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = false
			end
		end))
	end

	-- SubTab Pill Bar (centered below TopRow)
	local subTabBar = Instance.new("Frame")
	subTabBar.Name = "SubTabBar"
	subTabBar.AnchorPoint = Vector2.new(0.5, 0)
	subTabBar.Position = UDim2.new(0.5, 0, 0, 42)
	subTabBar.Size = UDim2.new(0, 0, 0, 26)
	subTabBar.AutomaticSize = Enum.AutomaticSize.X
	subTabBar.BackgroundColor3 = C.Card
	subTabBar.BackgroundTransparency = 0.06
	subTabBar.Visible = false
	subTabBar.Parent = root
	corner(subTabBar, 13)
	stroke(subTabBar, C.Border, 1, 0.25)
	pad(subTabBar, 3, 3, 4, 4)
	listLayout(subTabBar, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)

	-- Content Scrolling Area (below subTabBar)
	local contentArea = Instance.new("ScrollingFrame")
	contentArea.Name = "ContentArea"
	contentArea.BackgroundTransparency = 1
	contentArea.BorderSizePixel = 0
	contentArea.Position = UDim2.new(0, 0, 0, 76)
	contentArea.Size = UDim2.new(1, 0, 1, -142)
	contentArea.CanvasSize = UDim2.new(0, 0, 0, 0)
	contentArea.AutomaticCanvasSize = Enum.AutomaticSize.Y
	contentArea.ScrollBarThickness = 3
	contentArea.ScrollBarImageColor3 = C.Border
	contentArea.Parent = root

	-- Bottom Mini Dock (anchored to actual bottom of screen, never in the middle)
	local dock = Instance.new("Frame")
	dock.Name = "BottomDock"
	dock.AnchorPoint = Vector2.new(0.5, 1)
	dock.Position = UDim2.new(0.5, 0, 1, -14)
	dock.Size = UDim2.new(0, 0, 0, 32)
	dock.AutomaticSize = Enum.AutomaticSize.X
	dock.BackgroundColor3 = C.Card
	dock.BackgroundTransparency = 0.08
	dock.Parent = screenGui
	corner(dock, 17)
	stroke(dock, C.Border, 1, 0.2)
	pad(dock, 0, 0, 14, 14)
	listLayout(dock, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)

	local dockTitle = Instance.new("TextLabel")
	dockTitle.BackgroundTransparency = 1
	dockTitle.AutomaticSize = Enum.AutomaticSize.X
	dockTitle.Size = UDim2.new(0, 0, 1, 0)
	dockTitle.Font = Enum.Font.GothamBold
	dockTitle.TextSize = 12
	dockTitle.TextColor3 = C.Text
	dockTitle.Text = "DexecHub"
	dockTitle.Parent = dock

	local dockHint = Instance.new("TextLabel")
	dockHint.BackgroundTransparency = 1
	dockHint.AutomaticSize = Enum.AutomaticSize.X
	dockHint.Size = UDim2.new(0, 0, 1, 0)
	dockHint.Font = Enum.Font.Gotham
	dockHint.TextSize = 11
	dockHint.TextColor3 = C.TextDim
	dockHint.Text = "RightShift  hide"
	dockHint.Parent = dock

	-- Top-Right FPS & Clock Badge
	local fpsBadge = Instance.new("Frame")
	fpsBadge.Name = "FpsBadge"
	fpsBadge.AnchorPoint = Vector2.new(1, 0)
	fpsBadge.Position = UDim2.new(1, -16, 0, 14)
	fpsBadge.Size = UDim2.new(0, 112, 0, 26)
	fpsBadge.BackgroundColor3 = C.Card
	fpsBadge.BackgroundTransparency = 0.1
	fpsBadge.Parent = screenGui
	corner(fpsBadge, 8)
	stroke(fpsBadge, C.Border, 1, 0.25)

	local fpsLabel = Instance.new("TextLabel")
	fpsLabel.BackgroundTransparency = 1
	fpsLabel.Size = UDim2.new(1, 0, 1, 0)
	fpsLabel.Font = Enum.Font.GothamMedium
	fpsLabel.TextSize = 11
	fpsLabel.TextColor3 = C.TextMuted
	fpsLabel.Text = "60 fps | --:--"
	fpsLabel.Parent = fpsBadge

	do
		local frames, lastT = 0, os.clock()
		table.insert(W._conns, RunService.RenderStepped:Connect(function()
			frames = frames + 1
			local now = os.clock()
			if now - lastT >= 1 then
				local fps = math.floor(frames / (now - lastT) + 0.5)
				frames = 0
				lastT = now
				fpsLabel.Text = string.format("%d fps | %s", fps, os.date("%H:%M"))
			end
		end))
	end

	-- Notifications Container (bottom-right)
	local notifHolder = Instance.new("Frame")
	notifHolder.Name = "Notifications"
	notifHolder.AnchorPoint = Vector2.new(1, 1)
	notifHolder.Position = UDim2.new(1, -16, 1, -16)
	notifHolder.Size = UDim2.new(0, 290, 0, 300)
	notifHolder.BackgroundTransparency = 1
	notifHolder.Parent = screenGui
	listLayout(notifHolder, 8, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)

	-- Floating HUD Toggle Button (bottom-left, draggable)
	local hudBtn = Instance.new("TextButton")
	hudBtn.Name = "HudToggleBtn"
	hudBtn.AnchorPoint = Vector2.new(0, 1)
	hudBtn.Position = UDim2.new(0, 18, 1, -18)
	hudBtn.Size = UDim2.new(0, 88, 0, 32)
	hudBtn.BackgroundColor3 = C.Card
	hudBtn.BackgroundTransparency = 0.08
	hudBtn.Font = Enum.Font.GothamBold
	hudBtn.TextSize = 12
	hudBtn.TextColor3 = C.Text
	hudBtn.Text = "Dexec"
	hudBtn.AutoButtonColor = false
	hudBtn.ZIndex = 50
	hudBtn.Parent = screenGui
	corner(hudBtn, 16)
	stroke(hudBtn, C.Border, 1, 0.2)

	-- Toggle Menu Visibility (RightShift by default)
	local function setMenuVisible(state)
		W._visible = state
		root.Visible = state
		dock.Visible = state
		hudBtn.TextColor3 = state and C.Text or C.TextMuted
	end

	do
		local hudDrag, hudMoved, hudStart, hudPos = false, false, nil, nil
		hudBtn.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				hudDrag = true
				hudMoved = false
				hudStart = inp.Position
				hudPos = hudBtn.Position
			end
		end)
		table.insert(W._conns, UserInputService.InputChanged:Connect(function(inp)
			if hudDrag and inp.UserInputType == Enum.UserInputType.MouseMovement then
				local delta = inp.Position - hudStart
				if delta.Magnitude > 5 then
					hudMoved = true
					hudBtn.Position = UDim2.new(hudPos.X.Scale, hudPos.X.Offset + delta.X, hudPos.Y.Scale, hudPos.Y.Offset + delta.Y)
				end
			end
		end))
		table.insert(W._conns, UserInputService.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				if hudDrag and not hudMoved then
					setMenuVisible(not W._visible)
				end
				hudDrag = false
			end
		end))
	end

	table.insert(W._conns, UserInputService.InputBegan:Connect(function(inp)
		if UserInputService:GetFocusedTextBox() then return end
		if inp.KeyCode == W._toggleKey then
			setMenuVisible(not W._visible)
		end
	end))

	local function registerAccent(fn)
		table.insert(W._accentListeners, fn)
		pcall(fn, C.Accent, C.AccentText)
	end

	function W:GetIconAsset(name)
		return nil
	end

	W._unloadCallbacks = {}

	local function saveHubConfig()
		pcall(function()
			if writefile then
				local hs = game:GetService("HttpService")
				local data = hs:JSONEncode({
					Theme = W.Theme,
					ToggleKey = W._toggleKey and W._toggleKey.Name or "RightShift",
				})
				writefile("DexecHub_Config.json", data)
			end
		end)
	end

	function W:OnUnload(fn)
		if type(fn) == "function" then
			table.insert(W._unloadCallbacks, fn)
		end
	end

	function W:SetToggleKeybind(key, skipSave)
		if key then
			W._toggleKey = key
			dockHint.Text = tostring(key.Name) .. "  hide"
			if not skipSave then saveHubConfig() end
		end
	end

	function W:SetTheme(themeName, skipSave)
		local th = THEMES[themeName]
		if th then
			W.Theme = themeName
			C.Accent = th.Accent
			C.AccentText = th.AccentText
			for _, fn in ipairs(W._accentListeners) do
				pcall(fn, C.Accent, C.AccentText)
			end
			if not skipSave then saveHubConfig() end
			return true
		end
		return false
	end

	function W:Notify(nc)
		nc = nc or {}
		local dur = nc.Duration or 4
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, 0, 0, 58)
		card.BackgroundColor3 = C.Card
		card.BackgroundTransparency = 0.04
		card.ClipsDescendants = true
		card.Parent = notifHolder
		corner(card, 10)
		stroke(card, C.Border, 1, 0.2)

		local tLbl = Instance.new("TextLabel")
		tLbl.BackgroundTransparency = 1
		tLbl.Position = UDim2.new(0, 12, 0, 8)
		tLbl.Size = UDim2.new(1, -24, 0, 16)
		tLbl.Font = Enum.Font.GothamBold
		tLbl.TextSize = 12
		tLbl.TextXAlignment = Enum.TextXAlignment.Left
		tLbl.TextColor3 = C.Text
		tLbl.Text = tostring(nc.Title or "DexecHub")
		tLbl.Parent = card

		local mLbl = Instance.new("TextLabel")
		mLbl.BackgroundTransparency = 1
		mLbl.Position = UDim2.new(0, 12, 0, 25)
		mLbl.Size = UDim2.new(1, -24, 0, 26)
		mLbl.Font = Enum.Font.Gotham
		mLbl.TextSize = 11
		mLbl.TextXAlignment = Enum.TextXAlignment.Left
		mLbl.TextYAlignment = Enum.TextYAlignment.Top
		mLbl.TextWrapped = true
		mLbl.TextColor3 = C.TextMuted
		mLbl.Text = tostring(nc.Message or "")
		mLbl.Parent = card

		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = C.Accent
		bar.BorderSizePixel = 0
		bar.Position = UDim2.new(0, 0, 1, -2)
		bar.Size = UDim2.new(1, 0, 0, 2)
		bar.Parent = card

		tw(bar, dur, { Size = UDim2.new(0, 0, 0, 2) })
		task.delay(dur, function()
			if card and card.Parent then card:Destroy() end
		end)
	end

	function W:Toggle()
		setMenuVisible(not W._visible)
	end

	function W:SetFloatingButtonVisible(vis)
		hudBtn.Visible = (vis == true)
	end

	W.Config = {
		Save = function() end,
		Load = function() end,
	}

	function W:Destroy()
		for _, fn in ipairs(W._unloadCallbacks) do
			pcall(fn)
		end
		W._unloadCallbacks = {}
		for _, c in ipairs(W._conns) do
			pcall(function() c:Disconnect() end)
		end
		W._conns = {}
		pcall(function()
			local ad = rawget(_G, "__DexecObsidianAdapter")
			if ad and ad.Unload then ad:Unload() end
		end)
		if screenGui and screenGui.Parent then screenGui:Destroy() end
	end

	_G.__DexecHub_Cleanup = function()
		W:Destroy()
	end

	-- Helper: Build a 2-column page + Group API
	local function makePageAndGroupBuilder()
		local page = Instance.new("Frame")
		page.BackgroundTransparency = 1
		page.Size = UDim2.new(1, 0, 0, 0)
		page.AutomaticSize = Enum.AutomaticSize.Y
		page.Visible = false
		page.Parent = contentArea
		pad(page, 2, 16, 4, 4)

		local cols = Instance.new("Frame")
		cols.BackgroundTransparency = 1
		cols.Size = UDim2.new(1, 0, 0, 200)
		cols.Parent = page

		local leftCol = Instance.new("Frame")
		leftCol.BackgroundTransparency = 1
		leftCol.Position = UDim2.new(0, 0, 0, 0)
		leftCol.Size = UDim2.new(0.49, 0, 0, 0)
		leftCol.AutomaticSize = Enum.AutomaticSize.Y
		leftCol.Parent = cols
		local leftLayout = listLayout(leftCol, 12)

		local rightCol = Instance.new("Frame")
		rightCol.BackgroundTransparency = 1
		rightCol.Position = UDim2.new(0.51, 0, 0, 0)
		rightCol.Size = UDim2.new(0.49, 0, 0, 0)
		rightCol.AutomaticSize = Enum.AutomaticSize.Y
		rightCol.Parent = cols
		local rightLayout = listLayout(rightCol, 12)

		local function syncPageHeight()
			local h = math.max(leftLayout.AbsoluteContentSize.Y, rightLayout.AbsoluteContentSize.Y) + 18
			cols.Size = UDim2.new(1, 0, 0, h)
			page.Size = UDim2.new(1, 0, 0, h)
		end
		leftLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncPageHeight)
		rightLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncPageHeight)

		local groupCount = 0
		local detachedCards = {}
		page:GetPropertyChangedSignal("Visible"):Connect(function()
			for _, dc in ipairs(detachedCards) do
				if dc and dc.Parent then dc.Visible = page.Visible end
			end
		end)

		local function createGroup(gc)
			gc = gc or {}
			groupCount = groupCount + 1
			local targetCol = (gc.Side == "Right" or (gc.Side ~= "Left" and groupCount % 2 == 0)) and rightCol or leftCol

			local card = Instance.new("Frame")
			card.Name = "Group_" .. tostring(gc.Name or groupCount)
			card.BackgroundColor3 = C.Card
			card.BackgroundTransparency = 0.04
			card.Size = UDim2.new(1, 0, 0, 0)
			card.AutomaticSize = Enum.AutomaticSize.Y
			card.Parent = targetCol
			corner(card, 8)
			stroke(card, C.Border, 1, 0.25)
			pad(card, 10, 12, 12, 12)
			listLayout(card, 6)

			local header = Instance.new("TextLabel")
			header.BackgroundTransparency = 1
			header.Size = UDim2.new(1, 0, 0, 18)
			header.Font = Enum.Font.GothamBold
			header.TextSize = 13
			header.TextXAlignment = Enum.TextXAlignment.Left
			header.TextColor3 = C.Text
			header.Text = tostring(gc.Name or "Group")
			header.Active = true
			header.Parent = card
			local divider = Instance.new("Frame")
			divider.BackgroundColor3 = C.Border
			divider.BackgroundTransparency = 0.35
			divider.BorderSizePixel = 0
			divider.Size = UDim2.new(1, 0, 0, 1)
			divider.Parent = card

			-- Drag card freely anywhere on screen by holding its header
			do
				local dragging, detached, dragStart, startPos = false, false, nil, nil
				header.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then
						dragging = true
						dragStart = inp.Position
						if not detached then
							local absPos = card.AbsolutePosition
							local absSize = card.AbsoluteSize
							local rootPos = root.AbsolutePosition
							detached = true
							card.Size = UDim2.new(0, absSize.X, 0, 0)
							card.Position = UDim2.new(0, absPos.X - rootPos.X, 0, absPos.Y - rootPos.Y)
							card.ZIndex = 20
							card.Parent = root
							card.Visible = page.Visible
							table.insert(detachedCards, card)
						end
						startPos = card.Position
					end
				end)
				table.insert(W._conns, UserInputService.InputChanged:Connect(function(inp)
					if dragging and inp.UserInputType == Enum.UserInputType.MouseMovement then
						local delta = inp.Position - dragStart
						card.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
					end
				end))
				table.insert(W._conns, UserInputService.InputEnded:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then
						dragging = false
					end
				end))
			end

			local G = { _card = card }

			function G:CreateLabel(c)
				c = c or {}
				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(1, 0, 0, 0)
				lbl.AutomaticSize = Enum.AutomaticSize.Y
				lbl.Font = Enum.Font.Gotham
				lbl.TextSize = 11
				lbl.TextWrapped = true
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = C.TextMuted
				lbl.Text = tostring(c.Text or c.Name or "")
				lbl.Parent = card
				local obj = {}
				function obj:Set(t) lbl.Text = tostring(t or "") end
				return obj
			end

			function G:CreateParagraph(c)
				c = c or {}
				local box = Instance.new("Frame")
				box.BackgroundColor3 = C.CardAlt
				box.Size = UDim2.new(1, 0, 0, 0)
				box.AutomaticSize = Enum.AutomaticSize.Y
				box.Parent = card
				corner(box, 8)
				pad(box, 8, 8, 10, 10)
				listLayout(box, 4)

				local tLbl = Instance.new("TextLabel")
				tLbl.BackgroundTransparency = 1
				tLbl.Size = UDim2.new(1, 0, 0, 14)
				tLbl.Font = Enum.Font.GothamBold
				tLbl.TextSize = 11
				tLbl.TextXAlignment = Enum.TextXAlignment.Left
				tLbl.TextColor3 = C.Text
				tLbl.Text = tostring(c.Title or "")
				tLbl.Visible = (c.Title ~= nil and c.Title ~= "")
				tLbl.Parent = box

				local cLbl = Instance.new("TextLabel")
				cLbl.BackgroundTransparency = 1
				cLbl.Size = UDim2.new(1, 0, 0, 0)
				cLbl.AutomaticSize = Enum.AutomaticSize.Y
				cLbl.Font = Enum.Font.Gotham
				cLbl.TextSize = 11
				cLbl.TextWrapped = true
				cLbl.TextXAlignment = Enum.TextXAlignment.Left
				cLbl.TextColor3 = C.TextMuted
				cLbl.Text = tostring(c.Content or "")
				cLbl.Parent = box

				local obj = {}
				function obj:Set(newCfg)
					if type(newCfg) == "table" then
						if newCfg.Title ~= nil then
							tLbl.Text = tostring(newCfg.Title)
							tLbl.Visible = (tLbl.Text ~= "")
						end
						if newCfg.Content ~= nil then cLbl.Text = tostring(newCfg.Content) end
					elseif type(newCfg) == "string" then
						cLbl.Text = newCfg
					end
				end
				return obj
			end

			function G:CreateToggle(c)
				c = c or {}
				local state = (c.Default == true)
				local row = Instance.new("TextButton")
				row.BackgroundTransparency = 1
				row.Size = UDim2.new(1, 0, 0, 22)
				row.Text = ""
				row.AutoButtonColor = false
				row.Parent = card

				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(1, -44, 1, 0)
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 11
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.TextColor3 = C.Text
				lbl.Text = tostring(c.Name or "Toggle")
				lbl.Parent = row

				local pill = Instance.new("Frame")
				pill.AnchorPoint = Vector2.new(1, 0.5)
				pill.Position = UDim2.new(1, 0, 0.5, 0)
				pill.Size = UDim2.new(0, 30, 0, 16)
				pill.BackgroundColor3 = state and C.Accent or C.SwitchOff
				pill.Parent = row
				corner(pill, 8)

				local knob = Instance.new("Frame")
				knob.AnchorPoint = Vector2.new(0, 0.5)
				knob.Position = state and UDim2.new(1, -14, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
				knob.Size = UDim2.new(0, 12, 0, 12)
				knob.BackgroundColor3 = state and C.AccentText or C.Text
				knob.Parent = pill
				corner(knob, 6)

				local function render()
					tw(pill, 0.14, { BackgroundColor3 = state and C.Accent or C.SwitchOff })
					tw(knob, 0.14, {
						Position = state and UDim2.new(1, -14, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
						BackgroundColor3 = state and C.AccentText or C.Text,
					})
				end

				registerAccent(function()
					pill.BackgroundColor3 = state and C.Accent or C.SwitchOff
					knob.BackgroundColor3 = state and C.AccentText or C.Text
				end)

				local function setVal(v, fire)
					state = (v == true)
					render()
					if fire ~= false and c.Callback then
						task.spawn(function()
							local ok, err = pcall(c.Callback, state)
							if not ok then
								if W.Logger then W.Logger:Log("ERROR", "Toggle", tostring(c.Name) .. ": " .. tostring(err)) end
								W:Notify({ Title = "Toggle Error", Message = tostring(err):sub(1, 60), Duration = 3 })
							end
						end)
					end
				end

				row.MouseButton1Click:Connect(function() setVal(not state, true) end)
				if c.RightClickCallback then
					row.MouseButton2Click:Connect(function() pcall(c.RightClickCallback, state) end)
				end
				local obj = {}
				function obj:Set(v, fire) setVal(v, fire) end
				function obj:SetValue(v) setVal(v, true) end
				function obj:Get() return state end
				return obj
			end

			function G:CreateSlider(c)
				c = c or {}
				local minV = c.Min or 0
				local maxV = c.Max or 100
				local dec = c.Decimals or 0
				local val = math.clamp(c.Default or minV, minV, maxV)

				local wrap = Instance.new("Frame")
				wrap.BackgroundTransparency = 1
				wrap.Size = UDim2.new(1, 0, 0, 32)
				wrap.Parent = card

				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(0.7, 0, 0, 16)
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 11
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = C.Text
				lbl.Text = tostring(c.Name or "Slider")
				lbl.Parent = wrap

				local valLbl = Instance.new("TextLabel")
				valLbl.BackgroundTransparency = 1
				valLbl.Position = UDim2.new(0.7, 0, 0, 0)
				valLbl.Size = UDim2.new(0.3, 0, 0, 16)
				valLbl.Font = Enum.Font.Gotham
				valLbl.TextSize = 11
				valLbl.TextXAlignment = Enum.TextXAlignment.Right
				valLbl.TextColor3 = C.TextMuted
				valLbl.Parent = wrap

				local track = Instance.new("Frame")
				track.BackgroundColor3 = C.SwitchOff
				track.Position = UDim2.new(0, 0, 0, 24)
				track.Size = UDim2.new(1, 0, 0, 4)
				track.Parent = wrap
				corner(track, 2)

				local hitZone = Instance.new("TextButton")
				hitZone.BackgroundTransparency = 1
				hitZone.Text = ""
				hitZone.AutoButtonColor = false
				hitZone.Position = UDim2.new(0, 0, 0, 14)
				hitZone.Size = UDim2.new(1, 0, 0, 22)
				hitZone.ZIndex = 5
				hitZone.Parent = wrap

				local fill = Instance.new("Frame")
				fill.BackgroundColor3 = C.Accent
				fill.Size = UDim2.new(0, 0, 1, 0)
				fill.Parent = track
				corner(fill, 2)

				local knob = Instance.new("Frame")
				knob.AnchorPoint = Vector2.new(0.5, 0.5)
				knob.Size = UDim2.new(0, 12, 0, 12)
				knob.BackgroundColor3 = C.Accent
				knob.Parent = track
				corner(knob, 6)

				registerAccent(function(acc)
					fill.BackgroundColor3 = acc
					knob.BackgroundColor3 = acc
				end)

				local function render()
					local pct = (maxV > minV) and ((val - minV) / (maxV - minV)) or 0
					fill.Size = UDim2.new(pct, 0, 1, 0)
					knob.Position = UDim2.new(pct, 0, 0.5, 0)
					local fmt = dec > 0 and ("%." .. dec .. "f") or "%d"
					valLbl.Text = string.format(fmt, val) .. (c.Suffix or "")
				end
				render()

				local function setVal(v, fire)
					local mult = 10 ^ dec
					val = math.floor(math.clamp(tonumber(v) or minV, minV, maxV) * mult + 0.5) / mult
					render()
					if fire ~= false and c.Callback then task.spawn(c.Callback, val) end
				end

				local dragging = false
				local function updateFromX(x)
					local pct = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
					setVal(minV + (maxV - minV) * pct, true)
				end
				hitZone.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then
						dragging = true
						updateFromX(inp.Position.X)
					end
				end)
				table.insert(W._conns, UserInputService.InputChanged:Connect(function(inp)
					if dragging and inp.UserInputType == Enum.UserInputType.MouseMovement then
						updateFromX(inp.Position.X)
					end
				end))
				table.insert(W._conns, UserInputService.InputEnded:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
				end))

				local obj = {}
				function obj:Set(v, fire) setVal(v, fire) end
				function obj:SetValue(v) setVal(v, true) end
				function obj:Get() return val end
				return obj
			end

			function G:CreateButton(c)
				c = c or {}
				local btn = Instance.new("TextButton")
				btn.BackgroundColor3 = C.CardAlt
				btn.Size = UDim2.new(1, 0, 0, 24)
				btn.Font = Enum.Font.GothamMedium
				btn.TextSize = 11
				btn.TextColor3 = C.Text
				btn.Text = tostring(c.Name or "Button")
				btn.AutoButtonColor = false
				btn.Parent = card
				corner(btn, 6)
				stroke(btn, C.Border, 1, 0.35)
				btn.MouseEnter:Connect(function() tw(btn, 0.1, { BackgroundColor3 = C.CardHover }) end)
				btn.MouseLeave:Connect(function() tw(btn, 0.1, { BackgroundColor3 = C.CardAlt }) end)
				btn.MouseButton1Click:Connect(function()
					if c.Callback then
						task.spawn(function()
							local ok, err = pcall(c.Callback)
							if not ok then
								if W.Logger then W.Logger:Log("ERROR", "Button", tostring(c.Name) .. ": " .. tostring(err)) end
								W:Notify({ Title = "Button Error", Message = tostring(err):sub(1, 60), Duration = 3 })
							end
						end)
					end
				end)
				return btn
			end

			function G:CreateInput(c)
				c = c or {}
				local row = Instance.new("Frame")
				row.BackgroundTransparency = 1
				row.Size = UDim2.new(1, 0, 0, 30)
				row.Parent = card

				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(0.45, 0, 1, 0)
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 11
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = C.Text
				lbl.Text = tostring(c.Name or "Input")
				lbl.Parent = row

				local box = Instance.new("TextBox")
				box.Position = UDim2.new(0.47, 0, 0, 2)
				box.Size = UDim2.new(0.53, 0, 0, 26)
				box.BackgroundColor3 = C.CardAlt
				box.Font = Enum.Font.Gotham
				box.TextSize = 11
				box.TextColor3 = C.Text
				box.PlaceholderColor3 = C.TextDim
				box.PlaceholderText = tostring(c.Placeholder or "Type here...")
				box.Text = tostring(c.Default or "")
				box.ClearTextOnFocus = false
				box.Parent = row
				corner(box, 7)
				stroke(box, C.Border, 1, 0.35)
				pad(box, 0, 0, 8, 8)

				box.FocusLost:Connect(function()
					if c.Callback then task.spawn(c.Callback, box.Text) end
				end)

				local obj = {}
				function obj:Set(t) box.Text = tostring(t or "") end
				function obj:Get() return box.Text end
				return obj
			end

			function G:CreateDropdown(c)
				c = c or {}
				local opts = c.Options or {}
				local selected = c.Default or opts[1] or "None"
				local open = false

				local wrap = Instance.new("Frame")
				wrap.BackgroundTransparency = 1
				wrap.Size = UDim2.new(1, 0, 0, 0)
				wrap.AutomaticSize = Enum.AutomaticSize.Y
				wrap.Parent = card
				listLayout(wrap, 4)

				local row = Instance.new("Frame")
				row.BackgroundTransparency = 1
				row.Size = UDim2.new(1, 0, 0, 28)
				row.Parent = wrap

				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(0.45, 0, 1, 0)
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 11
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.TextColor3 = C.Text
				lbl.Text = tostring(c.Name or "Select")
				lbl.Parent = row

				local btn = Instance.new("TextButton")
				btn.Position = UDim2.new(0.47, 0, 0, 1)
				btn.Size = UDim2.new(0.53, 0, 0, 26)
				btn.BackgroundColor3 = C.CardAlt
				btn.Font = Enum.Font.Gotham
				btn.TextSize = 11
				btn.TextTruncate = Enum.TextTruncate.AtEnd
				btn.TextColor3 = C.TextMuted
				btn.Text = tostring(selected) .. "  v"
				btn.AutoButtonColor = false
				btn.Parent = row
				corner(btn, 7)
				stroke(btn, C.Border, 1, 0.35)

				local listFrame = Instance.new("ScrollingFrame")
				listFrame.BackgroundColor3 = C.CardAlt
				listFrame.Size = UDim2.new(1, 0, 0, 0)
				listFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
				listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
				listFrame.ScrollBarThickness = 2
				listFrame.BorderSizePixel = 0
				listFrame.Visible = false
				listFrame.Parent = wrap
				corner(listFrame, 8)
				stroke(listFrame, C.Border, 1, 0.3)
				pad(listFrame, 4, 4, 4, 4)
				listLayout(listFrame, 2)

				local function rebuild()
					for _, ch in ipairs(listFrame:GetChildren()) do
						if ch:IsA("TextButton") then ch:Destroy() end
					end
					for _, opt in ipairs(opts) do
						local item = Instance.new("TextButton")
						item.Size = UDim2.new(1, 0, 0, 22)
						item.BackgroundColor3 = C.CardAlt
						item.BackgroundTransparency = (opt == selected) and 0 or 1
						item.Font = Enum.Font.Gotham
						item.TextSize = 11
						item.TextXAlignment = Enum.TextXAlignment.Left
						item.TextColor3 = (opt == selected) and C.Text or C.TextMuted
						item.Text = "  " .. tostring(opt)
						item.AutoButtonColor = false
						item.Parent = listFrame
						corner(item, 6)
						item.MouseButton1Click:Connect(function()
							selected = opt
							btn.Text = tostring(selected) .. "  v"
							open = false
							listFrame.Visible = false
							listFrame.Size = UDim2.new(1, 0, 0, 0)
							rebuild()
							if c.Callback then task.spawn(c.Callback, selected) end
						end)
					end
				end
				rebuild()

				btn.MouseButton1Click:Connect(function()
					open = not open
					listFrame.Visible = open
					local h = math.min(#opts * 24 + 8, 130)
					listFrame.Size = open and UDim2.new(1, 0, 0, h) or UDim2.new(1, 0, 0, 0)
				end)

				local obj = {}
				function obj:Set(v, fire)
					selected = v
					btn.Text = tostring(selected) .. "  v"
					rebuild()
					if fire ~= false and c.Callback then task.spawn(c.Callback, selected) end
				end
				function obj:Refresh(newOpts)
					opts = newOpts or {}
					rebuild()
				end
				function obj:Get() return selected end
				return obj
			end

			function G:CreateColorPicker(c)
				c = c or {}
				local col = c.Default or Color3.fromRGB(244, 244, 245)
				local h, s, v = col:ToHSV()

				local row = Instance.new("TextButton")
				row.BackgroundTransparency = 1
				row.Size = UDim2.new(1, 0, 0, 22)
				row.Text = ""
				row.AutoButtonColor = false
				row.Parent = card

				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(1, -36, 1, 0)
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 11
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = C.Text
				lbl.Text = tostring(c.Name or "Color")
				lbl.Parent = row

				local swatch = Instance.new("Frame")
				swatch.AnchorPoint = Vector2.new(1, 0.5)
				swatch.Position = UDim2.new(1, 0, 0.5, 0)
				swatch.Size = UDim2.new(0, 26, 0, 14)
				swatch.BackgroundColor3 = col
				swatch.Parent = row
				corner(swatch, 4)
				stroke(swatch, C.Border, 1, 0.2)

				local popup = Instance.new("Frame")
				popup.Name = "HuePickerPopup"
				popup.Size = UDim2.new(0, 198, 0, 174)
				popup.BackgroundColor3 = C.Card
				popup.Visible = false
				popup.ZIndex = 100
				popup.Parent = screenGui
				corner(popup, 10)
				stroke(popup, C.Border, 1, 0.15)

				local svBox = Instance.new("ImageButton")
				svBox.Position = UDim2.new(0, 10, 0, 10)
				svBox.Size = UDim2.new(0, 148, 0, 128)
				svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
				svBox.AutoButtonColor = false
				svBox.ZIndex = 101
				svBox.Parent = popup
				corner(svBox, 6)

				local satOverlay = Instance.new("Frame")
				satOverlay.Size = UDim2.new(1, 0, 1, 0)
				satOverlay.BackgroundColor3 = Color3.new(1, 1, 1)
				satOverlay.BorderSizePixel = 0
				satOverlay.ZIndex = 102
				satOverlay.Parent = svBox
				corner(satOverlay, 6)
				local satGrad = Instance.new("UIGradient")
				satGrad.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(1, 1),
				})
				satGrad.Parent = satOverlay

				local valOverlay = Instance.new("Frame")
				valOverlay.Size = UDim2.new(1, 0, 1, 0)
				valOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
				valOverlay.BorderSizePixel = 0
				valOverlay.ZIndex = 103
				valOverlay.Parent = svBox
				corner(valOverlay, 6)
				local valGrad = Instance.new("UIGradient")
				valGrad.Rotation = 90
				valGrad.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(1, 0),
				})
				valGrad.Parent = valOverlay

				local svCursor = Instance.new("Frame")
				svCursor.AnchorPoint = Vector2.new(0.5, 0.5)
				svCursor.Size = UDim2.new(0, 10, 0, 10)
				svCursor.BackgroundColor3 = Color3.new(1, 1, 1)
				svCursor.ZIndex = 105
				svCursor.Parent = svBox
				corner(svCursor, 5)
				stroke(svCursor, Color3.new(0, 0, 0), 1.5, 0)

				local hueBar = Instance.new("TextButton")
				hueBar.Position = UDim2.new(0, 168, 0, 10)
				hueBar.Size = UDim2.new(0, 18, 0, 128)
				hueBar.BackgroundColor3 = Color3.new(1, 1, 1)
				hueBar.Text = ""
				hueBar.AutoButtonColor = false
				hueBar.ZIndex = 101
				hueBar.Parent = popup
				corner(hueBar, 6)
				local hueGrad = Instance.new("UIGradient")
				hueGrad.Rotation = 90
				hueGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
					ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
					ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
					ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
					ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
					ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
					ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
				})
				hueGrad.Parent = hueBar

				local hueCursor = Instance.new("Frame")
				hueCursor.AnchorPoint = Vector2.new(0.5, 0.5)
				hueCursor.Size = UDim2.new(1, 4, 0, 4)
				hueCursor.BackgroundColor3 = Color3.new(1, 1, 1)
				hueCursor.ZIndex = 105
				hueCursor.Parent = hueBar
				corner(hueCursor, 2)
				stroke(hueCursor, Color3.new(0, 0, 0), 1, 0)

				local hexLbl = Instance.new("TextLabel")
				hexLbl.BackgroundTransparency = 1
				hexLbl.Position = UDim2.new(0, 10, 0, 144)
				hexLbl.Size = UDim2.new(0, 110, 0, 22)
				hexLbl.Font = Enum.Font.GothamMedium
				hexLbl.TextSize = 11
				hexLbl.TextXAlignment = Enum.TextXAlignment.Left
				hexLbl.TextColor3 = C.TextMuted
				hexLbl.ZIndex = 102
				hexLbl.Parent = popup

				local closeBtn = Instance.new("TextButton")
				closeBtn.Position = UDim2.new(1, -60, 0, 144)
				closeBtn.Size = UDim2.new(0, 50, 0, 22)
				closeBtn.BackgroundColor3 = C.CardAlt
				closeBtn.Font = Enum.Font.GothamMedium
				closeBtn.TextSize = 11
				closeBtn.TextColor3 = C.Text
				closeBtn.Text = "Done"
				closeBtn.AutoButtonColor = false
				closeBtn.ZIndex = 102
				closeBtn.Parent = popup
				corner(closeBtn, 6)

				local function applyHSV(fire)
					col = Color3.fromHSV(h, s, v)
					swatch.BackgroundColor3 = col
					svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
					svCursor.Position = UDim2.new(s, 0, 1 - v, 0)
					hueCursor.Position = UDim2.new(0.5, 0, h, 0)
					hexLbl.Text = string.format("#%02X%02X%02X", math.floor(col.R * 255), math.floor(col.G * 255), math.floor(col.B * 255))
					if fire and c.Callback then task.spawn(c.Callback, col) end
				end
				applyHSV(false)

				local dragSV, dragHue = false, false
				local function updateSV(pos)
					s = math.clamp((pos.X - svBox.AbsolutePosition.X) / math.max(1, svBox.AbsoluteSize.X), 0, 1)
					v = 1 - math.clamp((pos.Y - svBox.AbsolutePosition.Y) / math.max(1, svBox.AbsoluteSize.Y), 0, 1)
					applyHSV(true)
				end
				local function updateHue(pos)
					h = math.clamp((pos.Y - hueBar.AbsolutePosition.Y) / math.max(1, hueBar.AbsoluteSize.Y), 0, 1)
					applyHSV(true)
				end

				svBox.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then dragSV = true; updateSV(inp.Position) end
				end)
				hueBar.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then dragHue = true; updateHue(inp.Position) end
				end)
				table.insert(W._conns, UserInputService.InputChanged:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseMovement then
						if dragSV then updateSV(inp.Position) elseif dragHue then updateHue(inp.Position) end
					end
				end))
				table.insert(W._conns, UserInputService.InputEnded:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then dragSV = false; dragHue = false end
				end))

				closeBtn.MouseButton1Click:Connect(function() popup.Visible = false end)
				row.MouseButton1Click:Connect(function()
					if W._activePicker and W._activePicker ~= popup then
						W._activePicker.Visible = false
					end
					popup.Visible = not popup.Visible
					if popup.Visible then
						W._activePicker = popup
						local ap = swatch.AbsolutePosition
						pcall(function()
							local vpSz = workspace.CurrentCamera.ViewportSize
							popup.Position = UDim2.new(0, math.clamp(ap.X + 34, 10, vpSz.X - 210), 0, math.clamp(ap.Y - 60, 10, vpSz.Y - 185))
						end)
					end
				end)

				local obj = {}
				function obj:Set(newCol, fire)
					col = newCol
					h, s, v = col:ToHSV()
					applyHSV(fire ~= false)
				end
				function obj:Get() return col end
				return obj
			end

			function G:CreateKeybind(c)
				c = c or {}
				local key = c.Default or Enum.KeyCode.RightShift
				local listening = false

				local function formatBind(k)
					if not k then return "None" end
					local n = tostring(k.Name)
					if n == "MouseButton1" then return "M1"
					elseif n == "MouseButton2" then return "M2"
					elseif n == "MouseButton3" then return "M3"
					elseif n == "RightShift" then return "RShift"
					elseif n == "LeftShift" then return "LShift"
					elseif n == "RightControl" then return "RCtrl"
					elseif n == "LeftControl" then return "LCtrl"
					end
					return n
				end

				local row = Instance.new("Frame")
				row.BackgroundTransparency = 1
				row.Size = UDim2.new(1, 0, 0, 22)
				row.Parent = card

				local lbl = Instance.new("TextLabel")
				lbl.BackgroundTransparency = 1
				lbl.Size = UDim2.new(1, -70, 1, 0)
				lbl.Font = Enum.Font.GothamMedium
				lbl.TextSize = 11
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextColor3 = C.Text
				lbl.Text = tostring(c.Name or "Keybind")
				lbl.Parent = row

				local badge = Instance.new("TextButton")
				badge.AnchorPoint = Vector2.new(1, 0.5)
				badge.Position = UDim2.new(1, 0, 0.5, 0)
				badge.Size = UDim2.new(0, 64, 0, 20)
				badge.BackgroundColor3 = C.CardAlt
				badge.Font = Enum.Font.GothamMedium
				badge.TextSize = 10
				badge.TextColor3 = C.TextMuted
				badge.Text = formatBind(key)
				badge.AutoButtonColor = false
				badge.Parent = row
				corner(badge, 5)
				stroke(badge, C.Border, 1, 0.3)

				badge.MouseButton1Click:Connect(function()
					badge.Text = "..."
					badge.TextColor3 = C.Accent
					task.defer(function()
						listening = true
					end)
				end)
				table.insert(W._conns, UserInputService.InputBegan:Connect(function(inp, gp)
					if not listening then return end
					if inp.UserInputType == Enum.UserInputType.Keyboard and inp.KeyCode ~= Enum.KeyCode.Unknown then
						listening = false
						key = inp.KeyCode
						badge.Text = formatBind(key)
						badge.TextColor3 = C.TextMuted
						if c.Callback then task.spawn(c.Callback, key) end
					elseif inp.UserInputType == Enum.UserInputType.MouseButton1
						or inp.UserInputType == Enum.UserInputType.MouseButton2
						or inp.UserInputType == Enum.UserInputType.MouseButton3 then
						listening = false
						key = inp.UserInputType
						badge.Text = formatBind(key)
						badge.TextColor3 = C.TextMuted
						if c.Callback then task.spawn(c.Callback, key) end
					end
				end))
				local obj = {}
				function obj:Set(k) key = k; badge.Text = formatBind(k) end
				function obj:Get() return key end
				return obj
			end

			-- Obsidian / Linoria convenience aliases
			G.AddToggle = function(self, id, cfg2) return G:CreateToggle(cfg2 or id) end
			G.AddSlider = function(self, id, cfg2) return G:CreateSlider(cfg2 or id) end
			G.AddDropdown = function(self, id, cfg2) return G:CreateDropdown(cfg2 or id) end
			G.AddButton = function(self, cfg2) return G:CreateButton(cfg2) end
			G.AddInput = function(self, id, cfg2) return G:CreateInput(cfg2 or id) end
			G.AddLabel = function(self, txt) return G:CreateLabel(type(txt) == "string" and { Text = txt } or txt) end

			return G
		end

		return page, createGroup
	end

	local activeTab = nil

	function W:CreateTab(tc)
		tc = tc or {}
		local tName = tostring(tc.Name or "Tab")
		local iconGlyph = ICON_GLYPHS[tc.Icon] or ""
		local tabBtn = Instance.new("TextButton")
		tabBtn.Name = "Tab_" .. tName
		tabBtn.Size = UDim2.new(0, 0, 0, 26)
		tabBtn.AutomaticSize = Enum.AutomaticSize.X
		tabBtn.BackgroundColor3 = Color3.new(1, 1, 1)
		tabBtn.BackgroundTransparency = 1
		tabBtn.Font = Enum.Font.GothamMedium
		tabBtn.TextSize = 12
		tabBtn.TextColor3 = C.TextMuted
		tabBtn.Text = (iconGlyph ~= "" and (iconGlyph .. "  ") or "") .. tName
		tabBtn.AutoButtonColor = false
		tabBtn.Parent = navPill
		corner(tabBtn, 13)
		pad(tabBtn, 0, 0, 12, 12)

		local Tab = {
			Name = tName,
			_subTabs = {},
			_activeSub = nil,
			_directPage = nil,
			_directCreateGroup = nil,
		}

		local function showTabContent()
			for _, other in ipairs(W.Tabs) do
				other._btn.BackgroundTransparency = 1
				other._btn.TextColor3 = C.TextMuted
				if other._directPage then other._directPage.Visible = false end
				for _, st in ipairs(other._subTabs) do
					st._page.Visible = false
				end
			end
			tabBtn.BackgroundTransparency = 0.86
			tabBtn.TextColor3 = C.Text
			activeTab = Tab

			-- Rebuild SubTab bar
			for _, ch in ipairs(subTabBar:GetChildren()) do
				if ch:IsA("TextButton") then ch:Destroy() end
			end

			if #Tab._subTabs > 0 then
				subTabBar.Visible = true
				contentArea.Position = UDim2.new(0, 0, 0, 76)
				contentArea.Size = UDim2.new(1, 0, 1, -78)
				for _, st in ipairs(Tab._subTabs) do
					local stBtn = Instance.new("TextButton")
					stBtn.Size = UDim2.new(0, 0, 0, 20)
					stBtn.AutomaticSize = Enum.AutomaticSize.X
					stBtn.Font = Enum.Font.GothamMedium
					stBtn.TextSize = 11
					stBtn.Text = st.Name
					stBtn.AutoButtonColor = false
					stBtn.Parent = subTabBar
					corner(stBtn, 10)
					pad(stBtn, 0, 0, 12, 12)
					st._btn = stBtn
					stBtn.MouseButton1Click:Connect(function() st._select() end)
				end
				local targetSub = Tab._activeSub or Tab._subTabs[1]
				if targetSub then targetSub._select() end
			else
				subTabBar.Visible = false
				contentArea.Position = UDim2.new(0, 0, 0, 42)
				contentArea.Size = UDim2.new(1, 0, 1, -44)
				if Tab._directPage then Tab._directPage.Visible = true end
			end
		end

		Tab._btn = tabBtn
		Tab._select = showTabContent
		tabBtn.MouseButton1Click:Connect(showTabContent)

		function Tab:CreateSubTab(stc)
			stc = stc or {}
			local page, createGroupFn = makePageAndGroupBuilder()
			local ST = { Name = tostring(stc.Name or "Sub"), _page = page, _btn = nil }
			function ST._select()
				for _, other in ipairs(Tab._subTabs) do
					other._page.Visible = false
					if other._btn then
						other._btn.BackgroundTransparency = 1
						other._btn.TextColor3 = C.TextMuted
					end
				end
				ST._page.Visible = true
				Tab._activeSub = ST
				if ST._btn then
					ST._btn.BackgroundColor3 = C.Accent
					ST._btn.BackgroundTransparency = 0
					ST._btn.TextColor3 = C.AccentText
				end
			end
			function ST:CreateGroup(gc) return createGroupFn(gc) end
			table.insert(Tab._subTabs, ST)
			if activeTab == Tab then showTabContent() end
			return ST
		end

		function Tab:CreateGroup(gc)
			if not Tab._directPage then
				Tab._directPage, Tab._directCreateGroup = makePageAndGroupBuilder()
				if activeTab == Tab and #Tab._subTabs == 0 then
					Tab._directPage.Visible = true
				end
			end
			return Tab._directCreateGroup(gc)
		end

		table.insert(W.Tabs, Tab)
		if #W.Tabs == 1 then showTabContent() end
		return Tab
	end

	W.ScreenGui = screenGui
	W._screenGui = screenGui
	Library.ScreenGui = screenGui
	Library._ActiveWindow = W
	return W
end

return Library
end)())
assert(Library, "[DexecHub] Core UI library failed to load!")
local loadUniversal = (function()
--[[
    ================================================================================
    DEXECHUB - UNIVERSAL GAME MODULE (Admin IY + ESP + Movement + Utilities)
    ================================================================================
]]

return function(Window, Library, Bypass, Logger)
    Logger = Logger or Window.Logger or (Library and Library.Logger) or _G.__DexecLogger
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local _TweenService = game:GetService("TweenService")
    local Lighting = game:GetService("Lighting")
    local LocalPlayer = Players.LocalPlayer
    local Camera = workspace.CurrentCamera
    local Mouse = LocalPlayer:GetMouse()

    local State = {
        -- Movement
        SpeedEnabled = false,
        SpeedMultiplier = 32,
        JumpEnabled = false,
        JumpPower = 50,
        FlyEnabled = false,
        FlySpeed = 50,
        Noclip = false,
        InfiniteJump = false,
        
        -- Visuals
        ESP_Boxes = false,
        ESP_Names = false,
        ESP_Distance = false,
        ESP_Tracers = false,
        ESP_Health = false,
        ESP_Skeleton = false,
        ESP_Tool = false,
        ESP_TeamCheck = true,
        ESP_Color = Color3.fromRGB(130, 90, 255),
        ESP_Chams = false,
        ESP_ChamsFill = Color3.fromRGB(130, 90, 255),
        ESP_ChamsOutline = Color3.fromRGB(255, 255, 255),
        ESP_ChamsTransparency = 0.5,
        
        -- World
        Fullbright = false,
        NoShadows = false,
        
        -- Admin / IY
        SelectedPlayer = nil,
        LoopFling = false,
        ClickTP = false,
    }
    -- UNIFIED 4-TAB SIDEBAR LAYOUT (Player, Combat & ESP, Dev & Tools, Settings)
    local CombatTabRoot = Window:CreateTab({ Name = "Combat", Icon = "gps_fixed" })
    local VisualsTabRoot = Window:CreateTab({ Name = "Visuals", Icon = "visibility" })
    local PlayerTab = Window:CreateTab({ Name = "Player", Icon = "speed" })
    local MiscTab = Window:CreateTab({ Name = "Misc", Icon = "settings" })




    -- --- SUB-TAB 1: CHARACTER ---
    local PlayerSub = PlayerTab:CreateSubTab({ Name = "Character" })
    local CharGroup = PlayerSub:CreateGroup({ Name = "Character Controls" })

    CharGroup:CreateToggle({
        Name = "Ghost Mode (Invisibility)",
        Default = false,
        Callback = function(val)
            pcall(function()
                local char = LocalPlayer.Character
                if not char then return end
                for _, part in ipairs(char:GetDescendants()) do
                    if part:IsA("BasePart") or part:IsA("Decal") then
                        part.Transparency = val and 0.85 or 0
                    end
                end
            end)
        end
    })

    CharGroup:CreateToggle({
        Name = "Anti-Fling (Push Protection)",
        Default = true,
        Callback = function(val)
            pcall(function()
                local char = LocalPlayer.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if root and val then
                    root.CanCollide = false
                end
            end)
        end
    })


    CharGroup:CreateButton({
        Name = "Sit / Stand",
        Callback = function()
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.Sit = not hum.Sit
                if hum.Sit then
                    pcall(function() hum:ChangeState(Enum.HumanoidStateType.Seated) end)
                else
                    pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
                end
                if Logger then Logger:Log("ACTION", "Player", "Sit state toggled to: " .. tostring(hum.Sit)) end
            else
                if Logger then Logger:Log("WARN", "Player", "Humanoid not found for Sit/Stand") end
                Window:Notify({ Title = "Player", Message = "Humanoid not found!", Duration = 2 })
            end
        end
    })

    CharGroup:CreateButton({
        Name = "Fast Reset (Character Reset)",
        Callback = function()
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.Health = 0
                pcall(function() hum:ChangeState(Enum.HumanoidStateType.Dead) end)
                pcall(function() char:BreakJoints() end)
                if Logger then Logger:Log("ACTION", "Player", "Reset command executed successfully.") end
            else
                if Logger then Logger:Log("WARN", "Player", "Humanoid not found for Reset") end
                Window:Notify({ Title = "Player", Message = "Humanoid not found!", Duration = 2 })
            end
        end
    })

    -- --- SUB-TAB 2: TELEPORT & SERVIDOR ---
    local TPSub = PlayerTab:CreateSubTab({ Name = "Teleport & Server" })
    local TPGroup = TPSub:CreateGroup({ Name = "Player Teleport" })

    local playerNames = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then table.insert(playerNames, p.Name) end
    end
    if #playerNames == 0 then table.insert(playerNames, "No players") end

    local playerDropdown = TPGroup:CreateDropdown({
        Name = "Select Player",
        Options = playerNames,
        Default = playerNames[1] or "",
        Callback = function(val)
            State.SelectedPlayer = val
        end
    })

    TPGroup:CreateButton({
        Name = "Refresh Player List",
        Callback = function()
            local newNames = {}
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer then table.insert(newNames, p.Name) end
            end
            if #newNames == 0 then table.insert(newNames, "No players") end
            playerDropdown:SetOptions(newNames)
            Window:Notify({ Title = "Teleport", Message = "Player list refreshed!", Duration = 2 })
        end
    })

    TPGroup:CreateButton({
        Name = "Goto Player",
        Callback = function()
            if not State.SelectedPlayer or State.SelectedPlayer == "" or State.SelectedPlayer == "No players" then
                if Logger then Logger:Log("WARN", "Teleport", "No player selected in Dropdown") end
                Window:Notify({ Title = "Teleport", Message = "Select a player from the list first!", Duration = 3 })
                return
            end
            local target = Players:FindFirstChild(State.SelectedPlayer)
            if not target then
                if Logger then Logger:Log("WARN", "Teleport", "Target player not found: " .. tostring(State.SelectedPlayer)) end
                Window:Notify({ Title = "Teleport", Message = "Target player not found on server!", Duration = 3 })
                return
            end
            local targetRoot = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
            local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if not targetRoot then
                if Logger then Logger:Log("WARN", "Teleport", "Target player HumanoidRootPart does not exist.") end
                Window:Notify({ Title = "Teleport", Message = "Target character not loaded yet!", Duration = 3 })
                return
            end
            if not myRoot then
                if Logger then Logger:Log("WARN", "Teleport", "Your HumanoidRootPart does not exist.") end
                Window:Notify({ Title = "Teleport", Message = "Your character is not ready!", Duration = 3 })
                return
            end
            myRoot.CFrame = targetRoot.CFrame * CFrame.new(0, 0, 3)
            if Logger then Logger:Log("SUCCESS", "Teleport", "Teleported successfully to " .. State.SelectedPlayer) end
            Window:Notify({ Title = "Teleport", Message = "Teleported to " .. State.SelectedPlayer, Duration = 2 })
        end
    })

    TPGroup:CreateToggle({
        Name = "Click TP (Ctrl + Click to Teleport)",
        Default = false,
        Callback = function(val)
            State.ClickTP = val
        end
    })

    local function queueTeleportAutoExec()
        local qot = rawget(_G, "queue_on_teleport") or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
        if qot then
            pcall(function()
                qot([[
                    repeat task.wait() until game:IsLoaded()
                    task.wait(0.5)
                    local paths = {
                        "DexecHub.lua",
                        "Scripts/DexecHub.lua",
                        "Workspace/DexecHub.lua"
                    }
                    for _, p in ipairs(paths) do
                        if loadfile then
                            local ok, fn = pcall(loadfile, p)
                            if ok and type(fn) == "function" then
                                task.spawn(fn)
                                break
                            end
                        end
                    end
                ]])
            end)
        end
    end
    _G.__DexecQueueTeleport = queueTeleportAutoExec

    local ServerGroup = TPSub:CreateGroup({ Name = "Server Actions & Persistence" })
    ServerGroup:CreateLabel({ Text = "Auto-reinjects DexecHub whenever you switch servers or reconnect." })

    ServerGroup:CreateButton({
        Name = "Rejoin Server",
        Callback = function()
            local ts = game:GetService("TeleportService")
            queueTeleportAutoExec()
            if Logger then Logger:Log("ACTION", "Server", "Attempting Rejoin on server: " .. tostring(game.JobId)) end
            local ok, err = pcall(function()
                ts:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
            end)
            if not ok then
                if Logger then Logger:Log("WARN", "Server", "TeleportToPlaceInstance failed, trying standard Teleport: " .. tostring(err)) end
                pcall(function() ts:Teleport(game.PlaceId, LocalPlayer) end)
            end
        end
    })

    ServerGroup:CreateButton({
        Name = "Server Hop",
        Callback = function()
            if Logger then Logger:Log("ACTION", "ServerHop", "Searching for available servers...") end
            local HttpService = game:GetService("HttpService")
            local TeleportService = game:GetService("TeleportService")
            local serversUrl = "https://games.roblox.com/v1/games/" .. tostring(game.PlaceId) .. "/servers/Public?sortOrder=Asc&limit=100"
            local reqFn = rawget(_G, "request") or rawget(_G, "http_request") or (syn and syn.request) or (http and http.request)
            local responseBody
            local okReq, reqErr = pcall(function()
                if reqFn then
                    local res = reqFn({ Url = serversUrl, Method = "GET" })
                    if res and res.Body then responseBody = res.Body end
                elseif game.HttpGet then
                    responseBody = game:HttpGet(serversUrl)
                end
            end)
            if not okReq or not responseBody then
                local errStr = tostring(reqErr or "No HTTP response")
                if Logger then Logger:Log("ERROR", "ServerHop", "HTTP server list request failed: " .. errStr) end
                Window:Notify({ Title = "Server Hop", Message = "Failed to fetch server list: " .. errStr, Duration = 3 })
                return
            end
            local okParse, serverData = pcall(function() return HttpService:JSONDecode(responseBody) end)
            if not okParse or not serverData or not serverData.data then
                if Logger then Logger:Log("ERROR", "ServerHop", "Failed to decode servers JSON") end
                Window:Notify({ Title = "Server Hop", Message = "Error parsing server data.", Duration = 3 })
                return
            end
            local candidateServers = {}
            for _, s in ipairs(serverData.data) do
                if type(s) == "table" and s.id and s.id ~= game.JobId and (s.playing or 0) < (s.maxPlayers or 0) then
                    table.insert(candidateServers, s.id)
                end
            end
            if #candidateServers > 0 then
                local randomServer = candidateServers[math.random(1, #candidateServers)]
                if Logger then Logger:Log("SUCCESS", "ServerHop", "Teleporting to server: " .. tostring(randomServer)) end
                Window:Notify({ Title = "Server Hop", Message = "Joining another server...", Duration = 3 })
                queueTeleportAutoExec()
                TeleportService:TeleportToPlaceInstance(game.PlaceId, randomServer, LocalPlayer)
            else
                if Logger then Logger:Log("WARN", "ServerHop", "No alternative servers found.") end
                Window:Notify({ Title = "Server Hop", Message = "No alternative servers available right now.", Duration = 3 })
            end
        end
    })

    ServerGroup:CreateButton({
        Name = "Copy Job ID (Server ID)",
        Callback = function()
            local synTable = rawget(_G, "syn") or rawget(_G, "Syn")
            local clipFn = rawget(_G, "setclipboard") or rawget(_G, "toclipboard") or (Clipboard and Clipboard.set) or (synTable and typeof(synTable) == "table" and rawget(synTable, "set_clipboard"))
            if clipFn then
                clipFn(tostring(game.JobId))
                if Logger then Logger:Log("SUCCESS", "Server", "Job ID copied: " .. tostring(game.JobId)) end
                Window:Notify({ Title = "Clipboard", Message = "Job ID copied to clipboard!", Duration = 3 })
            else
                if Logger then Logger:Log("WARN", "Server", "setclipboard not supported") end
                Window:Notify({ Title = "Clipboard", Message = "Your executor does not support setclipboard.", Duration = 3 })
            end
        end
    })

    ServerGroup:CreateButton({
        Name = "Hop to Small Server (1-2 Players)",
        Callback = function()
            Window:Notify({ Title = "Server Hop", Message = "Finding small server for quiet farming...", Duration = 3 })
            task.spawn(function()
                local HttpService = game:GetService("HttpService")
                local TeleportService = game:GetService("TeleportService")
                local serversUrl = "https://games.roblox.com/v1/games/" .. tostring(game.PlaceId) .. "/servers/Public?sortOrder=Asc&limit=100"
                local reqFn = rawget(_G, "request") or rawget(_G, "http_request") or (syn and syn.request) or (http and http.request)
                local body = nil
                if reqFn then
                    local r = reqFn({ Url = serversUrl, Method = "GET" })
                    body = r and r.Body
                elseif game.HttpGet then
                    body = game:HttpGet(serversUrl)
                end
                if body then
                    local okParse, parsed = pcall(function() return HttpService:JSONDecode(body) end)
                    if okParse and parsed and parsed.data then
                        local valid = {}
                        for _, s in ipairs(parsed.data) do
                            if s.id ~= game.JobId and s.playing and s.playing > 0 and s.playing < s.maxPlayers then
                                table.insert(valid, s)
                            end
                        end
                        table.sort(valid, function(a, b) return a.playing < b.playing end)
                        if #valid > 0 then
                            local best = valid[1]
                            Window:Notify({ Title = "Server Found", Message = "Hopping to server with " .. tostring(best.playing) .. " player(s)...", Duration = 3, Icon = "check" })
                            queueTeleportAutoExec()
                            TeleportService:TeleportToPlaceInstance(game.PlaceId, best.id, LocalPlayer)
                            return
                        end
                    end
                end
                Window:Notify({ Title = "Server Hop", Message = "No alternative small servers found.", Duration = 3, Icon = "info" })
            end)
        end
    })

    ServerGroup:CreateButton({
        Name = "Hop to Lowest Ping Server",
        Callback = function()
            Window:Notify({ Title = "Server Hop", Message = "Searching for lowest ping server...", Duration = 3 })
            task.spawn(function()
                local HttpService = game:GetService("HttpService")
                local TeleportService = game:GetService("TeleportService")
                local serversUrl = "https://games.roblox.com/v1/games/" .. tostring(game.PlaceId) .. "/servers/Public?sortOrder=Asc&limit=100"
                local body = nil
                if game.HttpGet then
                    body = game:HttpGet(serversUrl)
                end
                if body then
                    local okParse, parsed = pcall(function() return HttpService:JSONDecode(body) end)
                    if okParse and parsed and parsed.data then
                        local valid = {}
                        for _, s in ipairs(parsed.data) do
                            if s.id ~= game.JobId and s.playing and s.playing < s.maxPlayers then
                                table.insert(valid, s)
                            end
                        end
                        table.sort(valid, function(a, b)
                            local pA = tonumber(a.ping) or 999
                            local pB = tonumber(b.ping) or 999
                            return pA < pB
                        end)
                        if #valid > 0 then
                            local best = valid[1]
                            Window:Notify({ Title = "Server Found", Message = "Hopping to server (Ping: " .. tostring(best.ping or "N/A") .. ")...", Duration = 3, Icon = "check" })
                            queueTeleportAutoExec()
                            TeleportService:TeleportToPlaceInstance(game.PlaceId, best.id, LocalPlayer)
                            return
                        end
                    end
                end
                Window:Notify({ Title = "Server Hop", Message = "Could not find low-ping server.", Duration = 3, Icon = "info" })
            end)
        end
    })

    local autoReconnectConn = nil
    ServerGroup:CreateToggle({
        Name = "Auto-Reconnect on Error / Kick",
        Default = true,
        Callback = function(val)
            if autoReconnectConn then
                autoReconnectConn:Disconnect()
                autoReconnectConn = nil
            end
            if val then
                pcall(function()
                    local GuiService = game:GetService("GuiService")
                    local TeleportService = game:GetService("TeleportService")
                    autoReconnectConn = GuiService.ErrorMessageChanged:Connect(function()
                        task.wait(2.5)
                        queueTeleportAutoExec()
                        TeleportService:Teleport(game.PlaceId, LocalPlayer)
                    end)
                end)
            end
        end
    })

    -- --- SUB-TAB 3: MUNDO & VISUAL ---
    local WorldSub = VisualsTabRoot:CreateSubTab({ Name = "World" })
    local WorldGroup = WorldSub:CreateGroup({ Name = "Lighting & Environment" })

    local origBrightness = Lighting.Brightness
    local origClockTime = Lighting.ClockTime
    local origAmbient = Lighting.Ambient
    local origOutdoor = Lighting.OutdoorAmbient
    WorldGroup:CreateToggle({
        Name = "Fullbright (Maximum Vision)",
        Default = false,
        Callback = function(val)
            State.Fullbright = val
            if val then
                Lighting.Brightness = 2
                Lighting.ClockTime = 14
                Lighting.FogEnd = 100000
                Lighting.GlobalShadows = false
                Lighting.Ambient = Color3.fromRGB(255, 255, 255)
                Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
            else
                Lighting.Brightness = origBrightness
                Lighting.ClockTime = origClockTime
                Lighting.Ambient = origAmbient
                Lighting.OutdoorAmbient = origOutdoor
                Lighting.GlobalShadows = not State.NoShadows
            end
        end
    })

    WorldGroup:CreateToggle({
        Name = "Remove Shadows (No Shadows)",
        Default = false,
        Callback = function(val)
            State.NoShadows = val
            Lighting.GlobalShadows = not val
        end
    })

    WorldGroup:CreateButton({
        Name = "Set Day (12:00)",
        Callback = function()
            Lighting.ClockTime = 12
        end
    })

    WorldGroup:CreateButton({
        Name = "Set Night (00:00)",
        Callback = function()
            Lighting.ClockTime = 0
        end
    })

    -- --- SUB-TAB 4: TROLL & FLING ---
    local TrollSub = PlayerTab:CreateSubTab({ Name = "Troll & Terminal" })
    local TrollGroup = TrollSub:CreateGroup({ Name = "Physical Actions" })

    TrollGroup:CreateButton({
        Name = "Instant Fling Selected Player",
        Callback = function()
            pcall(function()
                if not State.SelectedPlayer then return end
                local target = Players:FindFirstChild(State.SelectedPlayer)
                local targetRoot = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
                local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                if myRoot and targetRoot then
                    local oldCF = myRoot.CFrame
                    pcall(function()
                        myRoot.AssemblyAngularVelocity = Vector3.new(999999, 999999, 999999)
                        myRoot.AssemblyLinearVelocity = Vector3.new(999999, 999999, 999999)
                    end)
                    for _ = 1, 15 do
                        myRoot.CFrame = targetRoot.CFrame * CFrame.new(0, 0, 0.5)
                        task.wait(0.02)
                    end
                    pcall(function()
                        myRoot.AssemblyAngularVelocity = Vector3.zero
                        myRoot.AssemblyLinearVelocity = Vector3.zero
                    end)
                    myRoot.CFrame = oldCF
                    Window:Notify({ Title = "Fling", Message = "Fling executed!", Duration = 2 })
                end
            end)
        end
    })

    TrollGroup:CreateToggle({
        Name = "Loop Fling Selected Player",
        Default = false,
        Callback = function(val)
            State.LoopFling = val
        end
    })

    -- --- SUB-TAB 5: COMANDOS DO INFINITE YIELD (Terminal) ---
    local CmdGroup = TrollSub:CreateGroup({ Name = "Execute Native IY Commands" })

    CmdGroup:CreateParagraph({
        Title = "Command Terminal",
        Content = "Type any of the 440+ Infinite Yield commands below (e.g. fly 50, unfly, btools, sit, rtx, remotespy, dex) and press Execute."
    })

    local commandToRun = ""
    CmdGroup:CreateInput({
        Name = "IY Command",
        Placeholder = "e.g.: fly 50, btools, dex, rtx...",
        Callback = function(txt)
            commandToRun = txt
        end
    })

    CmdGroup:CreateButton({
        Name = "Execute IY Command",
        Callback = function()
            if commandToRun and commandToRun ~= "" then
                pcall(function()
                    local iyLoaded = _G.IY_LOADED or (getgenv and getgenv().IY_LOADED)
                    local execCmdFn = rawget(_G, "execCmd") or (getgenv and rawget(getgenv(), "execCmd"))
                    if iyLoaded and execCmdFn then
                        execCmdFn(commandToRun)
                    else
                        -- Carrega o Infinite Yield localmente ou via web se necessrio
                        Window:Notify({ Title = "IY Terminal", Message = "Executing: " .. commandToRun, Duration = 2 })
                    end
                end)
            end
        end
    })

    CmdGroup:CreateButton({
        Name = "Load Full Infinite Yield Interface",
        Callback = function()
            pcall(function()
                local iySource = game:HttpGet("https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source")
                local iyFn = loadstring(iySource)
                if iyFn then
                    iyFn()
                end
                Window:Notify({ Title = "Infinite Yield", Message = "Full IY bar loaded successfully!", Duration = 3 })
            end)
        end
    })
    -- TAB: DEVELOPER TOOLS (Dex Explorer ++, Cobalt Spy, SaveInstance, sUNC Tester)
    local ToolsTab = MiscTab:CreateSubTab({ Name = "Tools" })
    local GameStatusGroup = ToolsTab:CreateGroup({ Name = "Game Detection & Status" })
    do
        local curPlace = tostring(game.PlaceId)
        local curGame = tostring(game.GameId)
        local dbInfo = _G.__DexecCurrentGameInfo
        local curName = (dbInfo and dbInfo.Name) or "Universal"
        local curStatus = _G.__DexecDedicatedLoaded and "[Active - Script Running]" or "[Universal Mode]"
        GameStatusGroup:CreateLabel({ Text = "PlaceId: " .. curPlace .. " | GameId: " .. curGame })
        GameStatusGroup:CreateLabel({ Text = "Detected: " .. curName .. " " .. curStatus })
    end

    local function resolveAndRunTool(toolFileName, toolDisplayName, fallbackUrls, customArg)
        local loadedFn, resolvedSource = resolveScriptFile("tools", toolFileName, fallbackUrls)

        if loadedFn then
            if Logger then
                Logger:Log("SUCCESS", "Tools", "Launching " .. toolDisplayName .. " from: " .. tostring(resolvedSource))
            end
            Window:Notify({
                Title = "Tools Suite",
                Message = "Launching " .. toolDisplayName .. "...",
                Duration = 3,
                Icon = "check"
            })
            task.spawn(function()
                local ok, res = pcall(loadedFn, customArg)
                if not ok then
                    if Logger then
                        Logger:Log("ERROR", "Tools", "Execution error in " .. toolDisplayName .. ": " .. tostring(res))
                    end
                    Window:Notify({
                        Title = "Tools Error",
                        Message = toolDisplayName .. " error: " .. tostring(res):sub(1, 40),
                        Duration = 5,
                        Icon = "info"
                    })
                else
                    if type(res) == "function" and customArg ~= nil then
                        pcall(res, customArg)
                    end
                end
            end)
            return true
        else
            if Logger then
                Logger:Log("ERROR", "Tools", "Could not locate tool file: " .. toolFileName)
            end
            Window:Notify({
                Title = "Tool Not Found",
                Message = "Could not find " .. toolFileName .. " on disk or web.",
                Duration = 4,
                Icon = "info"
            })
            return false
        end
    end

    -- --- GROUP 1: DEX EXPLORER ++ ---
    local DexGroup = ToolsTab:CreateGroup({ Name = "Dex Explorer ++ (v3.0)" })
    DexGroup:CreateLabel({ Text = "Full hierarchy inspector, property editor & script viewer." })
    DexGroup:CreateButton({
        Name = "Launch Dex Explorer ++",
        Callback = function()
            resolveAndRunTool("dex++.lua", "Dex Explorer ++", {
                "https://raw.githubusercontent.com/infyiff/backup/main/dex.lua"
            })
        end
    })

    -- --- GROUP 2: COBALT NETWORK & REMOTE SPY ---
    local CobaltGroup = ToolsTab:CreateGroup({ Name = "Cobalt Remote & Network Spy" })
    CobaltGroup:CreateLabel({ Text = "Real-time network traffic inspector & RemoteEvent interceptor." })
    CobaltGroup:CreateButton({
        Name = "Launch Cobalt Spy",
        Callback = function()
            resolveAndRunTool("Cobalt.luau", "Cobalt Spy", {
                "https://gitlab.com/upio/cobalt/-/raw/main/build/Cobalt.luau"
            })
        end
    })

    -- --- GROUP 3: UNIVERSAL SAVEINSTANCE ---
    local SaveGroup = ToolsTab:CreateGroup({ Name = "Universal SaveInstance (.rbxl Saver)" })
    SaveGroup:CreateLabel({ Text = "Decompile & save map, models, and scripts into workspace (.rbxl)." })

    local SaveState = {
        FileName = "",
        Decompile = true,
        SavePlayers = false,
        SaveNil = false,
    }

    SaveGroup:CreateInput({
        Name = "Custom File Name",
        Placeholder = "Optional (e.g. Map_Backup)",
        Callback = function(val)
            SaveState.FileName = val
        end
    })

    SaveGroup:CreateToggle({
        Name = "Decompile Scripts",
        Default = true,
        Callback = function(val)
            SaveState.Decompile = val
        end
    })

    SaveGroup:CreateToggle({
        Name = "Save Players / Characters",
        Default = false,
        Callback = function(val)
            SaveState.SavePlayers = val
        end
    })

    SaveGroup:CreateToggle({
        Name = "Save Nil Instances",
        Default = false,
        Callback = function(val)
            SaveState.SaveNil = val
        end
    })

    SaveGroup:CreateButton({
        Name = "Save Place Now (.rbxl)",
        Callback = function()
            local saveOpts = {
                mode = "optimized",
                Decompile = SaveState.Decompile,
                NilInstances = SaveState.SaveNil,
                IgnoreDefaultPlayerScripts = not SaveState.SavePlayers,
                ReadMe = false,
                ShowStatus = true,
            }
            if SaveState.FileName and #SaveState.FileName > 0 then
                local fn = SaveState.FileName
                if not fn:find("%.rbxl$") then
                    fn = fn .. ".rbxl"
                end
                saveOpts.FilePath = fn
            end

            Window:Notify({
                Title = "SaveInstance",
                Message = "Saving game place... Check workspace or F9 console.",
                Duration = 4,
                Icon = "file_download"
            })

            resolveAndRunTool("saveinstance.luau", "SaveInstance", {
                "https://raw.githubusercontent.com/luau/UniversalSynSaveInstance/main/saveinstance.luau",
                "https://codeberg.org/phoriah/UniversalSynSaveInstance/raw/branch/main/saveinstance.luau",
            }, saveOpts)
        end
    })

    -- --- GROUP 4: sUNC ENVIRONMENT TESTER ---
    local SunCGroup = ToolsTab:CreateGroup({ Name = "sUNC Environment Tester" })
    SunCGroup:CreateLabel({ Text = "Run full Unified Naming Convention executor benchmark in console." })
    SunCGroup:CreateButton({
        Name = "Run sUNC Test Suite",
        Callback = function()
            resolveAndRunTool("exectest.luau", "sUNC Tester", {
                "https://raw.githubusercontent.com/unified-naming-convention/NamingStandard/main/UNCCheckEnv.lua"
            })
        end
    })

    -- --- GROUP 5: DEVELOPER UTILITIES & SHORTCUTS ---
    local DevUtilGroup = ToolsTab:CreateGroup({ Name = "Developer Shortcuts" })
    DevUtilGroup:CreateButton({
        Name = "Btools (Building Tools / F3X)",
        Callback = function()
            local bp = LocalPlayer:FindFirstChildOfClass("Backpack") or LocalPlayer.Character
            if not bp then
                if Logger then Logger:Log("WARN", "Btools", "Backpack or Character not found!") end
                Window:Notify({ Title = "Btools", Message = "Error: Inventory not available right now.", Duration = 3 })
                return
            end
            local _f3xLoaded = false
            pcall(function()
                local f3xFn = loadstring(game:HttpGet("https://raw.githubusercontent.com/infyiff/backup/main/f3x.lua"))
                if f3xFn then
                    f3xFn()
                    _f3xLoaded = true
                end
            end)
            pcall(function()
                local btool = Instance.new("Tool")
                btool.Name = "Dexec Delete Tool"
                btool.RequiresHandle = false
                btool.CanBeDropped = false
                local conn
                btool.Equipped:Connect(function(mouse)
                    if not mouse then mouse = LocalPlayer:GetMouse() end
                    conn = mouse.Button1Down:Connect(function()
                        if mouse.Target and mouse.Target ~= workspace.Terrain then
                            pcall(function() mouse.Target:Destroy() end)
                        end
                    end)
                end)
                btool.Unequipped:Connect(function()
                    if conn then conn:Disconnect(); conn = nil end
                end)
                btool.Parent = bp
            end)
            if Logger then Logger:Log("SUCCESS", "Btools", "Btools loaded (F3X + Client Delete Tool in Backpack).") end
            Window:Notify({ Title = "Btools", Message = "Btools added to your inventory!", Duration = 3, Icon = "check" })
        end
    })

    DevUtilGroup:CreateButton({
        Name = "Open F9 Developer Console",
        Callback = function()
            pcall(function()
                game:GetService("StarterGui"):SetCore("DevConsoleVisible", true)
            end)
        end
    })

    DevUtilGroup:CreateButton({
        Name = "Copy Server Job ID",
        Callback = function()
            pcall(function()
                if setclipboard then
                    setclipboard(tostring(game.JobId))
                    Window:Notify({ Title = "Copied", Message = "JobId copied to clipboard!", Duration = 2 })
                end
            end)
        end
    })

    DevUtilGroup:CreateButton({
        Name = "Copy Place & Game IDs",
        Callback = function()
            pcall(function()
                if setclipboard then
                    setclipboard("PlaceId: " .. tostring(game.PlaceId) .. " | GameId: " .. tostring(game.GameId))
                    Window:Notify({ Title = "Copied", Message = "IDs copied to clipboard!", Duration = 2 })
                end
            end)
        end
    })
    -- TAB: COMBAT (UNIVERSAL COMBAT SUITE)
    local CombatTab = CombatTabRoot

    local CombatState = {
        -- Hitbox
        HitboxEnabled = false,
        HitboxSize = 12,
        HitboxTrans = 0.6,
        HitboxPart = "HumanoidRootPart",
        HitboxTeamCheck = true,
        OriginalParts = {},

        -- Aimbot
        AimbotEnabled = false,
        AimbotFOV = 120,
        AimbotSmooth = 5,
        AimbotPart = "Head",
        AimbotTeamCheck = true,
        AimbotVisibleCheck = false,
        AimbotDrawFOV = true,
        AimbotKey = Enum.UserInputType.MouseButton2,
        AimbotMode = "Hold",
        StickyAim = false,
        LockedTarget = nil,
        IsAiming = false,

        -- Triggerbot
        TriggerbotEnabled = false,
        TriggerDelay = 50,
        TriggerTeamCheck = true,
    }

    -- FOV Circle
    local fovCircle = nil
    pcall(function()
        if Drawing and Drawing.new then
            fovCircle = Drawing.new("Circle")
            fovCircle.Visible = false
            fovCircle.Thickness = 1.5
            fovCircle.Color = Color3.fromRGB(140, 95, 255)
            fovCircle.Filled = false
            fovCircle.Transparency = 1
            fovCircle.Radius = CombatState.AimbotFOV
            fovCircle.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
        end
    end)

    -- --- GROUP 1: HITBOX EXPANDER ---
    local HitboxGroup = CombatTab:CreateGroup({ Name = "Hitbox Expander" })
    HitboxGroup:CreateLabel({ Text = "Expands enemy hitboxes for effortless hits in any game." })

    local function restoreHitboxes()
        for part, orig in pairs(CombatState.OriginalParts) do
            if part and part.Parent then
                pcall(function()
                    part.Size = orig.Size
                    part.Transparency = orig.Transparency
                    part.CanCollide = orig.CanCollide
                end)
            end
        end
        table.clear(CombatState.OriginalParts)
    end

    HitboxGroup:CreateToggle({
        Name = "Expand Hitboxes",
        Default = false,
        Callback = function(val)
            CombatState.HitboxEnabled = val
            if not val then
                restoreHitboxes()
                if Logger then Logger:Log("INFO", "Combat", "Hitbox Expander disabled, hitboxes restored") end
            else
                if Logger then Logger:Log("INFO", "Combat", "Hitbox Expander enabled (Size: " .. tostring(CombatState.HitboxSize) .. ")") end
            end
        end
    })

    HitboxGroup:CreateSlider({
        Name = "Hitbox Size",
        Min = 2,
        Max = 40,
        Default = 12,
        Callback = function(val)
            CombatState.HitboxSize = val
        end
    })

    HitboxGroup:CreateSlider({
        Name = "Hitbox Transparency (%)",
        Min = 0,
        Max = 100,
        Default = 60,
        Callback = function(val)
            CombatState.HitboxTrans = val / 100
        end
    })

    HitboxGroup:CreateDropdown({
        Name = "Target Part",
        Options = { "HumanoidRootPart", "Head" },
        Default = "HumanoidRootPart",
        Callback = function(val)
            restoreHitboxes()
            CombatState.HitboxPart = val
        end
    })

    HitboxGroup:CreateToggle({
        Name = "Hitbox Team Check",
        Default = true,
        Callback = function(val)
            restoreHitboxes()
            CombatState.HitboxTeamCheck = val
        end
    })

    -- --- GROUP 2: CAMERA AIMBOT ---
    local AimGroup = CombatTab:CreateGroup({ Name = "Universal Camera Aimbot" })
    AimGroup:CreateLabel({ Text = "Smooth camera assistance with visible FOV circle." })

    AimGroup:CreateToggle({
        Name = "Camera Aimbot",
        Default = false,
        Callback = function(val)
            CombatState.AimbotEnabled = val
            if fovCircle then
                fovCircle.Visible = val and CombatState.AimbotDrawFOV
            end
            if Logger then Logger:Log("INFO", "Combat", "Camera Aimbot " .. (val and "enabled" or "disabled")) end
        end
    })

    AimGroup:CreateToggle({
        Name = "Show FOV Circle",
        Default = true,
        Callback = function(val)
            CombatState.AimbotDrawFOV = val
            if fovCircle then
                fovCircle.Visible = val and CombatState.AimbotEnabled
            end
        end
    })

    AimGroup:CreateSlider({
        Name = "FOV Radius",
        Min = 20,
        Max = 400,
        Default = 120,
        Callback = function(val)
            CombatState.AimbotFOV = val
            if fovCircle then fovCircle.Radius = val end
        end
    })

    AimGroup:CreateSlider({
        Name = "Aim Smoothness",
        Min = 1,
        Max = 20,
        Default = 5,
        Callback = function(val)
            CombatState.AimbotSmooth = val
        end
    })

    AimGroup:CreateDropdown({
        Name = "Aim Target Part",
        Options = { "Head", "HumanoidRootPart" },
        Default = "Head",
        Callback = function(val)
            CombatState.AimbotPart = val
        end
    })

    AimGroup:CreateKeybind({
        Name = "Aimbot Keybind",
        Default = Enum.UserInputType.MouseButton2,
        Callback = function(k)
            CombatState.AimbotKey = k
            CombatState.IsAiming = false
            CombatState.LockedTarget = nil
        end
    })

    AimGroup:CreateDropdown({
        Name = "Aimbot Mode",
        Options = { "Hold", "Toggle" },
        Default = "Hold",
        Callback = function(m)
            CombatState.AimbotMode = m
            CombatState.IsAiming = false
            CombatState.LockedTarget = nil
        end
    })

    AimGroup:CreateToggle({
        Name = "Sticky Aim (Lock Target)",
        Default = false,
        Callback = function(val)
            CombatState.StickyAim = val
            if not val then CombatState.LockedTarget = nil end
        end
    })

    AimGroup:CreateToggle({
        Name = "Visible Check (Wall Check)",
        Default = false,
        Callback = function(val)
            CombatState.AimbotVisibleCheck = val
        end
    })

    AimGroup:CreateToggle({
        Name = "Aimbot Team Check",
        Default = true,
        Callback = function(val)
            CombatState.AimbotTeamCheck = val
        end
    })

    local function matchesAimKey(input)
        local k = CombatState.AimbotKey
        if not k then return false end
        if typeof(k) == "EnumItem" then
            if k.EnumType == Enum.UserInputType then
                return input.UserInputType == k
            elseif k.EnumType == Enum.KeyCode then
                return input.KeyCode == k
            end
        end
        return false
    end

    UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe or UserInputService:GetFocusedTextBox() then return end
        if matchesAimKey(input) then
            if CombatState.AimbotMode == "Toggle" then
                CombatState.IsAiming = not CombatState.IsAiming
                if not CombatState.IsAiming then CombatState.LockedTarget = nil end
            else
                CombatState.IsAiming = true
            end
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if CombatState.AimbotMode ~= "Toggle" and matchesAimKey(input) then
            CombatState.IsAiming = false
            CombatState.LockedTarget = nil
        end
    end)

    -- --- GROUP 3: TRIGGERBOT ---
    local TrigGroup = CombatTab:CreateGroup({ Name = "Triggerbot" })
    TrigGroup:CreateLabel({ Text = "Auto-clicks when crosshair hovers over an enemy." })

    TrigGroup:CreateToggle({
        Name = "Triggerbot Active",
        Default = false,
        Callback = function(val)
            CombatState.TriggerbotEnabled = val
        end
    })

    TrigGroup:CreateSlider({
        Name = "Click Delay (ms)",
        Min = 0,
        Max = 300,
        Default = 50,
        Callback = function(val)
            CombatState.TriggerDelay = val
        end
    })

    TrigGroup:CreateToggle({
        Name = "Triggerbot Team Check",
        Default = true,
        Callback = function(val)
            CombatState.TriggerTeamCheck = val
        end
    })

    -- Aimbot & Hitbox Render loop
    local lastTrigger = 0
    RunService.RenderStepped:Connect(function()
        Camera = workspace.CurrentCamera or Camera
        if not Camera then return end
        -- Update FOV circle position
        if fovCircle and fovCircle.Visible then
            fovCircle.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
            fovCircle.Radius = CombatState.AimbotFOV
        end

        -- 1. Hitbox Expander loop
        if CombatState.HitboxEnabled then
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= LocalPlayer and plr.Character then
                    local isEnemy = true
                    if CombatState.HitboxTeamCheck and plr.Team and LocalPlayer.Team and plr.Team == LocalPlayer.Team then
                        isEnemy = false
                    end
                    local part = plr.Character:FindFirstChild(CombatState.HitboxPart)
                    local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                    if isEnemy and part and hum and hum.Health > 0 then
                        if not CombatState.OriginalParts[part] then
                            CombatState.OriginalParts[part] = {
                                Size = part.Size,
                                Transparency = part.Transparency,
                                CanCollide = part.CanCollide
                            }
                        end
                        part.Size = Vector3.new(CombatState.HitboxSize, CombatState.HitboxSize, CombatState.HitboxSize)
                        part.Transparency = CombatState.HitboxTrans
                        part.CanCollide = false
                    end
                end
            end
        end

        -- 2. Camera Aimbot loop
        if CombatState.AimbotEnabled and CombatState.IsAiming then
            local center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
            local closestDist = CombatState.AimbotFOV
            local bestTarget = nil

            local function isPartVisible(part, targetChar)
                if not CombatState.AimbotVisibleCheck then return true end
                local origin = Camera.CFrame.Position
                local dir = part.Position - origin
                local params = RaycastParams.new()
                params.FilterType = Enum.RaycastFilterType.Exclude
                params.FilterDescendantsInstances = LocalPlayer.Character and { LocalPlayer.Character } or {}
                local result = workspace:Raycast(origin, dir, params)
                return (not result) or result.Instance:IsDescendantOf(targetChar)
            end

            if CombatState.StickyAim and CombatState.LockedTarget and CombatState.LockedTarget.Parent then
                local lChar = CombatState.LockedTarget.Parent
                local lHum = lChar:FindFirstChildOfClass("Humanoid")
                if lHum and lHum.Health > 0 and isPartVisible(CombatState.LockedTarget, lChar) then
                    local _, onScreen = Camera:WorldToViewportPoint(CombatState.LockedTarget.Position)
                    if onScreen then bestTarget = CombatState.LockedTarget end
                end
            end

            if not bestTarget then
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= LocalPlayer and plr.Character then
                        local isEnemy = true
                        if CombatState.AimbotTeamCheck and plr.Team and LocalPlayer.Team and plr.Team == LocalPlayer.Team then
                            isEnemy = false
                        end
                        local part = plr.Character:FindFirstChild(CombatState.AimbotPart)
                        local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                        if isEnemy and part and hum and hum.Health > 0 and isPartVisible(part, plr.Character) then
                            local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
                            if onScreen then
                                local dist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
                                if dist < closestDist then
                                    closestDist = dist
                                    bestTarget = part
                                end
                            end
                        end
                    end
                end
                if CombatState.StickyAim then CombatState.LockedTarget = bestTarget end
            end

            if bestTarget then
                local currentCF = Camera.CFrame
                local targetCF = CFrame.new(currentCF.Position, bestTarget.Position)
                local smoothFactor = math.clamp(1 / math.max(1, CombatState.AimbotSmooth), 0.05, 1)
                Camera.CFrame = currentCF:Lerp(targetCF, smoothFactor)
            end
        end

        -- 3. Triggerbot loop
        if CombatState.TriggerbotEnabled and Mouse.Target and (tick() - lastTrigger) >= (CombatState.TriggerDelay / 1000) then
            local targetModel = Mouse.Target:FindFirstAncestorOfClass("Model")
            if targetModel then
                local targetPlr = Players:GetPlayerFromCharacter(targetModel)
                if targetPlr and targetPlr ~= LocalPlayer then
                    local isEnemy = true
                    if CombatState.TriggerTeamCheck and targetPlr.Team and LocalPlayer.Team and targetPlr.Team == LocalPlayer.Team then
                        isEnemy = false
                    end
                    local hum = targetModel:FindFirstChildOfClass("Humanoid")
                    if isEnemy and hum and hum.Health > 0 then
                        lastTrigger = tick()
                        if mouse1click then
                            mouse1click()
                        elseif mouse1press and mouse1release then
                            mouse1press()
                            task.wait(0.02)
                            mouse1release()
                        end
                    end
                end
            end
        end
    end)
    -- TAB: VISUALS (ESP SUITE + 3D PREVIEW + CHAMS)
    local VisualsTab = VisualsTabRoot:CreateSubTab({ Name = "ESP" })
    local ESPGroup = VisualsTab:CreateGroup({ Name = "ESP Settings (Right-Click = Color)", Side = "Left" })
    local PreviewGroup = VisualsTab:CreateGroup({ Name = "3D ESP Preview", Side = "Right" })
    local ChamsGroup = VisualsTab:CreateGroup({ Name = "Chams & Colors", Side = "Left" })

    local updateESPPreview = function() end
    local espColorPalette = {
        Color3.fromRGB(130, 90, 255),
        Color3.fromRGB(244, 244, 245),
        Color3.fromRGB(56, 189, 248),
        Color3.fromRGB(74, 222, 128),
        Color3.fromRGB(248, 113, 113),
        Color3.fromRGB(250, 204, 21),
    }
    local espColorIdx = 1
    local function cycleESPColor()
        espColorIdx = (espColorIdx % #espColorPalette) + 1
        State.ESP_Color = espColorPalette[espColorIdx]
        updateESPPreview()
        Window:Notify({ Title = "ESP Color", Message = "Updated ESP color preset #" .. tostring(espColorIdx), Duration = 1.5 })
    end

    ESPGroup:CreateToggle({
        Name = "ESP Box (2D Box)",
        Default = false,
        Callback = function(val) State.ESP_Boxes = val; updateESPPreview() end,
        RightClickCallback = cycleESPColor,
    })
    ESPGroup:CreateToggle({
        Name = "ESP Names",
        Default = false,
        Callback = function(val) State.ESP_Names = val; updateESPPreview() end,
        RightClickCallback = cycleESPColor,
    })
    ESPGroup:CreateToggle({
        Name = "ESP Distance",
        Default = false,
        Callback = function(val) State.ESP_Distance = val; updateESPPreview() end,
        RightClickCallback = cycleESPColor,
    })
    ESPGroup:CreateToggle({
        Name = "ESP Health Bar",
        Default = false,
        Callback = function(val) State.ESP_Health = val; updateESPPreview() end,
        RightClickCallback = cycleESPColor,
    })
    ESPGroup:CreateToggle({
        Name = "ESP Tracers",
        Default = false,
        Callback = function(val) State.ESP_Tracers = val; updateESPPreview() end,
        RightClickCallback = cycleESPColor,
    })
    ESPGroup:CreateToggle({
        Name = "ESP Skeleton",
        Default = false,
        Callback = function(val) State.ESP_Skeleton = val; updateESPPreview() end,
        RightClickCallback = cycleESPColor,
    })
    ESPGroup:CreateToggle({
        Name = "ESP Tool / Weapon",
        Default = false,
        Callback = function(val) State.ESP_Tool = val; updateESPPreview() end,
        RightClickCallback = cycleESPColor,
    })
    ESPGroup:CreateToggle({
        Name = "ESP Chams (Highlight)",
        Default = false,
        Callback = function(val) State.ESP_Chams = val; updateESPPreview() end,
        RightClickCallback = cycleESPColor,
    })
    ESPGroup:CreateToggle({
        Name = "Team Check",
        Default = true,
        Callback = function(val) State.ESP_TeamCheck = val end
    })

    ChamsGroup:CreateColorPicker({
        Name = "Enemy Color (Box/Skeleton/Tracer)",
        Default = Color3.fromRGB(130, 90, 255),
        Callback = function(col) State.ESP_Color = col; updateESPPreview() end
    })
    ChamsGroup:CreateColorPicker({
        Name = "Chams Fill Color",
        Default = Color3.fromRGB(130, 90, 255),
        Callback = function(col) State.ESP_ChamsFill = col; updateESPPreview() end
    })
    ChamsGroup:CreateColorPicker({
        Name = "Chams Outline Color",
        Default = Color3.fromRGB(255, 255, 255),
        Callback = function(col) State.ESP_ChamsOutline = col; updateESPPreview() end
    })
    ChamsGroup:CreateSlider({
        Name = "Chams Transparency",
        Min = 0,
        Max = 100,
        Default = 50,
        Suffix = "%",
        Callback = function(val) State.ESP_ChamsTransparency = val / 100; updateESPPreview() end
    })

    -- Build 3D ESP Preview inside PreviewGroup._card
    do
        local pCard = PreviewGroup._card
        local vpWrap = Instance.new("Frame")
        vpWrap.BackgroundColor3 = Color3.fromRGB(14, 14, 17)
        vpWrap.Size = UDim2.new(1, 0, 0, 260)
        vpWrap.ClipsDescendants = true
        vpWrap.Parent = pCard
        local vc = Instance.new("UICorner")
        vc.CornerRadius = UDim.new(0, 10)
        vc.Parent = vpWrap
        local vs = Instance.new("UIStroke")
        vs.Color = Color3.fromRGB(44, 44, 50)
        vs.Thickness = 1
        vs.Parent = vpWrap

        local vp = Instance.new("ViewportFrame")
        vp.BackgroundTransparency = 1
        vp.Size = UDim2.new(1, 0, 1, 0)
        vp.Ambient = Color3.fromRGB(180, 180, 195)
        vp.LightColor = Color3.fromRGB(255, 255, 255)
        vp.LightDirection = Vector3.new(-1, -1, -1)
        vp.Parent = vpWrap

        local wm = Instance.new("WorldModel")
        wm.Parent = vp

        local dummy = Instance.new("Model")
        dummy.Name = "PreviewDummy"
        local function mkPart(n, sz, cf, col)
            local p = Instance.new("Part")
            p.Name = n
            p.Size = sz
            p.CFrame = cf
            p.Anchored = true
            p.Material = Enum.Material.SmoothPlastic
            p.Color = col
            p.Parent = dummy
            return p
        end
        mkPart("Torso", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0), Color3.fromRGB(70, 70, 82))
        mkPart("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 4.6, 0), Color3.fromRGB(215, 190, 170))
        mkPart("Left Arm", Vector3.new(1, 2, 1), CFrame.new(-1.5, 3, 0), Color3.fromRGB(215, 190, 170))
        mkPart("Right Arm", Vector3.new(1, 2, 1), CFrame.new(1.5, 3, 0), Color3.fromRGB(215, 190, 170))
        mkPart("Left Leg", Vector3.new(1, 2, 1), CFrame.new(-0.5, 1, 0), Color3.fromRGB(45, 45, 55))
        mkPart("Right Leg", Vector3.new(1, 2, 1), CFrame.new(0.5, 1, 0), Color3.fromRGB(45, 45, 55))
        dummy.Parent = wm

        local previewHl = Instance.new("Highlight")
        previewHl.Adornee = dummy
        previewHl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        previewHl.Enabled = false
        previewHl.Parent = wm

        local vpCam = Instance.new("Camera")
        vpCam.CFrame = CFrame.new(Vector3.new(0, 3.1, 7.2), Vector3.new(0, 2.8, 0))
        vpCam.Parent = vp
        vp.CurrentCamera = vpCam

        -- 2D Overlay elements inside vpWrap
        local pBox = Instance.new("Frame")
        pBox.BackgroundTransparency = 1
        pBox.AnchorPoint = Vector2.new(0.5, 0.5)
        pBox.Position = UDim2.new(0.5, 0, 0.5, 2)
        pBox.Size = UDim2.new(0, 96, 0, 172)
        pBox.Visible = false
        pBox.Parent = vpWrap
        local pBoxStroke = Instance.new("UIStroke")
        pBoxStroke.Thickness = 1.5
        pBoxStroke.Parent = pBox

        local pName = Instance.new("TextLabel")
        pName.BackgroundTransparency = 1
        pName.AnchorPoint = Vector2.new(0.5, 1)
        pName.Position = UDim2.new(0.5, 0, 0.5, -88)
        pName.Size = UDim2.new(0, 140, 0, 16)
        pName.Font = Enum.Font.GothamBold
        pName.TextSize = 12
        pName.TextColor3 = Color3.new(1, 1, 1)
        pName.TextStrokeTransparency = 0.4
        pName.Text = "Enemy"
        pName.Visible = false
        pName.Parent = vpWrap

        local pDist = Instance.new("TextLabel")
        pDist.BackgroundTransparency = 1
        pDist.AnchorPoint = Vector2.new(0.5, 0)
        pDist.Position = UDim2.new(0.5, 0, 0.5, 90)
        pDist.Size = UDim2.new(0, 100, 0, 14)
        pDist.Font = Enum.Font.Gotham
        pDist.TextSize = 11
        pDist.TextColor3 = Color3.fromRGB(205, 205, 210)
        pDist.Text = "[24m]"
        pDist.Visible = false
        pDist.Parent = vpWrap

        local pTool = Instance.new("TextLabel")
        pTool.BackgroundTransparency = 1
        pTool.AnchorPoint = Vector2.new(0.5, 0)
        pTool.Position = UDim2.new(0.5, 0, 0.5, 105)
        pTool.Size = UDim2.new(0, 120, 0, 14)
        pTool.Font = Enum.Font.Gotham
        pTool.TextSize = 11
        pTool.TextColor3 = Color3.fromRGB(255, 220, 120)
        pTool.Text = "[Katana]"
        pTool.Visible = false
        pTool.Parent = vpWrap

        local pHealthBg = Instance.new("Frame")
        pHealthBg.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
        pHealthBg.BorderSizePixel = 0
        pHealthBg.AnchorPoint = Vector2.new(0.5, 0.5)
        pHealthBg.Position = UDim2.new(0.5, -55, 0.5, 2)
        pHealthBg.Size = UDim2.new(0, 3, 0, 172)
        pHealthBg.Visible = false
        pHealthBg.Parent = vpWrap
        local pHealthFill = Instance.new("Frame")
        pHealthFill.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
        pHealthFill.BorderSizePixel = 0
        pHealthFill.AnchorPoint = Vector2.new(0, 1)
        pHealthFill.Position = UDim2.new(0, 0, 1, 0)
        pHealthFill.Size = UDim2.new(1, 0, 0.82, 0)
        pHealthFill.Parent = pHealthBg

        local pSkelGroup = Instance.new("Frame")
        pSkelGroup.BackgroundTransparency = 1
        pSkelGroup.Size = UDim2.new(1, 0, 1, 0)
        pSkelGroup.Visible = false
        pSkelGroup.Parent = vpWrap
        local skelLines = {}
        local function mkSkel(x, y, w, h, rot)
            local f = Instance.new("Frame")
            f.BorderSizePixel = 0
            f.AnchorPoint = Vector2.new(0.5, 0.5)
            f.Position = UDim2.new(0.5, x, 0.5, y)
            f.Size = UDim2.new(0, w, 0, h)
            f.Rotation = rot or 0
            f.Parent = pSkelGroup
            table.insert(skelLines, f)
        end
        mkSkel(0, -18, 2, 62, 0)   -- spine
        mkSkel(0, -34, 46, 2, 0)   -- shoulders
        mkSkel(-24, -12, 2, 46, 6) -- left arm
        mkSkel(24, -12, 2, 46, -6) -- right arm
        mkSkel(-11, 36, 2, 52, 4)  -- left leg
        mkSkel(11, 36, 2, 52, -4)  -- right leg

        local pTracer = Instance.new("Frame")
        pTracer.BorderSizePixel = 0
        pTracer.AnchorPoint = Vector2.new(0.5, 1)
        pTracer.Position = UDim2.new(0.5, 0, 1, 0)
        pTracer.Size = UDim2.new(0, 1.5, 0, 44)
        pTracer.Visible = false
        pTracer.Parent = vpWrap

        updateESPPreview = function()
            local col = State.ESP_Color
            pBox.Visible = State.ESP_Boxes
            pBoxStroke.Color = col
            pName.Visible = State.ESP_Names
            pDist.Visible = State.ESP_Distance
            pTool.Visible = State.ESP_Tool
            pTool.Position = UDim2.new(0.5, 0, 0.5, State.ESP_Distance and 105 or 90)
            pHealthBg.Visible = State.ESP_Health
            pSkelGroup.Visible = State.ESP_Skeleton
            for _, ln in ipairs(skelLines) do ln.BackgroundColor3 = col end
            pTracer.Visible = State.ESP_Tracers
            pTracer.BackgroundColor3 = col

            previewHl.Enabled = State.ESP_Chams
            previewHl.FillColor = State.ESP_ChamsFill
            previewHl.OutlineColor = State.ESP_ChamsOutline
            previewHl.FillTransparency = State.ESP_ChamsTransparency
        end
        updateESPPreview()

        local hintLbl = Instance.new("TextLabel")
        hintLbl.BackgroundTransparency = 1
        hintLbl.AnchorPoint = Vector2.new(0.5, 1)
        hintLbl.Position = UDim2.new(0.5, 0, 1, -4)
        hintLbl.Size = UDim2.new(1, 0, 0, 14)
        hintLbl.Font = Enum.Font.Gotham
        hintLbl.TextSize = 10
        hintLbl.TextColor3 = Color3.fromRGB(115, 115, 125)
        hintLbl.Text = "Drag to rotate  |  Scroll to zoom"
        hintLbl.Parent = vpWrap

        -- Load real LocalPlayer 3D avatar into ViewportFrame (with R6 dummy fallback)
        task.spawn(function()
            pcall(function()
                local rig = Players:CreateHumanoidModelFromUserId(LocalPlayer.UserId)
                if rig then
                    for _, d in ipairs(rig:GetDescendants()) do
                        if d:IsA("BasePart") then d.Anchored = true end
                    end
                    rig:PivotTo(CFrame.new(0, 3, 0))
                    dummy:Destroy()
                    rig.Parent = wm
                    previewHl.Adornee = rig
                end
            end)
        end)

        local yaw, pitch, camDist = 0.25, 0.1, 6.8
        local draggingAvatar, lastMouse = false, nil
        vpWrap.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.MouseButton2 then
                draggingAvatar = true
                lastMouse = inp.Position
            end
        end)
        vpWrap.InputChanged:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseWheel then
                camDist = math.clamp(camDist - inp.Position.Z * 0.5, 4.2, 11)
            end
        end)
        table.insert(Window._conns, UserInputService.InputChanged:Connect(function(inp)
            if draggingAvatar and inp.UserInputType == Enum.UserInputType.MouseMovement and lastMouse then
                local delta = inp.Position - lastMouse
                lastMouse = inp.Position
                yaw = yaw - delta.X * 0.012
                pitch = math.clamp(pitch + delta.Y * 0.008, -0.5, 0.7)
            end
        end))
        table.insert(Window._conns, UserInputService.InputEnded:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.MouseButton2 then
                draggingAvatar = false
            end
        end))

        local rotConn = RunService.RenderStepped:Connect(function(dt)
            if vpWrap.Visible and VisualsTab._page and VisualsTab._page.Visible then
                if not draggingAvatar then
                    yaw = yaw + dt * 0.25
                end
                local cx = math.sin(yaw) * math.cos(pitch) * camDist
                local cy = 2.9 + math.sin(pitch) * camDist
                local cz = math.cos(yaw) * math.cos(pitch) * camDist
                vpCam.CFrame = CFrame.new(Vector3.new(cx, cy, cz), Vector3.new(0, 2.8, 0))
            end
        end)
        if Window and Window.OnUnload then
            Window:OnUnload(function()
                pcall(function() rotConn:Disconnect() end)
            end)
        end
    end
    -- TAB: MOVIMENTAO
    local MoveTab = PlayerTab:CreateSubTab({ Name = "Movement" })
    local MoveGroup = MoveTab:CreateGroup({ Name = "Speed & Flight" })

    MoveGroup:CreateToggle({
        Name = "Speed Modifier",
        Default = false,
        Callback = function(val)
            State.SpeedEnabled = val
            if not val and LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid") then
                LocalPlayer.Character:FindFirstChildOfClass("Humanoid").WalkSpeed = 16
            end
        end
    })

    MoveGroup:CreateSlider({
        Name = "Walk Speed",
        Min = 16,
        Max = 150,
        Default = 32,
        Callback = function(val) State.SpeedMultiplier = val end
    })

    MoveGroup:CreateToggle({
        Name = "JumpPower Modifier",
        Default = false,
        Callback = function(val)
            State.JumpEnabled = val
            if not val and LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid") then
                pcall(function() LocalPlayer.Character:FindFirstChildOfClass("Humanoid").JumpPower = 50 end)
            end
        end
    })

    MoveGroup:CreateSlider({
        Name = "Jump Power",
        Min = 50,
        Max = 250,
        Default = 50,
        Callback = function(val) State.JumpPower = val end
    })

    MoveGroup:CreateToggle({
        Name = "Fly Mode",
        Default = false,
        Callback = function(val) State.FlyEnabled = val end
    })

    MoveGroup:CreateSlider({
        Name = "Fly Speed",
        Min = 20,
        Max = 200,
        Default = 50,
        Callback = function(val) State.FlySpeed = val end
    })

    MoveGroup:CreateToggle({
        Name = "Noclip (Walk Through Walls)",
        Default = false,
        Callback = function(val) State.Noclip = val end
    })

    MoveGroup:CreateToggle({
        Name = "Infinite Jump",
        Default = false,
        Callback = function(val) State.InfiniteJump = val end
    })
    -- TAB: SEGURANA / BYPASS
    -- TAB: SEGURANCA / BYPASS (Diagnostico e Protecao em Tempo Real)
    local SecTab = MiscTab:CreateSubTab({ Name = "Security" })
    local SecGroup = SecTab:CreateGroup({ Name = "Real-Time Security Monitor" })

    local function getStatusText()
        local s = Bypass:GetStatus()
        local lines = {
            "- Executor: " .. tostring(s.Executor),
            "- Active Memory Hooks: " .. tostring(s.TotalHooks) .. " hook(s)",
            "- Adonis Protection (getgc): " .. (s.Protections.AdonisGC and "[OK] Protected" or "[!] Inactive/Unsupported"),
            "- Anti-Tamper Debug Guard: " .. (s.Protections.DebugGuard and "[OK] Protected" or "[!] Inactive/Unsupported"),
            "- Kick Interception: " .. (s.Protections.AntiKick and "[OK] Active" or "[!] Inactive/Unsupported"),
            "- Blocked Kick Attempts: " .. tostring(s.KicksBlocked),
            "- Current Memory Usage: " .. tostring(s.MemoryMB) .. " MB",
        }
        return table.concat(lines, "\n")
    end

    local statusParagraph = SecGroup:CreateParagraph({
        Title = "System Diagnostic & Anti-Cheat",
        Content = getStatusText()
    })

    SecGroup:CreateButton({
        Name = "Refresh Diagnostic",
        Callback = function()
            statusParagraph:Set({
                Title = "Diagnostico do Sistema & Anti-Cheat",
                Content = getStatusText()
            })
            Window:Notify({ Title = "Diagnostic", Message = "Status refreshed successfully!", Duration = 2 })
        end
    })

    SecGroup:CreateButton({
        Name = "Reapply Security Hooks (Force Re-Hook)",
        Callback = function()
            local res = Bypass:Reapply()
            statusParagraph:Set({
                Title = "Diagnostico do Sistema & Anti-Cheat",
                Content = getStatusText()
            })
            Window:Notify({
                Title = "Bypass Updated",
                Message = string.format("Scan complete! %d hook(s) active in system.", res.TotalHooks),
                Duration = 3
            })
        end
    })


    SecGroup:CreateButton({
        Name = "Test Kick Interception (Simulated)",
        Callback = function()
            pcall(function()
                LocalPlayer:Kick("DexecHub Safety Test - If you are reading this, interception worked!")
            end)
            task.wait(0.2)
            statusParagraph:Set({
                Title = "Diagnostico do Sistema & Anti-Cheat",
                Content = getStatusText()
            })
            Window:Notify({
                Title = "Anti-Kick Test",
                Message = "Simulation executed! The game did not disconnect and block was recorded.",
                Duration = 4
            })
        end
    })
    -- --- GROUP: ANTI-STAFF & MODERATOR DETECTOR ---
    local StaffGroup = SecTab:CreateGroup({ Name = "Anti-Staff & Moderator Detection" })
    StaffGroup:CreateLabel({ Text = "Monitors server joins for game creators, group staff and admins." })

    local StaffState = {
        Active = true,
        Action = "Notify & Sound",
        MinRank = 200,
        DetectedStaff = {},
    }

    local staffStatusLabel = StaffGroup:CreateLabel({ Text = "Staff Detection: Active (0 detected)" })

    StaffGroup:CreateToggle({
        Name = "Anti-Staff Active",
        Default = true,
        Callback = function(val)
            StaffState.Active = val
        end
    })

    StaffGroup:CreateDropdown({
        Name = "Action on Staff Detected",
        Options = { "Notify & Sound", "Server Hop", "Emergency Disconnect" },
        Default = "Notify & Sound",
        Callback = function(val)
            StaffState.Action = val
        end
    })

    StaffGroup:CreateSlider({
        Name = "Min Staff Group Rank",
        Min = 100,
        Max = 255,
        Default = 200,
        Callback = function(val)
            StaffState.MinRank = val
        end
    })

    local function handleStaffDetected(staffPlr, reason)
        if not StaffState.Active then return end
        table.insert(StaffState.DetectedStaff, staffPlr.Name)
        staffStatusLabel:Set("ALERT: Staff in server: " .. staffPlr.Name .. " (" .. reason .. ")")

        if Logger then
            Logger:Log("CRITICAL", "AntiStaff", "STAFF DETECTED: " .. staffPlr.Name .. " (" .. reason .. ")! Action: " .. StaffState.Action)
        end

        Window:Notify({
            Title = "[!] STAFF DETECTED",
            Message = staffPlr.Name .. " entered! (" .. reason .. ")",
            Duration = 8,
            Icon = "bug_report"
        })

        if StaffState.Action == "Server Hop" then
            task.wait(1)
            pcall(function()
                if _G.__DexecQueueTeleport then _G.__DexecQueueTeleport() end
                local ts = game:GetService("TeleportService")
                ts:Teleport(game.PlaceId, LocalPlayer)
            end)
        elseif StaffState.Action == "Emergency Disconnect" then
            task.wait(0.5)
            pcall(function()
                LocalPlayer:Kick("[DexecHub Anti-Staff Guard] Disconnected to protect account. Staff: " .. staffPlr.Name)
            end)
        end
    end

    local function checkPlayerForStaff(plr)
        if plr == LocalPlayer then return end
        pcall(function()
            if game.CreatorType == Enum.CreatorType.User and plr.UserId == game.CreatorId then
                handleStaffDetected(plr, "Game Creator")
                return
            end
            if game.CreatorType == Enum.CreatorType.Group and game.CreatorId > 0 then
                local rank = plr:GetRankInGroup(game.CreatorId)
                if rank and rank >= StaffState.MinRank then
                    handleStaffDetected(plr, "Group Staff Rank " .. tostring(rank))
                    return
                end
            end
            if plr:GetAttribute("IsAdmin") == true or plr:GetAttribute("Admin") == true or plr:GetAttribute("Mod") == true then
                handleStaffDetected(plr, "Admin Attribute")
                return
            end
        end)
    end

    for _, p in ipairs(Players:GetPlayers()) do
        checkPlayerForStaff(p)
    end
    Players.PlayerAdded:Connect(checkPlayerForStaff)

    -- --- GROUP: ANTI-AFK & EXTREME GPU SAVER ---
    local AFKGroup = SecTab:CreateGroup({ Name = "Anti-AFK & Extreme GPU Saver" })
    AFKGroup:CreateLabel({ Text = "Bypass 20-minute idle kick and reduce GPU/PC load to near 0%." })

    local AFKState = {
        AntiAFK = true,
        GPUSaver = false,
        FPSCap = 60,
    }

    local vu = game:GetService("VirtualUser")
    LocalPlayer.Idled:Connect(function()
        if AFKState.AntiAFK then
            pcall(function()
                vu:CaptureController()
                vu:ClickButton2(Vector2.new())
            end)
            if Logger then Logger:Log("INFO", "AntiAFK", "Intercepted 20m Idle kick; simulated user activity.") end
        end
    end)

    AFKGroup:CreateToggle({
        Name = "Anti-AFK (Bypass 20m Idle Kick)",
        Default = true,
        Callback = function(val)
            AFKState.AntiAFK = val
        end
    })

    local blackOverlay = nil
    AFKGroup:CreateToggle({
        Name = "Extreme GPU Saver (Disable 3D)",
        Default = false,
        Callback = function(val)
            AFKState.GPUSaver = val
            pcall(function()
                RunService:Set3dRenderingEnabled(not val)
            end)
            if val then
                if not blackOverlay then
                    local coreGui = game:GetService("CoreGui")
                    local sg = coreGui:FindFirstChild("DexecHub") or LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("DexecHub")
                    if sg then
                        blackOverlay = Instance.new("Frame")
                        blackOverlay.Name = "GPUSaverOverlay"
                        blackOverlay.BackgroundColor3 = Color3.fromRGB(8, 8, 12)
                        blackOverlay.BackgroundTransparency = 0.05
                        blackOverlay.Size = UDim2.new(1, 0, 1, 0)
                        blackOverlay.ZIndex = 5
                        blackOverlay.Parent = sg

                        local lbl = Instance.new("TextLabel")
                        lbl.BackgroundTransparency = 1
                        lbl.AnchorPoint = Vector2.new(0.5, 0.5)
                        lbl.Position = UDim2.new(0.5, 0, 0.5, 0)
                        lbl.Size = UDim2.new(0, 400, 0, 60)
                        lbl.Font = Enum.Font.GothamBold
                        lbl.TextSize = 16
                        lbl.TextColor3 = Color3.fromRGB(140, 95, 255)
                        lbl.Text = "EXTREME GPU SAVER ACTIVE\n3D Rendering Paused (Saving Power & GPU)\nToggle off in DexecHub to restore."
                        lbl.Parent = blackOverlay
                    end
                else
                    blackOverlay.Visible = true
                end
                Window:Notify({ Title = "GPU Saver", Message = "3D Rendering disabled! GPU load minimized.", Duration = 4 })
            else
                if blackOverlay then blackOverlay.Visible = false end
                Window:Notify({ Title = "GPU Saver", Message = "3D Rendering restored!", Duration = 3 })
            end
        end
    })

    AFKGroup:CreateSlider({
        Name = "FPS Limit Cap",
        Min = 15,
        Max = 240,
        Default = 60,
        Callback = function(val)
            AFKState.FPSCap = val
            if setfpscap then
                pcall(setfpscap, val)
            end
        end
    })
    -- TAB: CONSOLE & LOGS (Universal Diagnostic & Debug System)
    local ConsoleTab = MiscTab:CreateSubTab({ Name = "Console" })
    local LogActionGroup = ConsoleTab:CreateGroup({ Name = "Logger Actions & Diagnostics" })

    local logViewerParagraph -- forward declaration

    local function formatRecentLogs()
        if not Logger or not Logger.Logs or #Logger.Logs == 0 then
            return "No logs recorded yet.\nClick buttons or trigger actions to generate logs."
        end
        local maxDisplay = 15
        local startIdx = math.max(1, #Logger.Logs - maxDisplay + 1)
        local lines = {}
        table.insert(lines, string.format("Displaying last %d of %d recorded logs:\n", (#Logger.Logs - startIdx + 1), #Logger.Logs))
        for i = startIdx, #Logger.Logs do
            local entry = Logger.Logs[i]
            local icon = "-"
            if entry.Level == "ERROR" then icon = "[!]"
            elseif entry.Level == "WARN" then icon = "[?]"
            elseif entry.Level == "SUCCESS" then icon = "[+]"
            elseif entry.Level == "ENV" then icon = "[#]"
            end
            table.insert(lines, string.format("%s [%s] [%s] %s", icon, entry.Time, entry.Category, entry.Message))
            if entry.Details then
                table.insert(lines, "    -> " .. tostring(entry.Details))
            end
        end
        return table.concat(lines, "\n")
    end

    LogActionGroup:CreateButton({
        Name = "Scan Environment & APIs (Full Diagnostic)",
        Callback = function()
            if Logger and Logger.ScanEnvironment then
                Logger:ScanEnvironment()
                Window:Notify({
                    Title = "Diagnostic Complete",
                    Message = "Environment and executor APIs scan completed successfully!",
                    Duration = 4,
                    Icon = "check"
                })
                if logViewerParagraph then
                    logViewerParagraph:Set({
                        Title = "Real-Time Console (Recent Actions)",
                        Content = formatRecentLogs()
                    })
                end
            else
                Window:Notify({ Title = "Logger", Message = "Environment scanner not available.", Duration = 2 })
            end
        end
    })

    LogActionGroup:CreateButton({
        Name = "Copy All Logs to Clipboard",
        Callback = function()
            if Logger and Logger.Copy then
                local ok, msg = Logger:Copy()
                if ok then
                    Window:Notify({
                        Title = "Logs Copied!",
                        Message = "All logs copied! Paste them in the chat for debugging.",
                        Duration = 5,
                        Icon = "check"
                    })
                else
                    Window:Notify({
                        Title = "Clipboard Warning",
                        Message = tostring(msg) .. " Use 'Save Logs to File' instead.",
                        Duration = 4
                    })
                end
            end
        end
    })

    LogActionGroup:CreateButton({
        Name = "Save Logs to File (DexecHub_Log.txt)",
        Callback = function()
            if Logger and Logger.SaveToFile then
                local ok, msg = Logger:SaveToFile("DexecHub_Log.txt")
                if ok then
                    Window:Notify({
                        Title = "File Saved!",
                        Message = "Logs saved to DexecHub_Log.txt in executor workspace folder!",
                        Duration = 4,
                        Icon = "check"
                    })
                else
                    Window:Notify({
                        Title = "Save Error",
                        Message = tostring(msg),
                        Duration = 4
                    })
                end
            end
        end
    })

    LogActionGroup:CreateButton({
        Name = "Clear Log History",
        Callback = function()
            if Logger and Logger.Clear then
                Logger:Clear()
                if logViewerParagraph then
                    logViewerParagraph:Set({
                        Title = "Real-Time Console (Recent Actions)",
                        Content = "Console cleared successfully.\nClick any button to record new logs."
                    })
                end
                Window:Notify({ Title = "Console", Message = "Log history cleared!", Duration = 2 })
            end
        end
    })

    local LogViewGroup = ConsoleTab:CreateGroup({ Name = "Live Console Viewer" })

    logViewerParagraph = LogViewGroup:CreateParagraph({
        Title = "Real-Time Console (Recent Actions)",
        Content = formatRecentLogs()
    })

    LogViewGroup:CreateButton({
        Name = "Refresh Console Display",
        Callback = function()
            if logViewerParagraph then
                logViewerParagraph:Set({
                    Title = "Real-Time Console (Recent Actions)",
                    Content = formatRecentLogs()
                })
                Window:Notify({ Title = "Console", Message = "Console display refreshed!", Duration = 1 })
            end
        end
    })

    if Logger and Logger.OnLog then
        Logger:OnLog(function(entry)
            task.defer(function()
                if logViewerParagraph then
                    pcall(function()
                        logViewerParagraph:Set({
                            Title = "Real-Time Console (Recent Actions)",
                            Content = formatRecentLogs()
                        })
                    end)
                end
            end)
        end)
    end

    -- TAB: CONFIGURACOES (Temas, Teclas & Sistema)
    local GeneralSettingsSub = MiscTab:CreateSubTab({ Name = "Settings" })
    local SettingsGroup = GeneralSettingsSub:CreateGroup({ Name = "Appearance & Themes" })

    SettingsGroup:CreateDropdown({
        Name = "Interface Theme",
        Options = {
            "Matcha",
            "Monochrome",
            "Cyan & Black",
            "Red & Black",
            "Light Theme",
            "Purple & Black (Default)",
            "Midnight",
            "OLED",
            "Neon",
            "Forest",
            "Gold"
        },
        Default = "Matcha",
        Callback = function(themeName)
            local ok = Window:SetTheme(themeName)
            if ok then
                Window:Notify({ Title = "Theme Updated", Message = "Theme applied: " .. tostring(themeName), Duration = 2.5 })
            end
        end
    })

    local KeyGroup = GeneralSettingsSub:CreateGroup({ Name = "Keybinds & Shortcuts" })

    KeyGroup:CreateKeybind({
        Name = "Menu Toggle Keybind",
        Default = Enum.KeyCode.RightShift,
        Callback = function(key)
            Window:SetToggleKeybind(key)
        end
    })

    KeyGroup:CreateToggle({
        Name = "Floating Screen Toggle Button",
        Default = true,
        Callback = function(val)
            pcall(function() Window:SetFloatingButtonVisible(val) end)
        end
    })

    KeyGroup:CreateButton({
        Name = "Hide Menu Now",
        Callback = function()
            Window:Toggle()
        end
    })

    local SysGroup = GeneralSettingsSub:CreateGroup({ Name = "Management" })

    SysGroup:CreateButton({
        Name = "Unload Hub (Destroy UI)",
        Callback = function()
            if _G.__DexecHub_Cleanup then _G.__DexecHub_Cleanup() end
        end
    })



    -- RUNTIME LOOPS: MOVEMENT, ESP & CLICK TP
    RunService.Stepped:Connect(function()
        if State.Noclip and LocalPlayer.Character then
            for _, part in ipairs(LocalPlayer.Character:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then
                    part.CanCollide = false
                end
            end
        end
    end)

    RunService.Heartbeat:Connect(function(dt)
        if LocalPlayer.Character then
            local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            local root = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if hum and root then
                if State.SpeedEnabled then
                    hum.WalkSpeed = State.SpeedMultiplier
                    if hum.MoveDirection.Magnitude > 0 and State.SpeedMultiplier > 16 then
                        local extraSpeed = (State.SpeedMultiplier - 16)
                        root.CFrame = root.CFrame + (hum.MoveDirection * (extraSpeed * dt))
                    end
                end
                if State.JumpEnabled then
                    pcall(function()
                        hum.UseJumpPower = true
                        hum.JumpPower = State.JumpPower
                    end)
                end
            end
        end
    end)

    UserInputService.JumpRequest:Connect(function()
        if State.InfiniteJump and LocalPlayer.Character then
            local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            local root = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if hum then
                pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
            end
            if root then
                pcall(function()
                    root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 55, root.AssemblyLinearVelocity.Z)
                end)
            end
        end
    end)

    -- Click TP
    UserInputService.InputBegan:Connect(function(input, processed)
        if not processed and State.ClickTP and input.UserInputType == Enum.UserInputType.MouseButton1 and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
            local hit = Mouse.Hit
            local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if hit and root then
                root.CFrame = CFrame.new(hit.Position + Vector3.new(0, 3, 0))
            end
        end
    end)

    -- Fly Movement Engine (PGS & CFrame physics compliant)
    local _flyBodyGyro, _flyBodyVel
    RunService.RenderStepped:Connect(function(dt)
        local char = LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not root or not hum then return end
        
        if State.FlyEnabled then
            hum.PlatformStand = true
            local camCF = Camera.CFrame
            local dir = Vector3.zero
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir = dir + camCF.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir = dir - camCF.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir = dir - camCF.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir = dir + camCF.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then dir = dir - Vector3.new(0, 1, 0) end
            
            if dir.Magnitude > 0 then dir = dir.Unit end
            root.CFrame = root.CFrame + (dir * (State.FlySpeed * dt))
            pcall(function()
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end)
        else
            if hum.PlatformStand and not State.FlyEnabled then
                hum.PlatformStand = false
            end
        end
    end)

    -- Full ESP Rendering
    local ESPObjects = {}
    local ChamsMap = {}
    local function createESPForPlayer(player)
        if player == LocalPlayer then return end
        local drawings = {}
        if Drawing then
            drawings.Box = Drawing.new("Square")
            drawings.Box.Thickness = 1.5
            drawings.Box.Filled = false
            drawings.Box.Visible = false
            
            drawings.Name = Drawing.new("Text")
            drawings.Name.Size = 13
            drawings.Name.Center = true
            drawings.Name.Outline = true
            drawings.Name.Visible = false
            
            drawings.Distance = Drawing.new("Text")
            drawings.Distance.Size = 11
            drawings.Distance.Center = true
            drawings.Distance.Outline = true
            drawings.Distance.Visible = false
            
            drawings.Tracer = Drawing.new("Line")
            drawings.Tracer.Thickness = 1.2
            drawings.Tracer.Visible = false
            
            drawings.HealthBar = Drawing.new("Line")
            drawings.HealthBar.Thickness = 2.5
            drawings.HealthBar.Visible = false

            drawings.Tool = Drawing.new("Text")
            drawings.Tool.Size = 11
            drawings.Tool.Center = true
            drawings.Tool.Outline = true
            drawings.Tool.Visible = false

            drawings.Skeleton = {}
            for i = 1, 10 do
                local ln = Drawing.new("Line")
                ln.Thickness = 1.3
                ln.Visible = false
                drawings.Skeleton[i] = ln
            end

            ESPObjects[player] = drawings
        end
    end

    for _, p in ipairs(Players:GetPlayers()) do createESPForPlayer(p) end
    Players.PlayerAdded:Connect(createESPForPlayer)
    Players.PlayerRemoving:Connect(function(p)
        if ESPObjects[p] then
            for k, d in pairs(ESPObjects[p]) do
                if k == "Skeleton" and type(d) == "table" then
                    for _, ln in ipairs(d) do pcall(function() ln:Remove() end) end
                else
                    pcall(function() d:Remove() end)
                end
            end
            ESPObjects[p] = nil
        end
        if ChamsMap[p] then
            pcall(function() ChamsMap[p]:Destroy() end)
            ChamsMap[p] = nil
        end
    end)

    local R15_BONES = {
        {"Head", "UpperTorso"}, {"UpperTorso", "LowerTorso"},
        {"UpperTorso", "LeftUpperArm"}, {"LeftUpperArm", "LeftLowerArm"},
        {"UpperTorso", "RightUpperArm"}, {"RightUpperArm", "RightLowerArm"},
        {"LowerTorso", "LeftUpperLeg"}, {"LeftUpperLeg", "LeftLowerLeg"},
        {"LowerTorso", "RightUpperLeg"}, {"RightUpperLeg", "RightLowerLeg"},
    }
    local R6_BONES = {
        {"Head", "Torso"},
        {"Torso", "Left Arm"}, {"Torso", "Right Arm"},
        {"Torso", "Left Leg"}, {"Torso", "Right Leg"},
    }

    local function hideESPDrawings(drawings)
        for k, d in pairs(drawings) do
            if k == "Skeleton" and type(d) == "table" then
                for _, ln in ipairs(d) do ln.Visible = false end
            else
                d.Visible = false
            end
        end
    end

    local function isEnemy(player)
        if not State.ESP_TeamCheck then return true end
        if player == LocalPlayer then return false end
        if LocalPlayer.Team and player.Team then return LocalPlayer.Team ~= player.Team end
        return true
    end

    RunService.RenderStepped:Connect(function()
        Camera = workspace.CurrentCamera or Camera
        if not Camera then return end
        for player, drawings in pairs(ESPObjects) do
            pcall(function()
            local char = player.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            
            if char and hum and root and hum.Health > 0 and isEnemy(player) then
                if State.ESP_Chams then
                    local hl = ChamsMap[player]
                    if not hl or not hl.Parent or hl.Adornee ~= char then
                        if hl then pcall(function() hl:Destroy() end) end
                        hl = Instance.new("Highlight")
                        hl.Name = "DexecChams"
                        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                        hl.Adornee = char
                        hl.Parent = char
                        ChamsMap[player] = hl
                    end
                    hl.Enabled = true
                    hl.FillColor = State.ESP_ChamsFill
                    hl.OutlineColor = State.ESP_ChamsOutline
                    hl.FillTransparency = State.ESP_ChamsTransparency
                elseif ChamsMap[player] then
                    ChamsMap[player].Enabled = false
                end
                local rootPos, onScreen = Camera:WorldToViewportPoint(root.Position)
                local head = char:FindFirstChild("Head")
                local headPos = head and Camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.5, 0)) or rootPos
                
                if onScreen then
                    local height = math.abs(rootPos.Y - headPos.Y) * 2.2
                    local width = height * 0.65
                    local boxPos = Vector2.new(rootPos.X - width / 2, headPos.Y)
                    local col = State.ESP_Color
                    
                    drawings.Box.Visible = State.ESP_Boxes
                    drawings.Box.Position = boxPos
                    drawings.Box.Size = Vector2.new(width, height)
                    drawings.Box.Color = col
                    
                    drawings.Name.Visible = State.ESP_Names
                    drawings.Name.Position = Vector2.new(rootPos.X, boxPos.Y - 15)
                    drawings.Name.Text = player.DisplayName or player.Name
                    drawings.Name.Color = Color3.fromRGB(255, 255, 255)
                    
                    drawings.Distance.Visible = State.ESP_Distance
                    local dist = math.floor((Camera.CFrame.Position - root.Position).Magnitude)
                    drawings.Distance.Position = Vector2.new(rootPos.X, boxPos.Y + height + 2)
                    drawings.Distance.Text = "[" .. tostring(dist) .. "m]"
                    drawings.Distance.Color = Color3.fromRGB(200, 200, 200)
                    
                    drawings.Tracer.Visible = State.ESP_Tracers
                    drawings.Tracer.From = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y)
                    drawings.Tracer.To = Vector2.new(rootPos.X, rootPos.Y)
                    drawings.Tracer.Color = col
                    
                    drawings.HealthBar.Visible = State.ESP_Health
                    local healthPct = (hum.MaxHealth > 0) and math.clamp(hum.Health / hum.MaxHealth, 0, 1) or 0
                    drawings.HealthBar.From = Vector2.new(boxPos.X - 5, boxPos.Y + height)
                    drawings.HealthBar.To = Vector2.new(boxPos.X - 5, boxPos.Y + height - (height * healthPct))
                    drawings.HealthBar.Color = Color3.fromRGB(255 * (1 - healthPct), 255 * healthPct, 50)

                    if State.ESP_Tool then
                        local tool = char:FindFirstChildOfClass("Tool")
                        if tool then
                            drawings.Tool.Visible = true
                            drawings.Tool.Position = Vector2.new(rootPos.X, boxPos.Y + height + (State.ESP_Distance and 14 or 2))
                            drawings.Tool.Text = "[" .. tostring(tool.Name) .. "]"
                            drawings.Tool.Color = Color3.fromRGB(255, 220, 120)
                        else
                            drawings.Tool.Visible = false
                        end
                    else
                        drawings.Tool.Visible = false
                    end

                    if State.ESP_Skeleton and drawings.Skeleton then
                        local bones = char:FindFirstChild("UpperTorso") and R15_BONES or R6_BONES
                        for bi = 1, #drawings.Skeleton do
                            local ln = drawings.Skeleton[bi]
                            local pair = bones[bi]
                            if pair then
                                local p1 = char:FindFirstChild(pair[1])
                                local p2 = char:FindFirstChild(pair[2])
                                if p1 and p2 then
                                    local v1, on1 = Camera:WorldToViewportPoint(p1.Position)
                                    local v2, on2 = Camera:WorldToViewportPoint(p2.Position)
                                    if on1 and on2 then
                                        ln.Visible = true
                                        ln.From = Vector2.new(v1.X, v1.Y)
                                        ln.To = Vector2.new(v2.X, v2.Y)
                                        ln.Color = col
                                    else
                                        ln.Visible = false
                                    end
                                else
                                    ln.Visible = false
                                end
                            else
                                ln.Visible = false
                            end
                        end
                    elseif drawings.Skeleton then
                        for _, ln in ipairs(drawings.Skeleton) do ln.Visible = false end
                    end
                else
                    hideESPDrawings(drawings)
                end
            else
                hideESPDrawings(drawings)
                if ChamsMap[player] then ChamsMap[player].Enabled = false end
            end
            end)
        end
    end)

    if Window and Window.OnUnload then
        Window:OnUnload(function()
            State.SpeedEnabled = false
            State.JumpEnabled = false
            State.FlyEnabled = false
            State.Noclip = false
            State.InfiniteJump = false
            State.ClickTP = false
            CombatState.HitboxEnabled = false
            CombatState.AimbotEnabled = false
            CombatState.TriggerbotEnabled = false
            CombatState.IsAiming = false
            CombatState.LockedTarget = nil
            pcall(restoreHitboxes)
            if fovCircle then pcall(function() fovCircle:Remove() end) fovCircle = nil end
            for p, drawings in pairs(ESPObjects) do
                for k, d in pairs(drawings) do
                    if k == "Skeleton" and type(d) == "table" then
                        for _, ln in ipairs(d) do pcall(function() ln:Remove() end) end
                    else
                        pcall(function() d:Remove() end)
                    end
                end
                ESPObjects[p] = nil
            end
            for p, hl in pairs(ChamsMap) do
                pcall(function() hl:Destroy() end)
                ChamsMap[p] = nil
            end
            pcall(function()
                local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
                if hum then
                    hum.WalkSpeed = 16
                    hum.JumpPower = 50
                    hum.PlatformStand = false
                end
            end)
        end)
    end

    -- Auto-select first tab
    task.defer(function()
        if CombatTabRoot and CombatTabRoot._select then
            CombatTabRoot._select()
        end
    end)
end

end)()

-- [5] Initialize Main Window
local Window = Library:CreateWindow({
    Title = "DexecHub | Unified Edition",
    ConfigName = "DexecHub_Unified",
    Intro = false,
    Keybind = Enum.KeyCode.RightShift,
    Logger = Logger,
})

pcall(function()
    if isfile and isfile("DexecHub_Config.json") and readfile then
        local raw = readfile("DexecHub_Config.json")
        if raw and #raw > 2 then
            local decoded = game:GetService("HttpService"):JSONDecode(raw)
            if type(decoded) == "table" then
                if decoded.Theme then Window:SetTheme(decoded.Theme, true) end
                if decoded.ToggleKey and Enum.KeyCode[decoded.ToggleKey] then
                    Window:SetToggleKeybind(Enum.KeyCode[decoded.ToggleKey], true)
                end
            end
        end
    end
end)

_G.__DexecDedicatedLoaded = false
_G.__DexecCurrentGameInfo = { Name = "Universal" }

-- [6] Load Universal External UI immediately (0ms delay)
loadUniversal(Window, Library, Bypass, Logger)

if Logger then
    Logger:Log("INFO", "Init", "DexecHub Modular UI opened for PlaceId: " .. tostring(game.PlaceId))
end

-- [7] Load GamesDB + Dedicated Game Script asynchronously on demand
task.spawn(function()
    local currentPlaceId = game.PlaceId
    local currentGameId = game.GameId

    local PRIMARY_GAMES = {
        [17625359962] = "Rivals",
        [1730877806]  = "GPO",
        [7465136166]  = "GPO",
        [3978370137]  = "GPO",
        [11424731604] = "GPO",
        [6811831486]  = "GPO",
        [116480749200627] = "GPO",
    }
    local primaryType = PRIMARY_GAMES[currentPlaceId] or PRIMARY_GAMES[currentGameId]

    local GamesDB = ((function()
--[[
    ================================================================================
    DEXECHUB - MULTI-GAME DATABASE (380+ Games Suite)
    Maps PlaceId -> Game Name and Game Script File in games/
    ================================================================================
--]]

local GamesDB = {
    [1730877806] = { Name = "Grand Piece Online (First Sea)", File = "gpo.lua", Module = "GPO" },
    [3475397644] = { Name = "Dragon Adventures", File = "Dragon Adventures [3475397644].lua" },
    [3823781113] = { Name = "Saber Simulator", File = "Saber Simulator [3823781113].lua" },
    [3978370137] = { Name = "Grand Piece Online (Dungeon)", File = "gpo.lua", Module = "GPO" },
    [5286116071] = { Name = "Hunting Season", File = "Hunting Season [5286116071].lua" },
    [5902977746] = { Name = "Ultimate Tower Defense", File = "Ultimate Tower Defense [5902977746].lua" },
    [6811831486] = { Name = "Grand Piece Online (Colosseum)", File = "gpo.lua", Module = "GPO" },
    [7465136166] = { Name = "Grand Piece Online (Second Sea)", File = "gpo.lua", Module = "GPO" },
    [11424731604] = { Name = "Grand Piece Online (Trade Hub)", File = "gpo.lua", Module = "GPO" },
    [12338455185] = { Name = "Tropical Resort Tycoon 2", File = "Tropical Resort Tycoon 2 [12338455185].lua" },
    [12912731475] = { Name = "Mansion Tycoon", File = "Mansion Tycoon [12912731475].lua" },
    [16345149114] = { Name = "Hotel Tycoon", File = "Hotel Tycoon [16345149114].lua" },
    [16991287194] = { Name = "2omething evil will happen", File = "2omething evil will happen [16991287194].lua" },
    [17625359962] = { Name = "Rivals", File = "rivals.lua", Module = "Rivals" },
    [18666738837] = { Name = "Death Order Simon Says", File = "Death Order Simon Says [18666738837].lua" },
    [18916922845] = { Name = "Launch a Wheel!", File = "Launch a Wheel! [18916922845].lua" },
    [70654975563721] = { Name = "Star Catchers", File = "Star Catchers [70654975563721].lua" },
    [70904050766278] = { Name = "Merge an SCP", File = "Merge an SCP [70904050766278].lua" },
    [71132391335247] = { Name = "+1 Sword Fighting Escape", File = "+1 Sword Fighting Escape [71132391335247].lua" },
    [71132543521245] = { Name = "Anime Squadron", File = "Anime Squadron [71132543521245].lua" },
    [71245877600560] = { Name = "Defend my Ring Farm", File = "Defend my Ring Farm [71245877600560].lua" },
    [71443883879110] = { Name = "Raise an Anomaly", File = "Raise an Anomaly [71443883879110].lua" },
    [71607575632633] = { Name = "Zone Defense RNG", File = "Zone Defense RNG [71607575632633].lua" },
    [72216345408467] = { Name = "Roll An Army!", File = "Roll An Army! [72216345408467].lua" },
    [72390882197205] = { Name = "Pop Bubbles!", File = "Pop Bubbles! [72390882197205].lua" },
    [72600023868608] = { Name = "+1 Sword vs Anime", File = "+1 Sword vs Anime [72600023868608].lua" },
    [72896199592423] = { Name = "My Seafood Stand", File = "My Seafood Stand [72896199592423].lua" },
    [73578698401320] = { Name = "Bid For Soccer Cards!", File = "Bid For Soccer Cards! [73578698401320].lua" },
    [73613510857111] = { Name = "+1 Speed Squirrel Escape", File = "+1 Speed Squirrel Escape [73613510857111].lua" },
    [73768088906246] = { Name = "+1 Power Jujutsu Kaisen Evolution", File = "+1 Power Jujutsu Kaisen Evolution [73768088906246].lua" },
    [73814003954154] = { Name = "Pickaxe Tycoon", File = "Pickaxe Tycoon [73814003954154].lua" },
    [73897506680154] = { Name = "Idle Mafia Game", File = "Idle Mafia Game [73897506680154].lua" },
    [74102906764176] = { Name = "Greedy Growers", File = "Greedy Growers [74102906764176].lua" },
    [74218191398494] = { Name = "+1 Double Jump Bike Escape!", File = "+1 Double Jump Bike Escape! [74218191398494].lua" },
    [74341114342499] = { Name = "+1 Long Arm Toy Escape!", File = "+1 Long Arm Toy Escape! [74341114342499].lua" },
    [74569490529875] = { Name = "Merge & Dig Simulator!", File = "Merge & Dig Simulator! [74569490529875].lua" },
    [74629631798007] = { Name = "Pets Universe!", File = "Pets Universe! [74629631798007].lua" },
    [74729868188364] = { Name = "Fish an Anime RNG", File = "Fish an Anime RNG [74729868188364].lua" },
    [74889851913797] = { Name = "+1 Power Per Click", File = "+1 Power Per Click [74889851913797].lua" },
    [74968636725538] = { Name = "Kick an Uma", File = "Kick an Uma [74968636725538].lua" },
    [75290583112878] = { Name = "Fruit Zombie Survival", File = "Fruit Zombie Survival [75290583112878].lua" },
    [75568173037446] = { Name = "Get Fat to Break Tape", File = "Get Fat to Break Tape [75568173037446].lua" },
    [76113971506717] = { Name = "Snowcone Stand", File = "Snowcone Stand [76113971506717].lua" },
    [76196195821497] = { Name = "+1 SMASH Walls For Anime Characters!", File = "+1 SMASH Walls For Anime Characters! [76196195821497].lua" },
    [76377501906469] = { Name = "Steal an Anime Egg!", File = "Steal an Anime Egg! [76377501906469].lua" },
    [76841016201110] = { Name = "Dream Car Collection", File = "Dream Car Collection [76841016201110].lua" },
    [76943966208523] = { Name = "Clone to Steal Eggs", File = "Clone to Steal Eggs [76943966208523].lua" },
    [76984077812388] = { Name = "Be Monkey For Brainrots!", File = "Be Monkey For Brainrots! [76984077812388].lua" },
    [77084002576266] = { Name = "Blow up Lucky Blocks For Cars", File = "Blow up Lucky Blocks For Cars [77084002576266].lua" },
    [77404766588393] = { Name = "Tap Buttons!", File = "Tap Buttons! [77404766588393].lua" },
    [77649408247578] = { Name = "Dungeon Quest Reborn", File = "Dungeon Quest Reborn [77649408247578].lua" },
    [77807408969161] = { Name = "Burgir Incremental", File = "Burgir Incremental [77807408969161].lua" },
    [77876346348868] = { Name = "Roll a Sorcerer", File = "Roll a Sorcerer [77876346348868].lua" },
    [78053126230950] = { Name = "Make Soccer Players", File = "Make Soccer Players [78053126230950].lua" },
    [78091651370612] = { Name = "Build A Golem!", File = "Build A Golem! [78091651370612].lua" },
    [78177131121429] = { Name = "Drill Blocks for Brainrots", File = "Drill Blocks for Brainrots [78177131121429].lua" },
    [78292727217500] = { Name = "Grow It RNG", File = "Grow It RNG [78292727217500].lua" },
    [78417665924734] = { Name = "Tower VS Slimes", File = "Tower VS Slimes [78417665924734].lua" },
    [78490532994307] = { Name = "Build An Ant Empire", File = "Build An Ant Empire [78490532994307].lua" },
    [78769336859161] = { Name = "Farm an Island", File = "Farm an Island [78769336859161].lua" },
    [78793646042773] = { Name = "+1 Cut and Ride Pet", File = "+1 Cut and Ride Pet [78793646042773].lua" },
    [79226825467411] = { Name = "Shuffle an Egg", File = "Shuffle an Egg [79226825467411].lua" },
    [79237098587493] = { Name = "Roll for Chiikawa !", File = "Roll for Chiikawa ! [79237098587493].lua" },
    [79315121100812] = { Name = "Make a Drill Farm", File = "Make a Drill Farm [79315121100812].lua" },
    [79389059854988] = { Name = "My Anime Mine", File = "My Anime Mine [79389059854988].lua" },
    [79475945127283] = { Name = "Race Horses", File = "Race Horses [79475945127283].lua" },
    [79908803570376] = { Name = "Anime War RNG", File = "Anime War RNG [79908803570376].lua" },
    [80111254680893] = { Name = "Zombies", File = "Zombies [80111254680893].lua" },
    [80158232099900] = { Name = "Hole Fishing", File = "Hole Fishing [80158232099900].lua" },
    [80242821185181] = { Name = "+1 Wings For Eggs", File = "+1 Wings For Eggs [80242821185181].lua" },
    [80701570784699] = { Name = "My Dino Park!", File = "My Dino Park! [80701570784699].lua" },
    [80742451189972] = { Name = "Build An Ore Farm", File = "Build An Ore Farm [80742451189972].lua" },
    [81043694560974] = { Name = "Roll an ARMY", File = "Roll an ARMY [81043694560974].lua" },
    [81549698024226] = { Name = "Power Your City", File = "Power Your City [81549698024226].lua" },
    [81875183293545] = { Name = "+1 Poop Per Click", File = "+1 Poop Per Click [81875183293545].lua" },
    [82208825713916] = { Name = "Scale Slimy Fish", File = "Scale Slimy Fish [82208825713916].lua" },
    [82460561886298] = { Name = "+1 Lava Escape", File = "+1 Lava Escape [82460561886298].lua" },
    [82554996468034] = { Name = "+1 Pickaxe Swing Escape", File = "+1 Pickaxe Swing Escape [82554996468034].lua" },
    [82598548574073] = { Name = "+1 Stand Power Evolution", File = "+1 Stand Power Evolution [82598548574073].lua" },
    [82712304391069] = { Name = "Carve Wood!", File = "Carve Wood! [82712304391069].lua" },
    [82745432464897] = { Name = "Clean Your Keycaps", File = "Clean Your Keycaps [82745432464897].lua" },
    [82890021382517] = { Name = "Jump Beanstalk for Brainrots!", File = "Jump Beanstalk for Brainrots! [82890021382517].lua" },
    [83038462357724] = { Name = "Dig & Clean", File = "Dig & Clean [83038462357724].lua" },
    [83220467866714] = { Name = "Greedy Brainrots", File = "Greedy Brainrots [83220467866714].lua" },
    [83238501165241] = { Name = "Find the Needle!", File = "Find the Needle! [83238501165241].lua" },
    [83256791430098] = { Name = "+1 Banana Monkey Destruction", File = "+1 Banana Monkey Destruction [83256791430098].lua" },
    [83264774625004] = { Name = "+1 Jump Crunchy ASMR Escape!", File = "+1 Jump Crunchy ASMR Escape! [83264774625004].lua" },
    [83337738588990] = { Name = "Break For Anime!", File = "Break For Anime! [83337738588990].lua" },
    [83569851223739] = { Name = "+1 Speed Evolve", File = "+1 Speed Evolve [83569851223739].lua" },
    [83581240126371] = { Name = "My Farmers Garden", File = "My Farmers Garden [83581240126371].lua" },
    [83660368690441] = { Name = "Roll Your Army!", File = "Roll Your Army! [83660368690441].lua" },
    [83717725495693] = { Name = "Magnet Fishing", File = "Magnet Fishing [83717725495693].lua" },
    [83733952151811] = { Name = "Cake Mountain", File = "Cake Mountain [83733952151811].lua" },
    [83847197909679] = { Name = "My Pet Farm", File = "My Pet Farm [83847197909679].lua" },
    [83863726584027] = { Name = "Pet Forest", File = "Pet Forest [83863726584027].lua" },
    [83988958116126] = { Name = "Soccer Manager", File = "Soccer Manager [83988958116126].lua" },
    [84210392569061] = { Name = "Defend Your Animals!", File = "Defend Your Animals! [84210392569061].lua" },
    [84332574190497] = { Name = "+1 Wings for Brainrots", File = "+1 Wings for Brainrots [84332574190497].lua" },
    [84400387456675] = { Name = "Your Lumber Farm!", File = "Your Lumber Farm! [84400387456675].lua" },
    [84403204002907] = { Name = "Motorcycle for Animals", File = "Motorcycle for Animals [84403204002907].lua" },
    [84515722934860] = { Name = "Anime Expeditions", File = "Anime Expeditions [84515722934860].lua" },
    [84546345526935] = { Name = "Merge a Dino", File = "Merge a Dino [84546345526935].lua" },
    [84575720768520] = { Name = "Lucky Block Rush", File = "Lucky Block Rush [84575720768520].lua" },
    [84637477108843] = { Name = "Build an AI", File = "Build an AI [84637477108843].lua" },
    [84745252930301] = { Name = "Mine RNG", File = "Mine RNG [84745252930301].lua" },
    [85048226835181] = { Name = "Tree RNG", File = "Tree RNG [85048226835181].lua" },
    [85065221510105] = { Name = "+1 Speedster Escape", File = "+1 Speedster Escape [85065221510105].lua" },
    [85967844112283] = { Name = "Last Stop", File = "Last Stop [85967844112283].lua" },
    [86259628805375] = { Name = "+1 Strength to Grow Your Arm", File = "+1 Strength to Grow Your Arm [86259628805375].lua" },
    [87026033799342] = { Name = "Steal A Seed For Bees", File = "Steal A Seed For Bees [87026033799342].lua" },
    [87274635966213] = { Name = "Bid for Anime!", File = "Bid for Anime! [87274635966213].lua" },
    [88015023779741] = { Name = "Cliff Mansion Tycoon", File = "Cliff Mansion Tycoon [88015023779741].lua" },
    [88047783411976] = { Name = "Open Sea For Animals!", File = "Open Sea For Animals! [88047783411976].lua" },
    [88237852656234] = { Name = "Steal The Museum", File = "Steal The Museum [88237852656234].lua" },
    [88271351034688] = { Name = "Drive-Thru Empire", File = "Drive-Thru Empire [88271351034688].lua" },
    [88599461076137] = { Name = "Fishing Chef", File = "Fishing Chef [88599461076137].lua" },
    [88611017452341] = { Name = "Backflip for Animals!", File = "Backflip for Animals! [88611017452341].lua" },
    [88723502997575] = { Name = "Sword RNG X", File = "Sword RNG X [88723502997575].lua" },
    [88773823105878] = { Name = "Unfreeze an Animal", File = "Unfreeze an Animal [88773823105878].lua" },
    [88891488197895] = { Name = "Grow a Beehive", File = "Grow a Beehive [88891488197895].lua" },
    [88910662712492] = { Name = "Roller for Animals!", File = "Roller for Animals! [88910662712492].lua" },
    [88968590411663] = { Name = "+1 Hack Per Click", File = "+1 Hack Per Click [88968590411663].lua" },
    [89614588403906] = { Name = "Toss a Dice", File = "Toss a Dice [89614588403906].lua" },
    [89790257708758] = { Name = "Build A Solar Farm", File = "Build A Solar Farm [89790257708758].lua" },
    [89907728898683] = { Name = "Garden Cleaner Evolution", File = "Garden Cleaner Evolution [89907728898683].lua" },
    [90086669327265] = { Name = "+1 Cut Grass Adventure", File = "+1 Cut Grass Adventure [90086669327265].lua" },
    [90704250333473] = { Name = "Become a Billionaire", File = "Become a Billionaire [90704250333473].lua" },
    [90716098954183] = { Name = "My Fruit Blender", File = "My Fruit Blender [90716098954183].lua" },
    [90740816183375] = { Name = "+1 Speed Ninja Keyboard Escape", File = "+1 Speed Ninja Keyboard Escape [90740816183375].lua" },
    [90920025162454] = { Name = "Roll a Fisherman", File = "Roll a Fisherman [90920025162454].lua" },
    [91203203156283] = { Name = "Spin a Fem!", File = "Spin a Fem! [91203203156283].lua" },
    [91296119701853] = { Name = "Farm a Fish", File = "Farm a Fish [91296119701853].lua" },
    [91679585668032] = { Name = "Build a Keyboard", File = "Build a Keyboard [91679585668032].lua" },
    [91695551099066] = { Name = "+1 Shrink per Step", File = "+1 Shrink per Step [91695551099066].lua" },
    [91696807303847] = { Name = "Basketball Dynasty", File = "Basketball Dynasty [91696807303847].lua" },
    [92484997704115] = { Name = "+1 Anime Loot Upgrade", File = "+1 Anime Loot Upgrade [92484997704115].lua" },
    [92606991708989] = { Name = "Defeat Anime RNG", File = "Defeat Anime RNG [92606991708989].lua" },
    [92637789841354] = { Name = "Clean all the Leaves", File = "Clean all the Leaves [92637789841354].lua" },
    [92648272637932] = { Name = "+1 Mog Evolution", File = "+1 Mog Evolution [92648272637932].lua" },
    [93028168925975] = { Name = "My Flower Shop", File = "My Flower Shop [93028168925975].lua" },
    [93999763241813] = { Name = "Roll an Anime [93999763241813] (rollanimedice)", File = "Roll an Anime [93999763241813] (rollanimedice).lua" },
    [93999763241813] = { Name = "Roll an Anime", File = "Roll an Anime [93999763241813].lua" },
    [94640181989498] = { Name = "Grow a Chicken Fighter", File = "Grow a Chicken Fighter [94640181989498].lua" },
    [94860588848140] = { Name = "+1 Kitten Keyboard Escape", File = "+1 Kitten Keyboard Escape [94860588848140].lua" },
    [95223801959482] = { Name = "Brainrot Sniper", File = "Brainrot Sniper [95223801959482].lua" },
    [95570822232841] = { Name = "+1 Heat Per Click", File = "+1 Heat Per Click [95570822232841].lua" },
    [95942361689346] = { Name = "Forge and Sell", File = "Forge and Sell [95942361689346].lua" },
    [96003649748017] = { Name = "+1 Poor To Rich", File = "+1 Poor To Rich [96003649748017].lua" },
    [96179204081384] = { Name = "Cultivation Evermortal", File = "Cultivation Evermortal [96179204081384].lua" },
    [96401370703274] = { Name = "Climb and Drop a Lucky Block", File = "Climb and Drop a Lucky Block [96401370703274].lua" },
    [96425088123775] = { Name = "My Toll Farm!", File = "My Toll Farm! [96425088123775].lua" },
    [96469185605358] = { Name = "Age Evolution Tycoon", File = "Age Evolution Tycoon [96469185605358].lua" },
    [96612869170793] = { Name = "Surf for Animals!", File = "Surf for Animals! [96612869170793].lua" },
    [96645548064314] = { Name = "Catch And Tame!", File = "Catch And Tame! [96645548064314].lua" },
    [96727061242653] = { Name = "Steal Anime Eggs", File = "Steal Anime Eggs [96727061242653].lua" },
    [97824450589417] = { Name = "+1 Superhero Evolution", File = "+1 Superhero Evolution [97824450589417].lua" },
    [98073123711869] = { Name = "My Grass Farm", File = "My Grass Farm [98073123711869].lua" },
    [98168250096750] = { Name = "Merge Anime Defender", File = "Merge Anime Defender [98168250096750].lua" },
    [98393605725180] = { Name = "Cars VS Tape", File = "Cars VS Tape [98393605725180].lua" },
    [98502499119821] = { Name = "Heavyweight Fishing", File = "Heavyweight Fishing [98502499119821].lua" },
    [98610101874791] = { Name = "+1 Strength for Eggs", File = "+1 Strength for Eggs [98610101874791].lua" },
    [98664161516921] = { Name = "Catch a Monster", File = "Catch a Monster [98664161516921].lua" },
    [98695134949589] = { Name = "+1 Followers Per Click", File = "+1 Followers Per Click [98695134949589].lua" },
    [98800969324557] = { Name = "Storage Hunters Open World", File = "Storage Hunters Open World [98800969324557].lua" },
    [98906051062892] = { Name = "My Giant Farm", File = "My Giant Farm [98906051062892].lua" },
    [98951612738714] = { Name = "Slime Card Collection", File = "Slime Card Collection [98951612738714].lua" },
    [99183404085821] = { Name = "Steal Fish Eggs", File = "Steal Fish Eggs [99183404085821].lua" },
    [99248392277037] = { Name = "Untitled Melee RNG", File = "Untitled Melee RNG [99248392277037].lua" },
    [99416896791343] = { Name = "Coin Flip", File = "Coin Flip [99416896791343].lua" },
    [99468092262114] = { Name = "+1 Muscles for Prison Escape", File = "+1 Muscles for Prison Escape [99468092262114].lua" },
    [99521272836282] = { Name = "Final Swarm", File = "Final Swarm [99521272836282].lua" },
    [99702578544768] = { Name = "BE A FISH BAIT! SCI-FI UPD", File = "BE A FISH BAIT! SCI-FI UPD [99702578544768].lua" },
    [100227226022278] = { Name = "Survive The Swarm", File = "Survive The Swarm [100227226022278].lua" },
    [100293509865504] = { Name = "Catch 1 Billion Ducks", File = "Catch 1 Billion Ducks [100293509865504].lua" },
    [100641654440407] = { Name = "Defend Your Treehouse!", File = "Defend Your Treehouse! [100641654440407].lua" },
    [100753254401525] = { Name = "+1 DMG FPS", File = "+1 DMG FPS [100753254401525].lua" },
    [101145494627874] = { Name = "Build Golems and Fight", File = "Build Golems and Fight [101145494627874].lua" },
    [101304595834078] = { Name = "+1 TNT Mining", File = "+1 TNT Mining [101304595834078].lua" },
    [101396571928321] = { Name = "Merge a Spinner!", File = "Merge a Spinner! [101396571928321].lua" },
    [101558013317432] = { Name = "+1 Slash Per Click!", File = "+1 Slash Per Click! [101558013317432].lua" },
    [101670277171204] = { Name = "Automate a Restaurant", File = "Automate a Restaurant [101670277171204].lua" },
    [101672855717389] = { Name = "Fish an EGG from Rivers", File = "Fish an EGG from Rivers [101672855717389].lua" },
    [102072869879193] = { Name = "Anime Astral Simulator [102072869879193] (anime-world-fighters)", File = "Anime Astral Simulator [102072869879193] (anime-world-fighters).lua" },
    [102072869879193] = { Name = "Anime Astral Simulator", File = "Anime Astral Simulator [102072869879193].lua" },
    [102392235728099] = { Name = "Catch Dragons To Defend", File = "Catch Dragons To Defend [102392235728099].lua" },
    [102484409263550] = { Name = "Pan The River", File = "Pan The River [102484409263550].lua" },
    [102553576537621] = { Name = "+1 Backflip Keyboard Escape", File = "+1 Backflip Keyboard Escape [102553576537621].lua" },
    [102602309625870] = { Name = "My Dancing Animals!", File = "My Dancing Animals! [102602309625870].lua" },
    [103138601755519] = { Name = "+1 Dino Evolution", File = "+1 Dino Evolution [103138601755519].lua" },
    [103883942725157] = { Name = "+1 Drain Water Per Click", File = "+1 Drain Water Per Click [103883942725157].lua" },
    [103923778951081] = { Name = "Build An Ore Farm", File = "Build An Ore Farm [103923778951081].lua" },
    [104263864475588] = { Name = "Kawaii Anime RNG", File = "Kawaii Anime RNG [104263864475588].lua" },
    [104339804279870] = { Name = "Break Tape For Brainrots", File = "Break Tape For Brainrots [104339804279870].lua" },
    [104469958681645] = { Name = "Steal Brainrot Eggs", File = "Steal Brainrot Eggs [104469958681645].lua" },
    [104693964860826] = { Name = "Anime RNG Defense", File = "Anime RNG Defense [104693964860826].lua" },
    [104973076655377] = { Name = "Capybaras VS Plants", File = "Capybaras VS Plants [104973076655377].lua" },
    [105031185134358] = { Name = "Defend ur base with anime", File = "Defend ur base with anime [105031185134358].lua" },
    [105198923939638] = { Name = "Throw an Anime Coin!", File = "Throw an Anime Coin! [105198923939638].lua" },
    [105555311806207] = { Name = "Build a Zoo", File = "Build a Zoo [105555311806207].lua" },
    [105724836892064] = { Name = "Merge a Mini Army", File = "Merge a Mini Army [105724836892064].lua" },
    [105767799784652] = { Name = "Clean the WORLD!", File = "Clean the WORLD! [105767799784652].lua" },
    [105954652742326] = { Name = "Mutant Plants Base Defense", File = "Mutant Plants Base Defense [105954652742326].lua" },
    [106131416903029] = { Name = "Cook & Sell!", File = "Cook & Sell! [106131416903029].lua" },
    [106383201135975] = { Name = "Jump To Steal An Egg", File = "Jump To Steal An Egg [106383201135975].lua" },
    [106484206883664] = { Name = "Dungeon Lootr", File = "Dungeon Lootr [106484206883664].lua" },
    [106605020123719] = { Name = "Fishing Wars", File = "Fishing Wars [106605020123719].lua" },
    [107095834793267] = { Name = "Oil Empire", File = "Oil Empire [107095834793267].lua" },
    [107164765081465] = { Name = "Steal A Verity!", File = "Steal A Verity! [107164765081465].lua" },
    [107653945083776] = { Name = "Roll Anime to Fight!", File = "Roll Anime to Fight! [107653945083776].lua" },
    [107706720875645] = { Name = "Roll for Anime!", File = "Roll for Anime! [107706720875645].lua" },
    [107765897665486] = { Name = "+1 Horse Evolution", File = "+1 Horse Evolution [107765897665486].lua" },
    [107778070777162] = { Name = "Steal An Egg", File = "Steal An Egg [107778070777162].lua" },
    [108098130071760] = { Name = "Pop a Balloon RNG", File = "Pop a Balloon RNG [108098130071760].lua" },
    [108307565942574] = { Name = "Heroes RNG", File = "Heroes RNG [108307565942574].lua" },
    [108364799245223] = { Name = "My Sword Empire", File = "My Sword Empire [108364799245223].lua" },
    [108454764166583] = { Name = "Rescue Animals!", File = "Rescue Animals! [108454764166583].lua" },
    [108479378357844] = { Name = "Farmers Market", File = "Farmers Market [108479378357844].lua" },
    [109123260298300] = { Name = "RNG vs Fruit", File = "RNG vs Fruit [109123260298300].lua" },
    [109203247742910] = { Name = "Swing For Eggs", File = "Swing For Eggs [109203247742910].lua" },
    [109509029034984] = { Name = "+1 Aura Per Click", File = "+1 Aura Per Click [109509029034984].lua" },
    [109509628648368] = { Name = "Merge Vs Mobs", File = "Merge Vs Mobs [109509628648368].lua" },
    [109530157755211] = { Name = "Lift a Cube", File = "Lift a Cube [109530157755211].lua" },
    [109792243252518] = { Name = "Endless Tower Defense", File = "Endless Tower Defense [109792243252518].lua" },
    [110668201954727] = { Name = "+1 Web Swing Escape", File = "+1 Web Swing Escape [110668201954727].lua" },
    [110730550789828] = { Name = "+1 Chop Trees for Treasure", File = "+1 Chop Trees for Treasure [110730550789828].lua" },
    [110806816173057] = { Name = "+1 DMG Per Revive", File = "+1 DMG Per Revive [110806816173057].lua" },
    [111035930019117] = { Name = "My Timber Pets!", File = "My Timber Pets! [111035930019117].lua" },
    [111409347044446] = { Name = "Anime Ultron Simulator", File = "Anime Ultron Simulator [111409347044446].lua" },
    [111517697993641] = { Name = "Coach a Fighter!", File = "Coach a Fighter! [111517697993641].lua" },
    [111543903102439] = { Name = "+1 Stone Skipping", File = "+1 Stone Skipping [111543903102439].lua" },
    [111773649152177] = { Name = "Cut a Gem", File = "Cut a Gem [111773649152177].lua" },
    [111801263516291] = { Name = "Choose the Stronger Anime!", File = "Choose the Stronger Anime! [111801263516291].lua" },
    [111996161342573] = { Name = "Merge Plants vs Mobs", File = "Merge Plants vs Mobs [111996161342573].lua" },
    [112233638491976] = { Name = "Unbox ASMR!", File = "Unbox ASMR! [112233638491976].lua" },
    [112530679555916] = { Name = "Steal a Baby Egg", File = "Steal a Baby Egg [112530679555916].lua" },
    [112641748896693] = { Name = "Missiles vs Cities", File = "Missiles vs Cities [112641748896693].lua" },
    [112781315318195] = { Name = "Pull a Lucky Fish", File = "Pull a Lucky Fish [112781315318195].lua" },
    [112796336189704] = { Name = "Slap to Survive", File = "Slap to Survive [112796336189704].lua" },
    [113099333239841] = { Name = "RE Heads Please!", File = "RE Heads Please! [113099333239841].lua" },
    [113290951185459] = { Name = "Anime Dice", File = "Anime Dice [113290951185459].lua" },
    [113398232239418] = { Name = "Build a Bee Swarm", File = "Build a Bee Swarm [113398232239418].lua" },
    [113461233137974] = { Name = "Fill Water Tanks", File = "Fill Water Tanks [113461233137974].lua" },
    [113956654824187] = { Name = "Swim For Eggs!", File = "Swim For Eggs! [113956654824187].lua" },
    [114204398207377] = { Name = "Survive Zombie Arena", File = "Survive Zombie Arena [114204398207377].lua" },
    [114302935980927] = { Name = "Anomaly Garden", File = "Anomaly Garden [114302935980927].lua" },
    [114326934417838] = { Name = "Break and Steal an Egg", File = "Break and Steal an Egg [114326934417838].lua" },
    [114688126725619] = { Name = "+1 Speed Plane Escape", File = "+1 Speed Plane Escape [114688126725619].lua" },
    [114697347887839] = { Name = "+1 Speed Monkey Escape", File = "+1 Speed Monkey Escape [114697347887839].lua" },
    [115035699922620] = { Name = "Build a Garden Tower", File = "Build a Garden Tower [115035699922620].lua" },
    [115155881139305] = { Name = "My Dealership", File = "My Dealership [115155881139305].lua" },
    [115564147666832] = { Name = "+1 Football for Brainrots", File = "+1 Football for Brainrots [115564147666832].lua" },
    [115681808123944] = { Name = "Throw a Coin", File = "Throw a Coin [115681808123944].lua" },
    [115690665465501] = { Name = "Roll Anime & Fight", File = "Roll Anime & Fight [115690665465501].lua" },
    [115808762898625] = { Name = "Anime Battle RNG", File = "Anime Battle RNG [115808762898625].lua" },
    [116070952245255] = { Name = "Build Base to Survive VERITY", File = "Build Base to Survive VERITY [116070952245255].lua" },
    [116480749200627] = { Name = "Grand Piece Online (Battle Royale)", File = "gpo.lua", Module = "GPO" },
    [116497287371701] = { Name = "Karinderya!", File = "Karinderya! [116497287371701].lua" },
    [116501341774429] = { Name = "Defend Your Plushie! TD", File = "Defend Your Plushie! TD [116501341774429].lua" },
    [116766451305209] = { Name = "Anime Story 2 The Final Novel", File = "Anime Story 2 The Final Novel [116766451305209].lua" },
    [117459530347460] = { Name = "Drill for Anime", File = "Drill for Anime [117459530347460].lua" },
    [117539213094671] = { Name = "Roll A Gnome", File = "Roll A Gnome [117539213094671].lua" },
    [117616339044619] = { Name = "Anime Jackpot", File = "Anime Jackpot [117616339044619].lua" },
    [117740102453431] = { Name = "Merge a Squishy", File = "Merge a Squishy [117740102453431].lua" },
    [117747672521418] = { Name = "Stop The Bugs", File = "Stop The Bugs [117747672521418].lua" },
    [118055952211055] = { Name = "Hack A Business", File = "Hack A Business [118055952211055].lua" },
    [118418618261207] = { Name = "RUNAWAYS", File = "RUNAWAYS [118418618261207].lua" },
    [118575129990331] = { Name = "Loot RNG", File = "Loot RNG [118575129990331].lua" },
    [118605709428489] = { Name = "Merge a Black Hole", File = "Merge a Black Hole [118605709428489].lua" },
    [118637423917462] = { Name = "Case Paradise", File = "Case Paradise [118637423917462].lua" },
    [118677256126351] = { Name = "Bomb Fishing!", File = "Bomb Fishing! [118677256126351].lua" },
    [118805555015549] = { Name = "+1 Loot To Forge", File = "+1 Loot To Forge [118805555015549].lua" },
    [118884500321949] = { Name = "Anime Souls", File = "Anime Souls [118884500321949].lua" },
    [119004860768199] = { Name = "BreakDoor", File = "BreakDoor [119004860768199].lua" },
    [119031147890918] = { Name = "Dino Hunters", File = "Dino Hunters [119031147890918].lua" },
    [119409763193569] = { Name = "Dig Into Secrets", File = "Dig Into Secrets [119409763193569].lua" },
    [119427438574114] = { Name = "Save Your Cat", File = "Save Your Cat [119427438574114].lua" },
    [119715129239364] = { Name = "Lake Sipping", File = "Lake Sipping [119715129239364].lua" },
    [120135584963579] = { Name = "Don t Steal the Bobo", File = "Don t Steal the Bobo [120135584963579].lua" },
    [120252007682677] = { Name = "Surf And Rescue", File = "Surf And Rescue [120252007682677].lua" },
    [120285538222067] = { Name = "+1 Fart to Break Doors", File = "+1 Fart to Break Doors [120285538222067].lua" },
    [120297898552393] = { Name = "+1 Clone Evolution", File = "+1 Clone Evolution [120297898552393].lua" },
    [120475074479690] = { Name = "Steal From The Rich!", File = "Steal From The Rich! [120475074479690].lua" },
    [120491560796071] = { Name = "Load The Truck!", File = "Load The Truck! [120491560796071].lua" },
    [120579221585812] = { Name = "Collect Cars and Race", File = "Collect Cars and Race [120579221585812].lua" },
    [121143259662420] = { Name = "+1 Fruit Samurai", File = "+1 Fruit Samurai [121143259662420].lua" },
    [121180020176396] = { Name = "Snatch a Seed", File = "Snatch a Seed [121180020176396].lua" },
    [121443295737695] = { Name = "Sail For Eggs", File = "Sail For Eggs [121443295737695].lua" },
    [121582128546193] = { Name = "Merge a Tank", File = "Merge a Tank [121582128546193].lua" },
    [121863161094252] = { Name = "Axe RNG", File = "Axe RNG [121863161094252].lua" },
    [122004026354492] = { Name = "Merge Swords And Kill Zombies!", File = "Merge Swords And Kill Zombies! [122004026354492].lua" },
    [122216176958450] = { Name = "Steal A Seed!", File = "Steal A Seed! [122216176958450].lua" },
    [122245209010944] = { Name = "My Lucky Train", File = "My Lucky Train [122245209010944].lua" },
    [122245938604556] = { Name = "+1 Tongue Escape", File = "+1 Tongue Escape [122245938604556].lua" },
    [122278212262864] = { Name = "Race for Eggs", File = "Race for Eggs [122278212262864].lua" },
    [122391683154858] = { Name = "Make Hotsauce", File = "Make Hotsauce [122391683154858].lua" },
    [122526789002601] = { Name = "Aura For Brainrots", File = "Aura For Brainrots [122526789002601].lua" },
    [122572082932179] = { Name = "Sell Ores", File = "Sell Ores [122572082932179].lua" },
    [122598478666085] = { Name = "Rebirth Frenzy", File = "Rebirth Frenzy [122598478666085].lua" },
    [122719589673344] = { Name = "Roll a Spirit", File = "Roll a Spirit [122719589673344].lua" },
    [122854503601959] = { Name = "Roll For Avatar Items", File = "Roll For Avatar Items [122854503601959].lua" },
    [123698673940079] = { Name = "Steal A Lucky Egg", File = "Steal A Lucky Egg [123698673940079].lua" },
    [123708462523153] = { Name = "Break Walls for Brainrots!", File = "Break Walls for Brainrots! [123708462523153].lua" },
    [123720558354386] = { Name = "Build the Pyramid!", File = "Build the Pyramid! [123720558354386].lua" },
    [123724279728430] = { Name = "Jump To Steal SCP Monsters!", File = "Jump To Steal SCP Monsters! [123724279728430].lua" },
    [123822115505881] = { Name = "Save Animals!", File = "Save Animals! [123822115505881].lua" },
    [124017387606323] = { Name = "Farm RNG", File = "Farm RNG [124017387606323].lua" },
    [124124395449044] = { Name = "Brainrot Card Battles", File = "Brainrot Card Battles [124124395449044].lua" },
    [124216119978534] = { Name = "Ride A Pet", File = "Ride A Pet [124216119978534].lua" },
    [124293095895786] = { Name = "Stream A Cheese Pull!", File = "Stream A Cheese Pull! [124293095895786].lua" },
    [124472567087489] = { Name = "Hatch And Fry!", File = "Hatch And Fry! [124472567087489].lua" },
    [124943244212764] = { Name = "Penthouse Tycoon", File = "Penthouse Tycoon [124943244212764].lua" },
    [125039473548047] = { Name = "Anime Card Farm", File = "Anime Card Farm [125039473548047].lua" },
    [125410772032969] = { Name = "Tap 4 Money", File = "Tap 4 Money [125410772032969].lua" },
    [125495618008505] = { Name = "Destroy a House", File = "Destroy a House [125495618008505].lua" },
    [125503525638054] = { Name = "The Veil", File = "The Veil [125503525638054].lua" },
    [125927821145949] = { Name = "Mine a Mountain", File = "Mine a Mountain [125927821145949].lua" },
    [126003539836478] = { Name = "BUILD your Butterfly Garden", File = "BUILD your Butterfly Garden [126003539836478].lua" },
    [126061186342944] = { Name = "Backrooms Simulator", File = "Backrooms Simulator [126061186342944].lua" },
    [126358239678451] = { Name = "Anime RNG", File = "Anime RNG [126358239678451].lua" },
    [126870639873289] = { Name = "Jump for Animals!", File = "Jump for Animals! [126870639873289].lua" },
    [127082754898219] = { Name = "Survive Lava for Animals", File = "Survive Lava for Animals [127082754898219].lua" },
    [127103413498148] = { Name = "Collect The Alphabet", File = "Collect The Alphabet [127103413498148].lua" },
    [127475054933484] = { Name = "Power a City", File = "Power a City [127475054933484].lua" },
    [127590941940388] = { Name = "Build A Cart", File = "Build A Cart [127590941940388].lua" },
    [127634932179327] = { Name = "Kick Ball to Space", File = "Kick Ball to Space [127634932179327].lua" },
    [128329680321338] = { Name = "+1 Fat Per Click", File = "+1 Fat Per Click [128329680321338].lua" },
    [128363460800653] = { Name = "Press a Keycap!", File = "Press a Keycap! [128363460800653].lua" },
    [128448883585036] = { Name = "+1 Skinny Per Step", File = "+1 Skinny Per Step [128448883585036].lua" },
    [128683790553857] = { Name = "Break an Egg!", File = "Break an Egg! [128683790553857].lua" },
    [128718867767713] = { Name = "Parkour Pandemic", File = "Parkour Pandemic [128718867767713].lua" },
    [128784467030899] = { Name = "Merge a Nuke!", File = "Merge a Nuke! [128784467030899].lua" },
    [128931272139211] = { Name = "Claw Fishing", File = "Claw Fishing [128931272139211].lua" },
    [129216769649527] = { Name = "Beat the Anime Boss!", File = "Beat the Anime Boss! [129216769649527].lua" },
    [129300814231343] = { Name = "Anime Girl Paint by Numbers", File = "Anime Girl Paint by Numbers [129300814231343].lua" },
    [129350834403009] = { Name = "Dream Keyboard Escape", File = "Dream Keyboard Escape [129350834403009].lua" },
    [129441589031863] = { Name = "My Billionaire Zoo", File = "My Billionaire Zoo [129441589031863].lua" },
    [129559579789369] = { Name = "Roll to Defend", File = "Roll to Defend [129559579789369].lua" },
    [129619503633658] = { Name = "Project Aura RNG", File = "Project Aura RNG [129619503633658].lua" },
    [129827112113663] = { Name = "Prospecting!", File = "Prospecting! [129827112113663].lua" },
    [130190834497309] = { Name = "Cows RNG", File = "Cows RNG [130190834497309].lua" },
    [130594398886540] = { Name = "Garden Horizons", File = "Garden Horizons [130594398886540].lua" },
    [130602523975656] = { Name = "Spin a Superhero!", File = "Spin a Superhero! [130602523975656].lua" },
    [131103239963274] = { Name = "Cowboy DUELS", File = "Cowboy DUELS [131103239963274].lua" },
    [131346454575416] = { Name = "Mini War", File = "Mini War [131346454575416].lua" },
    [131479356121251] = { Name = "50 Player BINGO!", File = "50 Player BINGO! [131479356121251].lua" },
    [131776241538171] = { Name = "Jump To Steal Slime", File = "Jump To Steal Slime [131776241538171].lua" },
    [131910189515331] = { Name = "+1 Spinjitsu Escape", File = "+1 Spinjitsu Escape [131910189515331].lua" },
    [132010220154773] = { Name = "Fish For Junk", File = "Fish For Junk [132010220154773].lua" },
    [132016691802922] = { Name = "Build a Base and Steal", File = "Build a Base and Steal [132016691802922].lua" },
    [132097599643482] = { Name = "Merge a Mob!", File = "Merge a Mob! [132097599643482].lua" },
    [132239307080610] = { Name = "Deep Fishing", File = "Deep Fishing [132239307080610].lua" },
    [132508978828159] = { Name = "Roll to Survive", File = "Roll to Survive [132508978828159].lua" },
    [132767904294856] = { Name = "Blue Lock Farm", File = "Blue Lock Farm [132767904294856].lua" },
    [132906917070002] = { Name = "Launch A Nuke!", File = "Launch A Nuke! [132906917070002].lua" },
    [132958491990446] = { Name = "Steal A Tree!", File = "Steal A Tree! [132958491990446].lua" },
    [133007106457547] = { Name = "+1 Muscle Evolution", File = "+1 Muscle Evolution [133007106457547].lua" },
    [133288411471369] = { Name = "Where Seasons Pass", File = "Where Seasons Pass [133288411471369].lua" },
    [133294838637122] = { Name = "Jump To Steal Soccer Players", File = "Jump To Steal Soccer Players [133294838637122].lua" },
    [133363783004873] = { Name = "Collect 1 Million Items", File = "Collect 1 Million Items [133363783004873].lua" },
    [134129939916744] = { Name = "+1 Weight Escape", File = "+1 Weight Escape [134129939916744].lua" },
    [134162299584012] = { Name = "Build a Gun Army", File = "Build a Gun Army [134162299584012].lua" },
    [134381727982611] = { Name = "Evomon", File = "Evomon [134381727982611].lua" },
    [134679507313109] = { Name = "Steal an Egg for Squishy Dumplings!", File = "Steal an Egg for Squishy Dumplings! [134679507313109].lua" },
    [134719268825886] = { Name = "Clicker Simulator!", File = "Clicker Simulator! [134719268825886].lua" },
    [134807373415131] = { Name = "My Moo Farm", File = "My Moo Farm [134807373415131].lua" },
    [134900842931883] = { Name = "Survive Anime Arena", File = "Survive Anime Arena [134900842931883].lua" },
    [135169917851408] = { Name = "Merge Hackers", File = "Merge Hackers [135169917851408].lua" },
    [135512068353850] = { Name = "Lowball", File = "Lowball [135512068353850].lua" },
    [135729108619936] = { Name = "Build A Pet Factory", File = "Build A Pet Factory [135729108619936].lua" },
    [135830878717711] = { Name = "+1 Spider Evolution", File = "+1 Spider Evolution [135830878717711].lua" },
    [136327778829765] = { Name = "+1 Drill Blocks for animals", File = "+1 Drill Blocks for animals [136327778829765].lua" },
    [136448020793455] = { Name = "Steal a Giant Egg", File = "Steal a Giant Egg [136448020793455].lua" },
    [136758055891411] = { Name = "Spin a Car", File = "Spin a Car [136758055891411].lua" },
    [136871790892566] = { Name = "Build A Clone Obby", File = "Build A Clone Obby [136871790892566].lua" },
    [137202615981355] = { Name = "+1 Height Per Jump", File = "+1 Height Per Jump [137202615981355].lua" },
    [137233438285284] = { Name = "Chicken Farm", File = "Chicken Farm [137233438285284].lua" },
    [137671992254032] = { Name = "Steal Anime Eggs & FIGHT!", File = "Steal Anime Eggs & FIGHT! [137671992254032].lua" },
    [137783946150684] = { Name = "REELED Shoot Fish!", File = "REELED Shoot Fish! [137783946150684].lua" },
    [137789242313999] = { Name = "Steal a Mystery Egg", File = "Steal a Mystery Egg [137789242313999].lua" },
    [138363592957250] = { Name = "Hit a Golf Ball", File = "Hit a Golf Ball [138363592957250].lua" },
    [138408007583179] = { Name = "Clicker Simulator!", File = "Clicker Simulator! [138408007583179].lua" },
    [138486812747835] = { Name = "Airport Tycoon", File = "Airport Tycoon [138486812747835].lua" },
    [138831961498372] = { Name = "+1 Fish Per Click", File = "+1 Fish Per Click [138831961498372].lua" },
    [139617346573330] = { Name = "Climb Waterslide and Slide", File = "Climb Waterslide and Slide [139617346573330].lua" },
    [140302982046391] = { Name = "Be The Final Boss", File = "Be The Final Boss [140302982046391].lua" },
    [140334945309841] = { Name = "+1 Tall to Escape", File = "+1 Tall to Escape [140334945309841].lua" },
    [140623702130018] = { Name = "Steal an Employee", File = "Steal an Employee [140623702130018].lua" },
}

return GamesDB

end)())
    _G.__DexecGamesDB = GamesDB

    local dbGame = nil
    if GamesDB then
        dbGame = GamesDB[currentPlaceId]
              or (tonumber(currentPlaceId) and GamesDB[tonumber(currentPlaceId)])
              or (tostring(currentPlaceId) and GamesDB[tostring(currentPlaceId)])
              or GamesDB[currentGameId]
              or (tonumber(currentGameId) and GamesDB[tonumber(currentGameId)])
              or (tostring(currentGameId) and GamesDB[tostring(currentGameId)])
    end

    local detectedGameName = primaryType or (dbGame and dbGame.Name) or "Universal (External)"
    _G.__DexecCurrentGameInfo = dbGame or { Name = detectedGameName }

    local targetGameFile = (dbGame and dbGame.File) or (primaryType == "Rivals" and "rivals.lua") or (primaryType == "GPO" and "gpo.lua")
    local targetGameName = (dbGame and dbGame.Name) or detectedGameName
    local dedicatedGameLoaded = false

    if targetGameFile then
        -- Load Obsidian/Linoria adapter ONLY when a dedicated game script exists
        local ObsidianAdapter = ((function()
--[[
    ================================================================================
    DEXECHUB - OBSIDIAN & LINORIA & FLUENT COMPATIBILITY ADAPTER
    Allows 380+ game scripts written for Obsidian/LinoriaLib/Fluent to run
    directly, natively, and seamlessly inside DexecHub's Unified UI Engine.
    ================================================================================
]]

local ObsidianAdapter = {}
local Players = game:GetService("Players")

function ObsidianAdapter.create(parentWindow, parentLibrary, bypassModule, loggerModule)
    local Window = parentWindow
    local Library = parentLibrary
    local _Bypass = bypassModule
    local Logger = loggerModule or (Window and Window.Logger) or (Library and Library.Logger) or _G.__DexecLogger

    local Toggles = {}
    local Options = {}
    local UnloadCallbacks = {}
    local Connections = {}

    local activeScreenGui = Window and (Window.ScreenGui or Window._screenGui or Window.Gui)
    if not activeScreenGui then
        pcall(function()
            local coreGui = game:GetService("CoreGui")
            activeScreenGui = coreGui:FindFirstChild("DexecHub")
            if not activeScreenGui then
                local lp = game:GetService("Players").LocalPlayer
                local playerGui = lp and lp:FindFirstChild("PlayerGui")
                if playerGui then
                    activeScreenGui = playerGui:FindFirstChild("DexecHub")
                end
            end
        end)
    end
    if not activeScreenGui then
        pcall(function()
            activeScreenGui = Instance.new("ScreenGui")
            activeScreenGui.Name = "DexecHub_AdapterGui"
        end)
    end

    local Adapter = {
        Toggles = Toggles,
        Options = Options,
        Unloaded = false,
        Signals = {},
        ScreenGui = activeScreenGui,
    }

    local function safeCall(fn, ...)
        if type(fn) == "function" then
            local ok, err = pcall(fn, ...)
            if not ok and Logger then
                Logger:Log("ERROR", "Adapter", "Callback error: " .. tostring(err))
            end
            return ok, err
        end
    end
    -- NOTIFICATIONS
    function Adapter:Notify(opts, duration)
        local title = "Notification"
        local message = ""
        local dur = duration or 4
        local icon = "bell"

        if type(opts) == "table" then
            title = opts.Title or opts.Heading or title
            message = opts.Description or opts.Text or opts.Content or message
            dur = opts.Time or opts.Duration or dur
            icon = opts.Icon or icon
        elseif type(opts) == "string" then
            message = opts
        end

        if Window and Window.Notify then
            Window:Notify({
                Title = title,
                Message = message,
                Duration = dur,
                Icon = icon,
            })
        elseif Logger then
            Logger:Log("INFO", title, message)
        end
    end

    function Adapter:OnUnload(fn)
        if type(fn) == "function" then
            table.insert(UnloadCallbacks, fn)
        end
    end

    function Adapter:Unload()
        Adapter.Unloaded = true
        for _, fn in ipairs(UnloadCallbacks) do
            pcall(fn)
        end
        for _, conn in ipairs(Connections) do
            pcall(function()
                if typeof(conn) == "RBXScriptConnection" then
                    conn:Disconnect()
                elseif type(conn) == "table" and conn.Disconnect then
                    conn:Disconnect()
                end
            end)
        end
        if Logger then Logger:Log("INFO", "Adapter", "Unloaded game script hooks.") end
    end

    function Adapter:GiveSignal(signal)
        if signal then
            table.insert(Connections, signal)
        end
        return signal
    end

    function Adapter:SafeCallback(fn, ...)
        return safeCall(fn, ...)
    end

    function Adapter:GetIcon(iconName)
        if Window and Window.GetIconAsset then
            return Window:GetIconAsset(iconName)
        end
        return ""
    end

    function Adapter:ApplyIcon(...) end
    function Adapter:ApplyLucideIcon(...) end
    -- ELEMENT FACTORY (Toggle, Slider, Dropdown, Button, Input, KeyPicker)
    local createKeyPickerWrapper
    local createColorPickerWrapper

    local function createToggleWrapper(id, groupObj, cfg)
        local initialVal = cfg.Default or false
        local callback = cfg.Callback or function() end
        local changedCallbacks = {}

        local toggleObj = {
            Value = initialVal,
            Type = "Toggle",
        }

        local rawToggle
        if groupObj and groupObj.CreateToggle then
            rawToggle = groupObj:CreateToggle({
                Name = cfg.Text or id,
                Default = initialVal,
                Tooltip = cfg.Tooltip,
                Callback = function(val)
                    toggleObj.Value = val
                    safeCall(callback, val)
                    for _, fn in ipairs(changedCallbacks) do
                        safeCall(fn, val)
                    end
                end,
            })
        end

        function toggleObj:SetValue(newVal)
            newVal = (newVal == true)
            toggleObj.Value = newVal
            if rawToggle and rawToggle.Set then
                rawToggle:Set(newVal, false)
            else
                safeCall(callback, newVal)
                for _, fn in ipairs(changedCallbacks) do
                    safeCall(fn, newVal)
                end
            end
        end

        function toggleObj:OnChanged(fn)
            if type(fn) == "function" then
                table.insert(changedCallbacks, fn)
                -- Call immediately if Linoria contract expects it
                safeCall(fn, toggleObj.Value)
            end
            return toggleObj
        end

        function toggleObj:SetText(txt) end
        function toggleObj:SetDisabled(dis) end
        function toggleObj:SetVisible(vis) end

        function toggleObj:AddKeyPicker(keyId, keyCfg)
            return createKeyPickerWrapper(keyId, groupObj, keyCfg)
        end

        function toggleObj:AddColorPicker(colId, colCfg)
            return createColorPickerWrapper(colId, groupObj, colCfg)
        end

        setmetatable(toggleObj, {
            __index = function(tbl, key)
                if key == "AddKeyPicker" then
                    return function(self, keyId, keyCfg) return createKeyPickerWrapper(keyId, groupObj, keyCfg) end
                elseif key == "AddColorPicker" then
                    return function(self, colId, colCfg) return createColorPickerWrapper(colId, groupObj, colCfg) end
                end
                return function(self, ...) return self end
            end
        })

        Toggles[id] = toggleObj
        Options[id] = toggleObj
        return toggleObj
    end

    local function createSliderWrapper(id, groupObj, cfg)
        local initialVal = cfg.Default or cfg.Min or 0
        local callback = cfg.Callback or function() end
        local changedCallbacks = {}

        local sliderObj = {
            Value = initialVal,
            Type = "Slider",
        }

        local rawSlider
        if groupObj and groupObj.CreateSlider then
            rawSlider = groupObj:CreateSlider({
                Name = cfg.Text or id,
                Min = cfg.Min or 0,
                Max = cfg.Max or 100,
                Default = initialVal,
                Decimals = (cfg.Rounding and cfg.Rounding > 0) and 2 or 0,
                Suffix = cfg.Suffix or "",
                Callback = function(val)
                    sliderObj.Value = val
                    safeCall(callback, val)
                    for _, fn in ipairs(changedCallbacks) do
                        safeCall(fn, val)
                    end
                end,
            })
        end

        function sliderObj:SetValue(newVal)
            newVal = tonumber(newVal) or initialVal
            sliderObj.Value = newVal
            if rawSlider and rawSlider.Set then
                rawSlider:Set(newVal, false)
            else
                safeCall(callback, newVal)
                for _, fn in ipairs(changedCallbacks) do
                    safeCall(fn, newVal)
                end
            end
        end

        function sliderObj:OnChanged(fn)
            if type(fn) == "function" then
                table.insert(changedCallbacks, fn)
                safeCall(fn, sliderObj.Value)
            end
            return sliderObj
        end

        function sliderObj:SetMin(min) end
        function sliderObj:SetMax(max) end
        function sliderObj:SetDisabled(dis) end
        function sliderObj:SetVisible(vis) end

        function sliderObj:AddKeyPicker(keyId, keyCfg)
            return createKeyPickerWrapper(keyId, groupObj, keyCfg)
        end

        function sliderObj:AddColorPicker(colId, colCfg)
            return createColorPickerWrapper(colId, groupObj, colCfg)
        end

        setmetatable(sliderObj, {
            __index = function(tbl, key)
                if key == "AddKeyPicker" then
                    return function(self, keyId, keyCfg) return createKeyPickerWrapper(keyId, groupObj, keyCfg) end
                elseif key == "AddColorPicker" then
                    return function(self, colId, colCfg) return createColorPickerWrapper(colId, groupObj, colCfg) end
                end
                return function(self, ...) return self end
            end
        })

        Options[id] = sliderObj
        return sliderObj
    end

    local function createDropdownWrapper(id, groupObj, cfg)
        local values = cfg.Values or {}
        local initialVal = cfg.Default or values[1] or ""
        local callback = cfg.Callback or function() end
        local changedCallbacks = {}

        local dropdownObj = {
            Value = initialVal,
            Values = values,
            Type = "Dropdown",
        }

        local rawDropdown
        if groupObj and groupObj.CreateDropdown then
            rawDropdown = groupObj:CreateDropdown({
                Name = cfg.Text or id,
                Options = values,
                Default = initialVal,
                Callback = function(val)
                    dropdownObj.Value = val
                    safeCall(callback, val)
                    for _, fn in ipairs(changedCallbacks) do
                        safeCall(fn, val)
                    end
                end,
            })
        end

        function dropdownObj:SetValue(newVal)
            dropdownObj.Value = newVal
            if rawDropdown and rawDropdown.Set then
                rawDropdown:Set(newVal, false)
            else
                safeCall(callback, newVal)
                for _, fn in ipairs(changedCallbacks) do
                    safeCall(fn, newVal)
                end
            end
        end

        function dropdownObj:SetValues(newValues)
            dropdownObj.Values = newValues or {}
            if rawDropdown and rawDropdown.SetOptions then
                rawDropdown:SetOptions(dropdownObj.Values)
            end
        end

        function dropdownObj:OnChanged(fn)
            if type(fn) == "function" then
                table.insert(changedCallbacks, fn)
                safeCall(fn, dropdownObj.Value)
            end
            return dropdownObj
        end

        function dropdownObj:SetDisabled(dis) end
        function dropdownObj:SetVisible(vis) end

        function dropdownObj:AddKeyPicker(keyId, keyCfg)
            return createKeyPickerWrapper(keyId, groupObj, keyCfg)
        end

        function dropdownObj:AddColorPicker(colId, colCfg)
            return createColorPickerWrapper(colId, groupObj, colCfg)
        end

        setmetatable(dropdownObj, {
            __index = function(tbl, key)
                if key == "AddKeyPicker" then
                    return function(self, keyId, keyCfg) return createKeyPickerWrapper(keyId, groupObj, keyCfg) end
                elseif key == "AddColorPicker" then
                    return function(self, colId, colCfg) return createColorPickerWrapper(colId, groupObj, colCfg) end
                end
                return function(self, ...) return self end
            end
        })

        Options[id] = dropdownObj
        return dropdownObj
    end

    local function createInputWrapper(id, groupObj, cfg)
        local initialVal = cfg.Default or ""
        local callback = cfg.Callback or function() end
        local changedCallbacks = {}

        local inputObj = {
            Value = initialVal,
            Type = "Input",
        }

        local rawInput
        if groupObj and groupObj.CreateInput then
            rawInput = groupObj:CreateInput({
                Name = cfg.Text or id,
                Placeholder = cfg.Placeholder or "Enter value...",
                Default = initialVal,
                Callback = function(val)
                    inputObj.Value = val
                    safeCall(callback, val)
                    for _, fn in ipairs(changedCallbacks) do
                        safeCall(fn, val)
                    end
                end,
            })
        end

        function inputObj:SetValue(newVal)
            inputObj.Value = tostring(newVal)
            if rawInput and rawInput.Set then
                rawInput:Set(inputObj.Value, false)
            else
                safeCall(callback, inputObj.Value)
                for _, fn in ipairs(changedCallbacks) do
                    safeCall(fn, inputObj.Value)
                end
            end
        end

        function inputObj:SetText(txt)
            inputObj:SetValue(txt)
        end

        function inputObj:OnChanged(fn)
            if type(fn) == "function" then
                table.insert(changedCallbacks, fn)
                safeCall(fn, inputObj.Value)
            end
            return inputObj
        end

        function inputObj:SetDisabled(dis) end
        function inputObj:SetVisible(vis) end

        function inputObj:AddKeyPicker(keyId, keyCfg)
            return createKeyPickerWrapper(keyId, groupObj, keyCfg)
        end

        function inputObj:AddColorPicker(colId, colCfg)
            return createColorPickerWrapper(colId, groupObj, colCfg)
        end

        setmetatable(inputObj, {
            __index = function(tbl, key)
                if key == "AddKeyPicker" then
                    return function(self, keyId, keyCfg) return createKeyPickerWrapper(keyId, groupObj, keyCfg) end
                elseif key == "AddColorPicker" then
                    return function(self, colId, colCfg) return createColorPickerWrapper(colId, groupObj, colCfg) end
                end
                return function(self, ...) return self end
            end
        })

        Options[id] = inputObj
        return inputObj
    end

    createKeyPickerWrapper = function(id, groupObj, cfg)
        local initialKey = cfg.Default or "None"
        local callback = cfg.Callback or function() end
        local changedCallbacks = {}

        local keyObj = {
            Value = initialKey,
            Type = "KeyPicker",
        }

        local rawKey
        if groupObj and groupObj.CreateKeybind then
            local kc = Enum.KeyCode[initialKey] or Enum.KeyCode.RightShift
            rawKey = groupObj:CreateKeybind({
                Name = cfg.Text or id,
                Default = kc,
                Callback = function(k)
                    keyObj.Value = tostring(k.Name)
                    safeCall(callback, k)
                    for _, fn in ipairs(changedCallbacks) do
                        safeCall(fn, k)
                    end
                end,
            })
        end

        function keyObj:GetState()
            return false
        end

        function keyObj:SetValue(k)
            keyObj.Value = tostring(k)
            if rawKey and rawKey.Set then
                rawKey:Set(k, false)
            end
        end

        function keyObj:OnChanged(fn)
            if type(fn) == "function" then
                table.insert(changedCallbacks, fn)
            end
            return keyObj
        end

        setmetatable(keyObj, {
            __index = function(tbl, key)
                return function(self, ...) return self end
            end
        })

        Options[id] = keyObj
        return keyObj
    end

    createColorPickerWrapper = function(id, groupObj, cfg)
        cfg = cfg or {}
        local initialColor = cfg.Default or Color3.fromRGB(255, 255, 255)
        local callback = cfg.Callback or function() end
        local changedCallbacks = {}

        local colObj = {
            Value = initialColor,
            Type = "ColorPicker",
        }

        local rawColor
        if groupObj and groupObj.CreateColorPicker then
            rawColor = groupObj:CreateColorPicker({
                Name = cfg.Text or id,
                Default = initialColor,
                Callback = function(c)
                    colObj.Value = c
                    safeCall(callback, c)
                    for _, fn in ipairs(changedCallbacks) do
                        safeCall(fn, c)
                    end
                end,
            })
        end

        function colObj:SetValue(c)
            colObj.Value = c
            if rawColor and rawColor.Set then
                rawColor:Set(c)
            else
                safeCall(callback, c)
                for _, fn in ipairs(changedCallbacks) do
                    safeCall(fn, c)
                end
            end
        end

        function colObj:OnChanged(fn)
            if type(fn) == "function" then
                table.insert(changedCallbacks, fn)
                safeCall(fn, colObj.Value)
            end
            return colObj
        end

        setmetatable(colObj, {
            __index = function(tbl, key)
                return function(self, ...) return self end
            end
        })

        Options[id] = colObj
        return colObj
    end
    -- ANTI-PROMOTIONAL & ANTI-SPAM FILTER
    -- Blocks Discord, Socials, Ouroboros Hub, FAQ, Donations, Crypto Begging
    local function isBlacklistedGroupTitle(t)
        if not t then return false end
        local s = string.lower(tostring(t))
        return s:find("discord") ~= nil
            or s:find("faq") ~= nil
            or s:find("social") ~= nil
            or s:find("ouroboros") ~= nil
            or s:find("github") ~= nil
            or s:find("rscripts") ~= nil
            or s:find("donation") ~= nil
    end

    local function isBlacklistedButtonText(t)
        if not t then return false end
        local s = string.lower(tostring(t))
        return s:find("discord") ~= nil
            or s:find("rscripts") ~= nil
            or s:find("github") ~= nil
            or s:find("make money") ~= nil
            or s:find("keyless scripts") ~= nil
            or s:find("copy litecoin") ~= nil
            or s:find("copy bitcoin") ~= nil
            or s:find("copy ethereum") ~= nil
            or s:find("copy usdt") ~= nil
            or s:find("copy solana") ~= nil
            or s:find("copy paypal") ~= nil
            or s:find("copy venmo") ~= nil
    end

    local function isBlacklistedLabelText(t)
        if not t then return false end
        local s = string.lower(tostring(t))
        return s:find("discord.gg") ~= nil
            or s:find("rscripts.net") ~= nil
            or s:find("github.com") ~= nil
            or s:find("keyless") ~= nil
            or (s:find("config") ~= nil and (s:find("where do i get") ~= nil or s:find("how do i import") ~= nil))
            or s:find("report bugs") ~= nil
            or s:find("make suggestions") ~= nil
            or s:find("help or updates") ~= nil
            or s:find("early access to new scripts") ~= nil
            or s:find("started as a discord message") ~= nil
            or s:find("dm me and we'll work something out") ~= nil
            or s:find("all donations are optional") ~= nil
    end

    local function createDummyGroupbox()
        local D = {}
        local dummyItem = {
            Value = false,
            Text = "",
            OnChanged = function(self, fn) return self end,
            SetValue = function(self, v) self.Value = v end,
            SetText = function(self, t) self.Text = t end,
            AddKeyPicker = function(self) return self end,
            AddColorPicker = function(self) return self end,
        }
        setmetatable(dummyItem, {
            __index = function(tbl, key)
                return function(self, ...) return self end
            end
        })

        function D:AddToggle(id, cfg) Toggles[id] = dummyItem; Options[id] = dummyItem; return dummyItem end
        function D:AddSlider(id, cfg) Options[id] = dummyItem; return dummyItem end
        function D:AddDropdown(id, cfg) Options[id] = dummyItem; return dummyItem end
        function D:AddButton(cfgOrText, func) return dummyItem end
        function D:AddLabel(text, doesWrap) return dummyItem end
        function D:AddParagraph(cfg) return dummyItem end
        function D:AddDivider() return D end
        function D:AddInput(id, cfg) Options[id] = dummyItem; return dummyItem end
        function D:AddKeyPicker(id, cfg) Options[id] = dummyItem; return dummyItem end
        function D:AddColorPicker(id, cfg) Options[id] = dummyItem; return dummyItem end
        function D:AddDiscordBox(cfg) return dummyItem end
        function D:AddTabbox() return { AddTab = function() return D end } end
        function D:AddTab() return D end

        setmetatable(D, {
            __index = function(tbl, key)
                return function(self, ...) return dummyItem end
            end
        })
        return D
    end

    local function createDummyTab()
        local dummyTab = {}
        local dummyBox = createDummyGroupbox()
        function dummyTab:AddLeftGroupbox(title, icon) return dummyBox end
        function dummyTab:AddRightGroupbox(title, icon) return dummyBox end
        function dummyTab:AddGroupbox(title, icon) return dummyBox end
        function dummyTab:AddLeftTabbox(side) return { AddTab = function() return dummyBox end } end
        function dummyTab:AddRightTabbox(side) return { AddTab = function() return dummyBox end } end
        function dummyTab:AddTabbox(side) return { AddTab = function() return dummyBox end } end
        setmetatable(dummyTab, {
            __index = function(tbl, key)
                return function(self, ...) return dummyBox end
            end
        })
        return dummyTab
    end

    local function createButtonWrapper(groupObj, cfgOrText, func)
        local text = ""
        local cb = func

        if type(cfgOrText) == "table" then
            text = cfgOrText.Text or cfgOrText.Title or ""
            cb = cfgOrText.Func or cfgOrText.Callback or cb
        elseif type(cfgOrText) == "string" then
            text = cfgOrText
        end

        local buttonObj = {
            Type = "Button",
        }

        local _rawBtn
        if groupObj and groupObj.CreateButton and not isBlacklistedButtonText(text) then
            _rawBtn = groupObj:CreateButton({
                Name = text,
                Callback = function()
                    safeCall(cb)
                end,
            })
        end

        function buttonObj:AddButton(subCfgOrText, subFunc)
            return createButtonWrapper(groupObj, subCfgOrText, subFunc)
        end

        function buttonObj:SetText(txt) end
        function buttonObj:SetDisabled(dis) end
        function buttonObj:SetVisible(vis) end

        function buttonObj:AddKeyPicker(id, cfg)
            return createKeyPickerWrapper(id, groupObj, cfg)
        end

        function buttonObj:AddColorPicker(id, cfg)
            return createColorPickerWrapper(id, groupObj, cfg)
        end

        setmetatable(buttonObj, {
            __index = function(tbl, key)
                if key == "AddKeyPicker" then
                    return function(self, id, cfg) return createKeyPickerWrapper(id, groupObj, cfg) end
                elseif key == "AddColorPicker" then
                    return function(self, id, cfg) return createColorPickerWrapper(id, groupObj, cfg) end
                end
                return function(self, ...) return self end
            end
        })

        return buttonObj
    end

    local function createLabelWrapper(groupObj, text, doesWrap)
        local labelObj = {
            Type = "Label",
            Text = tostring(text or ""),
        }

        local rawLabel
        if groupObj and groupObj.CreateLabel and not isBlacklistedLabelText(labelObj.Text) then
            rawLabel = groupObj:CreateLabel({
                Text = labelObj.Text,
            })
        end

        function labelObj:SetText(newTxt)
            labelObj.Text = tostring(newTxt or "")
            if rawLabel and rawLabel.Set then
                rawLabel:Set(labelObj.Text)
            end
        end

        function labelObj:AddKeyPicker(id, cfg)
            return createKeyPickerWrapper(id, groupObj, cfg)
        end

        function labelObj:AddColorPicker(id, cfg)
            return createColorPickerWrapper(id, groupObj, cfg)
        end

        setmetatable(labelObj, {
            __index = function(tbl, key)
                if key == "AddKeyPicker" then
                    return function(self, id, cfg) return createKeyPickerWrapper(id, groupObj, cfg) end
                elseif key == "AddColorPicker" then
                    return function(self, id, cfg) return createColorPickerWrapper(id, groupObj, cfg) end
                end
                return function(self, ...) return self end
            end
        })

        return labelObj
    end
    -- GROUPBOX ADAPTER
    local function wrapGroupbox(rawGroup)
        local G = {}

        function G:AddToggle(id, cfg)
            return createToggleWrapper(id, rawGroup, cfg or {})
        end

        function G:AddSlider(id, cfg)
            return createSliderWrapper(id, rawGroup, cfg or {})
        end

        function G:AddDropdown(id, cfg)
            return createDropdownWrapper(id, rawGroup, cfg or {})
        end

        function G:AddButton(cfgOrText, func)
            return createButtonWrapper(rawGroup, cfgOrText, func)
        end

        function G:AddLabel(text, doesWrap)
            return createLabelWrapper(rawGroup, text, doesWrap)
        end

        function G:AddParagraph(cfg)
            if rawGroup and rawGroup.CreateParagraph then
                return rawGroup:CreateParagraph(cfg)
            elseif rawGroup and rawGroup.AddParagraph then
                return rawGroup:AddParagraph(cfg)
            end
            local title = (type(cfg) == "table" and cfg.Title) or ""
            local content = (type(cfg) == "table" and (cfg.Content or cfg.Text)) or tostring(cfg or "")
            return G:AddLabel(title ~= "" and (title .. ": " .. content) or content)
        end

        function G:CreateParagraph(cfg)
            return G:AddParagraph(cfg)
        end

        function G:AddDivider()
            if rawGroup and rawGroup.CreateSeparator then
                rawGroup:CreateSeparator()
            end
            return G
        end

        function G:AddInput(id, cfg)
            return createInputWrapper(id, rawGroup, cfg or {})
        end

        function G:AddKeyPicker(id, cfg)
            return createKeyPickerWrapper(id, rawGroup, cfg or {})
        end

        function G:AddColorPicker(id, cfg)
            return createColorPickerWrapper(id, rawGroup, cfg or {})
        end

        function G:AddDependencyBox()
            return G
        end

        function G:AddPlayerInfo(id, cfg)
            cfg = cfg or {}
            local p = cfg.Player or Players.LocalPlayer
            local pName = p and (p.DisplayName or p.Name) or "Player"
            local pId = p and tostring(p.UserId) or "0"
            local pAge = p and tostring(p.AccountAge) or "0"
            G:AddLabel("User: " .. pName .. " | ID: " .. pId .. " | Age: " .. pAge .. "d")
            return {
                Type = "PlayerInfo",
                SetPlayer = function() end,
                SetTitle = function() end,
            }
        end

        function G:AddStatusLabel(text)
            return G:AddLabel(text or "Status: Ready")
        end

        function G:AddDiscordBox(cfg)
            cfg = cfg or {}
            return G:AddButton({
                Text = cfg.Text or "Join Discord Server",
                Func = function()
                    local url = cfg.Invite or cfg.Url or "https://discord.gg"
                    if setclipboard then pcall(setclipboard, url) end
                    if Adapter and Adapter.Notify then
                        Adapter:Notify({ Title = "Discord", Description = "Discord link copied to clipboard!" })
                    end
                end
            })
        end

        function G:AddTabbox()
            return {
                AddTab = function(_, title)
                    return G
                end
            }
        end

        function G:AddTab(title)
            return G
        end

        -- Compatibility stubs
        function G:ApplyToTab() return G end
        function G:SetFolder() return G end
        function G:SetLibrary() return G end
        function G:SetValue() return G end
        function G:LoadDefault() return G end
        function G:SaveDefault() return G end
        function G:OnUnload() return G end
        function G:Remove() return G end

        -- Resilient metamethod: never fail on unknown method calls
        setmetatable(G, {
            __index = function(tbl, key)
                if rawGroup and rawGroup[key] ~= nil then
                    return rawGroup[key]
                end
                return function(self, ...)
                    if Logger then
                        Logger:Log("DEBUG", "GroupAdapter", "Fallback method called: Group." .. tostring(key))
                    end
                    return self
                end
            end
        })

        return G
    end
    -- TABBOX ADAPTER
    local function wrapTabbox(tabObj, side)
        local TB = {}
        function TB:AddTab(title)
            if side == "right" and tabObj and tabObj.AddRightGroupbox then
                return wrapGroupbox(tabObj:AddRightGroupbox(title))
            elseif tabObj and tabObj.AddLeftGroupbox then
                return wrapGroupbox(tabObj:AddLeftGroupbox(title))
            elseif tabObj and tabObj.CreateGroup then
                return wrapGroupbox(tabObj:CreateGroup({ Name = title }))
            end
            return wrapGroupbox({})
        end
        return TB
    end
    -- TAB ADAPTER
    local function wrapTab(rawTab)
        local T = {}

        function T:AddLeftGroupbox(title, icon)
            if isBlacklistedGroupTitle(title) then
                return createDummyGroupbox()
            end
            if rawTab and rawTab.AddLeftGroupbox then
                return wrapGroupbox(rawTab:AddLeftGroupbox(title, icon))
            end
            return wrapGroupbox(rawTab:CreateGroup({ Name = title or "Left Panel", Icon = icon }))
        end

        function T:AddRightGroupbox(title, icon)
            if isBlacklistedGroupTitle(title) then
                return createDummyGroupbox()
            end
            if rawTab and rawTab.AddRightGroupbox then
                return wrapGroupbox(rawTab:AddRightGroupbox(title, icon))
            end
            return wrapGroupbox(rawTab:CreateGroup({ Name = title or "Right Panel", Icon = icon }))
        end

        function T:AddGroupbox(title, icon)
            if isBlacklistedGroupTitle(title) then
                return createDummyGroupbox()
            end
            if rawTab and rawTab.AddGroupbox then
                return wrapGroupbox(rawTab:AddGroupbox(title, icon))
            end
            return wrapGroupbox(rawTab:CreateGroup({ Name = title or "Group", Icon = icon }))
        end

        function T:AddLeftTabbox()
            return wrapTabbox(rawTab, "left")
        end

        function T:AddRightTabbox()
            return wrapTabbox(rawTab, "right")
        end

        function T:AddSubTab(title, icon)
            if rawTab and rawTab.CreateSubTab then
                local st = rawTab:CreateSubTab({ Name = title, Icon = icon or "folder" })
                return wrapTab(st)
            end
            return T
        end

        function T:AddParagraph(cfg)
            return T:AddLeftGroupbox((type(cfg) == "table" and cfg.Title) or "Information"):AddParagraph(cfg)
        end
        function T:Paragraph(cfg)
            return T:AddParagraph(cfg)
        end
        function T:SetSubTabAlignment(align)
            return T
        end
        function T:AddPage(name)
            return T:AddSubTab(name)
        end
        function T:Section(title)
            return T:AddLeftGroupbox(title)
        end

        -- Direct Fluent methods on Tab
        function T:AddSection(title)
            return T:AddLeftGroupbox(title)
        end
        function T:AddToggle(id, cfg)
            return T:AddLeftGroupbox("Controls"):AddToggle(id, cfg)
        end
        function T:AddSlider(id, cfg)
            return T:AddLeftGroupbox("Controls"):AddSlider(id, cfg)
        end
        function T:AddDropdown(id, cfg)
            return T:AddLeftGroupbox("Controls"):AddDropdown(id, cfg)
        end
        function T:AddButton(cfg)
            return T:AddLeftGroupbox("Controls"):AddButton(cfg)
        end
        function T:AddDivider()
            return T:AddLeftGroupbox("Controls"):AddDivider()
        end
        function T:AddInput(id, cfg)
            return T:AddLeftGroupbox("Controls"):AddInput(id, cfg)
        end
        function T:AddDependencyBox()
            return T
        end

        -- Resilient metamethod: never fail on unknown method calls
        setmetatable(T, {
            __index = function(tbl, key)
                if rawTab and rawTab[key] ~= nil then
                    return rawTab[key]
                end
                return function(self, ...)
                    if Logger then
                        Logger:Log("DEBUG", "TabAdapter", "Fallback method called: Tab." .. tostring(key))
                    end
                    return self
                end
            end
        })

        return T
    end
    -- WINDOW ADAPTER
    local WindowAdapter = {}

    function WindowAdapter:AddTab(title, icon)
        local tName = title
        local tIcon = icon or "gamepad-2"
        if type(title) == "table" then
            tName = title.Title or title.Name or "Tab"
            tIcon = title.Icon or tIcon
        end

        local low = string.lower(tostring(tName))
        if low == "info" or low == "settings" or low == "config" or low == "configuration" or low == "credits" or low == "faq" or low == "discord" or low == "socials" then
            return createDummyTab()
        end

        local rawTab
        if Window and Window.CreateTab then
            rawTab = Window:CreateTab({ Name = tName, Icon = tIcon })
        else
            rawTab = {
                CreateGroup = function() return {} end,
            }
        end
        return wrapTab(rawTab)
    end

    function WindowAdapter:AddCustomTab(title, icon)
        return WindowAdapter:AddTab(title, icon)
    end

    function WindowAdapter:SetGlow(enabled, opts)
        if enabled and type(opts) == "table" and opts.Color and Window and Window.SetGlobalAccent then
            pcall(function() Window:SetGlobalAccent(opts.Color) end)
        end
        return WindowAdapter
    end

    function WindowAdapter:SetCompact(bool)
        return WindowAdapter
    end

    function WindowAdapter:SetSidebarWidth(width)
        return WindowAdapter
    end

    function WindowAdapter:GetSidebarWidth()
        return 58
    end

    function WindowAdapter:IsSidebarCompacted()
        return false
    end

    function WindowAdapter:SetCornerRadius(radius)
        return WindowAdapter
    end

    function WindowAdapter:SetTheme(name)
        if Window and Window.SetTheme then pcall(function() Window:SetTheme(name) end) end
        return WindowAdapter
    end

    function WindowAdapter:SetKeybind(key)
        if Window and Window.SetToggleKeybind then pcall(function() Window:SetToggleKeybind(key) end) end
        return WindowAdapter
    end

    function WindowAdapter:SetToggleKeybind(key)
        return WindowAdapter:SetKeybind(key)
    end

    function WindowAdapter:SetToggleButtonPlatform(p)
        return WindowAdapter
    end

    function WindowAdapter:SetGameplayPausedNotificationEnabled(b)
        return WindowAdapter
    end

    function WindowAdapter:SelectTab(tabIndexOrName)
        if Window and Window.Tabs then
            for idx, t in ipairs(Window.Tabs) do
                if idx == tabIndexOrName or t.Name == tabIndexOrName then
                    if t._select then pcall(t._select) end
                    break
                end
            end
        end
        return WindowAdapter
    end

    function WindowAdapter:Minimize()
        if Window and Window.EnterMiniMode then pcall(function() Window:EnterMiniMode() end) end
        return WindowAdapter
    end

    function WindowAdapter:AddDialog(cfg)
        return WindowAdapter
    end

    function WindowAdapter:LoadAutoload(name)
        return WindowAdapter
    end

    function WindowAdapter:Unload()
        if Window and Window.Destroy then pcall(function() Window:Destroy() end) end
        return WindowAdapter
    end

    function WindowAdapter:Destroy()
        return WindowAdapter:Unload()
    end

    function WindowAdapter:Notify(opts, duration)
        return Adapter:Notify(opts, duration)
    end

    function WindowAdapter:Toggle()
        if Window and Window.Toggle then pcall(function() Window:Toggle() end) end
        return WindowAdapter
    end

    function WindowAdapter:ChangeTitle(title)
        return WindowAdapter
    end

    -- Resilient metamethod: never fail on unknown method calls
    setmetatable(WindowAdapter, {
        __index = function(tbl, key)
            if key == "ActiveLoading" or key == "LoadingScreen" then
                return nil
            end
            if key == "ScreenGui" then
                return activeScreenGui
            end
            if Window and Window[key] ~= nil then
                return Window[key]
            end
            return function(self, ...)
                if Logger then
                    Logger:Log("DEBUG", "WindowAdapter", "Fallback method called: Window." .. tostring(key))
                end
                return self
            end
        end
    })
    -- LIBRARY FACTORY & EXTENDED API
    function Adapter:CreateWindow(cfg)
        if type(cfg) == "table" then
            if cfg.Footer then
                cfg.Footer = { { Text = "DexecHub", Copyable = false }, "|", "Unified Edition" }
            end
            if cfg.Title and type(cfg.Title) == "string" then
                cfg.Title = cfg.Title:gsub("Ouroboros", "DexecHub")
            end
        end
        if Logger then
            local hubTitle = (type(cfg) == "table" and cfg.Title) or "DexecHub Game Module"
            Logger:Log("INFO", "Adapter", "Bridging game window: " .. tostring(hubTitle))
        end
        return WindowAdapter
    end

    function Adapter:SetDPIScale(scale)
        if Window and Window.SetUIScale then pcall(function() Window:SetUIScale(scale) end) end
        return Adapter
    end

    function Adapter:SetFolder(folder) return Adapter end
    function Adapter:SetIgnoreIndexes(tbl) return Adapter end
    function Adapter:SetLibrary(lib) return Adapter end
    function Adapter:SetNotifySide(side) return Adapter end

    function Adapter:SetWatermark(text) return Adapter end
    function Adapter:SetWatermarkVisibility(vis)
        if Window and Window.SetWatermarkVisible then pcall(function() Window:SetWatermarkVisible(vis) end) end
        return Adapter
    end

    function Adapter:ResetCursorIcon() return Adapter end



    function Adapter:Toggle()
        if Window and Window.Toggle then pcall(function() Window:Toggle() end) end
        return Adapter
    end

    function Adapter:AddButton() return Adapter end
    function Adapter:AddToggle() return Adapter end
    function Adapter:AddDraggableButton() return Adapter end
    function Adapter:AddDraggableImageButton() return Adapter end
    function Adapter:AddDraggableLabel() return Adapter end

    -- Resilient metamethod on Adapter
    setmetatable(Adapter, {
        __index = function(tbl, key)
            if key == "ActiveLoading" or key == "LoadingScreen" then
                return nil
            end
            if key == "ScreenGui" then
                return activeScreenGui
            end
            if key == "ToggleKeybind" then
                return Options and Options.MenuKeybind
            end
            if Library and Library[key] ~= nil then
                return Library[key]
            end
            return function(self, ...)
                if Logger then
                    Logger:Log("DEBUG", "LibraryAdapter", "Fallback method called: Library." .. tostring(key))
                end
                return self
            end
        end
    })
    -- THEMEMANAGER & SAVEMANAGER COMPATIBILITY STUBS
    local ThemeManager
    ThemeManager = {
        SetLibrary = function() return ThemeManager end,
        SetFolder = function() return ThemeManager end,
        ApplyToTab = function() return ThemeManager end,
        ApplyToGroupbox = function() return ThemeManager end,
        SaveDefault = function() return ThemeManager end,
        LoadDefault = function() return ThemeManager end,
    }

    local SaveManager
    SaveManager = {
        SetLibrary = function() return SaveManager end,
        SetFolder = function() return SaveManager end,
        IgnoreThemeSettings = function() return SaveManager end,
        SetIgnoreIndexes = function() return SaveManager end,
        BuildConfigSection = function(self, tab)
            return createDummyGroupbox()
        end,
        LoadAutoloadConfig = function()
            if Window and Window.Config then
                pcall(function() Window.Config:AutoLoad() end)
            end
        end,
        SaveDefault = function()
            if Window and Window.Config then
                pcall(function() Window.Config:Save("Default") end)
            end
        end,
        LoadDefault = function()
            if Window and Window.Config then
                pcall(function() Window.Config:Load("Default") end)
            end
        end,
    }

    Adapter.Library = Adapter
    Adapter.ThemeManager = ThemeManager
    Adapter.SaveManager = SaveManager
    Adapter.Window = WindowAdapter

    -- Cache globally for scripts that directly look for it
    _G.__DexecObsidianAdapter = Adapter
    _G.Toggles = Toggles
    _G.Options = Options

    return {
        Library = Adapter,
        ThemeManager = ThemeManager,
        SaveManager = SaveManager,
        Toggles = Toggles,
        Options = Options,
        Window = WindowAdapter,
    }
end

return ObsidianAdapter

end)())
        if ObsidianAdapter then
            local activeAdapter = ObsidianAdapter.create(Window, Library, Bypass, Logger)
            _G.__DexecObsidianAdapter = activeAdapter
            _G.Toggles = activeAdapter.Toggles
            _G.Options = activeAdapter.Options
        end

        local loadedFn, resolvedPath, lastLoadError = resolveScriptFile("games", targetGameFile)
        if loadedFn then
            if Logger then Logger:Log("SUCCESS", "Dispatcher", "Found dedicated script from: " .. tostring(resolvedPath)) end
            local ok, res = pcall(loadedFn, Window, Library, Bypass, Logger)
            if ok and type(res) == "function" then
                ok, res = pcall(res, Window, Library, Bypass, Logger)
            end
            if ok then
                dedicatedGameLoaded = true
                _G.__DexecDedicatedLoaded = true
                if Logger then Logger:Log("SUCCESS", "Dispatcher", "Dedicated game script loaded: " .. targetGameName) end
            else
                if Logger then Logger:Log("ERROR", "Dispatcher", "Error in dedicated game script: " .. tostring(res)) end
                warn("[DexecHub Dispatcher Error]: " .. tostring(res))
            end
        elseif lastLoadError then
            if Logger then Logger:Log("ERROR", "Dispatcher", "Syntax/load error in dedicated script: " .. tostring(lastLoadError)) end
            warn("[DexecHub Dispatcher Error]: " .. tostring(lastLoadError))
        end
    end

    Window:Notify({
        Title = "DexecHub",
        Message = "Game: " .. detectedGameName .. (dedicatedGameLoaded and " [Game Module Active]" or "") .. "\nPress [RightShift] or click Dexec.",
        Duration = 5,
        Icon = dedicatedGameLoaded and "check" or "bell"
    })
end)
