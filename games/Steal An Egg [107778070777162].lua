--[[
    ================================================================================
    DEXECHUB - DEDICATED GAME MODULE
    Game: Steal An Egg [107778070777162]
    Adapted for DexecHub Unified UI Engine
    ================================================================================
]]

return function(Window, Library, Bypass, Logger, ...)
    Logger = Logger or (Window and Window.Logger) or (Library and Library.Logger) or _G.__DexecLogger
    
    local _AdapterModule
    pcall(function()
        if loadfile then
            _AdapterModule = loadfile("core/obsidian_adapter.lua")
        end
    end)
    local _Adapter = (_AdapterModule and _AdapterModule() and _AdapterModule().create(Window, Library, Bypass, Logger))
                  or (_G.__DexecObsidianAdapter)
                  or { Library = Library, ThemeManager = {}, SaveManager = {}, Toggles = {}, Options = {} }

    local _DexecLibrary = _Adapter.Library
    local _DexecThemeMgr = _Adapter.ThemeManager
    local _DexecSaveMgr = _Adapter.SaveManager

    _G.__DexecLibrary = _DexecLibrary
    _G.__DexecThemeMgr = _DexecThemeMgr
    _G.__DexecSaveMgr = _DexecSaveMgr

-- Ouroboros Hub :: Steal an Egg support notice
local Players = game:GetService("Players")

Players.LocalPlayer:Kick(table.concat({
    "Steal an Egg: No Longer Updated/Supported.",
    "\240\159\135\181\240\159\135\173 Hindi na updated/suportado.",
    "\240\159\135\187\240\159\135\179 Kh\195\180ng c\195\178n c\225\186\173p nh\225\186\173t/h\225\187\151 tr\225\187\163.",
    "\240\159\135\174\240\159\135\169 Tidak diperbarui/didukung.",
    "\240\159\135\183\240\159\135\186 \208\145\208\190\208\187\209\140\209\136\208\181 \208\189\208\181 \208\190\208\177\208\189\208\190\208\178\208\187\209\143\208\181\209\130\209\129\209\143/\208\191\208\190\208\180\208\180\208\181\209\128\208\182\208\184\208\178\208\176\208\181\209\130\209\129\209\143.",
    "\240\159\135\169\240\159\135\170 Nicht mehr aktualisiert/unterst\195\188tzt.",
    "\240\159\135\185\240\159\135\173 \224\185\132\224\184\161\224\185\136\224\184\173\224\184\177\224\184\155\224\185\128\224\184\148\224\184\149/\224\184\163\224\184\173\224\184\135\224\184\163\224\184\177\224\184\154\224\185\129\224\184\165\224\185\137\224\184\167",
}, "\n"))

end
