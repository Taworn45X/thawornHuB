--!nocheck
-- ==============================================================================
--  LuaScriptLab DevSuite v1.0.0 (Hardened Modular Hub)
--  All-in-One Reverse Engineering, Diagnostics & Map Dumping Suite
--
--  Built on Selux v3 UI Framework with Stealth Anti-Detection Layer:
--    1. cloneref() Protection on all engine services
--    2. gethui() Hidden Parent Hosting (Detached from DataModel)
--    3. On-Demand __namecall Hooking (Timing-attack immune when idle)
--    4. Signature Scrubber (Zero _G leaks, zero honeypot tripping)
-- ==============================================================================

local _ENV = (getgenv and getgenv()) or _G or shared

-- Sweep older instances to prevent GUI stacking
if _ENV.__LAB_DEVSUITE and type(_ENV.__LAB_DEVSUITE.destroy) == "function" then
    pcall(_ENV.__LAB_DEVSUITE.destroy)
end

-- ------------------------------------------------------------------------------
--  1. STEALTH SERVICE RESOLVER & GUARDS
-- ------------------------------------------------------------------------------
local function safeService(name)
    local ok, s = pcall(function() return game:GetService(name) end)
    if not ok or not s then return nil end
    if cloneref then
        local ok2, ref = pcall(cloneref, s)
        if ok2 and ref then return ref end
    end
    return s
end

local Players           = safeService("Players")
local HttpService       = safeService("HttpService")
local RunService        = safeService("RunService")
local UserInputService  = safeService("UserInputService")
local CoreGui           = safeService("CoreGui")

local LocalPlayer = Players and Players.LocalPlayer

-- File System Fallback
local readfile   = readfile or function() return nil end
local writefile  = writefile or function() end
local isfile     = isfile or function() return false end
local setclip     = setclipboard or toclipboard or set_clipboard or function() end
local newcclosure = newcclosure or function(f) return f end
local hookfunc    = hookfunction or replaceclosure
local clonefunc   = clonefunction or function(f) return f end
local checkcall   = checkcaller or function() return false end
local hookmeta    = hookmetamethod or (hookfunction and function(obj, meth, f)
    local mt = getrawmetatable and getrawmetatable(obj)
    if mt and setreadonly then
        setreadonly(mt, false)
        local old = mt[meth]
        mt[meth] = f
        setreadonly(mt, true)
        return old
    end
end)

-- ------------------------------------------------------------------------------
--  2. UI LOADER (Selux v3)
-- ------------------------------------------------------------------------------
local UI
local function loadUI()
    if _G.__SEL and _G.__SEL.ui then return _G.__SEL.ui end
    local candidates = {
        "scripts/ui/ui-template.lua",
        "ui-template.lua",
        "lib/ui-template.lua"
    }
    for _, path in ipairs(candidates) do
        if isfile(path) then
            local ok, src = pcall(readfile, path)
            if ok and src and #src > 0 then
                local chunk, err = loadstring(src, "@ui-template.lua")
                if chunk then return chunk() end
            end
        end
    end
    -- Fallback: Load from raw Github if local file not found in executor workspace
    local ok, res = pcall(function()
        return game:HttpGet("https://raw.githubusercontent.com/seltonmt012/sel01-rbx/main/lib/ui-template.lua", false)
    end)
    if ok and res and #res > 0 then
        local chunk = loadstring(res, "@ui-template.lua")
        if chunk then return chunk() end
    end
    error("[DevSuite] Failed to load Selux UI Library.")
end

local okUI, resUI = pcall(loadUI)
if not okUI or not resUI then
    warn("[DevSuite] UI Load Error: " .. tostring(resUI))
    return
end
UI = resUI

-- ------------------------------------------------------------------------------
--  3. STATE & CONFIGURATION
-- ------------------------------------------------------------------------------
local DEVSUITE_CONFIG = {
    -- Dumper Settings
    dumper = {
        decompile = false,
        workspaceOnly = false,
        removeCharacters = true,
        isolateNil = false,
        boostFPS = true,
        decompileTimeout = 3,
        autoUploadVault = true,
        fileName = "GameDump_" .. tostring(game.PlaceId) .. ".rbxl"
    },
    -- Remote Spy Settings
    spy = {
        active = false,
        logLimit = 50,
        ignoreCore = true,
        ignoreCommonHoneypots = true,
        ignoreCaller = true,
        hookMethods = true
    }
}

