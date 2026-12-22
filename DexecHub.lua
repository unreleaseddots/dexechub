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

local Logger  = loadModule("logger.lua")
local Bypass  = loadModule("bypass.lua")
local Library = loadModule("ui_library.lua")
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

    local GamesDB = loadModule("games_db.lua")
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
        local ObsidianAdapter = loadModule("obsidian_adapter.lua")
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
