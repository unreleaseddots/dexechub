--[[
    ================================================================================
    DEXECHUB - CLOUD BOOTSTRAPPER (Shareable loadstring)
    ================================================================================
    Instruções:
      1. Repositório: https://github.com/unreleaseddots/dexechub
      2. Execute no Roblox via loadstring:

    loadstring(game:HttpGet("https://raw.githubusercontent.com/unreleaseddots/dexechub/main/loader.lua"))()
    ================================================================================
]]

local GITHUB_USER = "unreleaseddots"
local REPO_NAME = "dexechub"
local BRANCH = "main"

local BASE_URL = string.format("https://raw.githubusercontent.com/%s/%s/%s/", GITHUB_USER, REPO_NAME, BRANCH)
if getgenv then
    getgenv().__DexecCloudBase = BASE_URL
else
    _G.__DexecCloudBase = BASE_URL
end

-- Tenta carregar localmente se os arquivos estiverem no PC (execução ultrarrápida no Lynx)
local loaded = false
if isfile and isfile("DexecHub.lua") and loadfile then
    local ok, fn = pcall(loadfile, "DexecHub.lua")
    if ok and type(fn) == "function" then
        task.spawn(fn)
        loaded = true
    end
end

-- Se não estiver no PC (ex: jogando em outro dispositivo ou compartilhando com amigos), baixa da nuvem
if not loaded then
    local ok, source = pcall(game.HttpGet, game, BASE_URL .. "DexecHub.lua")
    if ok and source and #source > 1000 then
        local fn, parseErr = loadstring(source)
        if fn then
            task.spawn(fn, BASE_URL)
        else
            warn("[DexecHub Loader]: Erro de compilação - " .. tostring(parseErr))
        end
    else
        warn("[DexecHub Loader]: Não foi possível baixar o DexecHub. Verifique se o repositório está público e se o nome de usuário está correto.")
    end
end
