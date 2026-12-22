return (function()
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

end)()
