--!nocheck
-- ==============================================================================
--  Roblox LiveBridge In-Game Client v1.0.0
--  Connects Roblox Game Instance to Local Antigravity MCP Server (Rojo-Style)
-- ==============================================================================

local _ENV = (getgenv and getgenv()) or _G or shared
local bridgeOverrides = _ENV.THAWORN_BRIDGE_CONFIG or {}
local CANDIDATE_HOSTS = bridgeOverrides.Hosts or { "192.168.10.79", "10.0.2.2", "127.0.0.1", "192.168.10.155" }
local currentHostIdx = 1

local BRIDGE_CONFIG = {
    PORT = 34872,
    POLL_INTERVAL = 0.25, -- 250ms
    HEARTBEAT_INTERVAL = 2.0
}

-- Sweep older bridge instance
if _ENV.__ROBLOX_BRIDGE_ACTIVE then
    _ENV.__ROBLOX_BRIDGE_ACTIVE = false
    task.wait(0.3)
end
_ENV.__ROBLOX_BRIDGE_ACTIVE = true

-- Services & Environment
local HttpService      = game:GetService("HttpService")
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local StarterGui       = game:GetService("StarterGui")
local LocalPlayer      = Players.LocalPlayer

local function getBaseUrl()
    return string.format("http://%s:%d", CANDIDATE_HOSTS[currentHostIdx], BRIDGE_CONFIG.PORT)
end

-- Polyfill Request API
local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request

local function notify(text)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = "Roblox LiveBridge",
            Text = text,
            Duration = 4
        })
    end)
    print("[LiveBridge] " .. text)
end

if not httpRequest then
    notify("❌ Executor ไม่รองรับ HTTP request (ฟังก์ชัน request ขาดหาย)")
    return
end

-- ------------------------------------------------------------------------------
--  1. HTTP WRAPPERS (With Auto Host Failover)
-- ------------------------------------------------------------------------------
local isConnectedAlready = false

