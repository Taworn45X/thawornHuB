--!nocheck
-- ==============================================================================
--  Roblox LiveBridge AutoDump v1.2.0
--  One-Click Event GUI, Remotes & Stage Geometry Dumper for AI Agent
-- ==============================================================================

local HttpService = game:GetService("HttpService")
local StarterGui  = game:GetService("StarterGui")
local Players     = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local plr         = Players.LocalPlayer
local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request

local function notify(title, text)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = title,
            Text = text,
            Duration = 6
        })
    end)
    print("[" .. title .. "] " .. text)
end

if not httpRequest then
    notify("AutoDump Error", "❌ Executor does not support HTTP request API.")
    return
end

notify("AutoDump", "⏳ Scanning PlayerGui, Remotes & Event hierarchy...")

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

-- 1. Scan PlayerGui for Event Windows / Buttons
local eventGuis = {}
if plr and plr:FindFirstChild("PlayerGui") then
    for _, gui in ipairs(plr.PlayerGui:GetChildren()) do
        local nameLower = gui.Name:lower()
        local isEventCandidate = nameLower:find("event") or nameLower:find("hollow") or nameLower:find("dungeon") or nameLower:find("shop") or nameLower:find("quest") or nameLower:find("main") or nameLower:find("game")
        
        -- Also scan descendants for "Hollow Dungeon" or "NEXT EVENT"
        local hasEventContent = false
        pcall(function()
            for _, d in ipairs(gui:GetDescendants()) do
                if d:IsA("TextLabel") or d:IsA("TextButton") then
                    local t = d.Text:lower()
                    if t:find("hollow") or t:find("dungeon") or t:find("event") or t:find("milestone") or t:find("blaster") or t:find("ram") then
                        hasEventContent = true
                        break
                    end
                end
            end
        end)

        if isEventCandidate or hasEventContent then
            table.insert(eventGuis, serialize(gui, 1, 8))
        end
    end
end

-- 2. Scan ReplicatedStorage Packets & Remotes
local remotesList = {}
pcall(function()
    for _, d in ipairs(ReplicatedStorage:GetDescendants()) do
        if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("BindableEvent") or d:IsA("ModuleScript") then
            local nLower = d.Name:lower()
            if nLower:find("packet") or nLower:find("event") or nLower:find("quest") or nLower:find("hollow") or nLower:find("dungeon") or nLower:find("shop") or nLower:find("milestone") or nLower:find("claim") or (d.Parent and d.Parent.Name:lower():find("packet")) or (d.Parent and d.Parent.Name:lower():find("data")) then
                table.insert(remotesList, {
                    name = d.Name,
                    class = d.ClassName,
                    parent = d.Parent and d.Parent.Name or ""
                })
            end
        end
    end
end)

-- 3. Scan Workspace for Event Booth / Models
local eventWorld = {}
pcall(function()
    for _, inst in ipairs(workspace:GetChildren()) do
        local nl = inst.Name:lower()
        if nl:find("event") or nl:find("hollow") or nl:find("dungeon") then
            table.insert(eventWorld, serialize(inst, 1, 4))
        end
    end
    local gameF = workspace:FindFirstChild("Game")
    if gameF then
        for _, inst in ipairs(gameF:GetChildren()) do
            local nl = inst.Name:lower()
            if nl:find("event") or nl:find("hollow") or nl:find("dungeon") then
                table.insert(eventWorld, serialize(inst, 1, 4))
            end
        end
    end
end)

-- 4. Stages & Map
local rootStages = (workspace:FindFirstChild("Game") and workspace.Game:FindFirstChild("Stages"))
    or workspace:FindFirstChild("Game")
    or workspace

local dumpPayload = {
    timestamp = os.time(),
    placeId = game.PlaceId,
    playerName = plr and plr.Name or "Unknown",
    eventGuis = eventGuis,
    remotes = remotesList,
    eventWorld = eventWorld,
    stages = serialize(rootStages, 1, 4)
}

local jsonBody = HttpService:JSONEncode(dumpPayload)
local sent = false

for _, host in ipairs({ "127.0.0.1", "192.168.10.155", "100.108.155.36" }) do
    local ok, res = pcall(httpRequest, {
        Url = string.format("http://%s:34872/api/dump", host),
        Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = jsonBody
    })
    if ok and res and res.StatusCode == 200 then
        notify("AutoDump Success", "✅ ดัมป์ Event GUI & Remotes ส่งเข้า AI สำเร็จแล้ว! (" .. host .. ")")
        sent = true
        break
    end
end

if not sent then
    notify("AutoDump Failed", "❌ ไม่สามารถส่งข้อมูลหา AI ได้ (เช็ค Wi-Fi หรือ server.py)")
end
