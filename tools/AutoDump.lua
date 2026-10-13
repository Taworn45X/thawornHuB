--!nocheck
-- AutoDump v2.0.0: complete client-visible inventory, typed data, source manifest.
-- Unknown modules are never required; no game remotes are fired by this tool.
-- Server-only content and unstreamed regions remain outside client visibility.
local ENV = (getgenv and getgenv()) or _G
local Config = {
    AutoRun = true, Hosts = {"192.168.10.79", "100.108.155.36", "10.0.2.2", "127.0.0.1", "192.168.10.155"},
    Port = 34872, Folder = "thaworn_dumps", YieldEvery = 100,
    MaxNodes = 0, MaxCaptureSeconds = 0, DecompileTimeout = 5,
    ReadSources = true, SaveBytecode = true, IncludeNil = true,
    IncludeLoadedModules = true, IncludeScripts = true, SettleSeconds = 1,
    ChunkBytes = 131072, Retries = 3, ShowHUD = false,
    SchemaUrl = "https://raw.githubusercontent.com/Taworn45X/thawornHuB/main/tools/AutoDumpPropertySchema.json",
    ApiUrl = "https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/API-Dump.json",
}

for key, value in pairs(ENV.THAWORN_AUTODUMP_CONFIG or {}) do Config[key] = value end
local HttpService = game:GetService("HttpService")
local requestFn = (syn and syn.request) or (http and http.request) or http_request or request
local decompileFn = decompile or (syn and syn.decompile)
local bytecodeFn = getscriptbytecode
local BASE64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