local function get(endpoint)
    local url = getBaseUrl() .. endpoint
    local ok, res = pcall(httpRequest, {
        Url = url,
        Method = "GET"
    })
    if ok and res and res.StatusCode == 200 then
        if not isConnectedAlready then
            isConnectedAlready = true
            notify("🟢 เชื่อมต่อ AI สำเร็จ! (" .. CANDIDATE_HOSTS[currentHostIdx] .. ")")
        end
        local okJson, data = pcall(HttpService.JSONDecode, HttpService, res.Body)
        if okJson then return data end
    else
        -- Failover to other host if disconnected
        if not isConnectedAlready then
            currentHostIdx = (currentHostIdx % #CANDIDATE_HOSTS) + 1
        end
    end
    return nil
end

local function post(endpoint, payload)
    local url = getBaseUrl() .. endpoint
    local ok, res = pcall(httpRequest, {
        Url = url,
        Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = HttpService:JSONEncode(payload)
    })
    return ok and res and res.StatusCode == 200
end

-- ------------------------------------------------------------------------------
--  2. RESOLVER & SERIALIZER LOGIC
-- ------------------------------------------------------------------------------
local function resolvePath(pathStr)
    if not pathStr or pathStr == "" or pathStr == "game" then return game end
    local parts = string.split(pathStr, ".")
    local curr = game
    for _, part in ipairs(parts) do
        local nextObj = curr:FindFirstChild(part)
        if not nextObj and curr == game then
            local ok, s = pcall(game.GetService, game, part)
            if ok and s then nextObj = s end
        end
        if not nextObj then return nil end
        curr = nextObj
    end
    return curr
end

local function serializeTree(inst, currentDepth, maxDepth)
    local node = {
        name = inst.Name,
        className = inst.ClassName,
        path = inst:GetFullName(),
        children = {}
    }
    if currentDepth < maxDepth then
        local children = inst:GetChildren()
        for i = 1, math.min(#children, 60) do -- Cap per node to prevent payload explosion
            table.insert(node.children, serializeTree(children[i], currentDepth + 1, maxDepth))
        end
        if #children > 60 then
            table.insert(node.children, { name = "... (" .. (#children - 60) .. " more)", className = "Truncated" })
        end
    end
    return node
end

-- ------------------------------------------------------------------------------
--  3. RPC COMMAND HANDLERS
-- ------------------------------------------------------------------------------
local Handlers = {}

Handlers["inspect"] = function(args)
    local target = resolvePath(args.path)
    if not target then return { success = false, error = "Path not found: " .. tostring(args.path) } end
    local depth = math.clamp(tonumber(args.depth) or 2, 1, 4)
    local tree = serializeTree(target, 1, depth)
    return { success = true, result = tree }
end

Handlers["list_remotes"] = function(args)
    local service = resolvePath(args.service or "ReplicatedStorage")
    if not service then return { success = false, error = "Service not found: " .. tostring(args.service) } end
    local remotes = {}
    for _, desc in ipairs(service:GetDescendants()) do
        if desc:IsA("RemoteEvent") or desc:IsA("RemoteFunction") then
            table.insert(remotes, {
                name = desc.Name,
                className = desc.ClassName,
                path = desc:GetFullName()
            })
            if #remotes >= 80 then break end
        end
    end
    return { success = true, result = { count = #remotes, remotes = remotes } }
end

Handlers["get_properties"] = function(args)
    local target = resolvePath(args.path)
    if not target then return { success = false, error = "Target not found: " .. tostring(args.path) } end
    local props = {
        Name = target.Name,
        ClassName = target.ClassName,
        FullName = target:GetFullName()
    }
    pcall(function() props.Archivable = target.Archivable end)
    if target:IsA("BasePart") then
        pcall(function()
            props.Position = tostring(target.Position)
            props.Size = tostring(target.Size)
            props.CFrame = tostring(target.CFrame)
            props.Anchored = target.Anchored
            props.CanCollide = target.CanCollide
            props.Transparency = target.Transparency
        end)
    end
    -- Attributes
    pcall(function()
        local attrs = target:GetAttributes()
        if next(attrs) ~= nil then props.Attributes = attrs end
    end)
    return { success = true, result = props }
end

Handlers["read_script"] = function(args)
    local target = resolvePath(args.path)
    if not target then return { success = false, error = "Script not found: " .. tostring(args.path) } end
    if not (target:IsA("LocalScript") or target:IsA("ModuleScript")) then
        return { success = false, error = "Target is not a LocalScript or ModuleScript: " .. target.ClassName }
    end
    local decompileFn = decompile or (syn and syn.decompile)
    if decompileFn then
        local ok, src = pcall(decompileFn, target)
        if ok and src and #src > 0 then
            return { success = true, result = { length = #src, source = src } }
        end
    end
    return { success = false, error = "Decompiler not supported by this executor or script protected." }
end

Handlers["execute"] = function(args)
    local code = args.code
    if not code or code == "" then return { success = false, error = "No Lua code provided." } end
    local chunk, parseErr = loadstring(code, "@AI_MCP_Execute")
    if not chunk then return { success = false, error = "Syntax Error: " .. tostring(parseErr) } end
    local ok, res = pcall(chunk)
    return { success = ok, result = tostring(res), error = (not ok) and tostring(res) or nil }
end

-- ------------------------------------------------------------------------------
--  4. MAIN DISPATCHER LOOP
-- ------------------------------------------------------------------------------
task.spawn(function()
    notify("🛰️ LiveBridge Connecting to " .. getBaseUrl())
    local lastHeartbeat = 0
    local fps = 60

    while _ENV.__ROBLOX_BRIDGE_ACTIVE do
        local now = os.clock()

        -- 1. Heartbeat
        if now - lastHeartbeat >= BRIDGE_CONFIG.HEARTBEAT_INTERVAL then
            lastHeartbeat = now
            post("/heartbeat", {
                player_name = LocalPlayer and LocalPlayer.Name or "Unknown",
                place_id = game.PlaceId,
                fps = math.floor(1 / math.max(0.001, RunService.RenderStepped:Wait()))
            })
        end

        -- 2. Command Polling
        local pollData = get("/poll")
        if pollData and pollData.status == "dispatch" and pollData.command then
            local cmd = pollData.command
            local handler = Handlers[cmd.type]
            local responsePayload
            if handler then
                local okHandle, res = pcall(handler, cmd.args or {})
                if okHandle then
                    responsePayload = res
                else
                    responsePayload = { success = false, error = "Handler exception: " .. tostring(res) }
                end
            else
                responsePayload = { success = false, error = "Unknown command type: " .. tostring(cmd.type) }
            end

            responsePayload.id = cmd.id
            post("/respond", responsePayload)
        end

        task.wait(BRIDGE_CONFIG.POLL_INTERVAL)
    end
    notify("🛑 LiveBridge Disconnected.")
end)