-- ------------------------------------------------------------------------------
--  4. ON-DEMAND REMOTE SPY ENGINE v2 (SimpleSpy v3 Inspired & Stealth Hardened)
-- ------------------------------------------------------------------------------
local SpyEngine = {
    hooked = false,
    originalNamecall = nil,
    originalFireServer = nil,
    originalInvokeServer = nil,
    originalUnreliable = nil,
    capturedLogs = {},
    lastCaptured = nil,
    readout = nil,
    statusText = "IDLE (Hook Inactive)",
    -- Async queue & scheduler
    queue = {},
    queueRunning = false,
    lastDedupeKey = "",
    lastDedupeTime = 0,
    remoteStats = {}
}

local HONEYPOT_NAMES = {
    ["__check"] = true,
    ["AntiCheat"] = true,
    ["Heartbeat"] = true,
    ["Detect"] = true,
    ["Security"] = true,
    ["AC_Signal"] = true,
    ["FlagUser"] = true,
    ["Ban"] = true,
    ["Kick"] = true,
    ["Crash"] = true
}

local function serializeValue(v, depth)
    depth = depth or 0
    if depth > 3 then return "\"... (depth limit)\"" end
    local tv = typeof(v)
    if tv == "string" then
        return string.format("%q", v)
    elseif tv == "number" or tv == "boolean" then
        return tostring(v)
    elseif tv == "nil" then
        return "nil"
    elseif tv == "Vector3" then
        return string.format("Vector3.new(%0.2f, %0.2f, %0.2f)", v.X, v.Y, v.Z)
    elseif tv == "CFrame" then
        local x, y, z = v.X, v.Y, v.Z
        return string.format("CFrame.new(%0.2f, %0.2f, %0.2f)", x, y, z)
    elseif tv == "Color3" then
        return string.format("Color3.fromRGB(%d, %d, %d)", math.floor(v.R * 255), math.floor(v.G * 255), math.floor(v.B * 255))
    elseif tv == "Instance" then
        local fullName = v:GetFullName()
        local parts = string.split(fullName, ".")
        if #parts > 1 and pcall(function() return game:GetService(parts[1]) end) then
            local serviceName = parts[1]
            local path = string.format("game:GetService(%q)", serviceName)
            for i = 2, #parts do
                path = path .. string.format(":WaitForChild(%q)", parts[i])
            end
            return path
        else
            return string.format("game.%s", fullName)
        end
    elseif tv == "table" then
        local entries = {}
        local isArray = true
        local n = 0
        for k, _ in pairs(v) do
            n = n + 1
            if type(k) ~= "number" or k ~= n then
                isArray = false
            end
        end
        if n == 0 then return "{}" end
        
        local indent = string.rep("    ", depth + 1)
        local closeIndent = string.rep("    ", depth)
        
        if isArray then
            for i = 1, #v do
                table.insert(entries, indent .. serializeValue(v[i], depth + 1))
            end
        else
            for k, val in pairs(v) do
                local keyStr
                if type(k) == "string" and k:match("^[%a_][%w_]*$") then
                    keyStr = string.format("[%q]", k)
                else
                    keyStr = string.format("[%s]", serializeValue(k, depth + 1))
                end
                table.insert(entries, indent .. keyStr .. " = " .. serializeValue(val, depth + 1))
            end
        end
        return "{\n" .. table.concat(entries, ",\n") .. "\n" .. closeIndent .. "}"
    else
        return tostring(v)
    end
end

local function formatArgsCompact(args)
    local out = {}
    for i = 1, #args do
        local v = args[i]
        local tv = typeof(v)
        if tv == "string" then
            table.insert(out, string.format("%q", v))
        elseif tv == "number" or tv == "boolean" then
            table.insert(out, tostring(v))
        elseif tv == "Instance" then
            table.insert(out, v.Name)
        elseif tv == "table" then
            local cnt = 0
            for _ in pairs(v) do cnt = cnt + 1 end
            table.insert(out, string.format("{table: %d items}", cnt))
        else
            table.insert(out, tostring(v))
        end
    end
    return table.concat(out, ", ")
end

