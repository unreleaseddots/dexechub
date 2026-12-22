--[[
    ================================================================================
    DEXECHUB - GRAND PIECE ONLINE (GPO) MODULE
    Extracted and refined from Tensen Hub (YAOEIOPUS)
    ================================================================================
]]

return function(Window, Library, Bypass, Logger)
    Logger = Logger or Window.Logger or (Library and Library.Logger) or _G.__DexecLogger
    local Players = game:GetService("Players")
    local _RunService = game:GetService("RunService")
    local LocalPlayer = Players.LocalPlayer

    local GPOState = {
        AutoFarmMobs = false,
        FarmDistanceAbove = 7,
        KillAura = false,
        KillAuraRange = 25,
        MobMagnet = false,
        AutoSkills = false,
        AutoStoreFruit = false,
    }

    -- ==========================================================================
    -- TAB: GPO FARM & RPG (DEDICATED)
    -- ==========================================================================
    local GPOTab = Window:CreateTab({ Name = "GPO Farm", Icon = "flash_on" })

    local FarmGroup = GPOTab:CreateGroup({ Name = "Auto Farm Mobs / Level" })

    FarmGroup:CreateToggle({
        Name = "Auto Farm Mobs Enabled",
        Default = false,
        Callback = function(val)
            GPOState.AutoFarmMobs = val
        end
    })

    FarmGroup:CreateSlider({
        Name = "Safe Farm Height (Distance Above)",
        Min = 4,
        Max = 20,
        Default = 7,
        Callback = function(val)
            GPOState.FarmDistanceAbove = val
        end
    })

    FarmGroup:CreateToggle({
        Name = "Kill Aura (Area Damage)",
        Default = false,
        Callback = function(val)
            GPOState.KillAura = val
        end
    })

    FarmGroup:CreateSlider({
        Name = "Kill Aura Radius",
        Min = 10,
        Max = 60,
        Default = 25,
        Callback = function(val)
            GPOState.KillAuraRange = val
        end
    })

    FarmGroup:CreateToggle({
        Name = "Mob Magnet (Pull Mobs Closer)",
        Default = false,
        Callback = function(val)
            GPOState.MobMagnet = val
        end
    })

    FarmGroup:CreateToggle({
        Name = "Auto Skills (Z, X, C, V Combo)",
        Default = false,
        Callback = function(val)
            GPOState.AutoSkills = val
        end
    })

    local MiscGroup = GPOTab:CreateGroup({ Name = "Fruits & Resources" })

    MiscGroup:CreateToggle({
        Name = "Auto Store Fruits",
        Default = false,
        Callback = function(val)
            GPOState.AutoStoreFruit = val
        end
    })

    MiscGroup:CreateButton({
        Name = "Collect Server Fruits (Fruit Sniper)",
        Callback = function()
            pcall(function()
                local count = 0
                for _, obj in ipairs(workspace:GetDescendants()) do
                    if obj:IsA("Tool") and (obj.Name:find("Fruit") or obj.Name:find("FruitBox")) and obj:FindFirstChild("Handle") then
                        if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
                            LocalPlayer.Character.HumanoidRootPart.CFrame = obj.Handle.CFrame
                            task.wait(0.15)
                            count = count + 1
                        end
                    end
                end
                Window:Notify({ Title = "Fruit Sniper", Message = "Collected: " .. tostring(count) .. " fruit(s)!", Duration = 3 })
            end)
        end
    })

    -- ==========================================================================
    -- GPO RUNTIME LOOPS
    -- ==========================================================================
    task.spawn(function()
        while true do
            task.wait(0.2)
            if GPOState.AutoFarmMobs or GPOState.KillAura then
                local char = LocalPlayer.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if root then
                    for _, model in ipairs(workspace:GetDescendants()) do
                        if model:IsA("Model") and model ~= char and model:FindFirstChild("Humanoid") and model.Humanoid.Health > 0 then
                            local mobRoot = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso")
                            if mobRoot then
                                local dist = (root.Position - mobRoot.Position).Magnitude
                                
                                if GPOState.AutoFarmMobs and dist < 250 then
                                    root.CFrame = CFrame.new(mobRoot.Position + Vector3.new(0, GPOState.FarmDistanceAbove, 0), mobRoot.Position)
                                    pcall(function() mouse1click() end)
                                end
                                
                                if GPOState.KillAura and dist <= GPOState.KillAuraRange then
                                    pcall(function()
                                        local tool = char:FindFirstChildOfClass("Tool")
                                        if tool then tool:Activate() end
                                        mouse1click()
                                    end)
                                end
                                
                                if GPOState.MobMagnet and dist <= 60 and dist > 8 then
                                    mobRoot.CFrame = root.CFrame * CFrame.new(0, 0, -4)
                                end
                            end
                        end
                    end
                end
            end
        end
    end)

    -- Auto Skills Loop
    task.spawn(function()
        local skillKeys = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V}
        local vim = game:GetService("VirtualInputManager")
        while true do
            task.wait(1.2)
            if GPOState.AutoSkills and (GPOState.AutoFarmMobs or GPOState.KillAura) then
                for _, key in ipairs(skillKeys) do
                    pcall(function()
                        vim:SendKeyEvent(true, key, false, game)
                        task.wait(0.05)
                        vim:SendKeyEvent(false, key, false, game)
                    end)
                    task.wait(0.3)
                end
            end
        end
    end)

    -- Auto-select GPO Tab
    task.defer(function()
        if GPOTab and GPOTab._select then
            GPOTab._select()
        end
    end)
end