-- Raw-byte encoding supports bytecode and chunks split inside UTF-8 characters.
local function base64(data)
    local out = {}
    for i = 1, #data, 3 do
        local a, b, c = data:byte(i, i + 2)
        b, c = b or 0, c or 0
        local n = a * 65536 + b * 256 + c
        local indices = {math.floor(n / 262144) % 64, math.floor(n / 4096) % 64, math.floor(n / 64) % 64, n % 64}
        for j = 1, 4 do
            out[#out + 1] = (j > #data - i + 2) and "=" or BASE64:sub(indices[j] + 1, indices[j] + 1)
        end
    end
    return table.concat(out)
end
local function adler32(data)
    local a, b = 1, 0
    for i = 1, #data do
        a = (a + data:byte(i)) % 65521
        b = (b + a) % 65521
        if i % 65536 == 0 then task.wait() end
    end
    return b * 65536 + a
end
local activeHUD = nil
local function createProgressHUD()
    if Config.ShowHUD == false then return nil end
    local hud = {active = false}
    pcall(function()
        local parent = (gethui and gethui())
        if not parent then
            local ok, core = pcall(game.GetService, game, "CoreGui")
            if ok and core then parent = core end
        end
        if not parent then
            local ok, plrs = pcall(game.GetService, game, "Players")
            local lp = ok and plrs and plrs.LocalPlayer
            if lp then parent = lp:FindFirstChild("PlayerGui") end
        end
        if not parent then return end

        local sg = Instance.new("ScreenGui")
        sg.Name = "ThawornAutoDumpHUD"
        sg.ResetOnSpawn = false
        pcall(function() sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling end)

        local frame = Instance.new("Frame")
        frame.Name = "Main"
        frame.AnchorPoint = Vector2.new(0.5, 0)
        frame.Position = UDim2.new(0.5, 0, 0, 18)
        frame.Size = UDim2.new(0, 310, 0, 72)
        frame.BackgroundColor3 = Color3.fromRGB(18, 16, 26)
        frame.BackgroundTransparency = 0.12
        frame.BorderSizePixel = 0
        frame.Parent = sg

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 10)
        corner.Parent = frame

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(168, 85, 247)
        stroke.Thickness = 1.2
        stroke.Transparency = 0.3
        stroke.Parent = frame

        local title = Instance.new("TextLabel")
        title.Name = "Title"
        title.Position = UDim2.new(0, 14, 0, 10)
        title.Size = UDim2.new(0, 130, 0, 16)
        title.BackgroundTransparency = 1
        title.Font = Enum.Font.GothamBold
        title.Text = "⚡ AutoDump v2"
        title.TextColor3 = Color3.fromRGB(216, 180, 254)
        title.TextSize = 13
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.Parent = frame

        local sub = Instance.new("TextLabel")
        sub.Name = "Sub"
        sub.Position = UDim2.new(1, -14, 0, 11)
        sub.AnchorPoint = Vector2.new(1, 0)
        sub.Size = UDim2.new(0, 150, 0, 14)
        sub.BackgroundTransparency = 1
        sub.Font = Enum.Font.Gotham
        sub.Text = "Starting..."
        sub.TextColor3 = Color3.fromRGB(156, 163, 175)
        sub.TextSize = 10
        sub.TextXAlignment = Enum.TextXAlignment.Right
        sub.Parent = frame

        local status = Instance.new("TextLabel")
        status.Name = "Status"
        status.Position = UDim2.new(0, 14, 0, 29)
        status.Size = UDim2.new(1, -28, 0, 15)
        status.BackgroundTransparency = 1
        status.Font = Enum.Font.GothamMedium
        status.Text = "Preparing capture..."
        status.TextColor3 = Color3.fromRGB(243, 244, 246)
        status.TextSize = 11
        status.TextXAlignment = Enum.TextXAlignment.Left
        status.Parent = frame

        local barBg = Instance.new("Frame")
        barBg.Name = "BarBg"
        barBg.Position = UDim2.new(0, 14, 0, 50)
        barBg.Size = UDim2.new(1, -28, 0, 6)
        barBg.BackgroundColor3 = Color3.fromRGB(35, 30, 50)
        barBg.BorderSizePixel = 0
        barBg.Parent = frame

        local barCorner = Instance.new("UICorner")
        barCorner.CornerRadius = UDim.new(0, 3)
        barCorner.Parent = barBg

        local barFill = Instance.new("Frame")
        barFill.Name = "BarFill"
        barFill.Position = UDim2.new(0, 0, 0, 0)
        barFill.Size = UDim2.new(0, 0, 1, 0)
        barFill.BackgroundColor3 = Color3.fromRGB(168, 85, 247)
        barFill.BorderSizePixel = 0
        barFill.Parent = barBg

        local fillCorner = Instance.new("UICorner")
        fillCorner.CornerRadius = UDim.new(0, 3)
        fillCorner.Parent = barFill

        sg.Parent = parent
        hud.gui = sg
        hud.frame = frame
        hud.status = status
        hud.sub = sub
        hud.barFill = barFill
        hud.active = true
    end)

    function hud:Update(statusText, current, total, subText)
        if not self.active then return end
        pcall(function()
            if statusText and self.status then self.status.Text = tostring(statusText) end
            if subText and self.sub then self.sub.Text = tostring(subText) end
            if current and total and total > 0 and self.barFill then
                local pct = math.clamp(current / total, 0, 1)
                self.barFill.Size = UDim2.new(pct, 0, 1, 0)
            end
        end)
    end

    function hud:Finish(dumpId, duration)
        if not self.active then return end
        pcall(function()
            if self.status then
                self.status.Text = "✅ Snapshot Complete"
                self.status.TextColor3 = Color3.fromRGB(74, 222, 128)
            end
            if self.sub then
                local dur = duration or 0
                self.sub.Text = string.format("%.1fs | Saved", dur)
            end
            if self.barFill then
                self.barFill.Size = UDim2.new(1, 0, 1, 0)
                self.barFill.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
            end
            task.delay(4, function()
                pcall(function()
                    if self.gui then self.gui:Destroy() end
                end)
            end)
        end)
    end

    return hud
end

local function notify(message)
    print("[AutoDump v2] " .. message)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {Title = "AutoDump v2", Text = message, Duration = 8})
    end)
    if activeHUD and activeHUD.active then
        activeHUD:Update(message)
    end
end

-- Cooperative timeout; a non-yielding native executor call cannot be preempted.
local function timed(fn, timeout, ...)
    local args, state = {...}, {done = false}
    local thread = task.spawn(function()
        state.ok, state.value = pcall(fn, table.unpack(args))
        state.done = true
    end)
    local start = os.clock()
    while not state.done and os.clock() - start < timeout do task.wait(0.05) end
    if not state.done then
        local cancelled = task.cancel and pcall(task.cancel, thread)
        return false, cancelled and "timeout_cancelled" or "timeout_not_cancelled"
    end
    return state.ok, state.value
end
local function jsonDecode(text)
    local ok, value = pcall(HttpService.JSONDecode, HttpService, text)
    return ok and type(value) == "table" and value or nil