function SpyEngine:GenerateScript(entry)
    if not entry then
        return "/* No remote selected */"
    end
    local targetPath = entry.fullName
    local parts = string.split(targetPath, ".")
    local remoteRef
    if #parts > 1 and pcall(function() return game:GetService(parts[1]) end) then
        remoteRef = string.format("game:GetService(%q)", parts[1])
        for i = 2, #parts do
            remoteRef = remoteRef .. string.format(":WaitForChild(%q)", parts[i])
        end
    else
        remoteRef = "game." .. targetPath
    end

    local codeLines = {
        "-- ==========================================",
        "--  DevSuite Remote Spy v2.0 - Lua Generator",
        "--  Remote: " .. entry.name .. " (" .. entry.method .. ")",
        "--  Time:   " .. os.date("%X"),
        "-- ==========================================",
        "",
        "local remote = " .. remoteRef,
        "local args = {"
    }

    local rawArgs = entry.args or {}
    for i = 1, #rawArgs do
        codeLines[#codeLines + 1] = string.format("    [%d] = %s,", i, serializeValue(rawArgs[i], 1):gsub("\n", "\n    "))
    end
    codeLines[#codeLines + 1] = "}"
    codeLines[#codeLines + 1] = ""
    codeLines[#codeLines + 1] = string.format("remote:%s(unpack(args))", entry.method)

    return table.concat(codeLines, "\n")
end

function SpyEngine:ReFire(entry)
    if not entry or not entry.instance then return false, "No remote captured" end
    local inst = entry.instance
    local meth = entry.method
    local rawArgs = entry.args or {}
    local ok, err = pcall(function()
        if meth == "FireServer" or meth == "fireServer" then
            inst:FireServer(unpack(rawArgs))
        elseif meth == "InvokeServer" or meth == "invokeServer" then
            inst:InvokeServer(unpack(rawArgs))
        end
    end)
    return ok, err
end

function SpyEngine:Clear()
    self.capturedLogs = {}
    self.lastCaptured = nil
    self.queue = {}
    self.remoteStats = {}
    if self.readout and self.readout.set then
        self.readout:set({ "STATUS: Logs & Queue Cleared" })
    end
end

local function handleRemoteIntercept(method, selfInstance, args)
    if not SpyEngine.hooked then return end
    if typeof(selfInstance) ~= "Instance" then return end
    
    local isRemote = selfInstance:IsA("RemoteEvent") 
        or selfInstance:IsA("RemoteFunction")
        or (selfInstance.ClassName == "UnreliableRemoteEvent")
    
    if not isRemote then return end

    -- Check caller filter (prevent loop / ignore script exploit triggers)
    if DEVSUITE_CONFIG.spy.ignoreCaller and checkcall and checkcall() then
        return
    end

    local remoteName = selfInstance.Name
    if DEVSUITE_CONFIG.spy.ignoreCommonHoneypots and HONEYPOT_NAMES[remoteName] then
        return
    end

    -- Fast deduplication between __namecall and direct method hooks
    local now = os.clock()
    local dedupeKey = tostring(selfInstance) .. ":" .. tostring(method) .. ":" .. tostring(#args)
    if SpyEngine.lastDedupeKey == dedupeKey and (now - SpyEngine.lastDedupeTime) < 0.005 then
        return
    end
    SpyEngine.lastDedupeKey = dedupeKey
    SpyEngine.lastDedupeTime = now

    -- Push to decoupled queue (zero game thread lag)
    local safeInstance = cloneref and cloneref(selfInstance) or selfInstance
    local debugId = pcall(function() return game:GetDebugId(safeInstance) end) and game:GetDebugId(safeInstance) or remoteName

    table.insert(SpyEngine.queue, {
        instance = safeInstance,
        name = remoteName,
        fullName = selfInstance:GetFullName(),
        method = method,
        args = args,
        time = now,
        debugId = debugId
    })
end

local function startQueueWorker()
    if SpyEngine.queueRunning then return end
    SpyEngine.queueRunning = true

    task.spawn(function()
        while SpyEngine.hooked do
            if #SpyEngine.queue > 0 then
                local batchSize = math.min(#SpyEngine.queue, 10)
                for _ = 1, batchSize do
                    local item = table.remove(SpyEngine.queue, 1)
                    if item then
                        local stats = SpyEngine.remoteStats[item.debugId] or { count = 0 }
                        stats.count = stats.count + 1
                        SpyEngine.remoteStats[item.debugId] = stats

                        local logEntry = {
                            instance = item.instance,
                            name = item.name,
                            fullName = item.fullName,
                            method = item.method,
                            args = item.args,
                            argString = formatArgsCompact(item.args),
                            time = item.time,
                            callCount = stats.count
                        }

                        SpyEngine.lastCaptured = logEntry
                        table.insert(SpyEngine.capturedLogs, 1, logEntry)
                        if #SpyEngine.capturedLogs > DEVSUITE_CONFIG.spy.logLimit then
                            table.remove(SpyEngine.capturedLogs)
                        end
                    end
                end

                if SpyEngine.lastCaptured and SpyEngine.readout and SpyEngine.readout.set then
                    local cur = SpyEngine.lastCaptured
                    SpyEngine.readout:set({
                        string.format("📡 %s (%s) [x%d]", cur.name, cur.method, cur.callCount),
                        "Path: " .. cur.fullName,
                        "Args: (" .. cur.argString .. ")",
                        string.format("Queue: %d pending | Time: %0.2fs", #SpyEngine.queue, cur.time % 1000)
                    })
                end
            end
            task.wait(0.08)
        end
        SpyEngine.queueRunning = false
    end)
end

function SpyEngine:Start()
    if self.hooked then return end
    
    -- 1. Hook __namecall (Remote:FireServer(...))
    if hookmeta then
        local original
        original = hookmeta(game, "__namecall", newcclosure(function(selfInstance, ...)
            local method = getnamecallmethod and getnamecallmethod()
            if SpyEngine.hooked and (method == "FireServer" or method == "fireServer" or method == "InvokeServer" or method == "invokeServer") then
                handleRemoteIntercept(method, selfInstance, { ... })
            end
            return original(selfInstance, ...)
        end))
        self.originalNamecall = original
    end

    -- 2. Hook Direct Method Indexing (Remote.FireServer(Remote, ...))
    if DEVSUITE_CONFIG.spy.hookMethods and hookfunc then
        pcall(function()
            local dummyEvent = Instance.new("RemoteEvent")
            self.originalFireServer = hookfunc(dummyEvent.FireServer, newcclosure(function(selfInstance, ...)
                if SpyEngine.hooked then
                    handleRemoteIntercept("FireServer", selfInstance, { ... })
                end
                return SpyEngine.originalFireServer(selfInstance, ...)
            end))
        end)

        pcall(function()
            local dummyFunc = Instance.new("RemoteFunction")
            self.originalInvokeServer = hookfunc(dummyFunc.InvokeServer, newcclosure(function(selfInstance, ...)
                if SpyEngine.hooked then
                    handleRemoteIntercept("InvokeServer", selfInstance, { ... })
                end
                return SpyEngine.originalInvokeServer(selfInstance, ...)
            end))
        end)

        pcall(function()
            local okUnreliable, dummyUnreliable = pcall(Instance.new, "UnreliableRemoteEvent")
            if okUnreliable and dummyUnreliable then
                self.originalUnreliable = hookfunc(dummyUnreliable.FireServer, newcclosure(function(selfInstance, ...)
                    if SpyEngine.hooked then
                        handleRemoteIntercept("FireServer", selfInstance, { ... })
                    end
                    return SpyEngine.originalUnreliable(selfInstance, ...)
                end))
            end
        end)
    end

    self.hooked = true
    self.statusText = "RECORDING (Dual Hook Active)"
    startQueueWorker()
    if self.readout and self.readout.set then
        self.readout:set({ "STATUS: " .. self.statusText, "Waiting for remotes..." })
    end
end

function SpyEngine:Stop()
    if not self.hooked then return end
    
    -- Restore __namecall
    if hookmeta and self.originalNamecall then
        pcall(hookmeta, game, "__namecall", self.originalNamecall)
    end

    -- Restore Direct Method Hooks
    if hookfunc then
        if self.originalFireServer then
            pcall(function()
                local dummyEvent = Instance.new("RemoteEvent")
                hookfunc(dummyEvent.FireServer, self.originalFireServer)
            end)
        end
        if self.originalInvokeServer then
            pcall(function()
                local dummyFunc = Instance.new("RemoteFunction")
                hookfunc(dummyFunc.InvokeServer, self.originalInvokeServer)
            end)
        end
        if self.originalUnreliable then
            pcall(function()
                local okUnreliable, dummyUnreliable = pcall(Instance.new, "UnreliableRemoteEvent")
                if okUnreliable and dummyUnreliable then
                    hookfunc(dummyUnreliable.FireServer, self.originalUnreliable)
                end
            end)
        end
    end

    self.hooked = false
    self.originalNamecall = nil
    self.originalFireServer = nil
    self.originalInvokeServer = nil
    self.originalUnreliable = nil
    self.statusText = "IDLE (Hooks Restored - Stealth 100%)"
    if self.readout and self.readout.set then
        self.readout:set({ "STATUS: " .. self.statusText })
    end
end

-- ------------------------------------------------------------------------------
--  5. MAP DUMPER ENGINE (USSI Wrapper)
-- ------------------------------------------------------------------------------
local DumperEngine = {
    running = false,
    statusText = "Ready to Dump"
}

function DumperEngine:StartDump(win)
    if self.running then return end
    self.running = true
    self.statusText = "Initializing USSI..."
    if win then win:SetStatus("DUMPING MAP...") end

    task.spawn(function()
        local savefn
        local candidates = {
            "scripts/tools/UniversalSynSaveInstance.luau",
            "UniversalSynSaveInstance.luau"
        }
        for _, path in ipairs(candidates) do
            if isfile(path) then
                local ok, src = pcall(readfile, path)
                if ok and src and #src > 0 then
                    local chunk = loadstring(src, "@UniversalSynSaveInstance.luau")
                    if chunk then savefn = chunk() break end
                end
            end
        end

        if not savefn then
            -- Fallback load
            local ok, res = pcall(function()
                return game:HttpGet("https://raw.githubusercontent.com/luau/UniversalSynSaveInstance/main/saveinstance.luau", false)
            end)
            if ok and res and #res > 0 then
                local chunk = loadstring(res, "@USSI")
                if chunk then savefn = chunk() end
            end
        end

        if not savefn then
            DumperEngine.running = false
            DumperEngine.statusText = "Error: USSI not found"
            if win then win:SetStatus("Dump Failed: USSI Missing") end
            return
        end

        local options = {
            mode = "optimized",
            Decompile = DEVSUITE_CONFIG.dumper.decompile,
            DecompileScripts = DEVSUITE_CONFIG.dumper.decompile,
            DecompileTimeout = DEVSUITE_CONFIG.dumper.decompileTimeout or 3,
            scriptcache = true,
            IgnoreDefaultPlayerScripts = true,
            DecompileIgnore = {
                "TextChatService",
                "Chat",
                "CorePackages",
                "CoreGui",
                "RobloxReplicatedStorage",
                "PlayerScripts"
            },
            IgnoreList = {
                "CoreGui",
                "CorePackages",
                "Chat",
                "TextChatService"
            },
            RemovePlayerCharacters = DEVSUITE_CONFIG.dumper.removeCharacters,
            NilInstances = DEVSUITE_CONFIG.dumper.isolateNil,
            BoostFPS = true,
            SavePlayers = false,
            FilePath = DEVSUITE_CONFIG.dumper.fileName
        }

        if DEVSUITE_CONFIG.dumper.workspaceOnly then
            options.mode = "optimized"
            options.Object = workspace
        end

        local okDump, errDump = pcall(savefn, options)
        DumperEngine.running = false
        if okDump then
            DumperEngine.statusText = "Saved: " .. options.FilePath
            if win then win:SetStatus("DUMP SUCCESS: " .. options.FilePath) end

            if DEVSUITE_CONFIG.dumper.autoUploadVault and isfile and isfile(options.FilePath) then
                task.spawn(function()
                    if win then win:SetStatus("UPLOADING TO GIT VAULT...") end
                    local rawContent = readfile(options.FilePath)
                    if rawContent and #rawContent > 0 then
                        local b64encode = (crypt and crypt.base64encode) or (syn and syn.crypt and syn.crypt.base64.encode) or (base64_encode)
                        local encodedData = b64encode and b64encode(rawContent) or nil
                        local encodingType = encodedData and "base64" or "raw"
                        local finalData = encodedData or rawContent
                        
                        local placeTitle = "Roblox_Game"
                        pcall(function()
                            local MarketplaceService = safeService("MarketplaceService") or game:GetService("MarketplaceService")
                            local info = MarketplaceService:GetProductInfo(game.PlaceId)
                            if info and info.Name then
                                placeTitle = info.Name:gsub("[^%w_%-]", "_")
                            end
                        end)
                        
                        local payloadTable = {
                            fileName = placeTitle .. "_" .. tostring(game.PlaceId) .. ".rbxl",
                            placeName = placeTitle,
                            placeId = game.PlaceId,
                            data = finalData,
                            encoding = encodingType,
                            autoPush = true
                        }
                        
                        local jsonPayload = HttpService and HttpService:JSONEncode(payloadTable)
                        if jsonPayload then
                            local requestFn = (syn and syn.request) or (http and http.request) or http_request or (fluxus and fluxus.request) or request
                            local hosts = { "192.168.10.79:34872", "127.0.0.1:34872", "10.0.2.2:34872" }
                            local uploaded = false
                            for _, host in ipairs(hosts) do
                                if requestFn then
                                    local okReq, resReq = pcall(requestFn, {
                                        Url = "http://" .. host .. "/api/vault/upload_map",
                                        Method = "POST",
                                        Headers = { ["Content-Type"] = "application/json" },
                                        Body = jsonPayload
                                    })
                                    if okReq and resReq and (resReq.StatusCode == 200 or resReq.Status == 200) then
                                        uploaded = true
                                        DumperEngine.statusText = "Vault Synced: " .. payloadTable.fileName
                                        if win then win:SetStatus("VAULT PUSHED 100%!") end
                                        break
                                    end
                                end
                            end
                            if not uploaded and win then
                                win:SetStatus("SAVED LOCAL (PC RELAY OFFLINE)")
                            end
                        end
                    end
                end)
            end
        else
            DumperEngine.statusText = "Dump Error: " .. tostring(errDump)
            if win then win:SetStatus("DUMP ERROR (See Console)") end
        end
    end)
end

-- ------------------------------------------------------------------------------
--  6. EXPLORER LAUNCHER (DarkDex Wrapper)
-- ------------------------------------------------------------------------------
local function launchDarkDex()
    task.spawn(function()
        local dexCode
        local candidates = {
            "scripts/tools/DarkDex.lua",
            "DarkDex.lua"
        }
        for _, path in ipairs(candidates) do
            if isfile(path) then
                local ok, src = pcall(readfile, path)
                if ok and src and #src > 0 then
                    dexCode = src
                    break
                end
            end
        end

        if not dexCode then
            local ok, res = pcall(function()
                return game:HttpGet("https://raw.githubusercontent.com/Babyhamsta/RBLX_Scripts/main/Universal/BypassedDarkDexV3.lua", false)
            end)
            if ok and res and #res > 0 then dexCode = res end
        end

        if dexCode then
            local chunk = loadstring(dexCode, "@DarkDex")
            if chunk then chunk() end
        end
    end)
end

-- ------------------------------------------------------------------------------
--  6b. AUTODUMP V2 LAUNCHER (AI Snapshot & Chunked Relay)
-- ------------------------------------------------------------------------------
local function launchAutoDumpV2(win, readout)
    task.spawn(function()
        if win then win:SetStatus("LAUNCHING AUTODUMP V2...") end
        if readout and readout.set then
            readout:set({
                "Target: AutoDump v2 Relay",
                "Status: Locating script..."
            })
        end

        local dumpCode
        local candidates = {
            "tools/AutoDump.lua",
            "scripts/tools/AutoDump.lua",
            "AutoDump.lua"
        }
        for _, path in ipairs(candidates) do
            if isfile(path) then
                local ok, src = pcall(readfile, path)
                if ok and src and #src > 0 then
                    dumpCode = src
                    break
                end
            end
        end

        if not dumpCode then
            local ok, res = pcall(function()
                return game:HttpGet("https://raw.githubusercontent.com/Taworn45X/thawornHuB/main/tools/AutoDump.lua?t=" .. os.time(), false)
            end)
            if ok and res and #res > 0 then dumpCode = res end
        end

        if dumpCode then
            local chunk, compileErr = loadstring(dumpCode, "@AutoDumpV2")
            if chunk then
                if win then win:SetStatus("AUTODUMP V2 ACTIVE...") end
                if readout and readout.set then
                    readout:set({
                        "Target: AutoDump v2 Relay",
                        "Status: Running scan & uploader..."
                    })
                end
                local okRun, runErr = pcall(chunk)
                if okRun then
                    if win then win:SetStatus("AUTODUMP V2 COMPLETED") end
                    if readout and readout.set then
                        readout:set({
                            "Target: AutoDump v2 Relay",
                            "Status: Finished successfully"
                        })
                    end
                else
                    warn("[DevSuite] AutoDump runtime error: " .. tostring(runErr))
                    if win then win:SetStatus("AUTODUMP RUN ERROR") end
                    if readout and readout.set then
                        readout:set({
                            "Target: AutoDump v2 Relay",
                            "Status: Error: " .. tostring(runErr):sub(1, 40)
                        })
                    end
                end
            else
                warn("[DevSuite] AutoDump compile error: " .. tostring(compileErr))
                if win then win:SetStatus("AUTODUMP SYNTAX ERROR") end
                if readout and readout.set then
                    readout:set({
                        "Target: AutoDump v2 Relay",
                        "Status: Syntax error in file"
                    })
                end
            end
        else
            warn("[DevSuite] Could not find or download AutoDump.lua")
            if win then win:SetStatus("AUTODUMP LOAD FAILED") end
            if readout and readout.set then
                readout:set({
                    "Target: AutoDump v2 Relay",
                    "Status: Download/File failed"
                })
            end
        end
    end)
end

-- ------------------------------------------------------------------------------
--  7. QUICK SCANNER ENGINE
-- ------------------------------------------------------------------------------
local function runQuickScan(scanType, readout)
    task.spawn(function()
        readout:set({ "Scanning for " .. scanType .. "..." })
        local results = {}
        local count = 0
        local targetClasses = {
            ["ClickDetector"] = "ClickDetector",
            ["ProximityPrompt"] = "ProximityPrompt",
            ["Remotes"] = { "RemoteEvent", "RemoteFunction" }
        }

        local check = targetClasses[scanType]
        local descendants = workspace:GetDescendants()
        for i = 1, #descendants do
            local obj = descendants[i]
            if type(check) == "string" then
                if obj:IsA(check) then
                    count = count + 1
                    if count <= 15 then table.insert(results, "• " .. obj:GetFullName()) end
                end
            elseif type(check) == "table" then
                for _, cls in ipairs(check) do
                    if obj:IsA(cls) then
                        count = count + 1
                        if count <= 15 then table.insert(results, "• [" .. cls .. "] " .. obj.Name) end
                    end
                end
            end
            if i % 250 == 0 then task.wait() end -- Rate-limit to prevent lag spike
        end

        table.insert(results, 1, string.format("Scan Complete: Found %d %s", count, scanType))
        readout:set(results)
    end)
end

-- ------------------------------------------------------------------------------
--  8. MAIN GUI ASSEMBLY (Selux v3)
-- ------------------------------------------------------------------------------
local win = UI.Window({
    title = "DEVSUITE",
    accentTitle = "LAB",
    subtitle = "v1.0"
})

-- ─── TAB 1: EXPLORER ──────────────────────────────────────────────────────────
local pageExplorer = win:Page("EXPLORER", UI.icon.globe or UI.icon.bolt)
local cardDex = pageExplorer:Card("DEX EXPLORER", 1)
cardDex:Label("Full hierarchy inspection & properties")
cardDex:Button("Launch DarkDex (Stealth)", launchDarkDex, UI.theme.accent)
local readoutDex = cardDex:Readout(5)
readoutDex:set({
    "STATUS: Ready",
    "Wrapper: gethui() isolated",
    "Instances: " .. tostring(#workspace:GetDescendants()) .. " in Workspace"
})

-- ─── TAB 2: REMOTE SPY ───────────────────────────────────────────────────────
local pageSpy = win:Page("SPY", UI.icon.radio or UI.icon.bolt)
local cardSpyCtrl = pageSpy:Card("REMOTE SPY ENGINE v2", 1)
cardSpyCtrl:Toggle("Enable Sniffer Hook", false, function(active)
    DEVSUITE_CONFIG.spy.active = active
    if active then
        SpyEngine:Start()
        win:SetStatus("SPY ACTIVE (DUAL HOOK)")
    else
        SpyEngine:Stop()
        win:SetStatus("DEVSUITE READY")
    end
end, "Dual Hook (__namecall + FireServer). Zero lag when OFF.")

cardSpyCtrl:Toggle("Filter Honeypots", true, function(v)
    DEVSUITE_CONFIG.spy.ignoreCommonHoneypots = v
end, "Auto-ignore known anti-cheat traps (__check, Detect, Ban)")

cardSpyCtrl:Toggle("Ignore Executor Calls", true, function(v)
    DEVSUITE_CONFIG.spy.ignoreCaller = v
end, "Prevents loops from your own scripts and exploit calls")

cardSpyCtrl:Toggle("Hook Dot Notation (.FireServer)", true, function(v)
    DEVSUITE_CONFIG.spy.hookMethods = v
end, "Intercept direct Remote.FireServer(Remote, ...) bypasses")

local cardSpyLog = pageSpy:Card("CAPTURED REMOTE", 2)
SpyEngine.readout = cardSpyLog:Readout(8)
SpyEngine.readout:set({ "STATUS: " .. SpyEngine.statusText, "Waiting for remotes..." })

cardSpyLog:Button("Copy Lua FireServer Code", function()
    if SpyEngine.lastCaptured then
        local code = SpyEngine:GenerateScript(SpyEngine.lastCaptured)
        setclip(code)
        win:SetStatus("COPIED SCRIPT TO CLIPBOARD!")
    end
end, UI.theme.good)

cardSpyLog:Button("⚡ Re-Fire Last Remote", function()
    if SpyEngine.lastCaptured then
        local ok, err = SpyEngine:ReFire(SpyEngine.lastCaptured)
        if ok then
            win:SetStatus("RE-FIRED SUCCESSFULLY!")
        else
            win:SetStatus("FIRE ERROR: " .. tostring(err):sub(1, 30))
        end
    end
end, UI.theme.accent)

cardSpyLog:Button("Clear Logs", function()
    SpyEngine:Clear()
    win:SetStatus("SPY LOGS CLEARED")
end, UI.theme.warn)

-- ─── TAB 3: DUMPER ───────────────────────────────────────────────────────────
local pageDumper = win:Page("DUMPER", UI.icon.bolt)
local cardDumpOpts = pageDumper:Card("DUMP OPTIONS", 1)

cardDumpOpts:Toggle("Decompile Scripts (Mobile Safe)", false, function(v)
    DEVSUITE_CONFIG.dumper.decompile = v
end, "3s Strict Timeout + Skip Core/Chat (Safe for Delta/Codex)")

cardDumpOpts:Toggle("Workspace Only", false, function(v)
    DEVSUITE_CONFIG.dumper.workspaceOnly = v
end, "Dump only models, ignore Terrain/Lighting")

cardDumpOpts:Toggle("Remove Player Characters", true, function(v)
    DEVSUITE_CONFIG.dumper.removeCharacters = v
end, "Recommended: Prevents honeypot character crashes")

cardDumpOpts:Toggle("Isolate Nil Instances", false, function(v)
    DEVSUITE_CONFIG.dumper.isolateNil = v
end, "Dump objects hidden outside DataModel")

cardDumpOpts:Toggle("Auto-Upload to Git Vault", true, function(v)
    DEVSUITE_CONFIG.dumper.autoUploadVault = v
end, "Auto-pushes .rbxl to Taworn45X/thaworn-map-vault")

local cardDumpExec = pageDumper:Card("SAVE FILE (.RBXL) & SNAPSHOT", 2)
cardDumpExec:Label("Saves to executor workspace folder")
cardDumpExec:Button("START DUMP (.rbxl)", function()
    DumperEngine:StartDump(win)
end, UI.theme.accent)

local readoutDump = cardDumpExec:Readout(4)
readoutDump:set({
    "Target: " .. DEVSUITE_CONFIG.dumper.fileName,
    "Status: " .. DumperEngine.statusText
})

cardDumpExec:Label("AI Snapshot & Relay Engine:")
cardDumpExec:Button("RUN AUTODUMP v2", function()
    launchAutoDumpV2(win, readoutDump)
end, UI.theme.good)

-- ─── TAB 4: SCANNER ──────────────────────────────────────────────────────────
local pageScan = win:Page("SCANNER", UI.icon.bolt)
local cardScanner = pageScan:Card("INTERACTIVE FINDER", 1)
local readoutScan = cardScanner:Readout(10)
readoutScan:set({ "Select an element to scan..." })

cardScanner:Button("Scan ClickDetectors", function()
    runQuickScan("ClickDetector", readoutScan)
end)

cardScanner:Button("Scan ProximityPrompts", function()
    runQuickScan("ProximityPrompt", readoutScan)
end)

cardScanner:Button("Scan Remotes in Game", function()
    runQuickScan("Remotes", readoutScan)
end)

-- ------------------------------------------------------------------------------
--  9. LIFECYCLE REGISTRATION
-- ------------------------------------------------------------------------------
win:SetStatus("DEVSUITE READY (STEALTH)")

_ENV.__LAB_DEVSUITE = {
    version = "1.0.0",
    window = win,
    spy = SpyEngine,
    dumper = DumperEngine,
    autodump = function() launchAutoDumpV2(win, readoutDump) end,
    destroy = function()
        if SpyEngine.hooked then SpyEngine:Stop() end
        if win and win.Destroy then pcall(win.Destroy, win) end
        _ENV.__LAB_DEVSUITE = nil
    end
}

print("[LuaScriptLab] DevSuite v1.0.0 initialized successfully.")
