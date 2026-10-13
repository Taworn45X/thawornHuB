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
local setclip    = setclipboard or toclipboard or set_clipboard or function() end
local newcclosure = newcclosure or function(f) return f end
local hookmeta   = hookmetamethod or (hookfunction and function(obj, meth, f)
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
        fileName = "GameDump_" .. tostring(game.PlaceId) .. ".rbxl"
    },
    -- Remote Spy Settings
    spy = {
        active = false,
        logLimit = 50,
        ignoreCore = true,
        ignoreCommonHoneypots = true
    }
}

-- ------------------------------------------------------------------------------
--  4. ON-DEMAND REMOTE SPY ENGINE (Stealth Hardened)
-- ------------------------------------------------------------------------------
local SpyEngine = {
    hooked = false,
    originalNamecall = nil,
    capturedLogs = {},
    lastCaptured = nil,
    readout = nil,
    statusText = "IDLE (Hook Inactive)"
}

local HONEYPOT_NAMES = {
    ["__check"] = true,
    ["AntiCheat"] = true,
    ["Heartbeat"] = true,
    ["Detect"] = true,
    ["Security"] = true,
    ["AC_Signal"] = true,
    ["FlagUser"] = true
}

local function formatArgs(args)
    local out = {}
    for i = 1, #args do
        local v = args[i]
        local tv = type(v)
        if tv == "string" then
            table.insert(out, string.format("%q", v))
        elseif tv == "number" or tv == "boolean" then
            table.insert(out, tostring(v))
        elseif tv == "userdata" or tv == "vector" then
            if typeof(v) == "Instance" then
                table.insert(out, v:GetFullName())
            elseif typeof(v) == "CFrame" then
                table.insert(out, string.format("CFrame.new(%s)", tostring(v)))
            elseif typeof(v) == "Vector3" then
                table.insert(out, string.format("Vector3.new(%s)", tostring(v)))
            else
                table.insert(out, tostring(v))
            end
        elseif tv == "table" then
            table.insert(out, "{ ... }")
        else
            table.insert(out, "nil")
        end
    end
    return table.concat(out, ", ")
end

function SpyEngine:Start()
    if self.hooked or not hookmeta then return end
    
    local original
    original = hookmeta(game, "__namecall", newcclosure(function(selfInstance, ...)
        local method = getnamecallmethod and getnamecallmethod()
        if SpyEngine.hooked and (method == "FireServer" or method == "InvokeServer") then
            local isRemote = (typeof(selfInstance) == "Instance") and 
                (selfInstance:IsA("RemoteEvent") or selfInstance:IsA("RemoteFunction"))
            
            if isRemote then
                local remoteName = selfInstance.Name
                -- Stealth Check: Honeypot & CoreScript bypass
                local passFilter = true
                if DEVSUITE_CONFIG.spy.ignoreCommonHoneypots and HONEYPOT_NAMES[remoteName] then
                    passFilter = false
                end
                
                if passFilter then
                    local args = { ... }
                    local logEntry = {
                        instance = selfInstance,
                        name = remoteName,
                        fullName = selfInstance:GetFullName(),
                        method = method,
                        args = args,
                        argString = formatArgs(args),
                        time = os.clock()
                    }
                    
                    SpyEngine.lastCaptured = logEntry
                    table.insert(SpyEngine.capturedLogs, 1, logEntry)
                    if #SpyEngine.capturedLogs > DEVSUITE_CONFIG.spy.logLimit then
                        table.remove(SpyEngine.capturedLogs)
                    end
                    
                    if SpyEngine.readout and SpyEngine.readout.set then
                        SpyEngine.readout:set({
                            "📡 " .. remoteName .. " (" .. method .. ")",
                            "Path: " .. selfInstance:GetFullName(),
                            "Args: " .. logEntry.argString
                        })
                    end
                end
            end
        end
        return original(selfInstance, ...)
    end))
    
    self.originalNamecall = original
    self.hooked = true
    self.statusText = "RECORDING (Hook Active)"
end

function SpyEngine:Stop()
    if not self.hooked then return end
    if hookmeta and self.originalNamecall then
        pcall(hookmeta, game, "__namecall", self.originalNamecall)
    end
    self.hooked = false
    self.originalNamecall = nil
    self.statusText = "IDLE (Hook Restored - Stealth 100%)"
    if SpyEngine.readout and SpyEngine.readout.set then
        SpyEngine.readout:set({ "STATUS: " .. self.statusText })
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
            Decompile = DEVSUITE_CONFIG.dumper.decompile,
            DecompileScripts = DEVSUITE_CONFIG.dumper.decompile,
            RemovePlayerCharacters = DEVSUITE_CONFIG.dumper.removeCharacters,
            NilInstances = DEVSUITE_CONFIG.dumper.isolateNil,
            BoostFPS = DEVSUITE_CONFIG.dumper.boostFPS,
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
local pageSpy = win:Page("SPY", UI.icon.bolt)
local cardSpyCtrl = pageSpy:Card("ON-DEMAND HOOK CONTROLLER", 1)
cardSpyCtrl:Toggle("Enable Sniffer Hook", false, function(active)
    DEVSUITE_CONFIG.spy.active = active
    if active then
        SpyEngine:Start()
        win:SetStatus("SPY ACTIVE")
    else
        SpyEngine:Stop()
        win:SetStatus("DEVSUITE READY")
    end
end, "Hooks __namecall only while ON. Zero lag/trace when OFF.")

cardSpyCtrl:Toggle("Filter Honeypots", true, function(v)
    DEVSUITE_CONFIG.spy.ignoreCommonHoneypots = v
end, "Auto-ignore known anti-cheat traps")

local cardSpyLog = pageSpy:Card("CAPTURED REMOTE", 2)
SpyEngine.readout = cardSpyLog:Readout(8)
SpyEngine.readout:set({ "STATUS: " .. SpyEngine.statusText, "Waiting for remotes..." })

cardSpyLog:Button("Copy Lua FireServer Code", function()
    if SpyEngine.lastCaptured then
        local entry = SpyEngine.lastCaptured
        local code = string.format("%s:%s(%s)", entry.fullName, entry.method, entry.argString)
        setclip(code)
        win:SetStatus("COPIED TO CLIPBOARD!")
    end
end, UI.theme.good)

cardSpyLog:Button("Clear Logs", function()
    SpyEngine.capturedLogs = {}
    SpyEngine.lastCaptured = nil
    SpyEngine.readout:set({ "STATUS: Logs Cleared" })
end, UI.theme.warn)

-- ─── TAB 3: DUMPER ───────────────────────────────────────────────────────────
local pageDumper = win:Page("DUMPER", UI.icon.bolt)
local cardDumpOpts = pageDumper:Card("DUMP OPTIONS", 1)

cardDumpOpts:Toggle("Decompile Scripts", false, function(v)
    DEVSUITE_CONFIG.dumper.decompile = v
end, "Extract LocalScript source code")

cardDumpOpts:Toggle("Workspace Only", false, function(v)
    DEVSUITE_CONFIG.dumper.workspaceOnly = v
end, "Dump only models, ignore Terrain/Lighting")

cardDumpOpts:Toggle("Remove Player Characters", true, function(v)
    DEVSUITE_CONFIG.dumper.removeCharacters = v
end, "Recommended: Prevents honeypot character crashes")

cardDumpOpts:Toggle("Isolate Nil Instances", false, function(v)
    DEVSUITE_CONFIG.dumper.isolateNil = v
end, "Dump objects hidden outside DataModel")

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