end
local function getJson(url, timeout)
    if not requestFn then return nil end
    local ok, res = timed(requestFn, timeout or 15, {Url = url, Method = "GET"})
    if ok and type(res) == "table" and res.StatusCode == 200 and type(res.Body) == "string" then return jsonDecode(res.Body) end
end
local function propertySchema()
    if type(Config.PropertySchema) == "table" and type(Config.PropertySchema.classes) == "table" then return Config.PropertySchema, "provided" end
    if readfile then
        for _, path in ipairs({"tools/AutoDumpPropertySchema.json", "scripts/tools/AutoDumpPropertySchema.json", Config.Folder .. "/property_schema.json"}) do
            local ok, text = pcall(readfile, path)
            local schema = ok and type(text) == "string" and jsonDecode(text)
            if schema and type(schema.classes) == "table" then return schema, path end
        end
    end
    local schema
    for _, host in ipairs(Config.Hosts) do
        schema = getJson("http://" .. host .. ":" .. Config.Port .. "/api/dump/schema", 2)
        if schema and type(schema.classes) == "table" then break end
    end
    if not schema or type(schema.classes) ~= "table" then schema = getJson(Config.SchemaUrl) end
    if not schema or type(schema.classes) ~= "table" then
        local api = getJson(Config.ApiUrl)
        if api and type(api.Classes) == "table" then
            schema = {classes = {}, source = Config.ApiUrl}
            for _, cls in ipairs(api.Classes) do
                local names = {}
                for _, member in ipairs(cls.Members or {}) do
                    if member.MemberType == "Property" and member.Name ~= "Source" and member.Name ~= "Parent" then names[#names + 1] = member.Name end
                end
                schema.classes[cls.Name] = {superclass = cls.Superclass, properties = names}
            end
        end
    end
    if schema and type(schema.classes) == "table" then
        if writefile then pcall(function()
            if makefolder then pcall(makefolder, Config.Folder) end
            writefile(Config.Folder .. "/property_schema.json", HttpService:JSONEncode(schema))
        end) end
        return schema, schema.source or Config.SchemaUrl
    end
    return {classes = {}}, "fallback_allowlist"
end
local fallback = {
    Instance = {"Archivable"}, BasePart = {"Size", "Position", "CFrame", "Color", "Material", "Anchored", "CanCollide", "CanTouch", "CanQuery", "Transparency", "CollisionGroup"},
    ValueBase = {"Value"}, GuiObject = {"Visible", "Position", "Size", "AbsolutePosition", "AbsoluteSize", "BackgroundColor3", "LayoutOrder"},
    TextLabel = {"Text", "TextColor3", "TextSize"}, TextButton = {"Text", "TextColor3", "TextSize"}, TextBox = {"Text", "TextColor3", "TextSize"},
    ImageLabel = {"Image"}, ImageButton = {"Image"}, MeshPart = {"MeshId", "TextureID"}, SpecialMesh = {"MeshId", "TextureId", "Scale"},
    Sound = {"SoundId", "Volume", "PlaybackSpeed"}, Animation = {"AnimationId"}, Attachment = {"CFrame", "WorldCFrame"},
    Constraint = {"Attachment0", "Attachment1", "Enabled"}, Model = {"PrimaryPart"}, ScreenGui = {"Enabled", "DisplayOrder"},
    ProximityPrompt = {"ActionText", "ObjectText", "Enabled", "HoldDuration", "MaxActivationDistance"}, ClickDetector = {"MaxActivationDistance"},
    Workspace = {"StreamingEnabled", "StreamingMinRadius", "StreamingTargetRadius"},
}

-- Iterative inventory avoids recursion depth and per-parent truncation.
local function capture()
    local start = os.clock()
    if not activeHUD then activeHUD = createProgressHUD() end
    if activeHUD then activeHUD:Update("Scanning DataModel...", 0, 1, "Initializing...") end
    local schema, schemaOrigin = propertySchema()

    local payload = {
        schemaVersion = 2, toolVersion = "2.0.0", dumpId = "ad2_" .. HttpService:GenerateGUID(false),
        startedAt = os.time(), placeId = game.PlaceId, gameId = game.GameId, placeVersion = game.PlaceVersion,
        nodes = {}, roots = {}, remotes = {}, scripts = {}, errors = {}, scopes = {},
        propertySchema = {origin = schemaOrigin, sourceSha256 = schema.sourceSha256},
        capabilities = {http = requestFn ~= nil, writefile = writefile ~= nil, decompile = decompileFn ~= nil,
            bytecode = bytecodeFn ~= nil, hiddenProperties = gethiddenproperty ~= nil,
            nilInstances = getnilinstances ~= nil, loadedModules = getloadedmodules ~= nil, scripts = getscripts ~= nil},
        coverage = {discovered = 0, exported = 0, scanComplete = true, propertyComplete = schemaOrigin ~= "fallback_allowlist", sourceComplete = true,
            typedComplete = true, displayOnlyValues = 0},
        limits = {serverOnly = "not_replicated_to_client", unstreamed = "not_available", liveSnapshot = "not_atomic", assets = "identifiers_only"},
    }
    local queue, ids, connections, propertyCache = {}, {}, {}, {}
    local function errorItem(stage, id, message)
        payload.errors[#payload.errors + 1] = {stage = stage, nodeId = id, message = tostring(message)}
    end
    local function enqueue(inst, origin)
        if not inst or ids[inst] then return ids[inst] end
        local id = #queue + 1
        ids[inst], queue[id] = id, {inst = inst, origin = origin or "reference"}
        payload.coverage.discovered = id
        return id
    end
    local function isA(inst, class)
        local ok, value = pcall(inst.IsA, inst, class)
        return ok and value
    end
    local function typed(value, seen)
        local kind = typeof(value)
        if value == nil then return {type = "nil"} end
        if kind == "boolean" then return value end
        if kind == "number" then
            if value ~= value or value == math.huge or value == -math.huge then return {type = "number", value = tostring(value)} end
            return value
        end
        if kind == "string" then
            local ok = pcall(HttpService.JSONEncode, HttpService, value)
            return ok and value or {type = "bytes", encoding = "base64", value = base64(value)}
        end
        if kind == "Instance" then return {type = "Instance", nodeId = enqueue(value)} end
        if kind == "Vector3" then return {type = kind, value = {value.X, value.Y, value.Z}} end
        if kind == "Vector2" then return {type = kind, value = {value.X, value.Y}} end
        if kind == "Color3" then return {type = kind, value = {value.R, value.G, value.B}} end
        if kind == "CFrame" then return {type = kind, value = {value:GetComponents()}} end
        if kind == "UDim" then return {type = kind, value = {value.Scale, value.Offset}} end
        if kind == "UDim2" then return {type = kind, value = {value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset}} end
        if kind == "NumberRange" then return {type = kind, value = {value.Min, value.Max}} end
        if kind == "BrickColor" then return {type = kind, number = value.Number, name = value.Name} end
        if kind == "EnumItem" then return {type = kind, name = tostring(value), value = value.Value} end
        if kind == "Rect" then return {type = kind, min = typed(value.Min), max = typed(value.Max)} end
        if kind == "Ray" then return {type = kind, origin = typed(value.Origin), direction = typed(value.Direction)} end
        if kind == "Region3" then return {type = kind, cframe = typed(value.CFrame), size = typed(value.Size)} end
        if kind == "DateTime" then return {type = kind, unixTimestampMillis = value.UnixTimestampMillis} end
        if kind == "Font" then return {type = kind, family = typed(value.Family), weight = typed(value.Weight), style = typed(value.Style)} end
        if kind == "PhysicalProperties" then
            return {type = kind, density = value.Density, friction = value.Friction, elasticity = value.Elasticity,
                frictionWeight = value.FrictionWeight, elasticityWeight = value.ElasticityWeight}
        end
        if kind == "buffer" and buffer and buffer.tostring then return {type = kind, encoding = "base64", value = base64(buffer.tostring(value))} end
        if kind == "NumberSequence" or kind == "ColorSequence" then
            local keys = {}
            for _, key in ipairs(value.Keypoints) do
                local entry = {time = key.Time, value = typed(key.Value)}
                if kind == "NumberSequence" then entry.envelope = key.Envelope end
                keys[#keys + 1] = entry
            end
            return {type = kind, keypoints = keys}
        end
        if kind == "table" then
            seen = seen or {}
            if seen[value] then return {type = "cycle"} end
            seen[value] = true
            local entries = {}
            for key, item in pairs(value) do entries[#entries + 1] = {key = typed(key, seen), value = typed(item, seen)} end
            seen[value] = nil
            return {type = "table", entries = entries}
        end
        payload.coverage.typedComplete = false
        payload.coverage.displayOnlyValues = payload.coverage.displayOnlyValues + 1
        return {type = kind, value = typed(tostring(value)), encoding = "display_only"}
    end
    local function propertiesFor(inst, class)
        if propertyCache[class] then return propertyCache[class] end
        local names, seen, visited = {}, {}, {}
        local current, metadataFound = class, schema.classes[class] ~= nil
        while schema.classes[current] and not visited[current] do
            visited[current] = true
            local entry = schema.classes[current]
            for _, name in ipairs(entry.properties or {}) do
                if name ~= "Source" and name ~= "Parent" and name ~= "Name" and name ~= "ClassName" and not seen[name] then seen[name], names[#names + 1] = true, name end
            end
            current = entry.superclass
        end
        if not metadataFound then
            payload.coverage.propertyComplete = false
            for base, list in pairs(fallback) do
                if isA(inst, base) then for _, name in ipairs(list) do
                    if not seen[name] then seen[name], names[#names + 1] = true, name end
                end end
            end
        end
        table.sort(names)
        propertyCache[class] = names
        return names
    end
    local function sourceFor(inst)
        if not Config.ReadSources then return {status = "disabled"} end
        local ok, source = pcall(function() return inst.Source end)
        if ok and type(source) == "string" then return {status = "read", text = typed(source)} end
        if decompileFn then
            local worked, output = timed(decompileFn, Config.DecompileTimeout, inst)
            if worked and type(output) == "string" and #output > 0 then return {status = "decompiled", text = typed(output), verification = "executor_output_unverified"} end
            return {status = "failed", error = tostring(output)}
        end
        return {status = "unavailable", error = "Source inaccessible; decompiler unavailable"}
    end
    enqueue(game, "DataModel")
    local discoveryStart = os.clock()
    payload.coverage.changesAfterDiscoveryWindow = 0
    local okConnection, connection = pcall(function()
        return game.DescendantAdded:Connect(function(inst)
            -- A continuously spawning game must not keep a one-shot dump alive forever.
            if os.clock() - discoveryStart <= Config.SettleSeconds then enqueue(inst, "during_capture")
            else payload.coverage.changesAfterDiscoveryWindow = payload.coverage.changesAfterDiscoveryWindow + 1 end
        end)
    end)
    if okConnection and connection then connections[#connections + 1] = connection end
    local scanItems = {
        {Config.IncludeNil, getnilinstances, "nil_instances"},
        {Config.IncludeLoadedModules, getloadedmodules, "loaded_modules"},
        {Config.IncludeScripts, getscripts, "executor_scripts"},
    }
    for _, item in ipairs(scanItems) do
        if item[1] and item[2] then

            local ok, instances = timed(item[2], Config.DecompileTimeout)
            if ok and type(instances) == "table" then
                for _, inst in pairs(instances) do if typeof(inst) == "Instance" then enqueue(inst, item[3]) end end
            else errorItem(item[3], nil, instances); payload.coverage.scanComplete = false end
        end
    end
    local function work()
        local cursor, lastChange, previousCount = 1, os.clock(), #queue
        while true do
            if cursor <= #queue and Config.MaxNodes > 0 and cursor > Config.MaxNodes then
                payload.coverage.scanComplete = false; payload.coverage.stoppedReason = "configured_node_budget"; break
            end
            if Config.MaxCaptureSeconds > 0 and os.clock() - start > Config.MaxCaptureSeconds then
                payload.coverage.scanComplete = false; payload.coverage.stoppedReason = "configured_time_budget"; break
            end
            if cursor > #queue then
                if #queue ~= previousCount then previousCount, lastChange = #queue, os.clock() end
                if os.clock() - lastChange >= Config.SettleSeconds then break end
                task.wait(0.1)
            else
                local item, id = queue[cursor], cursor
                cursor = cursor + 1
                local inst = item.inst
                local okNode, nodeError = pcall(function()
                    local node = {id = id, name = inst.Name, class = inst.ClassName, origin = item.origin,
                        childIds = {}, properties = {}, propertyErrors = {}, attributes = {}, tags = {}}
                    payload.nodes[#payload.nodes + 1] = node
                    local okParent, parent = pcall(function() return inst.Parent end)
                    if okParent and parent then node.parentId = enqueue(parent) end
                    local path, ancestor, pathSeen = {}, inst, {}
                    while ancestor and not pathSeen[ancestor] do
                        pathSeen[ancestor] = true
                        local ok, name, nextParent = pcall(function() return ancestor.Name, ancestor.Parent end)
                        if not ok then node.pathIncomplete = true; break end
                        table.insert(path, 1, name); ancestor = nextParent
                    end
                    node.pathSegments = path
                    node.scope = path[2] or item.origin
                    payload.scopes[node.scope] = (payload.scopes[node.scope] or 0) + 1
                    local okChildren, children = pcall(inst.GetChildren, inst)
                    if okChildren then
                        for _, child in ipairs(children) do node.childIds[#node.childIds + 1] = enqueue(child, "hierarchy") end
                    else errorItem("children", id, children); payload.coverage.scanComplete = false end
                    local okAttrs, attrs = pcall(inst.GetAttributes, inst)
                    if okAttrs then for name, value in pairs(attrs) do node.attributes[name] = typed(value) end
                    else errorItem("attributes", id, attrs); payload.coverage.propertyComplete = false end
                    local okTags, tags = pcall(function() return inst:GetTags() end)
                    if okTags then node.tags = tags else node.tagsStatus = tostring(tags); payload.coverage.propertyComplete = false end
                    for propertyIndex, name in ipairs(propertiesFor(inst, node.class)) do
                        local ok, value = pcall(function() return inst[name] end)
                        if not ok and gethiddenproperty then ok, value = pcall(gethiddenproperty, inst, name) end
                        if ok then
                            local encoded, output = pcall(typed, value)
                            if encoded then node.properties[name] = output else node.propertyErrors[name] = tostring(output) end
                        else node.propertyErrors[name] = tostring(value) end
                        if propertyIndex % 50 == 0 then task.wait() end
                    end
                    if next(node.propertyErrors) then payload.coverage.propertyComplete = false end
                    if isA(inst, "LuaSourceContainer") then
                        local source = sourceFor(inst); source.nodeId = id
                        if source.status ~= "read" and source.status ~= "decompiled" then payload.coverage.sourceComplete = false end
                        if Config.SaveBytecode and bytecodeFn then
                            local ok, bytes = timed(bytecodeFn, Config.DecompileTimeout, inst)
                            if ok and type(bytes) == "string" then source.bytecode = {encoding = "base64", value = base64(bytes)} else source.bytecodeError = tostring(bytes) end
                        end
                        payload.scripts[#payload.scripts + 1] = source
                    end
                    if isA(inst, "RemoteEvent") or isA(inst, "RemoteFunction") or isA(inst, "UnreliableRemoteEvent") or isA(inst, "BindableEvent") or isA(inst, "BindableFunction") then
                        payload.remotes[#payload.remotes + 1] = {nodeId = id, class = node.class, name = node.name, pathSegments = path}
                    end
                end)
                if not okNode then errorItem("node", id, nodeError); payload.coverage.scanComplete = false end
                if id % Config.YieldEvery == 0 then
                    print("[AutoDump v2] Scanned " .. #payload.nodes .. " / " .. #queue .. " nodes; scripts " .. #payload.scripts); task.wait()
                    if activeHUD then
                        activeHUD:Update("Scanning DataModel...", cursor, math.max(#queue, 1), string.format("%d nodes | %d scripts", #payload.nodes, #payload.scripts))
                    end
                end

                previousCount, lastChange = #queue, os.clock()
            end
        end
    end
    local worked, problem = pcall(work)
    for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
    if not worked then errorItem("capture", nil, problem); payload.coverage.scanComplete = false end
    local present = {}
    for _, node in ipairs(payload.nodes) do present[node.id] = true end
    for _, node in ipairs(payload.nodes) do
        if node.parentId and not present[node.parentId] then node.unresolvedParentId, node.parentId = node.parentId, nil end
        if not node.parentId then payload.roots[#payload.roots + 1] = node.id end
    end
    payload.coverage.exported = #payload.nodes
    payload.coverage.skipped = payload.coverage.discovered - #payload.nodes
    payload.coverage.errorCount = #payload.errors
    payload.finishedAt, payload.durationSeconds = os.time(), os.clock() - start
    local okStreaming, streaming = pcall(function() return workspace.StreamingEnabled end)
    if okStreaming then payload.streamingEnabled = streaming else payload.streamingStatus = "unavailable" end
    payload.inventoryStatus = payload.coverage.scanComplete and "client_visible_snapshot" or "partial"
    return payload
end

-- Upload retries require a JSON receipt, not merely HTTP 200.
local function post(host, endpoint, body)
    if not requestFn then return nil, "HTTP unavailable" end
    for attempt = 1, Config.Retries do
        local ok, res = timed(requestFn, 20, {Url = "http://" .. host .. ":" .. Config.Port .. endpoint,
            Method = "POST", Headers = {["Content-Type"] = "application/json"}, Body = HttpService:JSONEncode(body)})
        if ok and type(res) == "table" and res.StatusCode == 200 then
            local reply = jsonDecode(res.Body)
            if reply and reply.success == true then return reply end
        end
        task.wait(attempt * 0.2)
    end
    return nil, "No valid success receipt from " .. host .. endpoint
end
local function saveAndUpload(payload)
    local okEncode, raw = pcall(HttpService.JSONEncode, HttpService, payload)
    if not okEncode then return {success = false, error = "JSON encoding failed: " .. tostring(raw)} end
    local result = {success = false, dumpId = payload.dumpId, bytes = #raw, errors = {}}
    if writefile then
        local ok, problem = pcall(function()
            if makefolder then pcall(makefolder, Config.Folder) end
            local path = Config.Folder .. "/" .. payload.dumpId .. ".json"
            writefile(path, raw); result.localFile = path
        end)
        if not ok then result.errors[#result.errors + 1] = "Local save: " .. tostring(problem) end
    else result.errors[#result.errors + 1] = "writefile unavailable" end
    local chunks, checksum = math.ceil(#raw / Config.ChunkBytes), adler32(raw)
    if activeHUD then
        activeHUD:Update("Preparing Upload...", 0, chunks, string.format("0 / %d parts", chunks))
    end
    for _, host in ipairs(Config.Hosts) do
        local begin, problem = post(host, "/api/dump/begin", {dumpId = payload.dumpId, byteLength = #raw, chunkCount = chunks, adler32 = checksum})
        if begin then
            local sent = true
            if not begin.complete then
                local received = {}
                for _, index in ipairs(begin.received or {}) do received[index] = true end
                for index = 1, chunks do
                    if not received[index] then
                        local part = raw:sub((index - 1) * Config.ChunkBytes + 1, index * Config.ChunkBytes)
                        if activeHUD then
                            activeHUD:Update("Uploading to PC Relay...", index, chunks, string.format("Part %d / %d", index, chunks))
                        end
                        local reply, why = post(host, "/api/dump/chunk", {dumpId = payload.dumpId, index = index, data = base64(part)})
                        if not reply then sent, problem = false, why; break end
                    end
                end
            end
            if sent then
                local receipt, why = post(host, "/api/dump/commit", {dumpId = payload.dumpId})
                if receipt and receipt.dumpId == payload.dumpId and receipt.bytes == #raw and type(receipt.sha256) == "string" then
                    result.success, result.host, result.receipt = true, host, receipt; break
                end
                problem = why or "Receipt mismatch"
            end
        end
        result.errors[#result.errors + 1] = problem or "Upload failed"
    end
    if activeHUD then
        if result.success then
            activeHUD:Finish(result.dumpId, payload.durationSeconds)
        else
            activeHUD:Update("Saved Locally (Offline)", chunks, chunks, result.localFile or "Local")
        end
    end
    if result.localFile and writefile then pcall(writefile, result.localFile .. ".receipt.json", HttpService:JSONEncode(result)) end
    return result

end
local API = {capture = capture, saveAndUpload = saveAndUpload, base64 = base64, adler32 = adler32, config = Config}
if Config.AutoRun == false then return API end
notify("Capturing all client-visible services, scripts and inventory...")
local payload = capture()
local result = saveAndUpload(payload)
ENV.__THAWORN_AUTODUMP_V2_RESULT = result
notify((result.success and "Uploaded" or "Upload unavailable") .. ": " .. payload.coverage.exported .. " nodes, " .. #payload.scripts .. " scripts; " .. payload.inventoryStatus .. ". Local: " .. (result.localFile or "unavailable"))
return API
