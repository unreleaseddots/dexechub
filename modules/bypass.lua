return (function()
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

end)()
