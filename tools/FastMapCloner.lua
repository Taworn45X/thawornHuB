--!nocheck
-- ==============================================================================
--  thawornHuB Fast Map Cloner v2 (Mobile-Safe + Visual HUD + Auto Vault Push)
--  One-Click Standalone Place Dumper with LocalScript Decompilation
-- ==============================================================================

local SCRIPT_NAME = "thawornHuB MapCloner"
local RELAY_ENDPOINTS = {
    "https://hispanic-perfect-transaction-reminder.trycloudflare.com/api/vault/upload_map",
    "http://192.168.10.79:34872/api/vault/upload_map",
    "http://100.108.155.36:34872/api/vault/upload_map",
    "http://127.0.0.1:34872/api/vault/upload_map"
}


-- 1. Create Floating Visual On-Screen HUD for Mobile Feedback
local function createHUD()
    local updateStatus = function(txt, col) print("[MapCloner] " .. tostring(txt)) end
    local sg = nil
    pcall(function()
        sg = Instance.new("ScreenGui")
        sg.Name = "ThawornClonerHUD"
        sg.ResetOnSpawn = false
        
        local parent = (gethui and gethui()) or (game:GetService("CoreGui"))
        if not parent then
            local lp = game:GetService("Players").LocalPlayer
            if lp then parent = lp:FindFirstChildOfClass("PlayerGui") end
        end
        sg.Parent = parent
        
        local frame = Instance.new("Frame")
        frame.Size = UDim2.new(0, 310, 0, 90)
        frame.Position = UDim2.new(0.5, -155, 0, 25)
        frame.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
        frame.BorderSizePixel = 0
        frame.Active = true
        frame.Draggable = true
        frame.Parent = sg
        
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 10)
        corner.Parent = frame
        
        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(0, 170, 255)
        stroke.Thickness = 1.5
        stroke.Parent = frame
        
        local title = Instance.new("TextLabel")
        title.Size = UDim2.new(1, -20, 0, 24)
        title.Position = UDim2.new(0, 10, 0, 6)
        title.BackgroundTransparency = 1
        title.Text = "⚡ thawornHuB Map Cloner"
        title.TextColor3 = Color3.fromRGB(0, 205, 255)
        title.TextSize = 14
        title.Font = Enum.Font.GothamBold
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.Parent = frame
        
        local status = Instance.new("TextLabel")
        status.Size = UDim2.new(1, -20, 0, 50)
        status.Position = UDim2.new(0, 10, 0, 32)
        status.BackgroundTransparency = 1
        status.Text = "🚀 กำลังเริ่มต้นระบบ..."
        status.TextColor3 = Color3.fromRGB(240, 240, 240)
        status.TextSize = 12
        status.Font = Enum.Font.Gotham
        status.TextWrapped = true
        status.TextXAlignment = Enum.TextXAlignment.Left
        status.Parent = frame
        
        updateStatus = function(txt, col)
            pcall(function()
                print("[MapCloner] " .. tostring(txt))
                status.Text = tostring(txt)
                if col then status.TextColor3 = col end
            end)
        end
    end)
    return updateStatus, sg
end

local setHUD, hudGui = createHUD()

local function notify(title, text, duration)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = title or SCRIPT_NAME,
            Text = text or "",
            Duration = duration or 5
        })
    end)
end

