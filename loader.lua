--!nocheck
-- ==============================================================================
--  ████████╗██╗  ██╗ █████╗ ██╗    ██╗ ██████╗ ██████╗ ███╗   ██╗██╗  ██╗██╗   ██╗██████╗ 
--  ╚══██╔══╝██║  ██║██╔══██╗██║    ██║██╔═══██╗██╔══██╗████╗  ██║██║  ██║██║   ██║██╔══██╗
--     ██║   ███████║███████║██║ █╗ ██║██║   ██║██████╔╝██╔██╗ ██║███████║██║   ██║██████╔╝
--     ██║   ██╔══██║██╔══██║██║███╗██║██║   ██║██╔══██╗██║╚██╗██║██╔══██║██║   ██║██╔══██╗
--     ██║   ██║  ██║██║  ██║╚███╔███╔╝╚██████╔╝██║  ██║██║ ╚████║██║  ██║╚██████╔╝██████╔╝
--     ╚═╝   ╚═╝  ╚═╝╚═╝  ╚═╝ ╚══╝╚══╝  ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═══╝╚═╝  ╚═╝ ╚═════╝ ╚═════╝ 
-- ==============================================================================
--  thawornHuB Universal Script Loader
--  Repository: https://github.com/Taworn45X/thawornHuB
--
--  [ONE-LINER]:
--  loadstring(game:HttpGet("https://raw.githubusercontent.com/Taworn45X/thawornHuB/main/loader.lua"))()
-- ==============================================================================

local SCRIPT_NAME = "thawornHuB"
local GITHUB_BASE = "https://raw.githubusercontent.com/Taworn45X/thawornHuB/main/"
local CACHE_DIR   = "thaworn_cache/"

local function notify(title, text, duration)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = title or SCRIPT_NAME,
            Text = text or "",
            Duration = duration or 4,
        })
    end)
end

-- Ensure local cache folder exists
if makefolder and not (isfolder and isfolder(CACHE_DIR)) then
    pcall(makefolder, CACHE_DIR)
end

-- Game Registry: Map PlaceId / GameId to script path
local GAMES = {
    [105011592530400] = {
        name = "Build and Kill Zombies",
        file = "games/buildzombies.lua",
    },
    [113290951185459] = {
        name = "Anime Dice [UPD 7]",
        file = "games/animedice.lua",
    },
    [10708913337] = {
        name = "Anime Dice [UPD 7]",
        file = "games/animedice.lua",
    },
    [111543903102439] = {
        name = "+1 Skipping Stones!",
        file = "games/skippingstones.lua",
    },
    [112090289664622] = {
        name = "SUWANA [BETA]",
        file = "games/suwana.lua",
    },
}

-- Detect active game
local gameInfo = GAMES[game.PlaceId] or GAMES[game.GameId]

if not gameInfo then
    notify(SCRIPT_NAME, "Unsupported Game (PlaceId: " .. tostring(game.PlaceId) .. ")", 5)
    return
end

notify(SCRIPT_NAME, "Loading " .. gameInfo.name .. "...", 3)

-- Fetch and execute game script with cache-busting
local url = GITHUB_BASE .. gameInfo.file .. "?t=" .. os.time()
local ok, scriptContent = pcall(function()
    return game:HttpGet(url)
end)

if ok and scriptContent and #scriptContent > 500 then
    -- Cache locally
    if writefile then
        pcall(writefile, CACHE_DIR .. (gameInfo.file:gsub("/", "_")), scriptContent)
    end
    
    local fn, err = loadstring(scriptContent)
    if fn then
        task.spawn(fn)
    else
        notify(SCRIPT_NAME, "Syntax Error: " .. tostring(err), 6)
    end
else
    -- Fallback to local cache if offline
    local cachedPath = CACHE_DIR .. (gameInfo.file:gsub("/", "_"))
    if isfile and isfile(cachedPath) then
        local localCode = readfile(cachedPath)
        local fn, err = loadstring(localCode)
        if fn then
            notify(SCRIPT_NAME, "Loaded from Offline Cache", 3)
            task.spawn(fn)
            return
        end
    end
    notify(SCRIPT_NAME, "Failed to download script. Check connection.", 5)
end
