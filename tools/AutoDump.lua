--!nocheck
-- ==============================================================================
--  Roblox LiveBridge AutoDump v1.0.0
--  One-Click DataModel & Stage Geometry Dumper for AI Agent
-- ==============================================================================

local HttpService = game:GetService("HttpService")
local StarterGui  = game:GetService("StarterGui")
local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request

local function notify(title, text)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = title,
            Text = text,
            Duration = 5
        })
    end)
    print("[" .. title .. "] " .. text)
end

if not httpRequest then
    notify("AutoDump Error", "❌ Executor does not support HTTP request API.")
    return
end

notify("AutoDump", "⏳ Scanning and dumping Workspace hierarchy...")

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

    if depth < maxDepth then
        local children = inst:GetChildren()
        if #children > 0 then
            node.children = {}
            for i = 1, math.min(#children, 100) do
                local childNode = serialize(children[i], depth + 1, maxDepth)
                if childNode then table.insert(node.children, childNode) end
            end
        end
    end
    return node
end

-- Focus dump on Game, Stages, and Map
local rootTarget = (workspace:FindFirstChild("Game") and workspace.Game:FindFirstChild("Stages"))
    or workspace:FindFirstChild("Game")
    or workspace

local dumpPayload = {
    timestamp = os.time(),
    placeId = game.PlaceId,
    target = rootTarget:GetFullName(),
    data = serialize(rootTarget, 1, 5)
}

local jsonBody = HttpService:JSONEncode(dumpPayload)
local sent = false

for _, host in ipairs({ "127.0.0.1", "192.168.10.155" }) do
    local ok, res = pcall(httpRequest, {
        Url = string.format("http://%s:34872/api/dump", host),
        Method = "POST",
        Headers = { ["Content-Type"] = "application/json" },
        Body = jsonBody
    })
    if ok and res and res.StatusCode == 200 then
        notify("AutoDump Success", "✅ ดัมป์โครงสร้างแมพส่งเข้า AI สำเร็จแล้ว! (" .. host .. ")")
        sent = true
        break
    end
end

if not sent then
    notify("AutoDump Failed", "❌ ไม่สามารถส่งข้อมูลหา AI ได้ (โปรดตรวจสอบว่าเปิด server.py แล้ว)")
end
