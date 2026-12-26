--!nocheck
-- ==============================================================================
--  Roblox LiveBridge AutoDump v2.5 (Sharp Edition)
--  Tier A: Remotes (fullName + UnreliableRemoteEvent), Interactables, Attributes/Tags,
--          Player Snapshot, Client Scripts Index & Safe Config Previews
--  Tier B: Targeted Mobile-Safe Decompile (capped count & length)
--  Tier C: Optional Burst / Continuous Remote Capture (Outbound __namecall + Inbound OnClientEvent)
--          _G.AUTODUMP_BURST_SECONDS = 10   -> 10s burst capture then send
--          _G.AUTODUMP_CONTINUOUS = true    -> stream continuously until _G.AUTODUMP_STOP()
--          _G.AUTODUMP_CAPTURE_ALL = true   -> also capture Outbound calls from executor scripts
--          _G.AUTODUMP_FLUSH_INTERVAL = 5   -> seconds between background syncs in continuous mode
-- ==============================================================================

if type(_G.AUTODUMP_STOP) == "function" then
    pcall(_G.AUTODUMP_STOP)
end

local HttpService       = game:GetService("HttpService")
local StarterGui        = game:GetService("StarterGui")
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicatedFirst   = game:GetService("ReplicatedFirst")
local CollectionService = game:GetService("CollectionService")

local plr = Players.LocalPlayer
local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request

-- Config knobs (override via _G before running)
local BURST_SECONDS    = tonumber(_G.AUTODUMP_BURST_SECONDS) or 0
local CONTINUOUS       = (_G.AUTODUMP_CONTINUOUS == true) or (BURST_SECONDS < 0)
local CAPTURE_ALL      = (_G.AUTODUMP_CAPTURE_ALL == true)
local FLUSH_INTERVAL   = tonumber(_G.AUTODUMP_FLUSH_INTERVAL) or 5
local ENABLE_DECOMPILE = (_G.AUTODUMP_DECOMPILE == true)
local MAX_TRAFFIC_LOGS = tonumber(_G.AUTODUMP_MAX_LOGS) or 2000
local MAX_PER_SIG      = tonumber(_G.AUTODUMP_MAX_PER_REMOTE) or 5
local MAX_INTERACT     = 150
local MAX_CONFIGS      = 20
local MAX_DECOMPILE    = 8
local MAX_DECOMP_CHARS = 4000
local MAX_REMOTES_HOOK = 150

local function notify(title, text, dur)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = title,
            Text = text,
            Duration = dur or 6
        })
    end)
    print("[" .. title .. "] " .. text)
end

if not httpRequest then
    notify("AutoDump Error", "❌ Executor does not support HTTP request API.")
    return
end

notify("AutoDump v2.5", "⏳ กำลังเช็คการเชื่อมต่อ Bridge...")

local CUSTOM_BASE = (type(_G.AUTODUMP_URL) == "string" and _G.AUTODUMP_URL ~= "")
    and _G.AUTODUMP_URL:gsub("/+$", "")
    or nil

local candidateHosts = {
    "127.0.0.1",
    "192.168.10.79",
    "10.0.2.2",
    "100.108.155.36",
    "192.168.10.155"
}
local activeBase = nil

local function findActiveHost(timeoutSec)
    if CUSTOM_BASE then
        local ok, res = pcall(httpRequest, {
            Url = CUSTOM_BASE .. "/health",
            Method = "GET"
        })
        if ok and res and res.StatusCode == 200 then
            activeBase = CUSTOM_BASE
            return CUSTOM_BASE, nil
        end
        local err = not ok and tostring(res) or ("HTTP " .. tostring(res and res.StatusCode or "?"))
        return nil, err
    end

    timeoutSec = timeoutSec or 4
    local done = 0
    local total = #candidateHosts
    local winner = nil
    local lastErr = "timeout"

    for _, host in ipairs(candidateHosts) do
        task.spawn(function()
            local base = string.format("http://%s:34872", host)
            local ok, res = pcall(httpRequest, {
                Url = base .. "/health",
                Method = "GET"
            })
            if not winner then
                if ok and res and res.StatusCode == 200 then
                    winner = base
                elseif not ok then
                    lastErr = tostring(res)
                elseif res then
                    lastErr = "HTTP " .. tostring(res.StatusCode or "?")
                end
            end
            done = done + 1
        end)
    end

    local t0 = os.clock()
    while not winner and done < total and (os.clock() - t0) < timeoutSec do
        task.wait(0.05)
    end

    if winner then
        activeBase = winner
        return winner, nil
    end
    return nil, lastErr
