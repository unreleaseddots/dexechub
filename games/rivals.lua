--[[
    ================================================================================
    DEXECHUB - RIVALS MODULE (PvP & Combat Engine)
    Extracted and refined from KiciaHook (100% Cleaned)
    ================================================================================
]]

return function(Window, Library, Bypass, Logger, ...)
    Logger = Logger or Window.Logger or (Library and Library.Logger) or _G.__DexecLogger
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local LocalPlayer = Players.LocalPlayer
    local Camera = workspace.CurrentCamera
    local Mouse = LocalPlayer:GetMouse()

    local CombatState = {
        SilentAim = true,
        SilentAimFOV = 130,
        SilentAimPart = "Head",
        SilentAimHitChance = 100,
        ShowFOV = true,
        
        Aimbot = false,
        AimbotSmoothness = 5,
        AimbotKey = Enum.UserInputType.MouseButton2,
        
        HitboxExpander = false,
        HitboxSize = 7,
        HitboxPart = "Head",
        HitboxTransparency = 0.5,
        
        Triggerbot = false,
        TriggerbotDelay = 0.04,
    }

    -- ==========================================================================
    -- FOV DRAWING
    -- ==========================================================================
    local FOVCircle = nil
    pcall(function()
        if Drawing then
            FOVCircle = Drawing.new("Circle")
            FOVCircle.Thickness = 1.5
            FOVCircle.NumSides = 64
            FOVCircle.Radius = CombatState.SilentAimFOV
            FOVCircle.Filled = false
            FOVCircle.Visible = CombatState.ShowFOV
            FOVCircle.Color = Color3.fromRGB(130, 90, 255)
        end
    end)

    local function isAlive(p)
        local c = p and p.Character
        local h = c and c:FindFirstChildOfClass("Humanoid")
        return h and h.Health > 0 and c:FindFirstChild("Head") and c:FindFirstChild("HumanoidRootPart")
    end

    local function isEnemy(p)
        if p == LocalPlayer then return false end
        if LocalPlayer.Team and p.Team then return LocalPlayer.Team ~= p.Team end
        return true
    end

    local function getClosestEnemyInFOV()
        local bestTarget = nil
        local shortestDist = CombatState.SilentAimFOV
        local mousePos = Vector2.new(Mouse.X, Mouse.Y)

        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and isAlive(p) and isEnemy(p) then
                local part = p.Character:FindFirstChild(CombatState.SilentAimPart) or p.Character:FindFirstChild("Head")
                if part then
                    local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
                    if onScreen then
                        local dist = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                        if dist < shortestDist then
                            shortestDist = dist
                            bestTarget = part
                        end
                    end
                end
            end
        end
        return bestTarget
    end

    -- ==========================================================================
    -- TAB: COMBAT / PVP (RIVALS DEDICATED)
    -- ==========================================================================
    local CombatTab = Window:CreateTab({ Name = "Rivals Combat", Icon = "gps_fixed" })

    local AimGroup = CombatTab:CreateGroup({ Name = "Silent Aim" })

    AimGroup:CreateToggle({
        Name = "Silent Aim Enabled",
        Default = true,
        Callback = function(val)
            CombatState.SilentAim = val
            if FOVCircle then FOVCircle.Visible = val and CombatState.ShowFOV end
        end
    })

    AimGroup:CreateToggle({
        Name = "Show FOV Circle",
        Default = true,
        Callback = function(val)
            CombatState.ShowFOV = val
            if FOVCircle then FOVCircle.Visible = val and CombatState.SilentAim end
        end
    })

    AimGroup:CreateSlider({
        Name = "FOV Radius",
        Min = 40,
        Max = 500,
        Default = 130,
        Callback = function(val)
            CombatState.SilentAimFOV = val
            if FOVCircle then FOVCircle.Radius = val end
        end
    })

    AimGroup:CreateDropdown({
        Name = "Target Hitbox Part",
        Options = {"Head", "HumanoidRootPart", "UpperTorso"},
        Default = "Head",
        Callback = function(val)
            CombatState.SilentAimPart = val
        end
    })

    AimGroup:CreateSlider({
        Name = "Hit Chance (%)",
        Min = 10,
        Max = 100,
        Default = 100,
        Callback = function(val)
            CombatState.SilentAimHitChance = val
        end
    })

    local LockGroup = CombatTab:CreateGroup({ Name = "Camera Aimbot & Smoothness" })

    LockGroup:CreateToggle({
        Name = "Camera Lock Aimbot (Hold Right Mouse)",
        Default = false,
        Callback = function(val)
            CombatState.Aimbot = val
        end
    })

    LockGroup:CreateSlider({
        Name = "Camera Smoothness",
        Min = 1,
        Max = 20,
        Default = 5,
        Callback = function(val)
            CombatState.AimbotSmoothness = val
        end
    })

    local HitboxGroup = CombatTab:CreateGroup({ Name = "Hitbox Expander & Triggerbot" })

    HitboxGroup:CreateToggle({
        Name = "Hitbox Expander Enabled",
        Default = false,
        Callback = function(val)
            CombatState.HitboxExpander = val
            if not val then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LocalPlayer and isAlive(p) then
                        local part = p.Character:FindFirstChild(CombatState.HitboxPart)
                        if part then
                            part.Size = Vector3.new(2, 2, 1)
                            part.Transparency = 0
                            part.CanCollide = true
                        end
                    end
                end
            end
        end
    })

    HitboxGroup:CreateSlider({
        Name = "Hitbox Size",
        Min = 3,
        Max = 25,
        Default = 7,
        Callback = function(val)
            CombatState.HitboxSize = val
        end
    })

    HitboxGroup:CreateToggle({
        Name = "Auto Triggerbot",
        Default = false,
        Callback = function(val)
            CombatState.Triggerbot = val
        end
    })

    -- ==========================================================================
    -- HOOKS & RUNTIME
    -- ==========================================================================
    RunService.RenderStepped:Connect(function()
        if FOVCircle then
            FOVCircle.Position = Vector2.new(Mouse.X, Mouse.Y + 36)
        end
        if CombatState.Aimbot and UserInputService:IsMouseButtonPressed(CombatState.AimbotKey) then
            local target = getClosestEnemyInFOV()
            if target then
                local currentCF = Camera.CFrame
                local targetCF = CFrame.new(currentCF.Position, target.Position)
                Camera.CFrame = currentCF:Lerp(targetCF, 1 / math.clamp(CombatState.AimbotSmoothness, 1, 25))
            end
        end
    end)

    -- Silent Aim __namecall Hook
    local gmt = getrawmetatable and getrawmetatable(game)
    if gmt and setreadonly then
        pcall(function()
            setreadonly(gmt, false)
            local oldNamecall = gmt.__namecall
            gmt.__namecall = newcclosure(function(self, ...)
                local method = getnamecallmethod()
                local args = {...}
                if CombatState.SilentAim and (method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist" or method == "Raycast") then
                    if math.random(1, 100) <= CombatState.SilentAimHitChance then
                        local target = getClosestEnemyInFOV()
                        if target then
                            if method == "Raycast" and typeof(args[2]) == "Vector3" then
                                local origin = args[1]
                                args[2] = (target.Position - origin).Unit * 1000
                                return oldNamecall(self, table.unpack(args))
                            elseif typeof(args[1]) == "Ray" then
                                local origin = args[1].Origin
                                args[1] = Ray.new(origin, (target.Position - origin).Unit * 1000)
                                return oldNamecall(self, table.unpack(args))
                            end
                        end
                    end
                end
                return oldNamecall(self, ...)
            end)
            setreadonly(gmt, true)
        end)
    end

    -- Hitbox Expander Loop
    task.spawn(function()
        while true do
            task.wait(0.5)
            if CombatState.HitboxExpander then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LocalPlayer and isAlive(p) and isEnemy(p) then
                        local part = p.Character:FindFirstChild(CombatState.HitboxPart)
                        if part then
                            part.Size = Vector3.new(CombatState.HitboxSize, CombatState.HitboxSize, CombatState.HitboxSize)
                            part.Transparency = CombatState.HitboxTransparency
                            part.CanCollide = false
                        end
                    end
                end
            end
        end
    end)

    -- Triggerbot Loop
    task.spawn(function()
        while true do
            task.wait(math.clamp(CombatState.TriggerbotDelay, 0.01, 0.5))
            if CombatState.Triggerbot and Mouse.Target then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LocalPlayer and isAlive(p) and isEnemy(p) then
                        if Mouse.Target:IsDescendantOf(p.Character) then
                            pcall(function() mouse1click() end)
                            break
                        end
                    end
                end
            end
        end
    end)

    -- Auto-select Combat Tab
    task.defer(function()
        if CombatTab and CombatTab._select then
            CombatTab._select()
        end
    end)
end