task.spawn(function()
    setHUD("🔍 ตรวจหาเอนจิน SaveInstance...", Color3.fromRGB(255, 220, 100))
    
    -- Step 1: Detect Built-in or Universal SaveInstance
    local savefn = nil
    
    -- 1.1 Priority: Check Executor Built-in saveinstance (Delta, Codex, Fluxus, Synapse)
    local g = (getgenv and getgenv()) or _G or shared or {}
    if type(g.saveinstance) == "function" then
        savefn = g.saveinstance
    elseif type(saveinstance) == "function" then
        savefn = saveinstance
    elseif g.syn and type(g.syn.saveinstance) == "function" then
        savefn = g.syn.saveinstance
    elseif syn and type(syn.saveinstance) == "function" then
        savefn = syn.saveinstance
    end

    -- 1.2 Fallback: Check local UniversalSynSaveInstance file in workspace
    if not savefn then
        local candidates = {
            "scripts/tools/UniversalSynSaveInstance.luau",
            "UniversalSynSaveInstance.luau"
        }
        for _, path in ipairs(candidates) do
            if isfile and isfile(path) then
                local ok, src = pcall(readfile, path)
                if ok and src and #src > 0 then
                    local chunk = loadstring(src, "@USSI")
                    if chunk then savefn = chunk() break end
                end
            end
        end
    end

    -- 1.3 Fallback: Download USSI from Official Raw GitHub
    if not savefn then
        setHUD("🌐 กำลังโหลด Universal Engine จาก GitHub...", Color3.fromRGB(100, 200, 255))
        local ok, res = pcall(function()
            return game:HttpGet("https://raw.githubusercontent.com/luau/UniversalSynSaveInstance/main/saveinstance.luau", false)
        end)
        if ok and res and #res > 0 then
            local chunk = loadstring(res, "@USSI")
            if chunk then savefn = chunk() end
        end
    end

    if not savefn then
        setHUD("❌ ไม่พบเอนจิน SaveInstance ในระบบ", Color3.fromRGB(255, 80, 80))
        notify(SCRIPT_NAME, "❌ Error: Failed to find saveinstance engine", 8)
        task.wait(8)
        if hudGui then hudGui:Destroy() end
        return
    end

    -- Step 2: Configure Place Title & File Path
    local placeTitle = "Roblox_Game"
    pcall(function()
        local info = game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
        if info and info.Name then
            placeTitle = info.Name:gsub("[^%w_%-]", "_")
        end
    end)
    local fileName = placeTitle .. "_" .. tostring(game.PlaceId) .. ".rbxl"

    setHUD("⏳ กำลังสกัดแมพ & แตกไฟล์สคริปต์\n(กรุณารอ 30-90 วิ ห้ามพับจอ)...", Color3.fromRGB(255, 180, 50))
    notify(SCRIPT_NAME, "⏳ Cloning Map & Decompiling Scripts...", 6)

    -- Step 3: Run Mobile-Safe SaveInstance Options
    local options = {
        mode = "optimized",
        Decompile = true,
        DecompileScripts = true,
        DecompileTimeout = 3, -- 3s strict cutoff prevents mobile freeze/crash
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
        RemovePlayerCharacters = true,
        NilInstances = false,
        BoostFPS = true,
        SavePlayers = false,
        FilePath = fileName
    }

    local okDump, errDump = pcall(function()
        return savefn(options)
    end)

    if not okDump then
        -- Retry with minimal signature if table failed
        okDump, errDump = pcall(function()
            return savefn(game, options)
        end)
    end

    if not okDump then
        setHUD("❌ Dump ไม่สำเร็จ: " .. tostring(errDump), Color3.fromRGB(255, 80, 80))
        notify(SCRIPT_NAME, "❌ Dump Failed: " .. tostring(errDump), 8)
        task.wait(10)
        if hudGui then hudGui:Destroy() end
        return
    end

    setHUD("💾 เซฟสำเร็จ! กำลังค้นหาไฟล์ในเครื่อง...", Color3.fromRGB(100, 255, 150))
    task.wait(1)

    -- Step 4: Verify Local File & Push to Git Vault (PC Relay)
    local fileFound = false
    local rawContent = nil

    -- Check direct filename or sanitized place name
    local possibleNames = {
        fileName,
        "place " .. tostring(game.PlaceId) .. ".rbxl",
        tostring(game.PlaceId) .. ".rbxl"
    }

    if isfile then
        for _, name in ipairs(possibleNames) do
            if isfile(name) then
                fileFound = true
                fileName = name
                local okRead, content = pcall(readfile, name)
                if okRead and content and #content > 0 then
                    rawContent = content
                    break
                end
            end
        end
    end

    if rawContent and #rawContent > 0 then
        setHUD("📡 กำลังส่งไฟล์ (" .. string.format("%.1f", #rawContent / (1024 * 1024)) .. " MB) ไปยัง PC...", Color3.fromRGB(100, 220, 255))
        
        local b64encode = (crypt and crypt.base64encode) or (syn and syn.crypt and syn.crypt.base64.encode) or (base64_encode)
        local encodedData = b64encode and b64encode(rawContent) or nil
        local encodingType = encodedData and "base64" or "raw"
        local finalData = encodedData or rawContent

        local payload = {
            fileName = fileName,
            placeName = placeTitle,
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
                    setHUD("🎉 สมบูรณ์แบบ 100%!\nอัปโหลดขึ้น GitHub เรียบร้อย", Color3.fromRGB(50, 255, 120))
                    notify(SCRIPT_NAME, "✅ VAULT PUSHED 100%! Check GitHub: thaworn-map-vault", 10)
                    break
                end
            end
        end

        if not uploaded then
            setHUD("📁 เซฟในมือถือเรียบร้อย!\nworkspace/" .. fileName .. "\n(PC Relay ออฟไลน์)", Color3.fromRGB(255, 220, 100))
            notify(SCRIPT_NAME, "⚠️ Saved in executor workspace (" .. fileName .. ")", 10)
        end
    else
        setHUD("✅ สกัดสำเร็จแล้ว!\nไฟล์อยู่ในโฟลเดอร์ workspace ของ Executor", Color3.fromRGB(50, 255, 120))
        notify(SCRIPT_NAME, "✅ Map saved in executor workspace!", 10)
    end

    task.wait(15)
    if hudGui then hudGui:Destroy() end
end)