end

do
    local found, err = findActiveHost(4)
    if not found then
        notify("AutoDump Failed", "❌ เชื่อมต่อ Bridge ไม่ได้ (" .. tostring(err):sub(1, 80) .. ")", 8)
        return
    end
    notify("AutoDump v2.5", "✅ พบ Bridge (" .. found .. ") กำลังสแกน...", 4)
end

-- ==============================================================================
-- Safe Value & Instance Serializers
-- ==============================================================================
local function safeGetPos(inst)
    if not inst then return nil end
    if inst:IsA("BasePart") then
        return string.format("%.2f, %.2f, %.2f", inst.Position.X, inst.Position.Y, inst.Position.Z)
    end
    if inst:IsA("Attachment") then
        return string.format("%.2f, %.2f, %.2f", inst.WorldPosition.X, inst.WorldPosition.Y, inst.WorldPosition.Z)
    end
    local p = inst.Parent
    if p and p:IsA("BasePart") then
        return string.format("%.2f, %.2f, %.2f", p.Position.X, p.Position.Y, p.Position.Z)
    elseif p and p:IsA("Model") then
        local ok, cf = pcall(p.GetPivot, p)
        if ok and cf then
            return string.format("%.2f, %.2f, %.2f", cf.Position.X, cf.Position.Y, cf.Position.Z)
        end
    end
    return nil
end

