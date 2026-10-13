--!nocheck
-- ==============================================================================
--  thawornHuB Sync Local Map To Vault
--  One-Click: Sends Already-Dumped .rbxl From Mobile Workspace to GitHub Vault
-- ==============================================================================

local SCRIPT_NAME = "thawornHuB Vault Sync"
local RELAY_ENDPOINTS = {
    "https://hispanic-perfect-transaction-reminder.trycloudflare.com/api/vault/upload_map",
    "http://192.168.10.79:34872/api/vault/upload_map",
    "http://100.108.155.36:34872/api/vault/upload_map",
    "http://127.0.0.1:34872/api/vault/upload_map"
}

local function notify(title, text, duration)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = title or SCRIPT_NAME,
            Text = text or "",
            Duration = duration or 6
        })
    end)
    print("[" .. title .. "] " .. text)
end

task.spawn(function()
    notify(SCRIPT_NAME, "🔍 กำลังค้นหาไฟล์แมพในเครื่องมือถือ...", 4)

    local targetFile = nil
    local rawContent = nil

    -- Candidate files (including the Capybaras map from user screenshot)
    local candidates = {
        "_________Capybaras____________________________104973076655377.rbxl",
        "Capybaras_104973076655377.rbxl",
        "place 104973076655377.rbxl",
        "104973076655377.rbxl"
    }

    -- 1. Check known candidates
    if isfile then
        for _, name in ipairs(candidates) do
            if isfile(name) then
                local okRead, content = pcall(readfile, name)
                if okRead and content and #content > 0 then
                    targetFile = name
                    rawContent = content
                    break
                end
            end
        end
    end

    -- 2. If listfiles is available, scan workspace for any .rbxl
    if not rawContent and listfiles then
        local okList, files = pcall(listfiles, "")
        if okList and type(files) == "table" then
            for _, f in ipairs(files) do
                if type(f) == "string" and f:match("%.rbxl$") then
                    local okRead, content = pcall(readfile, f)
                    if okRead and content and #content > 0 then
                        targetFile = f:gsub("^.*/", ""):gsub("^.*\\", "")
                        rawContent = content
                        break
                    end
                end
            end
        end
    end

    if not rawContent or #rawContent == 0 then
        notify(SCRIPT_NAME, "❌ ไม่พบไฟล์ .rbxl ในโฟลเดอร์ workspace", 8)
        return
    end

    local mbSize = string.format("%.1f", #rawContent / (1024 * 1024))
    notify(SCRIPT_NAME, "📡 กำลังส่ง " .. targetFile .. " (" .. mbSize .. " MB) ไปยัง MCP Cloud...", 8)

    local b64encode = (crypt and crypt.base64encode) or (syn and syn.crypt and syn.crypt.base64.encode) or (base64_encode)
    local encodedData = b64encode and b64encode(rawContent) or nil
    local encodingType = encodedData and "base64" or "raw"
    local finalData = encodedData or rawContent

    local payload = {
        fileName = targetFile,
        placeName = "Capybaras_VS_Plants",
        placeId = game.PlaceId,
        data = finalData,
        encoding = encodingType,
        autoPush = true
    }

    local HttpService = game:GetService("HttpService")
    local jsonPayload = HttpService:JSONEncode(payload)
    local requestFn = (syn and syn.request) or (http and http.request) or http_request or (fluxus and fluxus.request) or request
    local uploaded = false

    for _, endpointUrl in ipairs(RELAY_ENDPOINTS) do
        if requestFn then
            local okReq, resReq = pcall(requestFn, {
                Url = endpointUrl,
                Method = "POST",
                Headers = { ["Content-Type"] = "application/json" },
                Body = jsonPayload
            })
            if okReq and resReq and (resReq.StatusCode == 200 or resReq.Status == 200) then
                uploaded = true
                notify(SCRIPT_NAME, "🎉 VAULT PUSHED 100%! เช็ค GitHub ได้เลย!", 10)
                break
            end
        end
    end

    if not uploaded then
        notify(SCRIPT_NAME, "❌ อัปโหลดไม่สำเร็จ (เช็คการเชื่อมต่ออินเทอร์เน็ต)", 8)
    end
end)
