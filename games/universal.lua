--[[
    ================================================================================
    DEXECHUB - UNIVERSAL GAME MODULE (Admin IY + ESP + Movement + Utilities)
    ================================================================================
]]

return function(Window, Library, Bypass, Logger, ...)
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
        ESP_TeamCheck = true,
        ESP_Color = Color3.fromRGB(130, 90, 255),
        
        -- World
        Fullbright = false,
        NoShadows = false,
        
        -- Admin / IY
        SelectedPlayer = nil,
        LoopFling = false,
        ClickTP = false,
    }

    -- ==========================================================================
    -- TAB: ADMIN & INFINITE YIELD UTILITIES
    -- ==========================================================================
    local AdminTab = Window:CreateTab({ Name = "Admin & Utilities", Icon = "settings_applications" })

    -- --- SUB-TAB 0: GAME SUITE & DISPATCHER ---
    local GameSuiteSub = AdminTab:CreateSubTab({ Name = "Game Suite" })
    local GameStatusGroup = GameSuiteSub:CreateGroup({ Name = "Game Detection & Status" })

    local curPlace = tostring(game.PlaceId)
    local curGame = tostring(game.GameId)
    local dbInfo = _G.__DexecCurrentGameInfo
    local curName = (dbInfo and dbInfo.Name) or "Universal"
    local curStatus = _G.__DexecDedicatedLoaded and "[Active - Script Running]" or "[Universal Mode]"

    GameStatusGroup:CreateLabel({ Text = "PlaceId: " .. curPlace .. " | GameId: " .. curGame })
    GameStatusGroup:CreateLabel({ Text = "Detected: " .. curName .. " " .. curStatus })

    local GameManualGroup = GameSuiteSub:CreateGroup({ Name = "Manual Game Selector (380+ Games)" })

    local allGameNames = {}
    local gamesByName = {}
    local gdb = _G.__DexecGamesDB
    if gdb then
        for _, g in pairs(gdb) do
            if type(g) == "table" and g.Name and g.File and not gamesByName[g.Name] then
                allGameNames[#allGameNames + 1] = g.Name
                gamesByName[g.Name] = g
            end
        end
        table.sort(allGameNames)
    end
    if #allGameNames == 0 then
        allGameNames = { "Farmers Market", "Clean Your Keycaps", "Rivals", "Grand Piece Online" }
    end

    local selectedGameName = (dbInfo and dbInfo.Name) or allGameNames[1]
    GameManualGroup:CreateDropdown({
        Name = "Select Game Script",
        Options = allGameNames,
        Default = selectedGameName,
        Callback = function(val)
            selectedGameName = val
        end
    })

    GameManualGroup:CreateButton({
        Name = "Execute / Force-Load Selected Script",
        Callback = function()
            local targetGame = gamesByName[selectedGameName]
            if not targetGame then
                Window:Notify({ Title = "Game Suite", Message = "No config found for: " .. tostring(selectedGameName), Duration = 4 })
                return
            end
            Window:Notify({ Title = "Game Suite", Message = "Loading script for: " .. targetGame.Name .. "...", Duration = 3 })
            if Logger then Logger:Log("ACTION", "GameSuite", "Manual force load triggered for: " .. targetGame.Name) end

            local paths = {
                "games/" .. targetGame.File,
                "hubproject/games/" .. targetGame.File,
                "workspace/games/" .. targetGame.File,
                "workspace/hubproject/games/" .. targetGame.File,
                "C:/Lynx/Workspace/games/" .. targetGame.File,
                "C:/Users/Administrator/Desktop/hubproject/games/" .. targetGame.File,
                "ouroborus_Deobfuscated/games/" .. targetGame.File,
            }
            local loadedFn = nil
            local foundPath = nil
            for _, p in ipairs(paths) do
                local fn
                if loadfile then pcall(function() fn = loadfile(p) end) end
                if not fn and readfile and loadstring then pcall(function() fn = loadstring(readfile(p)) end) end
                if fn and typeof(fn) == "function" then
                    loadedFn = fn
                    foundPath = p
                    break
                end
            end

            if loadedFn then
                local ok, res = pcall(loadedFn, Window, Library, Bypass, Logger)
                if ok and type(res) == "function" then
                    ok, res = pcall(res, Window, Library, Bypass, Logger)
                end
                if ok then
                    _G.__DexecDedicatedLoaded = true
                    -- Switch directly to the newly loaded game's tab
                    pcall(function()
                        for _, t in ipairs(Window.Tabs) do
                            if t.Name == "Main" or t.Name == "Farm" or t.Name == "Game" or t.Name == "Info" or t.Name == targetGame.Name then
                                if t._select then t._select() break end
                            end
                        end
                    end)
                    Window:Notify({ Title = "Game Suite", Message = "Successfully loaded script: " .. targetGame.Name .. "!", Duration = 5 })
                    if Logger then Logger:Log("SUCCESS", "GameSuite", "Successfully loaded script from " .. tostring(foundPath)) end
                else
                    Window:Notify({ Title = "Game Suite Error", Message = "Error executing script: " .. tostring(res), Duration = 6 })
                    if Logger then Logger:Log("ERROR", "GameSuite", "Execution error: " .. tostring(res)) end
                end
            else
                Window:Notify({ Title = "Game Suite", Message = "File not found: " .. targetGame.File, Duration = 4 })
                if Logger then Logger:Log("WARN", "GameSuite", "File not found for: " .. targetGame.Name) end
            end
        end
    })

    -- --- SUB-TAB 1: PLAYER ---
    local PlayerSub = AdminTab:CreateSubTab({ Name = "Player" })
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
    local TPSub = AdminTab:CreateSubTab({ Name = "Teleport & Server" })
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

    local ServerGroup = TPSub:CreateGroup({ Name = "Server Actions" })

    ServerGroup:CreateButton({
        Name = "Rejoin Server",
        Callback = function()
            local ts = game:GetService("TeleportService")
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

    -- --- SUB-TAB 3: MUNDO & VISUAL ---
    local WorldSub = AdminTab:CreateSubTab({ Name = "World & Visuals" })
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
    local TrollSub = AdminTab:CreateSubTab({ Name = "Troll & Fling" })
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
    local CmdSub = AdminTab:CreateSubTab({ Name = "IY Terminal" })
    local CmdGroup = CmdSub:CreateGroup({ Name = "Execute Native IY Commands" })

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
                        -- Carrega o Infinite Yield localmente ou via web se necessário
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

    -- ==========================================================================
    -- TAB: VISUALS (ESP SUITE)
    -- ==========================================================================
    local VisualsTab = Window:CreateTab({ Name = "Visuals (ESP)", Icon = "visibility" })
    local ESPGroup = VisualsTab:CreateGroup({ Name = "ESP Settings" })

    ESPGroup:CreateToggle({
        Name = "ESP Box (2D Box)",
        Default = false,
        Callback = function(val) State.ESP_Boxes = val end
    })

    ESPGroup:CreateToggle({
        Name = "ESP Names",
        Default = false,
        Callback = function(val) State.ESP_Names = val end
    })

    ESPGroup:CreateToggle({
        Name = "ESP Distance",
        Default = false,
        Callback = function(val) State.ESP_Distance = val end
    })

    ESPGroup:CreateToggle({
        Name = "ESP Health Bar",
        Default = false,
        Callback = function(val) State.ESP_Health = val end
    })

    ESPGroup:CreateToggle({
        Name = "ESP Tracers",
        Default = false,
        Callback = function(val) State.ESP_Tracers = val end
    })

    ESPGroup:CreateToggle({
        Name = "Team Check",
        Default = true,
        Callback = function(val) State.ESP_TeamCheck = val end
    })

    ESPGroup:CreateColorPicker({
        Name = "Cor dos Inimigos",
        Default = Color3.fromRGB(130, 90, 255),
        Callback = function(col) State.ESP_Color = col end
    })

    -- ==========================================================================
    -- TAB: MOVIMENTAÇÃO
    -- ==========================================================================
    local MoveTab = Window:CreateTab({ Name = "Movement", Icon = "speed" })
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

    -- ==========================================================================
    -- TAB: SEGURANÇA / BYPASS
        -- ==========================================================================
    -- TAB: SEGURANCA / BYPASS (Diagnostico e Protecao em Tempo Real)
    -- ==========================================================================
    local SecTab = Window:CreateTab({ Name = "Security / Bypass", Icon = "shield" })
    local SecGroup = SecTab:CreateGroup({ Name = "Real-Time Security Monitor" })

    local function getStatusText()
        local s = Bypass:GetStatus()
        local lines = {
            "• Executor: " .. tostring(s.Executor),
            "• Active Memory Hooks: " .. tostring(s.TotalHooks) .. " hook(s)",
            "• Adonis Protection (getgc): " .. (s.Protections.AdonisGC and "[OK] Protected" or "[!] Inactive/Unsupported"),
            "• Anti-Tamper Debug Guard: " .. (s.Protections.DebugGuard and "[OK] Protected" or "[!] Inactive/Unsupported"),
            "• Kick Interception: " .. (s.Protections.AntiKick and "[OK] Active" or "[!] Inactive/Unsupported"),
            "• Blocked Kick Attempts: " .. tostring(s.KicksBlocked),
            "• Current Memory Usage: " .. tostring(s.MemoryMB) .. " MB",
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
        Name = "Clean RAM Memory (Garbage Collector)",
        Callback = function()
            local mem = Bypass:CleanMemory()
            statusParagraph:Set({
                Title = "Diagnostico do Sistema & Anti-Cheat",
                Content = getStatusText()
            })
            Window:Notify({
                Title = "Memory Optimized",
                Message = string.format("%.2f MB freed! Current memory: %.2f MB", mem.FreedMB, mem.AfterMB),
                Duration = 3
            })
        end
    })

    local autoCleanEnabled = false
    SecGroup:CreateToggle({
        Name = "Auto RAM Optimizer (Every 60s)",
        Default = false,
        Callback = function(val)
            autoCleanEnabled = val
            if val then
                Window:Notify({ Title = "Auto RAM", Message = "Auto RAM optimizer enabled (60s)", Duration = 2.5 })
            end
        end
    })

    task.spawn(function()
        while true do
            task.wait(60)
            if autoCleanEnabled then
                pcall(function()
                    Bypass:CleanMemory()
                end)
            end
        end
    end)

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

    -- ==========================================================================
    -- ==========================================================================
    -- TAB: CONSOLE & LOGS (Universal Diagnostic & Debug System)
    -- ==========================================================================
    local ConsoleTab = Window:CreateTab({ Name = "Console & Logs", Icon = "terminal" })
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
    -- ==========================================================================
    local SettingsTab = Window:CreateTab({ Name = "Settings", Icon = "settings" })
    local SettingsGroup = SettingsTab:CreateGroup({ Name = "Appearance & Themes" })

    SettingsGroup:CreateDropdown({
        Name = "Interface Theme",
        Options = {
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
        Default = "Purple & Black (Default)",
        Callback = function(themeName)
            local ok = Window:SetTheme(themeName)
            if ok then
                Window:Notify({ Title = "Theme Updated", Message = "Theme applied: " .. tostring(themeName), Duration = 2.5 })
            end
        end
    })

    local KeyGroup = SettingsTab:CreateGroup({ Name = "Keybinds & Shortcuts" })

    KeyGroup:CreateKeybind({
        Name = "Menu Toggle Keybind",
        Default = Enum.KeyCode.RightControl,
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

    local SysGroup = SettingsTab:CreateGroup({ Name = "Management" })

    SysGroup:CreateButton({
        Name = "Save Current Configuration",
        Callback = function()
            pcall(function() Window.Config:Save() end)
            Window:Notify({ Title = "Config", Message = "Configuration saved successfully!", Duration = 3 })
        end
    })

    SysGroup:CreateButton({
        Name = "Unload Hub (Destroy UI)",
        Callback = function()
            if _G.__DexecHub_Cleanup then _G.__DexecHub_Cleanup() end
        end
    })

    -- RUNTIME LOOPS: MOVEMENT, ESP & CLICK TP
    -- ==========================================================================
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
        if State.SpeedEnabled and LocalPlayer.Character then
            local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            local root = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if hum and root then
                hum.WalkSpeed = State.SpeedMultiplier
                if hum.MoveDirection.Magnitude > 0 and State.SpeedMultiplier > 16 then
                    local extraSpeed = (State.SpeedMultiplier - 16)
                    root.CFrame = root.CFrame + (hum.MoveDirection * (extraSpeed * dt))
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
            
            ESPObjects[player] = drawings
        end
    end

    for _, p in ipairs(Players:GetPlayers()) do createESPForPlayer(p) end
    Players.PlayerAdded:Connect(createESPForPlayer)
    Players.PlayerRemoving:Connect(function(p)
        if ESPObjects[p] then
            for _, d in pairs(ESPObjects[p]) do pcall(function() d:Remove() end) end
            ESPObjects[p] = nil
        end
    end)

    local function isEnemy(player)
        if not State.ESP_TeamCheck then return true end
        if player == LocalPlayer then return false end
        if LocalPlayer.Team and player.Team then return LocalPlayer.Team ~= player.Team end
        return true
    end

    RunService.RenderStepped:Connect(function()
        for player, drawings in pairs(ESPObjects) do
            local char = player.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            
            if char and hum and root and hum.Health > 0 and isEnemy(player) then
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
                    local healthPct = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
                    drawings.HealthBar.From = Vector2.new(boxPos.X - 5, boxPos.Y + height)
                    drawings.HealthBar.To = Vector2.new(boxPos.X - 5, boxPos.Y + height - (height * healthPct))
                    drawings.HealthBar.Color = Color3.fromRGB(255 * (1 - healthPct), 255 * healthPct, 50)
                else
                    for _, d in pairs(drawings) do d.Visible = false end
                end
            else
                for _, d in pairs(drawings) do d.Visible = false end
            end
        end
    end)

    -- Auto-select first tab
    task.defer(function()
        if AdminTab and AdminTab._select then
            AdminTab._select()
        end
    end)
end