local function serializeValue(val, depth, seen)
    depth = depth or 0
    local t = typeof(val)
    if t == "string" then
        return (#val > 200) and (val:sub(1, 200) .. "...") or val
    elseif t == "number" or t == "boolean" or t == "nil" then
        return val
    elseif t == "Instance" then
        local ok, fn = pcall(val.GetFullName, val)
        return { __type = "Instance", class = val.ClassName, path = ok and fn or val.Name }
    elseif t == "Vector3" then
        return string.format("V3(%.2f, %.2f, %.2f)", val.X, val.Y, val.Z)
    elseif t == "Vector2" then
        return string.format("V2(%.2f, %.2f)", val.X, val.Y)
    elseif t == "CFrame" then
        local p = val.Position
        return string.format("CF(%.2f, %.2f, %.2f)", p.X, p.Y, p.Z)
    elseif t == "Color3" then
        return string.format("RGB(%d, %d, %d)", math.floor(val.R * 255), math.floor(val.G * 255), math.floor(val.B * 255))
    elseif t == "EnumItem" then
        return tostring(val)
    elseif t == "table" then
        if depth >= 4 then return "{...}" end
        seen = seen or {}
        if seen[val] then return "<cycle>" end
        seen[val] = true
        local out, count = {}, 0
        for k, v in pairs(val) do
            count = count + 1
            if count > 24 then
                out["__truncated"] = true
                break
            end
            local ks = tostring(k)
            out[ks] = serializeValue(v, depth + 1, seen)
        end
        seen[val] = nil
        return out
    else
        return tostring(val)
    end
end

local function serialize(inst, depth, maxDepth)
    if not inst then return nil end
    local node = {
        name = inst.Name,
        class = inst.ClassName
    }
    if inst:IsA("BasePart") then
        node.size = string.format("%.2f, %.2f, %.2f", inst.Size.X, inst.Size.Y, inst.Size.Z)
        node.pos = string.format("%.2f, %.2f, %.2f", inst.Position.X, inst.Position.Y, inst.Position.Z)
        pcall(function() node.canCollide = inst.CanCollide end)
    end
    if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
        pcall(function()
            node.text = inst.Text
            node.visible = inst.Visible
        end)
    end
    if inst:IsA("GuiObject") then
        pcall(function()
            node.visible = inst.Visible
        end)
    end

    -- Enrich with Attributes & CollectionService Tags when non-empty
    local okAttr, attrs = pcall(inst.GetAttributes, inst)
    if okAttr and type(attrs) == "table" and next(attrs) ~= nil then
        local clean = {}
        local n = 0
        for k, v in pairs(attrs) do
            n = n + 1
            if n > 20 then break end
            clean[tostring(k)] = serializeValue(v, 1)
        end
        node.attributes = clean
    end
    local okTags, tags = pcall(CollectionService.GetTags, CollectionService, inst)
    if okTags and type(tags) == "table" and #tags > 0 then
        node.tags = tags
    end

    if depth < maxDepth then
        local children = inst:GetChildren()
        if #children > 0 then
            node.children = {}
            for i = 1, math.min(#children, 80) do
                local childNode = serialize(children[i], depth + 1, maxDepth)
                if childNode then table.insert(node.children, childNode) end
            end
        end
    end
    return node
end

-- ==============================================================================
-- 1. Scan PlayerGui (backward-compatible)
-- ==============================================================================
local eventGuis = {}
if plr and plr:FindFirstChild("PlayerGui") then
    for _, gui in ipairs(plr.PlayerGui:GetChildren()) do
        table.insert(eventGuis, serialize(gui, 1, 8))
    end
end

-- ==============================================================================
-- 2. Scan Remotes (ReplicatedStorage + ReplicatedFirst) & Single-Pass Workspace
--    Collects remotes + ProximityPrompt/ClickDetector in one yielding pass
-- ==============================================================================
local remotesList = {}
local hookableEvents = {}
local remoteSeen = {}
local interactables = {}

local function recordRemote(d)
    local full = d:GetFullName()
    if remoteSeen[full] then return end
    remoteSeen[full] = true
    table.insert(remotesList, {
        name = d.Name,
        class = d.ClassName,
        parent = d.Parent and d.Parent.Name or "",
        fullName = full
    })
    if (d:IsA("RemoteEvent") or d:IsA("UnreliableRemoteEvent")) and #hookableEvents < MAX_REMOTES_HOOK then
        table.insert(hookableEvents, d)
    end
end

local function isRemoteOrModule(d)
    return d:IsA("RemoteEvent")
        or d:IsA("UnreliableRemoteEvent")
        or d:IsA("RemoteFunction")
        or d:IsA("BindableEvent")
        or d:IsA("BindableFunction")
        or d:IsA("ModuleScript")
end

local function scanRemotesIn(root)
    if not root then return end
    pcall(function()
        local desc = root:GetDescendants()
        for i = 1, #desc do
            local d = desc[i]
            if isRemoteOrModule(d) then
                recordRemote(d)
            end
            if i % 1000 == 0 then task.wait() end
        end
    end)
end

scanRemotesIn(ReplicatedStorage)
scanRemotesIn(ReplicatedFirst)

pcall(function()
    local desc = workspace:GetDescendants()
    for i = 1, #desc do
        local d = desc[i]
        if isRemoteOrModule(d) then
            recordRemote(d)
        elseif #interactables < MAX_INTERACT and d:IsA("ProximityPrompt") then
            table.insert(interactables, {
                class = "ProximityPrompt",
                name = d.Name,
                fullName = d:GetFullName(),
                actionText = d.ActionText,
                objectText = d.ObjectText,
                maxDist = d.MaxActivationDistance,
                holdDuration = d.HoldDuration,
                enabled = d.Enabled,
                pos = safeGetPos(d)
            })
        elseif #interactables < MAX_INTERACT and d:IsA("ClickDetector") then
            table.insert(interactables, {
                class = "ClickDetector",
                name = d.Name,
                fullName = d:GetFullName(),
                maxDist = d.MaxActivationDistance,
                pos = safeGetPos(d)
            })
        end
        if i % 1000 == 0 then task.wait() end
    end
end)

-- ==============================================================================
-- 4. Player Snapshot (pos, leaderstats, backpack, equipped)
-- ==============================================================================
local playerSnapshot = {
    pos = nil,
    leaderstats = {},
    backpack = {},
    equipped = nil
}
pcall(function()
    if not plr then return end
    local char = plr.Character
    if char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if hrp then
            playerSnapshot.pos = string.format("%.2f, %.2f, %.2f", hrp.Position.X, hrp.Position.Y, hrp.Position.Z)
        end
        local tool = char:FindFirstChildOfClass("Tool")
        if tool then playerSnapshot.equipped = tool.Name end
    end
    local ls = plr:FindFirstChild("leaderstats")
    if ls then
        for _, v in ipairs(ls:GetChildren()) do
            if v:IsA("ValueBase") then
                playerSnapshot.leaderstats[v.Name] = v.Value
            end
        end
    end
    local bp = plr:FindFirstChild("Backpack")
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") then
                table.insert(playerSnapshot.backpack, t.Name)
            end
        end
    end
end)

-- ==============================================================================
-- 5. Client Scripts Index & Safe Config Previews
-- ==============================================================================
local clientScripts = {}
local configPreviews = {}
local decompileCandidates = {}

local scriptRoots = {}
if plr and plr:FindFirstChild("PlayerScripts") then
    table.insert(scriptRoots, plr.PlayerScripts)
end
table.insert(scriptRoots, ReplicatedStorage)
table.insert(scriptRoots, ReplicatedFirst)

local CONFIG_PATTERN = "config|data|item|ore|fish|shop|crop|rice|wood|mine|reward"
local DECOMP_PATTERN = "mine|wood|rice|fish|shop|trade|sell|farm|remote|client|controller|system"

local function matchesAny(str, pipeList)
    local low = str:lower()
    for pat in pipeList:gmatch("[^|]+") do
        if low:find(pat, 1, true) then return true end
    end
    return false
end

for _, root in ipairs(scriptRoots) do
    pcall(function()
        local desc = root:GetDescendants()
        for i = 1, #desc do
            local d = desc[i]
            if d:IsA("LocalScript") or d:IsA("ModuleScript") then
                local full = d:GetFullName()
                if #clientScripts < 250 then
                    table.insert(clientScripts, {
                        name = d.Name,
                        class = d.ClassName,
                        fullName = full
                    })
                end
                if ENABLE_DECOMPILE
                    and #decompileCandidates < MAX_DECOMPILE * 2
                    and (matchesAny(d.Name, DECOMP_PATTERN) or matchesAny(full, DECOMP_PATTERN))
                then
                    table.insert(decompileCandidates, d)
                end
            end
            if i % 1000 == 0 then task.wait() end
        end
    end)
end

-- ==============================================================================
-- 6. Tier B: Targeted Mobile-Safe Decompile
-- ==============================================================================
local decompiledScripts = {}
if ENABLE_DECOMPILE and type(decompile) == "function" then
    for i = 1, math.min(#decompileCandidates, MAX_DECOMPILE) do
        local sc = decompileCandidates[i]
        local ok, src = pcall(decompile, sc)
        if ok and type(src) == "string" and #src > 0 then
            table.insert(decompiledScripts, {
                fullName = sc:GetFullName(),
                class = sc.ClassName,
                source = src:sub(1, MAX_DECOMP_CHARS),
                truncated = (#src > MAX_DECOMP_CHARS)
            })
        end
        task.wait() -- mobile-safe frame yield
    end
end

-- ==============================================================================
-- 7. Scan Workspace for Event Booth / Models (backward-compatible)
-- ==============================================================================
local eventWorld = {}
pcall(function()
    for _, inst in ipairs(workspace:GetChildren()) do
        local nl = inst.Name:lower()
        if nl:find("event") or nl:find("hollow") or nl:find("dungeon") or nl:find("shop") or nl:find("leaderboard") then
            table.insert(eventWorld, serialize(inst, 1, 4))
        end
    end
    local gameF = workspace:FindFirstChild("Game")
    if gameF then
        for _, inst in ipairs(gameF:GetChildren()) do
            local nl = inst.Name:lower()
            if nl:find("event") or nl:find("hollow") or nl:find("dungeon") or nl:find("shop") then
                table.insert(eventWorld, serialize(inst, 1, 4))
            end
        end
    end
end)

-- ==============================================================================
-- 8. Stages & Map (backward-compatible)
-- ==============================================================================
local rootStages = (workspace:FindFirstChild("Game") and workspace.Game:FindFirstChild("Stages"))
    or workspace:FindFirstChild("Game")
    or workspace

-- ==============================================================================
-- 9. LiveBridge Sender (caches activeHost for fast continuous flushes)
-- ==============================================================================
local liveTraffic = {}
local trafficDropped = {}
local sigCounts = {}
local dumpPayload = {
    schemaVersion = "2.5-sharp",
    timestamp = os.time(),
    placeId = game.PlaceId,
    gameId = game.GameId,
    playerName = plr and plr.Name or "Unknown",
    playerSnapshot = playerSnapshot,
    eventGuis = eventGuis,
    remotes = remotesList,
    interactables = interactables,
    clientScripts = clientScripts,
    configPreviews = configPreviews,
    decompiledScripts = decompiledScripts,
    liveTraffic = liveTraffic,
    trafficDropped = trafficDropped,
    eventWorld = eventWorld,
    stages = serialize(rootStages, 1, 4)
}

-- activeHost already discovered via parallel /health probe at startup

local function sanitizeForJson(val, depth, seen)
    depth = depth or 0
    local t = typeof(val)
    if t == "number" then
        if val ~= val or val == math.huge or val == -math.huge then
            return tostring(val)
        end
        return val
    elseif t == "string" then
        val = val:gsub("%z", "")
        if #val > 4000 then
            return val:sub(1, 4000) .. "..."
        end
        return val
    elseif t == "boolean" or t == "nil" then
        return val
    elseif t == "table" then
        if depth >= 8 then return "{...}" end
        seen = seen or {}
        if seen[val] then return "<cycle>" end
        seen[val] = true

        local isArr = true
        local count = 0
        for k in pairs(val) do
            count = count + 1
            if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then
                isArr = false
                break
            end
        end
        if isArr then
            for i = 1, count do
                if val[i] == nil then
                    isArr = false
                    break
                end
            end
        end

        local out = {}
        if isArr then
            for i = 1, count do
                out[i] = sanitizeForJson(val[i], depth + 1, seen)
            end
        else
            for k, v in pairs(val) do
                out[tostring(k)] = sanitizeForJson(v, depth + 1, seen)
            end
        end
        seen[val] = nil
        return out
    else
        return tostring(val)
    end
end

local function sendDump(silent)
    dumpPayload.timestamp = os.time()
    local safePayload = {}
    for k, v in pairs(dumpPayload) do
        local cleanV = sanitizeForJson(v, 0)
        local okTest, testErr = pcall(HttpService.JSONEncode, HttpService, cleanV)
        if okTest then
            safePayload[k] = cleanV
        else
            safePayload[k] = { __encodeError = tostring(testErr) }
        end
    end
    local okEnc, jsonBody = pcall(HttpService.JSONEncode, HttpService, safePayload)
    if not okEnc or type(jsonBody) ~= "string" then
        if not silent then
            notify("AutoDump Error", "❌ JSONEncode ล้มเหลว: " .. tostring(jsonBody), 8)
        end
        return false
    end

    if not activeBase then
        local found, err = findActiveHost()
        if not found then
            if not silent then
                notify("AutoDump Failed", "❌ เชื่อมต่อ Bridge ไม่ได้ (" .. tostring(err):sub(1, 80) .. ")", 8)
            end
            return false
        end
    end

    local ok, res = pcall(httpRequest, {
        Url = activeBase .. "/api/dump",
        Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = jsonBody
    })
    if ok and res and res.StatusCode == 200 then
        if not silent then
            local summary = string.format(
                "✅ ส่งเข้า AI แล้ว! (%s)\nRemotes:%d | Prompts:%d | Scripts:%d | Traffic:%d",
                activeBase, #remotesList, #interactables, #clientScripts, #liveTraffic
            )
            notify("AutoDump v2.5 Success", summary, 8)
        end
        return true
    end

    local errMsg = ok and ("HTTP " .. tostring(res and res.StatusCode or "?")) or tostring(res)
    if not silent then
        notify("AutoDump Failed", "❌ ส่ง dump ไม่สำเร็จ (" .. errMsg:sub(1, 80) .. ")", 8)
    end
    activeBase = nil
    return false
end

-- ==============================================================================
-- 10. Tier C: Burst / Continuous Remote Traffic Capture (Outbound + Inbound)
--     Inspired by Cobalt & SimpleSpy v3 dual-direction architecture
-- ==============================================================================
local capturing = false
local inboundConns = {}
local oldNamecall = nil

local function attachHooks()
    capturing = true
    local hasNamecallHook = (type(hookmetamethod) == "function" and type(getnamecallmethod) == "function")
    local wrapC = (type(newcclosure) == "function") and newcclosure or function(f) return f end
    local isCaller = (type(checkcaller) == "function") and checkcaller or function() return false end
    local getCaller = (type(getcallingscript) == "function") and getcallingscript or function() return nil end

    local rawQueue = {}
    local function pushLog(entry)
        if not capturing or (#liveTraffic + #rawQueue) >= MAX_TRAFFIC_LOGS then return end
        local a1 = (entry.args and entry.args[1] ~= nil) and tostring(entry.args[1]) or ""
        local sig = tostring(entry.dir) .. "|" .. tostring(entry.fromExecutor) .. "|" .. tostring(entry.method) .. "|" .. tostring(entry.remote) .. "|" .. a1
        local c = (sigCounts[sig] or 0) + 1
        sigCounts[sig] = c
        if c > MAX_PER_SIG then
            trafficDropped[sig] = (trafficDropped[sig] or 0) + 1
            return
        end
        entry.t = math.floor(os.clock() * 1000) / 1000
        table.insert(rawQueue, entry)
    end

    -- Drain & validate queue asynchronously so __namecall never blocks or stalls game remotes
    task.spawn(function()
        while capturing do
            if #rawQueue > 0 then
                local batch = rawQueue
                rawQueue = {}
                for i = 1, #batch do
                    local entry = batch[i]
                    local cleanEntry = sanitizeForJson(entry, 0)
                    local okTest = pcall(HttpService.JSONEncode, HttpService, cleanEntry)
                    if not okTest then
                        local fallbackArgs = {}
                        if type(entry.args) == "table" then
                            for j, v in ipairs(entry.args) do
                                fallbackArgs[j] = tostring(v)
                            end
                        end
                        cleanEntry = {
                            t = entry.t,
                            dir = tostring(entry.dir),
                            fromExecutor = entry.fromExecutor and true or false,
                            method = tostring(entry.method),
                            class = tostring(entry.class),
                            remote = tostring(entry.remote),
                            caller = entry.caller and tostring(entry.caller) or nil,
                            args = fallbackArgs,
                            __sanitizedArgs = true
                        }
                    end
                    table.insert(liveTraffic, cleanEntry)
                    if i % 20 == 0 then task.wait() end
                end
            end
            task.wait(0.25)
        end
    end)

    -- Outbound: __namecall hook for FireServer / InvokeServer (wrapped in pcall so oldNamecall always runs)
    if hasNamecallHook then
        pcall(function()
            oldNamecall = hookmetamethod(game, "__namecall", wrapC(function(self, ...)
                if capturing then
                    pcall(function(...)
                        local fromExec = isCaller()
                        if CAPTURE_ALL or not fromExec then
                            local method = getnamecallmethod()
                            if method == "FireServer" or method == "InvokeServer" then
                                if typeof(self) == "Instance"
                                    and (self:IsA("RemoteEvent") or self:IsA("UnreliableRemoteEvent") or self:IsA("RemoteFunction"))
                                then
                                    local args = { ... }
                                    local serArgs = {}
                                    for idx = 1, math.min(#args, 12) do
                                        serArgs[idx] = serializeValue(args[idx], 0)
                                    end
                                    local okFn, fn = pcall(self.GetFullName, self)
                                    local callerScript = nil
                                    pcall(function()
                                        local cs = getCaller()
                                        if cs then callerScript = cs:GetFullName() end
                                    end)
                                    pushLog({
                                        dir = "OUT",
                                        fromExecutor = fromExec,
                                        method = method,
                                        class = self.ClassName,
                                        remote = okFn and fn or self.Name,
                                        caller = callerScript,
                                        args = serArgs
                                    })
                                end
                            end
                        end
                    end, ...)
                end
                return oldNamecall(self, ...)
            end))
        end)
    end

    -- Inbound: passive OnClientEvent listeners on discovered RemoteEvents
    for _, rem in ipairs(hookableEvents) do
        pcall(function()
            local conn = rem.OnClientEvent:Connect(function(...)
                if not capturing then return end
                local args = { ... }
                local serArgs = {}
                for idx = 1, math.min(#args, 12) do
                    serArgs[idx] = serializeValue(args[idx], 0)
                end
                local okFn, fn = pcall(rem.GetFullName, rem)
                pushLog({
                    dir = "IN",
                    method = "OnClientEvent",
                    class = rem.ClassName,
                    remote = okFn and fn or rem.Name,
                    args = serArgs
                })
            end)
            table.insert(inboundConns, conn)
        end)
    end
end

local function detachHooks()
    capturing = false
    for _, c in ipairs(inboundConns) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(inboundConns)
    if oldNamecall and type(hookmetamethod) == "function" then
        pcall(function() hookmetamethod(game, "__namecall", oldNamecall) end)
        oldNamecall = nil
    end
end

if CONTINUOUS then
    sendDump(false)
    attachHooks()
    local lastSentCount = #liveTraffic

    _G.AUTODUMP_STOP = function()
        if not capturing then return end
        detachHooks()
        if #liveTraffic > lastSentCount then
            sendDump(true)
        end
        _G.AUTODUMP_STOP = nil
        notify("AutoDump Stopped", string.format("🛑 หยุดดักจับแล้ว (รวม %d events)", #liveTraffic), 6)
    end

    notify(
        "AutoDump Continuous",
        string.format("🎯 ดักจับต่อเนื่องเปิดแล้ว (ส่งทุก %d วิ | CaptureAll:%s)\nรัน _G.AUTODUMP_STOP() เพื่อหยุด", FLUSH_INTERVAL, tostring(CAPTURE_ALL)),
        8
    )

    task.spawn(function()
        while capturing do
            task.wait(FLUSH_INTERVAL)
            if not capturing then break end
            if #liveTraffic > lastSentCount then
                lastSentCount = #liveTraffic
                sendDump(true)
            end
        end
    end)
elseif BURST_SECONDS > 0 then
    attachHooks()
    notify("AutoDump Burst", string.format("🎯 กำลังดักจับ Remote สด %.0f วิ — ลองกดขุด/ขาย/ตกปลา...", BURST_SECONDS), BURST_SECONDS)
    task.wait(BURST_SECONDS)
    detachHooks()
    sendDump(false)
else
    sendDump(false)
end
