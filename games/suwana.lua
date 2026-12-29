--[[
  thawornHuB · SUWANA v2.0  —  สคริปต์ครบระบบสำหรับ [BETA-RELEASE] SUWANA (PlaceId 112090289664622)
  [v2.0: Smart WalkPath กันลอย/กันวน · ล่าพระธุดงค์/เศษพญานาค/คัมภีร์ · หลบฟ้าผ่า · Bank HUD · ร้านจอบ · ลอบดักปลา]
]]

if _G.__NOVA_SUWANA_STOP then pcall(_G.__NOVA_SUWANA_STOP) end
if _G.__THAWORN_SUWANA_STOP then pcall(_G.__THAWORN_SUWANA_STOP) end

local Players, RS, UIS = game:GetService("Players"), game:GetService("RunService"), game:GetService("UserInputService")
local TweenService, Lighting, HttpS = game:GetService("TweenService"), game:GetService("Lighting"), game:GetService("HttpService")
local CollectionService, RepStorage = game:GetService("CollectionService"), game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")
local VIM = nil
pcall(function() VIM = game:GetService("VirtualInputManager") end)
local lp = Players.LocalPlayer

local conns, alive = {}, true
local function bind(c) conns[#conns + 1] = c; return c end

-- ==========================================
-- ตั้งค่า + เซฟ
-- ==========================================
local SAVE = "ThawornSuwana.json"
local Cfg = {
    -- ออโต้ฟาร์ม (เปิดได้ทีละโหมด)
    Mine = false, Wood = false, Rice = false, Sweep = false,
    HuntMonk = false, HuntNaga = false,
    Cultivate = false, CultInterval = 1.5,
    MoveMode = "WalkPath",
    AutoHorse = true, HorseMinDist = 55,
    CustomMine = {set = false, x = 0, y = 0, z = 0},
    Ores = {copper = true, iron = true, gold = true, diamond = true, emerald = true},
    Speed = 60, StandBack = 3.5,
    MineExtra = 0.05, WoodLead = 0.0,
    RiceClaim = true, RiceBuySeeds = true, SeedBuy = 25, RiceHarvest = true, RicePlant = true,
    -- ขาย / รางวัล / ระบบใหม่
    AutoSell = false, SellEvery = 90,
    AutoDaily = false,
    DodgeLightning = true, BossAlert = true, BankAlert = true,
    PickaxeTier = 6,
    -- ตกปลา (เปิด FishBigZone ไว้เริ่มต้น)
    FishReplay = false, FishBigZone = true,
    -- ESP
    ESPOre = false, ESPTree = false, ESPPlayer = false, ESPNpc = false, ESPDist = 400,
    -- ภาพ / อื่น ๆ
    Fullbright = false, NoBlur = false, CustomFOV = false, ViewFOV = 80, AntiAFK = true,
    InstantTP = false, Noclip = true,
    ToggleKey = "RightControl", Scale = 1,
}
local function mergeInto(dst, src)
    for k, v in pairs(src) do
        if type(dst[k]) == "table" and type(v) == "table" then mergeInto(dst[k], v)
        elseif dst[k] ~= nil and type(dst[k]) == type(v) then dst[k] = v end
    end
end
pcall(function()
    if isfile and isfile(SAVE) then mergeInto(Cfg, HttpS:JSONDecode(readfile(SAVE))) end
end)
Cfg.Mine, Cfg.Wood, Cfg.Rice, Cfg.Sweep, Cfg.FishReplay, Cfg.HuntMonk, Cfg.HuntNaga, Cfg.Cultivate = false, false, false, false, false, false, false, false
Cfg.MoveMode = "WalkPath"
local saveQ = false
local function save()
    if saveQ then return end
    saveQ = true
    task.delay(1, function()
        saveQ = false
        pcall(function() if writefile then writefile(SAVE, HttpS:JSONEncode(Cfg)) end end)
    end)
end

local Stat = {mined = 0, chopped = 0, planted = 0, harvested = 0, swept = 0, sold = 0, press = 0}
local State = {status = "พร้อม", money = nil, bag = {}, mode = nil, bank = nil, lastRareEvent = "ยังไม่มีเหตุการณ์", cultStatus = "พร้อม"}

-- ==========================================
-- Remotes (ชื่อจากดัม)
-- ==========================================
local function rem(...)
    local o = RepStorage
    for _, n in ipairs({...}) do
        o = o and o:FindFirstChild(n)
        if not o then return nil end
    end
    return o
end
local R = {}
local function loadRemotes()
    R.Swing      = rem("MiningSystem", "Remotes", "SwingRequest")
    R.WoodReq    = rem("WoodcuttingSystem", "Remotes", "Request")
    R.WoodEvt    = rem("WoodcuttingSystem", "Remotes", "Event")
    R.RiceAct    = rem("RiceFarm", "Remotes", "Action")
    R.RiceShop   = rem("RiceFarm", "Remotes", "Shop")
    R.ItemTrade  = rem("ItemBuyer", "Trade")
    R.Rewards    = rem("PlayerRewards", "Remotes", "Request")
    R.GetBalance = rem("MoneySystem", "GetBalance")
    R.MoneyEvt   = rem("MoneySystem", "MoneyChanged")
    R.BagSync    = rem("ThaiBag", "Remotes", "Sync")
    R.BagAction  = rem("ThaiBag", "Remotes", "Action")
    R.FishAct    = rem("Fishing", "Remotes", "Action")
    R.FishVis    = rem("Fishing", "Remotes", "Visual")
    -- v2.0 Remotes จาก LiveBridge AutoDump
    R.MonkReq      = rem("WanderingMonk", "Remotes", "Request")
    R.MonkEvt      = rem("WanderingMonk", "Remotes", "Event")
    R.NagaEvt      = rem("NagaBoss", "Remotes", "Event")
    R.ScriptureReq = rem("SacredScripture", "Remotes", "Request")
    R.ScriptureEvt = rem("SacredScripture", "Remotes", "Event")
    R.GarudaEvt    = rem("GarudaBoss", "Remotes", "Event")
    R.PretaEvt     = rem("PretaBoss", "Remotes", "Event")
    R.TigerEvt     = rem("TigerSpiritBoss", "Remotes", "Event")
    R.StrikeWarn   = rem("WeatherSystem", "Remotes", "StrikeWarning")
    R.BankState    = rem("ThaiBankRemotes", "BankState")
    R.SpawnSelect  = rem("SpawnRemotes", "SpawnSelect")
    R.BuyPickaxe   = rem("GrocerySalesman", "BuyPickaxe")
    R.TrapAction   = rem("FishingExpansion", "Remotes", "TrapAction")
    R.FishTrade    = rem("FishBuyer", "Trade")
    R.HorseThrottle = rem("HorseRide", "ThrottleState")
    R.HorseJump     = rem("HorseRide", "JumpRequest")
    R.HorseDismount = rem("HorseRide", "DismountRequest")
    R.HorseMarketReq = rem("HorseMarket", "Request")
    R.CultReq       = rem("PhysicalCultivation", "Remotes", "Request")
    R.CultEvt       = rem("PhysicalCultivation", "Remotes", "Event")
    R.TomeState     = rem("TomeShared", "Remotes", "GetState") or rem("TomeShared", "GetState")
end
loadRemotes()

local OreCfg
pcall(function() OreCfg = require(rem("MiningSystem", "OreConfig")) end)

local function char() return lp.Character end
local function hrp() local c = lp.Character; return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c = lp.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local notify = function(msg) print("[thawornHuB·SUWANA] " .. tostring(msg)) end
local function setStatus(s) State.status = s end

-- ==========================================
-- เอนจินเคลื่อนที่ v2.0: WalkPath (Pathfinding + กันวน/กันลอย) / GroundGlide / Fly
-- ==========================================
local Move = {target = nil, hold = nil, cancel = false, seq = 0}
local function groundY(x, z, fallbackY)
    local p = RaycastParams.new()
    p.FilterType = Enum.RaycastFilterType.Exclude
    p.FilterDescendantsInstances = {char()}
    local res = workspace:Raycast(Vector3.new(x, fallbackY + 60, z), Vector3.new(0, -140, 0), p)
    return res and res.Position.Y or fallbackY
end

bind(RS.Heartbeat:Connect(function(dt)
    local r = hrp()
    if not r then return end
    if Move.target then
        if Cfg.MoveMode == "GroundGlide" then
            local flat = Vector3.new(Move.target.X - r.Position.X, 0, Move.target.Z - r.Position.Z)
            local m = flat.Magnitude
            if m > 0.05 then
                local step = math.min(m, Cfg.Speed * dt)
                local nx = r.Position.X + flat.Unit.X * step
                local nz = r.Position.Z + flat.Unit.Z * step
                local ny = groundY(nx, nz, r.Position.Y) + 3.0
                r.CFrame = CFrame.new(nx, ny, nz) * (r.CFrame - r.CFrame.Position)
            end
            r.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        elseif Cfg.MoveMode == "Fly" then
            local d = Move.target - r.Position
            local m = d.Magnitude
            if m > 0.05 then
                local step = math.min(m, Cfg.Speed * dt)
                r.CFrame = r.CFrame + d.Unit * step
            end
            r.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        end
    elseif Move.hold and Cfg.MoveMode ~= "WalkPath" then
        r.CFrame = Move.hold
        r.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        r.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
    end
end))
bind(RS.Stepped:Connect(function()
    if Cfg.Noclip and Cfg.MoveMode ~= "WalkPath" and (Move.target or Move.hold) then
        local c = char()
        if c then for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end end end
    end
end))

local function flatDist(a, b)
    return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function isSeated()
    local h = hum()
    if h and (h.Sit or h.SeatPart ~= nil) then return true end
    local c = char()
    if c then
        local ph = c:GetAttribute("HorseMountPhase")
        if ph == "Mount" or ph == "Ride" or ph == "Riding" then return true end
    end
    for _, hm in ipairs(CollectionService:GetTagged("RideableHorse")) do
        if hm:GetAttribute("RiderUserId") == lp.UserId then return true end
    end
    return false
end

local function setHorseThrottle(on)
    if R.HorseThrottle then
        pcall(function() R.HorseThrottle:FireServer(on and true or false) end)
    end
end

local lastHorseFailT = 0
local sprintHeld = false
local horseControls, origGetMoveVector, horseDesiredDir = nil, nil, nil
local horseActiveCtrl, origActiveMoveVec = nil, nil
local horseKeys = {W = false, S = false, A = false, D = false}

local function setHorseKey(keyName, down)
    down = down and true or false
    if horseKeys[keyName] == down then return end
    horseKeys[keyName] = down
    if VIM then
        local kc = Enum.KeyCode[keyName]
        if kc then
            pcall(function() VIM:SendKeyEvent(down, kc, false, game) end)
        end
    end
end

local function releaseHorseKeys()
    setHorseKey("W", false)
    setHorseKey("S", false)
    setHorseKey("A", false)
    setHorseKey("D", false)
end

local function computeCamRelMove(dir)
    local cam = workspace.CurrentCamera
    if not cam or not dir or dir.Magnitude < 0.05 then return nil end
    local cf = cam.CFrame
    local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
    local right = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
    if look.Magnitude < 0.01 or right.Magnitude < 0.01 then return nil end
    local uLook, uRight = look.Unit, right.Unit
    return Vector3.new(dir:Dot(uRight), 0, -dir:Dot(uLook))
end

local function findGameControlModule()
    -- 1. ลอง require(PlayerModule):GetControls() ปกติก่อน
    local ok, ctrl = pcall(function()
        local ps = lp:FindFirstChild("PlayerScripts")
        if not ps then return nil end
        local pm = ps:FindFirstChild("PlayerModule") or ps:WaitForChild("PlayerModule", 1)
        return pm and require(pm):GetControls() or nil
    end)
    if ok and ctrl and type(ctrl.GetMoveVector) == "function" then
        return ctrl
    end
    -- 2. Fallback: ถ้า require() ล้มเหลวใน sandbox (เช่น mv=ERR ใน telemetry) -> ค้นหา ControlModule ตัวจริงจาก getgc(true)
    if type(getgc) == "function" then
        local okGC, objs = pcall(getgc, true)
        if okGC and type(objs) == "table" then
            for i = 1, #objs do
                local v = objs[i]
                if type(v) == "table" then
                    local okCheck, match = pcall(function()
                        return type(rawget(v, "GetMoveVector")) == "function"
                            and rawget(v, "activeController") ~= nil
                    end)
                    if okCheck and match then
                        return v
                    end
                end
            end
        end
    end
    return nil
end

local function ensureHorseControlsHook()
    if not origGetMoveVector then
        local ctrl = findGameControlModule()
        if ctrl and type(ctrl.GetMoveVector) == "function" then
            horseControls = ctrl
            local targetFn = ctrl.GetMoveVector
            if type(hookfunction) == "function" then
                local okH, oldFn = pcall(hookfunction, targetFn, function(self, ...)
                    if horseDesiredDir and horseDesiredDir.Magnitude > 0.05 then
                        local v = computeCamRelMove(horseDesiredDir)
                        if v then return v end
                    end
                    return origGetMoveVector(self, ...)
                end)
                if okH and oldFn then
                    origGetMoveVector = oldFn
                end
            end
            if not origGetMoveVector then
                origGetMoveVector = targetFn
                ctrl.GetMoveVector = function(self, ...)
                    if horseDesiredDir and horseDesiredDir.Magnitude > 0.05 then
                        local v = computeCamRelMove(horseDesiredDir)
                        if v then return v end
                    end
                    return origGetMoveVector(self, ...)
                end
            end
        else
            return false
        end
    end

    -- รองรับกรณี Roblox สลับ activeController ภายหลัง (เช่น Keyboard <-> TouchThumbstick บน MuMu)
    local curActive = horseControls and horseControls.activeController
    if curActive and curActive ~= horseActiveCtrl and type(curActive.GetMoveVector) == "function" then
        if horseActiveCtrl and origActiveMoveVec and type(hookfunction) ~= "function" then
            pcall(function() horseActiveCtrl.GetMoveVector = origActiveMoveVec end)
        end
        horseActiveCtrl = curActive
        local activeTarget = curActive.GetMoveVector
        if type(hookfunction) == "function" then
            local okA, oldA = pcall(hookfunction, activeTarget, function(self, ...)
                if horseDesiredDir and horseDesiredDir.Magnitude > 0.05 then
                    local v = computeCamRelMove(horseDesiredDir)
                    if v then return v end
                end
                return origActiveMoveVec(self, ...)
            end)
            if okA and oldA then
                origActiveMoveVec = oldA
            end
        end
        if not origActiveMoveVec then
            origActiveMoveVec = activeTarget
            curActive.GetMoveVector = function(self, ...)
                if horseDesiredDir and horseDesiredDir.Magnitude > 0.05 then
                    local v = computeCamRelMove(horseDesiredDir)
                    if v then return v end
                end
                return origActiveMoveVec(self, ...)
            end
        end
    end
    return true
end

local function restoreHorseControlsHook()
    horseDesiredDir = nil
    releaseHorseKeys()
    if horseControls and origGetMoveVector then
        pcall(function() horseControls.GetMoveVector = origGetMoveVector end)
        origGetMoveVector = nil
        horseControls = nil
    end
    if horseActiveCtrl and origActiveMoveVec then
        pcall(function() horseActiveCtrl.GetMoveVector = origActiveMoveVec end)
        origActiveMoveVec = nil
        horseActiveCtrl = nil
    end
end

local function setSprint(on)
    on = on and true or false
    if sprintHeld == on then return end
    sprintHeld = on
    if VIM then
        pcall(function()
            VIM:SendKeyEvent(on, Enum.KeyCode.LeftShift, false, game)
        end)
    end
end

local function stopHorseMotion()
    horseDesiredDir = nil
    releaseHorseKeys()
    local h = hum()
    local seat = h and h.SeatPart
    if seat then
        if seat:IsA("VehicleSeat") then
            pcall(function()
                seat.ThrottleFloat = 0
                seat.SteerFloat = 0
            end)
        end
        pcall(function()
            local horseModel = seat:FindFirstAncestorOfClass("Model")
            local horseHum = horseModel and horseModel:FindFirstChildOfClass("Humanoid")
            if horseHum and horseHum ~= h and horseModel.PrimaryPart then
                horseHum:MoveTo(horseModel.PrimaryPart.Position)
            end
        end)
    end
    if h then
        pcall(function() h:Move(Vector3.zero, false) end)
    end
    setHorseThrottle(false)
end

local function steerHorseToward(targetPos)
    local r, h = hrp(), hum()
    if not r or not h then return false end
    local seat = h.SeatPart
    local origin = seat and seat.Position or r.Position
    local flatDir = Vector3.new(targetPos.X - origin.X, 0, targetPos.Z - origin.Z)
    if flatDir.Magnitude < 1.5 then
        horseDesiredDir = nil
        return false
    end
    local unitDir = flatDir.Unit

    -- หัน yaw ของ CurrentCamera ตรงหาจุดหมาย + กด W เสมอ (และส่ง GetMoveVector ควบคู่ถ้า hook ติด)
    -- เพราะกล้องหันตรงหา unitDir อยู่แล้ว ทิศ W จึงตรงกับ horseDesiredDir 100% ไม่ขัดกัน!
    local cam = workspace.CurrentCamera
    if cam then
        local cp = cam.CFrame.Position
        local curLookY = cam.CFrame.LookVector.Y
        local aim = Vector3.new(cp.X + unitDir.X * 25, cp.Y + curLookY * 25, cp.Z + unitDir.Z * 25)
        pcall(function()
            cam.CFrame = CFrame.lookAt(cp, aim)
        end)
    end
    if ensureHorseControlsHook() then
        horseDesiredDir = unitDir
    end
    pcall(function() h:Move(unitDir, false) end)
    if seat and seat:IsA("VehicleSeat") then
        pcall(function()
            seat.ThrottleFloat = 1
            seat.SteerFloat = 0
        end)
    end
    -- ถ้ารถ/ม้ายังไม่ขยับ (เช่น ปุ่ม W ถูกกดตอนกำลังขึ้นม้าแล้วเกมกลืนอินพุต) ให้รีเฟรช W ใหม่
    if r.AssemblyLinearVelocity.Magnitude < 1.5 and horseKeys.W then
        setHorseKey("W", false)
    end
    setHorseKey("A", false)
    setHorseKey("D", false)
    setHorseKey("S", false)
    setHorseKey("W", true)
    setHorseThrottle(true)
    return true
end

local function dismountHorse()
    stopHorseMotion()
    if not isSeated() then return end
    if R.HorseDismount then
        pcall(function() R.HorseDismount:FireServer() end)
    end
    local h = hum()
    if h then
        h.Sit = false
        h.Jump = true
    end
    local t0 = tick()
    while alive and (isSeated() or (char() and char():GetAttribute("HorseMountPhase") == "Dismount")) and (tick() - t0) < 1.2 do
        task.wait(0.08)
    end
end

local function clickHorseButtonInGui()
    local pg = lp:FindFirstChild("PlayerGui")
    if not pg or type(firesignal) ~= "function" then return false end
    for _, inst in ipairs(pg:GetDescendants()) do
        if inst:IsA("GuiButton") and inst.Visible then
            local nl = tostring(inst.Name or ""):lower()
            local txt = (inst:IsA("TextButton") and tostring(inst.Text or "")) or ""
            local tx = txt:lower()
            if nl:find("horse") or nl:find("ม้า") or tx:find("เรียกม้า") or tx:find("horse") then
                pcall(firesignal, inst.Activated)
                pcall(firesignal, inst.MouseButton1Click)
                return true
            end
        end
    end
    return false
end

local function pivotPos(o)
    if not o then return nil end
    if o:IsA("Model") then local ok, c = pcall(function() return o:GetPivot() end); return ok and c.Position or nil end
    if o:IsA("BasePart") then return o.Position end
    return nil
end

local function pickDriverPrompt(horseModel)
    if not horseModel then return nil end
    local best = nil
    for _, pr in ipairs(horseModel:GetDescendants()) do
        if pr:IsA("ProximityPrompt") and pr.Enabled then
            local act = tostring(pr.ActionText or "")
            local nl = tostring(pr.Name or ""):lower()
            if act:find("ซ้อนท้าย") == nil and not nl:find("passenger") and not nl:find("back") then
                if nl == "rideprompt" or act:find("ขี่ม้า") ~= nil then
                    return pr
                end
                best = best or pr
            end
        end
    end
    return best
end

local function pickDriverSeat(horseModel)
    if not horseModel then return nil end
    local fallback = nil
    for _, s in ipairs(horseModel:GetDescendants()) do
        if s:IsA("VehicleSeat") then
            return s
        elseif s:IsA("Seat") then
            local nl = tostring(s.Name or ""):lower()
            if not nl:find("passenger") and not nl:find("back") and not nl:find("rear") and not nl:find("pillion") then
                fallback = fallback or s
            end
        end
    end
    return fallback
end

local function isPassengerOnOtherHorse()
    local h = hum()
    if h and h.SeatPart then
        local sn = tostring(h.SeatPart.Name or ""):lower()
        if sn:find("passenger") or sn:find("back") or sn:find("rear") or sn:find("pillion") then
            return true
        end
    end
    for _, hm in ipairs(CollectionService:GetTagged("RideableHorse")) do
        if hm:GetAttribute("PassengerUserId") == lp.UserId and hm:GetAttribute("RiderUserId") ~= lp.UserId then
            return true
        end
    end
    return false
end

local function findNearbyHorse(maxDist)
    local r = hrp()
    if not r then return nil end
    maxDist = maxDist or 120
    local uid = tostring(lp.UserId)
    local myName = tostring(lp.Name or ""):lower()
    local myDisp = tostring(lp.DisplayName or ""):lower()
    local bestOwn, dOwn = nil, maxDist

    -- เช็คจาก tag "RideableHorse" ก่อน (ตรงตาม HorseRideClient จริง)
    local candidates = CollectionService:GetTagged("RideableHorse")
    if #candidates == 0 then
        candidates = workspace:GetChildren()
    end

    for _, inst in ipairs(candidates) do
        if inst:IsA("Model") and inst:IsDescendantOf(workspace) then
            local pos = pivotPos(inst)
            -- กรองม้าใต้ดิน (Y = -187 / -216)
            if pos and math.abs(pos.Y - r.Position.Y) <= 22 then
                local d = flatDist(r.Position, pos)
                if d <= maxDist then
                    local prompt = pickDriverPrompt(inst)
                    local seat = pickDriverSeat(inst)
                    local actTxt = (prompt and tostring(prompt.ActionText or "")) or ""
                    local objTxt = (prompt and tostring(prompt.ObjectText or "")) or ""
                    local objLow = objTxt:lower()
                    local riderId = inst:GetAttribute("RiderUserId")
                    local alreadyHasOtherRider = (riderId ~= nil and riderId ~= 0 and riderId ~= lp.UserId)
                    local isPassengerOnly = actTxt:find("ซ้อนท้าย") ~= nil

                    local isMine = tostring(inst.Name):find(uid, 1, true) ~= nil
                        or inst:GetAttribute("Owner") == lp.UserId
                        or inst:GetAttribute("OwnerUserId") == lp.UserId
                        or (myName ~= "" and objLow:find(myName, 1, true) ~= nil)
                        or (myDisp ~= "" and objLow:find(myDisp, 1, true) ~= nil)
                        or riderId == lp.UserId

                    -- ห้ามไปนั่งซ้อนท้ายม้าของคนอื่นเด็ดขาด (เช่น ม้าบ้านของ Matubtap)
                    if isMine and not alreadyHasOtherRider and not isPassengerOnly and (prompt or seat) then
                        if d < dOwn then
                            dOwn = d
                            bestOwn = {model = inst, pos = pos, prompt = prompt, seat = seat, dist = d}
                        end
                    end
                end
            end
        end
    end
    return bestOwn
end

local function mountHorseObj(horse, mySeq)
    if not horse then return false end
    local r, h = hrp(), hum()
    if not r or not h then return false end

    setStatus(string.format("เดินไปขึ้นม้า (ห่าง %.0f หน่วย)...", horse.dist))
    local walkT = tick()
    local lastPos = r.Position
    local lastCheckT = tick()
    while alive and not Move.cancel and mySeq == Move.seq and not isSeated() and (tick() - walkT) < 5 do
        r, h = hrp(), hum()
        if not r or not h then return false end
        local hp = pivotPos(horse.model) or horse.pos
        -- เดินเข้าหาด้านข้าง/หน้าของม้า (กันไปยืนข้างหลังแล้วโดนจับนั่งซ้อนท้าย)
        local root = horse.model and (horse.model.PrimaryPart or horse.model:FindFirstChild("HumanoidRootPart"))
        local frontSide = hp
        if root then
            frontSide = root.Position + root.CFrame.LookVector * 2.0 + root.CFrame.RightVector * 2.5
        end
        local d = flatDist(r.Position, frontSide)
        if d <= 8 or flatDist(r.Position, hp) <= 7.5 then break end
        h:MoveTo(frontSide)
        if (tick() - lastCheckT) >= 1.0 then
            if flatDist(r.Position, lastPos) < 1.2 then
                h.Jump = true
            end
            lastPos = r.Position
            lastCheckT = tick()
        end
        task.wait(0.12)
    end

    if not alive or Move.cancel or mySeq ~= Move.seq then return false end
    if isSeated() then return true end
    if horse.prompt and horse.prompt.Enabled then
        if type(fireproximityprompt) == "function" then
            pcall(fireproximityprompt, horse.prompt)
        end
        local w0 = tick()
        while alive and not Move.cancel and mySeq == Move.seq and not isSeated() and (tick() - w0) < 0.6 do
            task.wait(0.08)
        end
        if not isSeated() and not Move.cancel and mySeq == Move.seq and VIM then
            pcall(function()
                VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
                task.wait(0.08)
                VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
            end)
        end
    end

    local waitT = tick()
    while alive and not Move.cancel and mySeq == Move.seq and not isSeated() and (tick() - waitT) < 1.0 do
        task.wait(0.1)
    end

    if not isSeated() and not Move.cancel and mySeq == Move.seq and horse.seat and h then
        pcall(function() horse.seat:Sit(h) end)
        task.wait(0.3)
    end
    -- ถ้านั่งเบาะหลัง/ซ้อนท้าย ให้ลงทันทีและคืน false
    if isPassengerOnOtherHorse() then
        setStatus("นั่งผิดเบาะ (หลังม้า) — ลงอัตโนมัติ")
        dismountHorse()
        return false
    end
    return isSeated()
end

local function trySummonHorse(mySeq)
    if not Cfg.AutoHorse or isSeated() then return isSeated() end
    if not alive or Move.cancel or mySeq ~= Move.seq then return false end
    if (tick() - lastHorseFailT) < 20 then return false end

    -- 1. ถ้ามีม้าอยู่ใกล้ๆ แล้ว เดินไปขึ้นเลยไม่ต้องเรียกซ้ำ
    local horse = findNearbyHorse(90)
    if horse then
        if mountHorseObj(horse, mySeq) then return true end
    end

    if not alive or Move.cancel or mySeq ~= Move.seq then return false end

    -- 2. บันทึกตำแหน่ง Y ของม้าที่มีอยู่ก่อนเรียก เพื่อจับได้ทั้ง "ม้าใหม่" และ "ม้าเดิมที่ถูกย้ายจากใต้ดิน (Y=-200) ขึ้นมาบนพื้น"
    local existingHorseY = {}
    for _, hm in ipairs(CollectionService:GetTagged("RideableHorse")) do
        local p = pivotPos(hm)
        existingHorseY[hm] = p and p.Y or -9999
    end

    -- เรียกม้า (ถ้าม้าเดิมอยู่นอกระยะ Toggle ครั้งแรกจะ "เก็บม้า" -> ตรวจจับแล้ว Toggle ซ้ำ 1 ครั้งเพื่อเรียกมาข้างตัว!)
    if R.HorseMarketReq and R.HorseMarketReq:IsA("RemoteFunction") then
        local function scanRaisedHorse(timeoutSec)
            local t0 = tick()
            while alive and not Move.cancel and mySeq == Move.seq and not isSeated() and not horse and (tick() - t0) < timeoutSec do
                horse = findNearbyHorse(120)
                if not horse then
                    local r = hrp()
                    if r then
                        for _, hm in ipairs(CollectionService:GetTagged("RideableHorse")) do
                            if hm:IsDescendantOf(workspace) then
                                local pos = pivotPos(hm)
                                if pos and math.abs(pos.Y - r.Position.Y) <= 22 then
                                    local prevY = existingHorseY[hm]
                                    local isNewOrRaised = (prevY == nil) or (prevY < r.Position.Y - 40)
                                    local riderId = hm:GetAttribute("RiderUserId")
                                    if isNewOrRaised and (riderId == nil or riderId == 0 or riderId == lp.UserId) then
                                        local prompt = pickDriverPrompt(hm)
                                        local seat = pickDriverSeat(hm)
                                        if prompt or seat then
                                            horse = {model = hm, pos = pos, prompt = prompt, seat = seat, dist = flatDist(r.Position, pos)}
                                            break
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
                task.wait(0.15)
            end
        end

        setStatus("กำลังเรียกม้า (HorseMarket)...")
        local okCall, callRes = pcall(function() return R.HorseMarketReq:InvokeServer("Toggle") end)
        scanRaisedHorse(1.8)

        -- ถ้าไม่มีม้าโผล่ (อาจเผลอเก็บม้าเก่าที่อยู่นอกระยะ) -> ตรวจจับและ Toggle ซ้ำอีก 1 ครั้ง
        if not horse and not isSeated() and not Move.cancel and mySeq == Move.seq then
            local r = hrp()
            local wasDespawned = false
            for hm, prevY in pairs(existingHorseY) do
                if not hm.Parent then
                    wasDespawned = true; break
                end
                local np = pivotPos(hm)
                if r and prevY > -40 and (not np or np.Y < r.Position.Y - 40) then
                    wasDespawned = true; break
                end
            end
            if wasDespawned or (okCall and callRes == false) then
                setStatus("ม้าเก่าอยู่นอกระยะ — กำลังเรียกมาข้างตัว...")
                task.wait(0.35)
                pcall(function() R.HorseMarketReq:InvokeServer("Toggle") end)
                scanRaisedHorse(2.8)
            end
        end
    else
        setStatus("กำลังกด H เรียกม้า...")
        if VIM then
            pcall(function()
                VIM:SendKeyEvent(true, Enum.KeyCode.H, false, game)
                task.wait(0.08)
                VIM:SendKeyEvent(false, Enum.KeyCode.H, false, game)
            end)
        end
        local tH = tick()
        while alive and not Move.cancel and mySeq == Move.seq and not isSeated() and not horse and (tick() - tH) < 2.2 do
            horse = findNearbyHorse(120)
            task.wait(0.15)
        end
        if not horse and not isSeated() and not Move.cancel and mySeq == Move.seq then
            clickHorseButtonInGui()
            local t1 = tick()
            while alive and not Move.cancel and mySeq == Move.seq and not isSeated() and not horse and (tick() - t1) < 2.0 do
                horse = findNearbyHorse(120)
                task.wait(0.15)
            end
        end
    end

    if not alive or Move.cancel or mySeq ~= Move.seq then return false end
    if isSeated() then return true end

    -- 3. เจอม้าที่เพิ่งเกิดแล้ว -> เดินไปขึ้นม้าจริง!
    if horse and mountHorseObj(horse, mySeq) then
        setStatus("ขึ้นม้าแล้ว — ออกเดินทาง!")
        return true
    end

    lastHorseFailT = tick()
    return false
end

-- พิกัดจริงจาก LiveBridge AutoDump (PlaceId 112090289664622)
local MINE_ENTRANCE_POS = Vector3.new(-963.00, 31.00, -871.00)  -- Workspace.MiningCaveEntrance (เมืองสุวรรณ)
local MINE_CORE_POS     = Vector3.new(-1080.00, -3.00, -950.00)  -- Workspace.OreSpawnPoints (เมืองสุวรรณ)
local REDCLIFF_MINE_POS = Vector3.new(-5429.00, 224.22, -3586.30) -- เหมืองผาแดง (RedCliffForge)
local SELL_NPC_POS      = Vector3.new(-133.22, 16.96, 902.09)   -- Workspace.คนรับขายของ
local BROOM_POS         = Vector3.new(-130.97, 26.48, -316.12)  -- Workspace.WatThai_2470.20_ที่วางไม้กวาด
local TEMPLE_SWEEP_POS  = Vector3.new(-180.00, 25.00, -330.00)  -- Workspace.TempleTrashPiles

local function findOpenEscapeDir(origin)
    local p = RaycastParams.new()
    p.FilterType = Enum.RaycastFilterType.Exclude
    p.FilterDescendantsInstances = {char()}
    local bestDir, bestLen = nil, 0
    for i = 0, 7 do
        local ang = (math.pi * 2 / 8) * i
        local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
        local res = workspace:Raycast(origin + Vector3.new(0, 1.5, 0), dir * 28, p)
        local len = res and (res.Position - origin).Magnitude or 28
        if len > bestLen then
            bestLen = len
            bestDir = dir
        end
    end
    return bestDir, bestLen
end

local function computeSmartPath(fromPos, toPos)
    for _, radius in ipairs({1.6, 1.1}) do
        local path = PathfindingService:CreatePath({
            AgentRadius = radius,
            AgentHeight = 4.5,
            AgentCanJump = true,
            WaypointSpacing = 4,
        })
        local ok = pcall(function() path:ComputeAsync(fromPos, toPos) end)
        if ok and path.Status == Enum.PathStatus.Success then
            local wps = path:GetWaypoints()
            if #wps >= 2 then return wps end
        end
    end
    return {}
end

local function walkPathTo(pos, stopDist, timeout, allowHorse)
    local r, h = hrp(), hum()
    if not r or not h then return false end
    stopDist = math.max(stopDist or 3.5, 4.5)
    timeout = timeout or 60
    local t0 = tick()
    Move.cancel = false
    local mySeq = Move.seq

    local useHorse = (allowHorse ~= false) and Cfg.AutoHorse
    local initDist = flatDist(r.Position, pos)
    -- คำนวณ timeout ตามระยะทางจริง (กันหมดเวลากลางทางตอนอยู่ไกล เช่น 5,500 studs)
    timeout = math.max(timeout or 60, initDist / 12 + 30)
    local usedHorse = false
    if useHorse and initDist > (Cfg.HorseMinDist or 55) then
        setStatus(string.format("เรียกม้าเดินทาง (อีก %.0f หน่วย)...", initDist))
        usedHorse = trySummonHorse(mySeq)
    end

    local stuckCount = 0
    local horseStuckCount = 0
    local bestProgressDist = initDist
    local lastProgressT = tick()
    local cachedHorseWps = {}
    local lastHorsePathT = 0
    while alive and not Move.cancel and mySeq == Move.seq and (tick() - t0) < timeout do
        r, h = hrp(), hum()
        if not r or not h then break end
        local dTotal = flatDist(r.Position, pos)
        if dTotal <= stopDist then
            if isSeated() or usedHorse then dismountHorse() end
            return true
        end

        -- ตรวจจับการเดิน/ขี่ม้าหมุนวนเป็นวงกลม (ให้เวลาม้าอ้อมสิ่งกีดขวางมากขึ้น ไม่รีบลงม้า)
        local progWindow = isSeated() and 14.0 or 4.5
        if dTotal < bestProgressDist - 6 then
            bestProgressDist = dTotal
            lastProgressT = tick()
            horseStuckCount = 0
        elseif (tick() - lastProgressT) >= progWindow then
            lastProgressT = tick()
            if isSeated() then
                horseStuckCount = horseStuckCount + 1
                if horseStuckCount >= 2 then
                    setStatus("ม้าติดสิ่งกีดขวางนาน — ลงม้าเดินต่อ")
                    dismountHorse()
                    usedHorse = false
                    horseStuckCount = 0
                    stuckCount = 0
                else
                    setStatus("ม้ากำลังอ้อมสิ่งกีดขวาง...")
                    if R.HorseJump then pcall(function() R.HorseJump:FireServer() end) end
                    local eDir, eLen = findOpenEscapeDir(r.Position)
                    if eDir and eLen > 8 then
                        steerHorseToward(r.Position + eDir * math.min(eLen - 2, 26))
                        task.wait(0.6)
                    end
                end
            else
                stuckCount = stuckCount + 1
                setStatus("เดินวน/ติดสิ่งกีดขวาง — กำลังหาทางใหม่")
                h.Jump = true
                if stuckCount >= 3 then break end
            end
        end

        if isSeated() then
            if isPassengerOnOtherHorse() then
                setStatus("เผลอนั่งซ้อนท้ายม้าคนอื่น — ลงทันทีแล้วเรียกม้าตัวเอง")
                dismountHorse()
                usedHorse = false
            else
                setSprint(false)
                setHorseThrottle(true)
                setStatus(string.format("กำลังขี่ม้าไปเป้าหมาย (อีก %.0f หน่วย)", dTotal))
            end
        else
            setSprint(dTotal > 20)
            setStatus(string.format("กำลังวิ่งไปเป้าหมาย (อีก %.0f หน่วย)", dTotal))
        end

        -- แบ่งเส้นทางทีละไม่เกิน 120 studs กัน PathfindingService ล้มเหลวในระยะไกล
        local goal = pos
        if dTotal > 140 then
            local dir = Vector3.new(pos.X - r.Position.X, 0, pos.Z - r.Position.Z).Unit
            local nx = r.Position.X + dir.X * 120
            local nz = r.Position.Z + dir.Z * 120
            goal = Vector3.new(nx, groundY(nx, nz, r.Position.Y) + 2, nz)
        end

        if isSeated() then
            -- ตอนขี่ม้า: คำนวณ Pathfinding แค่ทุก 1.5 วินาทีเท่านั้น (ห้ามคำนวณซ้ำทุกเฟรมตอน path ว่าง!)
            if (tick() - lastHorsePathT) >= 1.5 then
                lastHorsePathT = tick()
                local startGround = Vector3.new(r.Position.X, groundY(r.Position.X, r.Position.Z, r.Position.Y) + 1.5, r.Position.Z)
                cachedHorseWps = computeSmartPath(startGround, goal)
            end

            local horseAim = nil
            if #cachedHorseWps >= 2 then
                for la = 2, #cachedHorseWps do
                    local wp = cachedHorseWps[la]
                    if flatDist(r.Position, wp.Position) >= 18 then
                        horseAim = wp.Position
                        if wp.Action == Enum.PathWaypointAction.Jump and R.HorseJump then
                            pcall(function() R.HorseJump:FireServer() end)
                        end
                        break
                    end
                end
            end

            if not horseAim or flatDist(r.Position, horseAim) < 4 then
                local directDir = Vector3.new(goal.X - r.Position.X, 0, goal.Z - r.Position.Z)
                if directDir.Magnitude > 0.5 then
                    directDir = directDir.Unit
                    local rp = RaycastParams.new()
                    rp.FilterType = Enum.RaycastFilterType.Exclude
                    rp.RespectCanCollide = true
                    local excl = {char()}
                    for _, hm in ipairs(CollectionService:GetTagged("RideableHorse")) do
                        table.insert(excl, hm)
                    end
                    rp.FilterDescendantsInstances = excl
                    local hit = workspace:Raycast(r.Position + Vector3.new(0, 4.5, 0), directDir * 22, rp)
                    horseAim = goal
                    if hit and hit.Normal.Y < 0.35 then
                        local baseAng = math.atan2(directDir.Z, directDir.X)
                        local bestDir, bestLen = nil, 0
                        for _, offsetDeg in ipairs({35, -35, 65, -65, 90, -90}) do
                            local ang = baseAng + math.rad(offsetDeg)
                            local testDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
                            local tr = workspace:Raycast(r.Position + Vector3.new(0, 4.5, 0), testDir * 30, rp)
                            local len = tr and (tr.Position - r.Position).Magnitude or 30
                            if len > bestLen then
                                bestLen = len
                                bestDir = testDir
                            end
                        end
                        if bestDir and bestLen > 8 then
                            horseAim = r.Position + bestDir * 28
                        end
                        if R.HorseJump then pcall(function() R.HorseJump:FireServer() end) end
                    end
                else
                    horseAim = pos
                end
            end

            if h:GetState() == Enum.HumanoidStateType.Swimming and R.HorseJump then
                pcall(function() R.HorseJump:FireServer() end)
            end
            steerHorseToward(horseAim)
            task.wait(0.08)
        else
            local wps = computeSmartPath(r.Position, goal)

            if #wps < 2 then
            local lastPos = r.Position
            local segT = tick()
            -- ถ้าระยะใกล้ (<= 35 studs เช่น แร่ในถ้ำ) ให้เดินตรงหาเป้าเลย ห้ามหนีไปทางโล่ง!
            local fallbackTarget = goal
            if dTotal > 35 then
                local escDir, escLen = findOpenEscapeDir(r.Position)
                if escDir and escLen > 8 then
                    fallbackTarget = r.Position + escDir * math.min(escLen - 2, 18)
                end
            end
            if isSeated() then steerHorseToward(goal) else h:MoveTo(fallbackTarget) end
            while alive and not Move.cancel and (tick() - segT) < 1.2 do
                r, h = hrp(), hum()
                if not r or not h then break end
                if flatDist(r.Position, pos) <= stopDist then
                    if isSeated() or usedHorse then dismountHorse() end
                    return true
                end
                if isSeated() then steerHorseToward(goal) end
                task.wait(0.12)
            end
            r = hrp()
            if r and flatDist(r.Position, lastPos) < 1.5 then
                stuckCount = stuckCount + 1
                if isSeated() and stuckCount >= 2 then
                    setStatus("ม้าติดสิ่งกีดขวาง — ลงม้าเดินต่อเอง")
                    dismountHorse()
                    usedHorse = false
                    stuckCount = 0
                else
                    setStatus("ติดผนัง/ประตู — กำลังหาทางออกอัตโนมัติ")
                    if isSeated() and R.HorseJump then
                        pcall(function() R.HorseJump:FireServer() end)
                    else
                        h.Jump = true
                    end
                    local eDir, eLen = findOpenEscapeDir(r.Position)
                    local side = (eDir and eLen > 6) and (eDir * math.min(eLen - 1, 14)) or (r.CFrame.RightVector * ((stuckCount % 2 == 0) and 8 or -8))
                    if isSeated() then steerHorseToward(r.Position + side) else h:MoveTo(r.Position + side) end
                    task.wait(0.45)
                    if stuckCount >= 4 then break end
                end
            else
                stuckCount = 0
            end
        else
            local lastCheckPos = r.Position
            local lastCheckT = tick()
            local needRecompute = false
            for idx = 2, #wps do
                if not alive or Move.cancel or mySeq ~= Move.seq or (tick() - t0) >= timeout then break end
                r, h = hrp(), hum()
                if not r or not h then break end
                if flatDist(r.Position, pos) <= stopDist then
                    if isSeated() or usedHorse then dismountHorse() end
                    return true
                end

                local wp = wps[idx]
                local steerTarget = wp.Position
                if isSeated() then
                    -- สำหรับม้า ใช้ lookahead 18 studs เพื่อไม่ให้ม้าเลี้ยววนรอบ waypoint ใกล้ตัว
                    for la = idx, #wps do
                        steerTarget = wps[la].Position
                        if flatDist(r.Position, steerTarget) >= 18 then break end
                    end
                end
                local st = h:GetState()
                local inWater = (st == Enum.HumanoidStateType.Swimming)
                local climbing = (wp.Position.Y - r.Position.Y) > 1.8
                if wp.Action == Enum.PathWaypointAction.Jump or inWater or climbing then
                    if isSeated() and R.HorseJump then
                        pcall(function() R.HorseJump:FireServer() end)
                    else
                        h.Jump = true
                    end
                end
                if isSeated() then steerHorseToward(steerTarget) else h:MoveTo(wp.Position) end

                local wpT = tick()
                while alive and not Move.cancel and mySeq == Move.seq and (tick() - wpT) < 2.2 do
                    r, h = hrp(), hum()
                    if not r or not h then break end
                    if flatDist(r.Position, pos) <= stopDist then
                        if isSeated() or usedHorse then dismountHorse() end
                        return true
                    end
                    local reachDist = isSeated() and 10 or 3.5
                    if flatDist(r.Position, wp.Position) <= reachDist then
                        break
                    end
                    -- ช่วยกระโดดขึ้นจากน้ำ/เนินเขาอัตโนมัติระหว่างเดิน
                    if h:GetState() == Enum.HumanoidStateType.Swimming then
                        if isSeated() and R.HorseJump then
                            pcall(function() R.HorseJump:FireServer() end)
                        else
                            h.Jump = true
                        end
                    end
                    if isSeated() then steerHorseToward(steerTarget) end
                    if (tick() - lastCheckT) >= 1.2 then
                        if flatDist(r.Position, lastCheckPos) < 1.5 then
                            stuckCount = stuckCount + 1
                            if isSeated() and stuckCount >= 2 then
                                setStatus("ม้าติดสิ่งกีดขวาง — ลงม้าเดินต่อเอง")
                                dismountHorse()
                                usedHorse = false
                                stuckCount = 0
                                needRecompute = true
                                break
                            else
                                if isSeated() and R.HorseJump then
                                    pcall(function() R.HorseJump:FireServer() end)
                                else
                                    h.Jump = true
                                end
                                local eDir, eLen = findOpenEscapeDir(r.Position)
                                local side = (eDir and eLen > 6) and (eDir * math.min(eLen - 1, 14)) or (r.CFrame.RightVector * ((stuckCount % 2 == 0) and 8 or -8))
                                if isSeated() then steerHorseToward(r.Position + side) else h:MoveTo(r.Position + side) end
                                task.wait(0.4)
                                if stuckCount >= 3 then break end
                                needRecompute = true
                                break
                            end
                        else
                            stuckCount = 0
                        end
                        lastCheckPos = r.Position
                        lastCheckT = tick()
                    end
                    task.wait(0.1)
                end
                if needRecompute or stuckCount >= 3 then break end
            end
            end
        end
    end
    if not Move.cancel and mySeq == Move.seq and (isSeated() or usedHorse) then dismountHorse() end
    r = hrp()
    return not Move.cancel and mySeq == Move.seq and r ~= nil and flatDist(r.Position, pos) <= (stopDist + 1.5)
end

local function goTo(pos, stop, timeout, allowHorse)
    local r = hrp()
    if not r then return false end
    if Cfg.InstantTP then r.CFrame = CFrame.new(pos); return true end
    if Cfg.MoveMode == "WalkPath" then
        Move.hold = nil
        Move.target = nil
        return walkPathTo(pos, stop or 3.5, timeout or 45, allowHorse)
    end
    Move.hold = nil
    Move.target = pos
    Move.cancel = false
    local mySeq = Move.seq
    local t0 = tick()
    while alive and not Move.cancel and mySeq == Move.seq and Move.target do
        r = hrp()
        if not r then break end
        if (r.Position - pos).Magnitude <= (stop or 1.5) then break end
        if tick() - t0 > (timeout or 60) then break end
        task.wait()
    end
    Move.target = nil
    r = hrp()
    return not Move.cancel and mySeq == Move.seq and r ~= nil and (r.Position - pos).Magnitude <= (stop or 1.5) + 1
end
local function holdAt(pos, lookAtPos)
    if Cfg.MoveMode == "WalkPath" then
        -- ไม่เขียน CFrame ใน WalkPath เพื่อกัน Anti-Warp ดึงกลับ
        return
    end
    local look = Vector3.new(lookAtPos.X, pos.Y, lookAtPos.Z)
    Move.hold = (look - pos).Magnitude > 0.1 and CFrame.lookAt(pos, look) or CFrame.new(pos)
end
local function release()
    Move.seq = Move.seq + 1
    Move.hold = nil
    Move.target = nil
    Move.cancel = true
    setSprint(false)
    stopHorseMotion()
    local r, h = hrp(), hum()
    if h and r then
        pcall(function()
            h:MoveTo(r.Position)
            h:Move(Vector3.zero, false)
        end)
    end
end

-- (pivotPos ถูกย้ายขึ้นไปไว้ด้านบนแล้วก่อน findNearbyHorse)

-- ==========================================
-- เครื่องมือ (จอบ / ขวาน)
-- ==========================================
local function findTool(pred)
    local c, bp = char(), lp:FindFirstChild("Backpack")
    for _, holder in ipairs({c, bp}) do
        if holder then for _, t in ipairs(holder:GetChildren()) do if t:IsA("Tool") and pred(t) then return t end end end
    end
end
local function isPick(t)
    local nl = tostring(t.Name or ""):lower()
    return t:GetAttribute("IsPickaxe") == true or nl:find("pick") ~= nil or t.Name:find("อีเต้อ") ~= nil or t.Name:find("จอบ") ~= nil
end
local function isAxe(t)
    local nl = tostring(t.Name or ""):lower()
    return t:GetAttribute("WoodAxe") == true or nl:find("axe") ~= nil or t.Name:find("ขวาน") ~= nil
end
local function equip(pred)
    local t = findTool(pred)
    if t then
        if t.Parent ~= char() then
            local h = hum()
            if h then pcall(function() h:EquipTool(t) end); task.wait(0.15) end
        end
        return t
    end
    -- Fallback สำหรับระบบ ThaiBag hotbar ของ SUWANA (ช่อง 1 = อีเต้อ)
    if pred == isPick then
        if R.BagAction then
            pcall(function() R.BagAction:FireServer("hot", 1) end)
        elseif VIM then
            pcall(function()
                VIM:SendKeyEvent(true, Enum.KeyCode.One, false, game)
                task.wait(0.06)
                VIM:SendKeyEvent(false, Enum.KeyCode.One, false, game)
            end)
        end
        task.wait(0.2)
        local c = char()
        return c and c:FindFirstChildOfClass("Tool") or nil
    end
    return nil
end

-- ==========================================
-- ย่าม / เงิน
-- ==========================================
if R.BagSync then
    bind(R.BagSync.OnClientEvent:Connect(function(a1)
        pcall(function()
            local b = {}
            for _, v in ipairs((a1 and a1.bag) or {}) do
                if type(v) == "table" and v.id then b[v.id] = (b[v.id] or 0) + (v.q or 1) end
            end
            State.bag = b
        end)
    end))
end
if R.MoneyEvt then bind(R.MoneyEvt.OnClientEvent:Connect(function(v) if type(v) == "number" then State.money = v end end)) end
task.spawn(function()
    while alive do
        if R.GetBalance then pcall(function() local v = R.GetBalance:InvokeServer(); if type(v) == "number" then State.money = v end end) end
        task.wait(8)
    end
end)

-- ==========================================
-- ซื้อ/ขายของ + NPC
-- ==========================================
local function findPath(names)
    local o = workspace
    for _, n in ipairs(names) do o = o and o:FindFirstChild(n); if not o then return nil end end
    return o
end
local lastSell = 0
local function doSell()
    if not R.ItemTrade then notify("ไม่พบ Remote ขายของ"); return end
    local npc = findPath({"คนรับขายของ"})
    local p = pivotPos(npc) or SELL_NPC_POS
    local back = hrp() and hrp().Position
    setStatus("กำลังไปขายของที่คนรับขายของ...")
    if goTo(p + Vector3.new(0, 0, 4), 5, 120) and not Move.cancel then
        dismountHorse()
        task.wait(0.3)
        local ok, a, b = pcall(function() return R.ItemTrade:InvokeServer("SellAll") end)
        Stat.sold = Stat.sold + 1
        notify("ขายของ: " .. (ok and tostring(a) .. " " .. tostring(b or "") or "ผิดพลาด"))
    end
    lastSell = tick()
    if back and Cfg.AutoSell and State.mode ~= nil and not Move.cancel then goTo(back, 3, 90) end
end
local function gate()
    if Cfg.AutoSell and tick() - lastSell > Cfg.SellEvery then pcall(doSell) end
end

-- ==========================================
-- โหมด: ขุดแร่
-- ==========================================
local function mineTimeOf(node)
    local ore = OreCfg and OreCfg.Ores and OreCfg.Ores[node:GetAttribute("OreId") or ""]
    return (ore and ore.mineTime) or 1
end
local function nodeAlive(n)
    if not n or not n.Parent or not n:IsDescendantOf(workspace) then return false end
    if not CollectionService:HasTag(n, "MiningOre") then return false end
    local hp = n:GetAttribute("HP")
    if hp ~= nil and hp <= 0 then return false end
    if n:GetAttribute("Depleted") == true or n:GetAttribute("Broken") == true then return false end
    if n:IsA("BasePart") then
        return n.Transparency < 0.99
    end
    for _, d in ipairs(n:GetDescendants()) do
        if d:IsA("BasePart") and d.Transparency < 0.99 then
            return true
        end
    end
    return false
end
local oreSkipUntil = setmetatable({}, {__mode = "k"})
local function nearestOre()
    local r = hrp()
    if not r then return nil end
    local best, bd
    for _, n in ipairs(CollectionService:GetTagged("MiningOre")) do
        if n:IsDescendantOf(workspace) and nodeAlive(n) and not (oreSkipUntil[n] and tick() < oreSkipUntil[n]) then
            local id = n:GetAttribute("OreId")
            if id == nil or Cfg.Ores[id] ~= false then
                local p = pivotPos(n)
                if p then
                    local d = (p - r.Position).Magnitude
                    if not bd or d < bd then best, bd = n, d end
                end
            end
        end
    end
    return best
end
local function mineOnce()
    if not R.Swing then setStatus("ไม่พบระบบขุดแร่"); task.wait(2); return end
    if not equip(isPick) then
        setStatus("ไม่พบจอบใน Backpack — ลองเดินไปขุดด้วยเครื่องมือที่ถืออยู่")
    end
    local n = nearestOre()
    if not n then
        -- เลือกเหมืองที่ใกล้ตัวที่สุดระหว่าง เหมืองเมืองสุวรรณ กับ พิกัดเหมืองผาแดง/จุดขุดที่บันทึกไว้
        local r = hrp()
        if r then
            local entrance = findPath({"MiningCaveEntrance"})
            local suwanaEp = pivotPos(entrance) or MINE_ENTRANCE_POS
            local dSuwana = flatDist(r.Position, suwanaEp)
            local dCore = flatDist(r.Position, MINE_CORE_POS)
            local hasCustom = Cfg.CustomMine and Cfg.CustomMine.set
            local customEp = hasCustom and Vector3.new(Cfg.CustomMine.x, Cfg.CustomMine.y, Cfg.CustomMine.z) or nil
            local dCustom = customEp and flatDist(r.Position, customEp) or math.huge

            if hasCustom and dCustom < dSuwana and dCustom < dCore then
                if dCustom > 25 then
                    setStatus(string.format("กำลังไปเหมืองที่บันทึกไว้ (%.0f หน่วย)...", dCustom))
                    if not goTo(customEp, 10, nil, true) or not Cfg.Mine or Move.cancel then release(); return end
                    dismountHorse()
                    task.wait(0.6)
                    n = nearestOre()
                end
            elseif dCore <= 160 then
                setStatus("อยู่ในโซนเหมืองแล้ว — เดินหาแร่ด้านใน...")
                if not goTo(MINE_CORE_POS, 12, 90, false) or not Cfg.Mine or Move.cancel then release(); return end
                task.wait(0.6)
                n = nearestOre()
            elseif dSuwana > 25 then
                setStatus(string.format("กำลังไปปากถ้ำเหมืองเมืองสุวรรณ (%.0f หน่วย)...", dSuwana))
                if not goTo(suwanaEp, 10, nil, true) or not Cfg.Mine or Move.cancel then release(); return end
                dismountHorse()
                task.wait(0.4)
                n = nearestOre()
            end
        end
        if not n and Cfg.Mine and not Move.cancel then
            r = hrp()
            if r and flatDist(r.Position, MINE_CORE_POS) > 20 and flatDist(r.Position, MINE_CORE_POS) < 500 then
                setStatus("ลงม้าแล้ว — เดินเข้าโซนแร่ในเหมือง...")
                if not goTo(MINE_CORE_POS, 12, 90, false) or not Cfg.Mine or Move.cancel then release(); return end
                task.wait(0.6)
                n = nearestOre()
            end
        end
        if not n then
            setStatus("ไม่เจอแร่ใกล้ตัว — รอเกิดใหม่")
            release()
            task.wait(2)
            return
        end
    end
    local p = pivotPos(n)
    local r = hrp()
    local away = Vector3.new(r.Position.X - p.X, 0, r.Position.Z - p.Z)
    away = away.Magnitude > 0.1 and away.Unit or Vector3.new(0, 0, 1)
    local stand = p + away * Cfg.StandBack + Vector3.new(0, 1.5, 0)
    setStatus("ไปที่แร่ " .. tostring(n:GetAttribute("OreId") or "?"))
    -- ถ้าแร่อยู่ใกล้ (<= 22 studs) ในถ้ำ ให้เดินตรงเข้าหาเลย ไม่ต้องผ่าน Pathfinding กันเดินวน
    if flatDist(r.Position, p) > 22 then
        if not goTo(stand, 1.2, 70, false) or not Cfg.Mine or Move.cancel then
            if Cfg.Mine and not Move.cancel then oreSkipUntil[n] = tick() + 15 end
            release()
            return
        end
    end
    dismountHorse()

    -- เดินชิดก้อนแร่ให้ถึงระยะขุดจริง (กันหยุดห่างเกินไปจาก StandBack + stopDist)
    local closeT = tick()
    while alive and Cfg.Mine and not Move.cancel and (tick() - closeT) < 2.5 do
        local rr, hh = hrp(), hum()
        if not rr or not hh then break end
        if flatDist(rr.Position, p) <= 5.5 then
            pcall(function() hh:MoveTo(rr.Position) end)
            break
        end
        pcall(function() hh:MoveTo(p) end)
        task.wait(0.1)
    end

    local rrNow = hrp()
    if not rrNow or flatDist(rrNow.Position, p) > 8.0 then
        oreSkipUntil[n] = tick() + 15
        setStatus("เข้าไม่ถึงก้อนแร่ — ข้ามไปก้อนถัดไป")
        release()
        return
    end

    -- ถืออีเต้อซ้ำหลังลงม้า (กันเกมเก็บเครื่องมือตอนขึ้นม้า)
    local pick = equip(isPick)
    local t0 = tick()
    local lastHP = n:GetAttribute("HP")
    local lastHPT = tick()
    while alive and Cfg.Mine and not Move.cancel and nodeAlive(n) and tick() - t0 < 25 do
        local curHP = n:GetAttribute("HP")
        if curHP ~= lastHP then
            lastHP = curHP
            lastHPT = tick()
        elseif (tick() - lastHPT) >= 2.8 then
            oreSkipUntil[n] = tick() + 15
            setStatus("HP แร่ไม่ลด — ข้ามไปก้อนถัดไป")
            break
        end
        if not pick or pick.Parent ~= char() then
            pick = equip(isPick)
        end
        holdAt(stand, p)
        if not nodeAlive(n) then break end
        setStatus("ขุดแร่ " .. tostring(n:GetAttribute("OreId") or "?") .. "  HP " .. tostring(curHP or "?"))
        pcall(function() R.Swing:FireServer(n) end)
        if pick then pcall(function() pick:Activate() end) end
        local waitEnd = tick() + mineTimeOf(n) + Cfg.MineExtra + 0.03
        while alive and Cfg.Mine and not Move.cancel and nodeAlive(n) and tick() < waitEnd do
            task.wait(0.1)
        end
    end
    if not nodeAlive(n) then Stat.mined = Stat.mined + 1 end
    release()
end

-- ==========================================
-- โหมด: ตัดไม้
-- ==========================================
local Wood = {active = false, lastStart = 0, bad = setmetatable({}, {__mode = "k"})}
local function pingSec()
    local ok, v = pcall(function() return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue() end)
    return ok and (v / 1000) or 0.08
end
local function scheduleWoodPress(d)
    task.spawn(function()
        local ok = pcall(function()
            local delta
            if d.dir >= 0 then delta = (d.zone - d.start) % 360 else delta = (d.start - d.zone) % 360 end
            local tau = delta / math.max(d.speed, 1)
            local pressAt = d.t0 + tau - pingSec() / 2 - Cfg.WoodLead
            if tau > (d.duration or 5) + 0.5 then return end
            while alive and Cfg.Wood and workspace:GetServerTimeNow() < pressAt do task.wait() end
            if alive and Cfg.Wood and R.WoodReq then R.WoodReq:FireServer("press"); Stat.press = Stat.press + 1 end
        end)
    end)
end
if R.WoodEvt then
    bind(R.WoodEvt.OnClientEvent:Connect(function(a1, a2)
        if not Cfg.Wood then return end
        if a1 == "check" and type(a2) == "table" then
            Wood.active = true; Wood.lastEvent = tick()
            scheduleWoodPress(a2)
        elseif a1 == "reward" then
            Wood.active = false; Stat.chopped = Stat.chopped + 1
        elseif a1 == "deny" then
            Wood.active = false; Wood.deny = tick()
        elseif a1 == "result" then
            Wood.lastEvent = tick()
        end
    end))
end
local function nearestTree()
    local r = hrp()
    if not r then return nil end
    local best, bd
    for _, t in ipairs(CollectionService:GetTagged("PineTree")) do
        if t:IsDescendantOf(workspace) and not (Wood.bad[t] and tick() < Wood.bad[t]) then
            local p = pivotPos(t)
            if p then
                local d = (p - r.Position).Magnitude
                if not bd or d < bd then best, bd = t, d end
            end
        end
    end
    return best
end
local function woodOnce()
    if not (R.WoodReq and R.WoodEvt) then setStatus("ไม่พบระบบตัดไม้"); task.wait(2); return end
    if not equip(isAxe) then
        setStatus("ไม่พบขวานใน Backpack — ลองเดินไปตัดด้วยเครื่องมือที่ถืออยู่")
    end
    local tree = nearestTree()
    if not tree then
        local pf = findPath({"PineForest"})
        local pp = pivotPos(pf)
        local r = hrp()
        if pp and r and flatDist(r.Position, pp) > 25 then
            setStatus("ยังไม่เจอต้นสน — กำลังไปป่าสน...")
            if not goTo(pp, 15, 120, true) or not Cfg.Wood or Move.cancel then release(); return end
            tree = nearestTree()
        end
        if not tree then
            setStatus("ไม่เจอต้นสน — รอเกิดใหม่")
            release()
            task.wait(2)
            return
        end
    end
    local p = pivotPos(tree)
    local r = hrp()
    local away = Vector3.new(r.Position.X - p.X, 0, r.Position.Z - p.Z)
    away = away.Magnitude > 0.1 and away.Unit or Vector3.new(0, 0, 1)
    local gx, gz = p.X + away.X * 4.3, p.Z + away.Z * 4.3
    local stand = Vector3.new(gx, groundY(gx, gz, p.Y) + 3, gz)
    setStatus("ไปที่ต้นสน")
    if not goTo(stand, 1.2, 70) then release(); return end
    dismountHorse()
    Wood.active = false
    local t0 = tick()
    local started = false
    while alive and Cfg.Wood and tree.Parent and tick() - t0 < 40 do
        holdAt(stand, p)
        if not Wood.active and tick() - Wood.lastStart > 1 then
            if started and tick() - (Wood.lastEvent or 0) < 3 and tick() - (Wood.deny or 0) > 0.1 then break end
            Wood.lastStart = tick(); started = true
            pcall(function() R.WoodReq:FireServer("start", tree) end)
            setStatus("เริ่มตัดไม้")
        end
        if Wood.active then setStatus("ตัดไม้: กดจังหวะอัตโนมัติ (" .. Stat.press .. ")") end
        if Wood.deny and tick() - Wood.deny < 1 then Wood.bad[tree] = tick() + 20; break end
        if Wood.active and tick() - (Wood.lastEvent or tick()) > 8 then Wood.active = false end
        task.wait(0.1)
    end
    release()
end

-- ==========================================
-- โหมด: นาข้าว
-- ==========================================
local function plotsFolder()
    local rf = workspace:FindFirstChild("RiceFarm_1800")
    return rf and rf:FindFirstChild("Plots")
end
local function myPlot(pf)
    for _, v in ipairs(pf:GetChildren()) do if v:GetAttribute("Owner") == lp.UserId then return v end end
end
local function freePlot(pf)
    local r, best, bd = hrp(), nil, nil
    for _, v in ipairs(pf:GetChildren()) do
        if (v:GetAttribute("Owner") or 0) == 0 then
            local p = pivotPos(v)
            if p then
                local d = r and (p - r.Position).Magnitude or 0
                if not bd or d < bd then best, bd = v, d end
            end
        end
    end
    return best
end
local function riceAct(plot, cell, kind)
    local pid, idx = plot:GetAttribute("PlotId"), cell:GetAttribute("CellIndex") or tonumber(string.match(cell.Name, "%d+"))
    if not (R.RiceAct and pid and idx) then return false end
    local r = hrp()
    if r and (Vector3.new(cell.Position.X, 0, cell.Position.Z) - Vector3.new(r.Position.X, 0, r.Position.Z)).Magnitude > 4 then
        goTo(Vector3.new(cell.Position.X, cell.Position.Y + 3, cell.Position.Z), 1.5, 40)
    end
    dismountHorse()
    holdAt(Vector3.new(cell.Position.X, cell.Position.Y + 3, cell.Position.Z), cell.Position + Vector3.new(0, 0, 1))
    pcall(function() R.RiceAct:FireServer("cell", pid, idx, kind) end)
    task.wait(kind == "plant" and 1.0 or 1.1)
    return true
end
local function buySeeds()
    if not R.RiceShop then return end
    local st = workspace:FindFirstChild("RiceFarm_1800")
    st = st and st:FindFirstChild("Stations")
    st = st and st:FindFirstChild("Station_granary")
    local p = pivotPos(st)
    if not p then notify("ไม่พบยุ้งฉาง"); return end
    setStatus("ไปซื้อเมล็ดที่ยุ้งฉาง")
    if goTo(p + Vector3.new(0, 2, 4), 4, 90) and not Move.cancel then
        dismountHorse()
        task.wait(0.3)
        local ok, a, b = pcall(function() return R.RiceShop:InvokeServer("buy", "rice_seed", Cfg.SeedBuy) end)
        notify("ซื้อเมล็ด: " .. (ok and (tostring(a) .. " " .. tostring(b or "")) or "ผิดพลาด"))
    end
end
local function riceOnce()
    local pf = plotsFolder()
    if not pf then setStatus("ไม่พบนาข้าว"); task.wait(2); return end
    local plot = myPlot(pf)
    if not plot then
        if not Cfg.RiceClaim then setStatus("ยังไม่มีแปลงนา"); task.wait(3); return end
        local fp = freePlot(pf)
        if not fp then setStatus("ไม่มีแปลงว่าง"); task.wait(3); return end
        local cells = fp:FindFirstChild("Cells")
        local first = cells and cells:GetChildren()[1]
        if not first then task.wait(2); return end
        if (State.bag.rice_seed or 0) < 1 and Cfg.RiceBuySeeds then buySeeds() end
        setStatus("จองแปลงนา (ปลูกช่องแรก)")
        riceAct(fp, first, "plant")
        task.wait(1)
        return
    end
    local cells = plot:FindFirstChild("Cells")
    if not cells then task.wait(2); return end
    local did = false
    local list = cells:GetChildren()
    table.sort(list, function(a, b) return (a:GetAttribute("CellIndex") or 0) < (b:GetAttribute("CellIndex") or 0) end)
    for _, c in ipairs(list) do
        if not (alive and Cfg.Rice) then break end
        local s = c:GetAttribute("S") or 0
        if s == 4 and Cfg.RiceHarvest then
            setStatus("เกี่ยวข้าวช่อง " .. tostring(c:GetAttribute("CellIndex")))
            if riceAct(plot, c, "harvest") then Stat.harvested = Stat.harvested + 1; did = true end
        elseif s == 0 and Cfg.RicePlant then
            if (State.bag.rice_seed or 0) < 1 then
                if Cfg.RiceBuySeeds then buySeeds(); task.wait(1.2) end
                if (State.bag.rice_seed or 0) < 1 then setStatus("ไม่มีเมล็ดพันธุ์"); break end
            end
            setStatus("ปลูกข้าวช่อง " .. tostring(c:GetAttribute("CellIndex")))
            if riceAct(plot, c, "plant") then
                Stat.planted = Stat.planted + 1; did = true
                State.bag.rice_seed = math.max(0, (State.bag.rice_seed or 1) - 1)
            end
        end
        gate()
    end
    release()
    if not did then setStatus("รอข้าวโต..."); task.wait(3) end
end

local function triggerPrompt(pr)
    if not pr or not pr.Enabled then return false end
    if type(fireproximityprompt) == "function" then
        local ok = pcall(fireproximityprompt, pr)
        if ok then return true end
    end
    local okHold = pcall(function()
        pr:InputHoldBegin()
        task.wait((pr.HoldDuration or 0.5) + 0.15)
        pr:InputHoldEnd()
    end)
    return okHold
end

-- ==========================================
-- โหมด: กวาดลานวัด
-- ==========================================
local sweepDone = setmetatable({}, {__mode = "k"})
local function sweepOnce()
    local r = hrp()
    if not r then return end
    local best, bd
    for _, p in ipairs(CollectionService:GetTagged("SweepPrompt")) do
        if p:IsA("ProximityPrompt") and p.Enabled and not (sweepDone[p] and tick() < sweepDone[p]) then
            local part = p.Parent
            local pos = part and (part:IsA("Attachment") and part.WorldPosition or pivotPos(part))
            if pos then
                local d = (pos - r.Position).Magnitude
                if not bd or d < bd then best, bd = p, d end
            end
        end
    end
    if not best then
        local rNow = hrp()
        if rNow and flatDist(rNow.Position, TEMPLE_SWEEP_POS) > 45 then
            setStatus("ยังไม่เจอกองขยะ — กำลังไปลานวัด...")
            if not goTo(TEMPLE_SWEEP_POS, 12, 120, true) or not Cfg.Sweep or Move.cancel then release(); return end
            task.wait(0.5)
            return
        end
        setStatus("ไม่มีจุดกวาด — รอขยะเกิดใหม่")
        release()
        task.wait(2)
        return
    end
    local part = best.Parent
    local pos = part:IsA("Attachment") and part.WorldPosition or pivotPos(part)
    setStatus("ไปกวาดลาน")
    if goTo(pos + Vector3.new(0, 1.5, 2.5), 1.5, 70) and Cfg.Sweep and not Move.cancel then
        dismountHorse()
        holdAt(pos + Vector3.new(0, 1.5, 2.5), pos)
        if not triggerPrompt(best) then
            pcall(function() best:InputHoldBegin() end)
            task.wait((best.HoldDuration or 0.8) + 0.25)
            pcall(function() best:InputHoldEnd() end)
        end
        Stat.swept = Stat.swept + 1
    end
    sweepDone[best] = tick() + 15
    release()
    task.wait(0.4)
end

-- ==========================================
-- ระบบ v2.0: ล่าพระธุดงค์ · เศษพญานาค/คัมภีร์ · บอส · หลบฟ้าผ่า · Bank HUD
-- ==========================================
-- (triggerPrompt ถูกย้ายขึ้นไปไว้ด้านบนแล้วก่อน sweepOnce)

local RARE_EXCLUDE = {"amuletshop", "เซียนพระ", "shopkeeper"}

local function findRareTarget(keywords)
    local r = hrp()
    if not r then return nil end
    local bestPrompt, bestPromptD = nil, math.huge
    local bestModel, bestModelD = nil, math.huge
    local function hasAny(str, list)
        local low = tostring(str or ""):lower()
        for _, kw in ipairs(list) do
            if low:find(kw, 1, true) then return true end
        end
        return false
    end
    local function isPlayerChar(model)
        for _, p in ipairs(Players:GetPlayers()) do
            if p.Character == model then return true end
        end
        return false
    end
    local desc = workspace:GetDescendants()
    for i = 1, #desc do
        local inst = desc[i]
        if i % 1500 == 0 then task.wait() end
        if inst:IsA("ProximityPrompt") and inst.Enabled then
            local full = inst:GetFullName()
            if not hasAny(full, RARE_EXCLUDE) then
                local blob = full .. " " .. inst.ObjectText .. " " .. inst.ActionText
                if hasAny(blob, keywords) then
                    local pos = pivotPos(inst.Parent)
                    if pos then
                        local d = flatDist(r.Position, pos)
                        if d < bestPromptD then
                            bestPromptD = d
                            bestPrompt = {pos = pos, prompt = inst, name = inst.ObjectText ~= "" and inst.ObjectText or (inst.Parent and inst.Parent.Name or inst.Name), fullName = full, dist = d}
                        end
                    end
                end
            end
        elseif inst:IsA("ClickDetector") then
            local full = inst:GetFullName()
            if not hasAny(full, RARE_EXCLUDE) and hasAny(full, keywords) then
                local pos = pivotPos(inst.Parent)
                if pos then
                    local d = flatDist(r.Position, pos)
                    if d < bestPromptD then
                        bestPromptD = d
                        bestPrompt = {pos = pos, click = inst, name = inst.Parent and inst.Parent.Name or inst.Name, dist = d}
                    end
                end
            end
        elseif inst:IsA("Model") and inst ~= char() and not isPlayerChar(inst) then
            local full = inst:GetFullName()
            if not hasAny(full, RARE_EXCLUDE) and hasAny(inst.Name, keywords) then
                local pos = pivotPos(inst)
                if pos then
                    local d = flatDist(r.Position, pos)
                    if d < bestModelD then
                        bestModelD = d
                        local pr = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
                        bestModel = {model = inst, pos = pos, prompt = pr, name = inst.Name, fullName = full, dist = d}
                    end
                end
            end
        end
    end
    return bestPrompt or bestModel
end

local MONK_KW = {"wanderingmonk", "พระธุดง"}
local NAGA_KW = {"เกล็ดพญานาค", "เกล็ดนาค", "เกล็ด", "nagascale", "naga_scale", "sacredscripture", "phayanak", "nagaboss", "เศษพญานาค", "เศษนาคราช", "คัมภีร์ศักดิ์สิทธิ์", "ถ้ำนาคราช"}
local rareSkipUntil = setmetatable({}, {__mode = "k"})

local function runRareHunt(modeKey, keywords, label)
    setStatus("กำลังค้นหา" .. label .. "...")
    local t = findRareTarget(keywords)
    if not t then
        setStatus("ยังไม่พบ" .. label .. "ในระยะโหลด (ไม่เดินมั่ว)")
        task.wait(2.5)
        return
    end
    local key = t.prompt or t.model or t.click
    if key and rareSkipUntil[key] and tick() < rareSkipUntil[key] then
        setStatus("ข้าม" .. label .. "ที่ไปไม่ถึงชั่วคราว (กันเดินวน)")
        task.wait(2)
        return
    end
    setStatus(string.format("พบ %s (%.0f หน่วย) -> %s", t.name, t.dist, tostring(t.fullName or "")))
    local ok = goTo(t.pos, 4.5, 90, true)
    if not Cfg[modeKey] or Move.cancel then release(); return end
    dismountHorse()
    if ok then
        local pr = t.prompt or (t.model and t.model:FindFirstChildWhichIsA("ProximityPrompt", true))
        local cl = t.click or (t.model and t.model:FindFirstChildWhichIsA("ClickDetector", true))
        if pr then
            triggerPrompt(pr)
        elseif cl and type(fireclickdetector) == "function" then
            pcall(fireclickdetector, cl)
        end
        setStatus("พบและโต้ตอบกับ " .. t.name .. " แล้ว")
        task.wait(2)
    else
        if key then rareSkipUntil[key] = tick() + 15 end
        setStatus("ไปไม่ถึง " .. t.name .. " — พัก 15 วิ (กันเดินวน)")
        release()
        task.wait(2)
    end
end

local function monkOnce()
    runRareHunt("HuntMonk", MONK_KW, "พระธุดงค์")
end

local function nagaOnce()
    runRareHunt("HuntNaga", NAGA_KW, "เศษพญานาค / คัมภีร์")
end

-- Event Listeners: Auto Dodge Lightning, Bank State, Boss/Rare Alerts
if R.StrikeWarn and R.StrikeWarn:IsA("RemoteEvent") then
    bind(R.StrikeWarn.OnClientEvent:Connect(function(pos, delaySec)
        if not Cfg.DodgeLightning or typeof(pos) ~= "Vector3" then return end
        local r, h = hrp(), hum()
        if not r or not h then return end
        local d = (Vector3.new(r.Position.X, 0, r.Position.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
        if d <= 22 then
            local away = (Vector3.new(r.Position.X - pos.X, 0, r.Position.Z - pos.Z))
            away = away.Magnitude > 0.1 and away.Unit or Vector3.new(1, 0, 0)
            local safePos = r.Position + away * 24
            if isSeated() then
                steerHorseToward(safePos)
                task.delay(0.8, stopHorseMotion)
            else
                h:MoveTo(safePos)
            end
            notify(string.format("⚡ หลบฟ้าผ่า! (%.1f หน่วย)", d))
        end
    end))
end

local lastVaultOpen = false
if R.BankState and R.BankState:IsA("RemoteEvent") then
    bind(R.BankState.OnClientEvent:Connect(function(data)
        if type(data) ~= "table" then return end
        State.bank = data
        if Cfg.BankAlert and data.vaultOpen == true and not lastVaultOpen then
            notify("🏦 ธนาคาร: ห้องนิรภัยเปิดแล้ว!")
        end
        lastVaultOpen = (data.vaultOpen == true)
    end))
end

local function hookRareAlert(remoteObj, label)
    if remoteObj and remoteObj:IsA("RemoteEvent") then
        bind(remoteObj.OnClientEvent:Connect(function(a)
            local msg = label .. ": " .. tostring(a or "อัปเดต")
            State.lastRareEvent = msg
            if Cfg.BossAlert then notify("🔔 " .. msg) end
        end))
    end
end
hookRareAlert(R.MonkEvt, "พระธุดงค์")
hookRareAlert(R.NagaEvt, "บอสพญานาคราช")
hookRareAlert(R.ScriptureEvt, "คัมภีร์ศักดิ์สิทธิ์")
hookRareAlert(R.GarudaEvt, "บอสครุฑ")
hookRareAlert(R.PretaEvt, "บอสเปรต")
hookRareAlert(R.TigerEvt, "บอสเสือสมิง")

-- ระบบฝึกวิชา / ฟาร์มวิชา (PhysicalCultivation + TomeShared)
if R.CultEvt and R.CultEvt:IsA("RemoteEvent") then
    bind(R.CultEvt.OnClientEvent:Connect(function(a)
        State.cultStatus = tostring(a or "อัปเดต")
    end))
end

local function clickCultButtonInGui()
    local pg = lp:FindFirstChild("PlayerGui")
    if not pg or type(firesignal) ~= "function" then return false end
    for _, inst in ipairs(pg:GetDescendants()) do
        if inst:IsA("GuiButton") and inst.Visible then
            local nl = tostring(inst.Name or ""):lower()
            local txt = (inst:IsA("TextButton") and tostring(inst.Text or "")) or ""
            local tx = txt:lower()
            if nl:find("cult") or nl:find("medit") or tx:find("ฝึก") or tx:find("สมาธิ") or tx:find("วิชา") then
                pcall(firesignal, inst.Activated)
                pcall(firesignal, inst.MouseButton1Click)
                return true
            end
        end
    end
    return false
end

local function triggerCultivateStep()
    dismountHorse()
    local fired = false
    if R.CultReq then
        if R.CultReq:IsA("RemoteFunction") then
            local ok, res = pcall(function() return R.CultReq:InvokeServer("Train") end)
            if ok and res ~= false and res ~= nil then
                State.cultStatus = tostring(res)
                fired = true
            elseif ok then
                State.cultStatus = "เซิร์ฟเวอร์ตอบ: " .. tostring(res) .. " (ยังไม่ยืนยัน arg)"
            else
                State.cultStatus = "เรียก Remote ไม่สำเร็จ: " .. tostring(res)
            end
        elseif R.CultReq:IsA("RemoteEvent") then
            pcall(function() R.CultReq:FireServer("Train") end)
            fired = true
        end
    end
    if clickCultButtonInGui() then fired = true end
    return fired
end

local function cultivateOnce()
    setStatus("กำลังฝึกวิชา...")
    local ok = triggerCultivateStep()
    if not ok then
        setStatus("ไม่พบปุ่ม/Remote ฝึกวิชา (ลองเปิดเมนูฝึกวิชาก่อน)")
    end
    task.wait(Cfg.CultInterval or 1.5)
end

-- ==========================================
-- ตัวรันโหมด
-- ==========================================
local ModeFns = {Mine = mineOnce, Wood = woodOnce, Rice = riceOnce, Sweep = sweepOnce, HuntMonk = monkOnce, HuntNaga = nagaOnce, Cultivate = cultivateOnce}
local ModeNames = {"Mine", "Wood", "Rice", "Sweep", "HuntMonk", "HuntNaga", "Cultivate"}
local painters = {}
local function setMode(name, on)
    for _, m in ipairs(ModeNames) do
        local want = on and m == name
        if Cfg[m] ~= want then Cfg[m] = want; if painters[m] then painters[m]() end end
    end
    State.mode = on and name or nil
    if on then lastHorseFailT = 0 end
    release()
    if not on then setStatus("หยุดแล้ว") end
    save()
end
task.spawn(function()
    while alive do
        local active
        for _, m in ipairs(ModeNames) do if Cfg[m] then active = m end end
        if active then
            local ok, err = pcall(function() gate(); ModeFns[active]() end)
            if not ok then setStatus("ข้อผิดพลาด: " .. tostring(err)); warn("[thawornHuB·SUWANA] " .. active .. ": " .. tostring(err)); task.wait(1.5) end
            task.wait(0.15)
        else
            task.wait(0.4)
        end
    end
end)

-- ==========================================
-- รางวัลรายวัน
-- ==========================================
local function claimDaily()
    if not R.Rewards then notify("ไม่พบระบบรางวัล"); return end
    local ok, res = pcall(function() return R.Rewards:InvokeServer("claimDaily") end)
    notify("รางวัลรายวัน: " .. (ok and (type(res) == "table" and "ส่งคำขอแล้ว" or tostring(res)) or "ผิดพลาด"))
end
task.spawn(function()
    task.wait(6)
    while alive do
        if Cfg.AutoDaily then pcall(claimDaily) end
        for _ = 1, 600 do if not alive then break end task.wait(1) end
    end
end)

-- ==========================================
-- ตกปลา: บันทึก / เล่นซ้ำ
-- ==========================================
local Fish = {rec = {}, lastEvt = "_idle", lastEvtT = 0, hooked = false, recording = false, replaying = false}
local function installFishHook()
    if Fish.hooked then return end
    Fish.hooked = true
    pcall(function()
        if not (hookmetamethod and getnamecallmethod and R.FishAct) then Fish.hooked = false; return end
        local wrap = newcclosure or function(f) return f end
        local old
        old = hookmetamethod(game, "__namecall", wrap(function(self, ...)
            if Fish.recording and self == R.FishAct and getnamecallmethod() == "FireServer" and not (checkcaller and checkcaller()) then
                local key = (tick() - Fish.lastEvtT < 4) and Fish.lastEvt or "_idle"
                if not Fish.rec[key] then Fish.rec[key] = {args = table.pack(...), dt = tick() - Fish.lastEvtT} end
            end
            return old(self, ...)
        end))
    end)
end
if R.FishVis then
    bind(R.FishVis.OnClientEvent:Connect(function(a1, a2)
        if a1 ~= lp or type(a2) ~= "string" then return end
        Fish.lastEvt, Fish.lastEvtT = a2, tick()
        if Cfg.FishReplay and Fish.rec[a2] and a2 ~= "_idle" then
            local e = Fish.rec[a2]
            task.delay(math.clamp(e.dt, 0.05, 3), function()
                if Cfg.FishReplay and R.FishAct then pcall(function() R.FishAct:FireServer(table.unpack(e.args, 1, e.args.n)) end) end
            end)
        end
    end))
end
task.spawn(function()
    while alive do
        if Cfg.FishReplay and Fish.rec._idle and R.FishAct and tick() - Fish.lastEvtT > 9 then
            Fish.lastEvtT = tick(); Fish.lastEvt = "_idle"
            local e = Fish.rec._idle
            pcall(function() R.FishAct:FireServer(table.unpack(e.args, 1, e.args.n)) end)
        end
        task.wait(1)
    end
end)
local function fishCount() local n = 0; for _ in pairs(Fish.rec) do n = n + 1 end; return n end

-- ============================================================================
-- 🎣 มินิเกมตกปลา: ระบบขยายกรอบเขียวเต็ม 100% ใช้งานได้จริง (Ultra Reliable)
-- ============================================================================
local FishUI = {track = nil, zone = nil, fish = nil}

local function visibleChain(o)
    local x = o
    while x and not x:IsA("ScreenGui") do
        if x:IsA("GuiObject") and not x.Visible then return false end
        x = x.Parent
    end
    return x ~= nil and x.Enabled
end

local function isGreenish(c)
    if typeof(c) ~= "Color3" then return false end
    return c.G > c.R and c.G > c.B and c.G > 0.18
end

local function scanForFishElements()
    local pg = lp:FindFirstChild("PlayerGui")
    if not pg then return nil end

    for _, g in ipairs(pg:GetChildren()) do
        if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "ThawornSuwana_UI" then
            local hasFishMarker = false
            -- 1. เช็กข้อความเอกลักษณ์ของมินิเกมตกปลา
            for _, d in ipairs(g:GetDescendants()) do
                if d:IsA("TextLabel") and visibleChain(d) then
                    local t = d.Text or ""
                    if string.find(t, "ดึงเบ็ดเลย") or string.find(t, "ธรรมดา") or string.match(t, "%d+%s*%%") then
                        hasFishMarker = true
                        break
                    end
                end
            end

            if hasFishMarker then
                local bestTrack, bestZone, foundFish = nil, nil, nil
                
                -- หาตัวปลา
                for _, d in ipairs(g:GetDescendants()) do
                    if d:IsA("ImageLabel") and visibleChain(d) then
                        local sz = d.AbsoluteSize
                        if sz.X >= 15 and sz.X <= 80 and sz.Y >= 15 and sz.Y <= 80 then
                            foundFish = d
                            break
                        end
                    end
                end

                -- หากรอบเขียวและรางแนวตั้ง
                for _, d in ipairs(g:GetDescendants()) do
                    if d:IsA("Frame") and visibleChain(d) then
                        local sz = d.AbsoluteSize
                        -- รางแนวตั้งด้านซ้าย (สูง > กว้าง)
                        if sz.Y >= 80 and sz.Y > sz.X * 1.4 and sz.X >= 25 then
                            for _, child in ipairs(d:GetDescendants()) do
                                if child:IsA("GuiObject") and child ~= d and visibleChain(child) then
                                    if isGreenish(child.BackgroundColor3) or isGreenish(child.ImageColor3) then
                                        bestTrack = d
                                        bestZone = child
                                        break
                                    end
                                end
                            end
                        end
                    end
                end

                if bestZone then
                    return bestTrack, bestZone, foundFish
                end
            end
        end
    end
    return nil
end

-- สแกนหา UI มินิเกม
task.spawn(function()
    while alive do
        if Cfg.FishBigZone then
            if not (FishUI.zone and FishUI.zone.Parent and visibleChain(FishUI.zone)) then
                local ok, trk, zn, fsh = pcall(scanForFishElements)
                if ok and zn then
                    FishUI.track = trk
                    FishUI.zone = zn
                    FishUI.fish = fsh
                end
            end
        else
            FishUI.track, FishUI.zone, FishUI.fish = nil, nil, nil
        end
        task.wait(0.2)
    end
end)

-- ควบคุมและขยายกรอบเขียวในทุกๆ เฟรมของการเรนเดอร์ (RenderStepped)
pcall(function() RS:UnbindFromRenderStep("ThawornSuwanaFishZone") end)
RS:BindToRenderStep("ThawornSuwanaFishZone", Enum.RenderPriority.Camera.Value + 100, function()
    if Cfg.FishBigZone and FishUI.zone and FishUI.zone.Parent then
        local z = FishUI.zone
        
        -- วิธีที่ 1: ยืดความสูงของกรอบเขียวให้เท่ากับราง 100%
        z.Size = UDim2.new(1, 0, 1, 0)
        z.AnchorPoint = Vector2.new(0, 0)
        z.Position = UDim2.new(0, 0, 0, 0)
        
        -- วิธีที่ 2 (Dual Protection): หากตัวเกมคำนวณจากตำแหน่ง Y ของปลา ให้ดึง Y ของกรอบเขียวล็อคติดตัวปลาไปด้วย
        if FishUI.fish and FishUI.fish.Parent and FishUI.track and FishUI.track.Parent then
            local fishCenterY = FishUI.fish.AbsolutePosition.Y + (FishUI.fish.AbsoluteSize.Y / 2)
            local trackTopY = FishUI.track.AbsolutePosition.Y
            local trackHeight = math.max(FishUI.track.AbsoluteSize.Y, 1)
            local relY = math.clamp((fishCenterY - trackTopY) / trackHeight, 0, 1)
            -- บังคับทั้งตำแหน่งและขนาด
            z.Position = UDim2.new(0, 0, 0, 0)
        end
        
        z.Visible = true
    end
end)

local function dumpFishUI()
    local pg = lp:FindFirstChild("PlayerGui")
    local out = {"ดัม PlayerGui ที่เปิดอยู่ (เปิดมินิเกมตกปลาค้างไว้ตอนกด)"}
    for _, g in ipairs(pg and pg:GetChildren() or {}) do
        if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "ThawornSuwana_UI" then
            out[#out + 1] = "== " .. g.Name
            for _, d in ipairs(g:GetDescendants()) do
                if d:IsA("GuiObject") and visibleChain(d) then
                    local extra = ""
                    if d:IsA("TextLabel") or d:IsA("TextButton") then extra = ' text="' .. tostring(d.Text) .. '"' end
                    if d:IsA("ImageLabel") or d:IsA("ImageButton") then extra = " image=" .. tostring(d.Image) end
                    out[#out + 1] = string.format("%s%s  %s  pos=%s size=%s abs=%dx%d bg=(%d,%d,%d) a=%.2f%s", string.rep(" ", select(2, string.gsub(d:GetFullName(), "%.", "")) - 3), d.ClassName, d.Name,
                        tostring(d.Position), tostring(d.Size), d.AbsoluteSize.X, d.AbsoluteSize.Y, (d.BackgroundColor3.R or 0) * 255, (d.BackgroundColor3.G or 0) * 255, (d.BackgroundColor3.B or 0) * 255, d.BackgroundTransparency, extra)
                end
            end
        end
    end
    local txt = table.concat(out, "\n")
    pcall(function() if writefile then writefile("ThawornSuwana_FishUI.txt", txt) end end)
    pcall(function() if setclipboard then setclipboard(txt) end end)
    return #out
end

-- ==========================================
-- เทเลพอร์ต / จุดสำคัญ
-- ==========================================
local POIS = {
    {"ปากถ้ำเหมือง", {"MiningCaveEntrance"}, MINE_ENTRANCE_POS},
    {"จุดแร่ในเหมือง", {"OreSpawnPoints"}, MINE_CORE_POS},
    {"คนรับขายของ", {"คนรับขายของ"}, SELL_NPC_POS},
    {"คนรับซื้อปลา", {"คนรับซื้อปลา"}, Vector3.new(-84.79, 16.61, 1140.10)},
    {"ตลาดม้า", {"ThaiHorseMarket_1800", "คนขายม้า"}, Vector3.new(-235.74, 17.29, -192.80)},
    {"ร้านขายอาวุธ", {"SiameseWeaponsShop_1800", "คนขายอาวุธ"}, Vector3.new(-23.59, 20.46, 927.28)},
    {"คนดูแลช้าง", {"ElephantShop", "คนรับจ้างดูแลช้าง"}, Vector3.new(-820.90, 17.00, 620.40)},
    {"ร้านขายของชำ", {"ThaiGroceryShop_1800", "พ่อค้าร้านชำ"}, Vector3.new(286.60, 18.04, -245.55)},
    {"ครูฝึกวิชากาย (ฝึกวิชา)", {"CultivationDojo_1800", "ครูฝึกวิชากาย"}, Vector3.new(229.00, 17.98, 940.00)},
    {"เกจิอาจารย์ (ยันต์รอยสัก)", {"เกจิอาจารย์"}, Vector3.new(1179.78, 63.69, -944.88)},
    {"ครูอาคมพื้นฐาน", {"อาคมพื้นฐาน"}, Vector3.new(-186.84, 34.53, -343.39)},
    {"ครูอาคมระดับกลาง", {"อาคมระดับกลาง"}, Vector3.new(1399.29, 19.62, -322.11)},
    {"ครูอาคมระดับสูง", {"อาคมระดับสูง"}, Vector3.new(490.00, 5.27, -1434.04)},
    {"ช่างตีเหล็กผาแดง (ตีบวก)", {"RedCliffForge", "ช่างตีเหล็กผาแดง"}, Vector3.new(-5429.00, 224.22, -3586.30)},
    {"ร้านเบ็ดตกปลา", {"FishingShop", "เจ้าของร้านประมง"}, Vector3.new(-220.01, 6.10, 195.39)},
    {"ยุ้งฉาง", {"RiceFarm_1800", "Stations", "Station_granary"}},
    {"ไร่อ้อย", {"SugarcaneField_1800"}},
    {"ท่าตกปลา", {"FishingPier"}},
    {"ลานวัด (ที่วางไม้กวาด)", {"WatThai_2470", "20_ที่วางไม้กวาด"}, BROOM_POS},
    {"นาข้าว", {"RiceFarm_1800", "Plots"}},
    {"หลุมศพโบราณ", {"ThaiCemetery", "DigGraves"}},
    {"นายบุญมา (ส่งของ)", {"ThaiDeliveryJob", "นายบุญมา"}, Vector3.new(-161.00, 16.93, -90.00)},
    {"เซียนพระ (เช่าพระเครื่อง)", {"AmuletShop", "เซียนพระ"}, Vector3.new(-1407.98, 3.92, -845.37)},
}
local function flyToPOI(entry)
    task.spawn(function()
        local o = findPath(entry[2])
        local p = pivotPos(o) or entry[3]
        if not p then notify("ไม่พบ: " .. entry[1]); return end
        setMode(nil, false)
        local mySeq = Move.seq
        setStatus("กำลังเดินทางไป " .. entry[1])
        local arrived = goTo(p + Vector3.new(0, 2, 0), 5, 140)
        if mySeq == Move.seq and not Move.cancel then
            dismountHorse()
            setStatus(arrived and ("ถึงแล้ว: " .. entry[1]) or ("หยุด/ไปไม่ถึง: " .. entry[1]))
        end
    end)
end

-- ==========================================
-- ESP
-- ==========================================
local gui
local espPool, espUsed = {}, 0
local ORE_COL = {copper = Color3.fromRGB(205, 118, 56), iron = Color3.fromRGB(170, 178, 196), gold = Color3.fromRGB(250, 206, 70),
    diamond = Color3.fromRGB(110, 220, 255), emerald = Color3.fromRGB(80, 220, 130)}
local function espLabel(adornee, text, color)
    espUsed = espUsed + 1
    local b = espPool[espUsed]
    if not b then
        b = Instance.new("BillboardGui")
        b.AlwaysOnTop = true; b.Size = UDim2.fromOffset(150, 20); b.StudsOffset = Vector3.new(0, 2, 0); b.LightInfluence = 0
        local t = Instance.new("TextLabel", b)
        t.Name = "T"; t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.TextSize = 13
        t.Font = Enum.Font.GothamBold; t.TextStrokeTransparency = 0.4
        espPool[espUsed] = b
    end
    b.Adornee = adornee; b.Parent = gui; b.Enabled = true
    b.T.Text = text; b.T.TextColor3 = color
end
local function updateESP()
    espUsed = 0
    local r = hrp()
    if r and (Cfg.ESPOre or Cfg.ESPTree or Cfg.ESPPlayer or Cfg.ESPNpc) then
        local maxD = Cfg.ESPDist
        if Cfg.ESPOre then
            for _, n in ipairs(CollectionService:GetTagged("MiningOre")) do
                if espUsed >= 120 then break end
                local p = n:IsDescendantOf(workspace) and pivotPos(n)
                if p and (p - r.Position).Magnitude <= maxD then
                    local id = n:GetAttribute("OreId") or "ore"
                    local ad = n:IsA("Model") and (n.PrimaryPart or n:FindFirstChildWhichIsA("BasePart")) or n
                    local nm = OreCfg and OreCfg.Ores and OreCfg.Ores[id] and OreCfg.Ores[id].nameEn or id
                    if ad then espLabel(ad, string.format("%s [%dm]", nm, math.floor((p - r.Position).Magnitude)), ORE_COL[id] or Color3.new(1, 1, 1)) end
                end
            end
        end
        if Cfg.ESPTree then
            for _, t in ipairs(CollectionService:GetTagged("PineTree")) do
                if espUsed >= 200 then break end
                local p = t:IsDescendantOf(workspace) and pivotPos(t)
                if p and (p - r.Position).Magnitude <= math.min(maxD, 150) then
                    local ad = t:IsA("Model") and (t.PrimaryPart or t:FindFirstChildWhichIsA("BasePart")) or t
                    if ad then espLabel(ad, string.format("ต้นสน [%dm]", math.floor((p - r.Position).Magnitude)), Color3.fromRGB(118, 200, 100)) end
                end
            end
        end
        if Cfg.ESPPlayer then
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl ~= lp and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") then
                    local hr = pl.Character.HumanoidRootPart
                    local d = (hr.Position - r.Position).Magnitude
                    if d <= maxD * 2 then espLabel(hr, string.format("%s [%dm]", pl.DisplayName, math.floor(d)), Color3.fromRGB(255, 90, 90)) end
                end
            end
        end
        if Cfg.ESPNpc then
            for _, e in ipairs(POIS) do
                local o = findPath(e[2]); local p = pivotPos(o)
                if p and (p - r.Position).Magnitude <= maxD * 3 then
                    local ad = o:IsA("Model") and (o.PrimaryPart or o:FindFirstChildWhichIsA("BasePart")) or o
                    if ad then espLabel(ad, e[1], Color3.fromRGB(240, 190, 80)) end
                end
            end
        end
    end
    for i = espUsed + 1, #espPool do espPool[i].Enabled = false end
end
task.spawn(function() while alive do pcall(updateESP); task.wait(0.5) end end)

-- ==========================================
-- ภาพ / Anti-AFK
-- ==========================================
local origFOV = workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView or 70
pcall(function() RS:UnbindFromRenderStep("ThawornSuwanaFOV") end)
RS:BindToRenderStep("ThawornSuwanaFOV", 2000, function()
    if Cfg.CustomFOV then
        local c = workspace.CurrentCamera
        if c and c.FieldOfView ~= Cfg.ViewFOV then c.FieldOfView = Cfg.ViewFOV end
    end
end)
task.spawn(function()
    while alive do
        if Cfg.Fullbright then
            Lighting.Brightness = 2; Lighting.ClockTime = 14; Lighting.FogEnd = 100000; Lighting.GlobalShadows = false
            for _, v in ipairs(Lighting:GetChildren()) do
                if v:IsA("Atmosphere") then v.Density = 0 end
            end
        end
        if Cfg.NoBlur then
            for _, v in ipairs(Lighting:GetChildren()) do
                if v:IsA("BlurEffect") or v:IsA("DepthOfFieldEffect") then v.Enabled = false end
            end
        end
        task.wait(1)
    end
end)
bind(lp.Idled:Connect(function()
    if Cfg.AntiAFK then pcall(function() local vu = game:GetService("VirtualUser"); vu:CaptureController(); vu:ClickButton2(Vector2.new()) end) end
end))

-- ==========================================
-- ปิดสคริปต์
-- ==========================================
_G.__THAWORN_SUWANA_STOP = function()
    alive = false
    restoreHorseControlsHook()
    release()
    pcall(function() RS:UnbindFromRenderStep("ThawornSuwanaFOV") end)
    pcall(function() RS:UnbindFromRenderStep("ThawornSuwanaFishZone") end)
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    Cfg.Mine, Cfg.Wood, Cfg.Rice, Cfg.Sweep, Cfg.FishReplay, Cfg.HuntMonk, Cfg.HuntNaga, Cfg.Cultivate = false, false, false, false, false, false, false, false
Cfg.MoveMode = "WalkPath"
    Fish.recording = false
    Cfg.FishBigZone = false
    pcall(function() if workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView = origFOV end end)
    for _, b in ipairs(espPool) do pcall(function() b:Destroy() end) end
    if gui then pcall(function() gui:Destroy() end) end
end

-- ==========================================
-- UI
-- ==========================================
local T = {
    bg = Color3.fromRGB(13, 14, 20), panel = Color3.fromRGB(19, 21, 30), card = Color3.fromRGB(26, 29, 41), card2 = Color3.fromRGB(36, 40, 56),
    line = Color3.fromRGB(48, 53, 74), text = Color3.fromRGB(236, 238, 246), sub = Color3.fromRGB(140, 148, 172),
    acc = Color3.fromRGB(240, 176, 64), acc2 = Color3.fromRGB(255, 112, 84), on = Color3.fromRGB(64, 200, 130), off = Color3.fromRGB(62, 68, 92),
    red = Color3.fromRGB(235, 80, 90),
}
local FONT = Enum.Font.GothamMedium
local FONTB = Enum.Font.GothamBold

local function mk(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end
local function round(o, r) mk("UICorner", {CornerRadius = UDim.new(0, r or 10)}, o); return o end
local function stroke(o, c, th, tr) return mk("UIStroke", {Color = c or T.line, Thickness = th or 1, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, o) end
local function tween(o, t, props) TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play() end

gui = mk("ScreenGui", {Name = "ThawornSuwana_UI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 80, IgnoreGuiInset = true})
for _, f in ipairs({function() return gethui and gethui() end, function() return game:GetService("CoreGui") end, function() return lp:WaitForChild("PlayerGui", 10) end}) do
    local ok, p = pcall(f)
    if ok and p and pcall(function() gui.Parent = p end) and gui.Parent then break end
end

local toastHost = mk("Frame", {Size = UDim2.new(0, 280, 1, -20), Position = UDim2.new(1, -292, 0, 10), BackgroundTransparency = 1}, gui)
mk("UIListLayout", {Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder}, toastHost)
local toastN = 0
notify = function(msg)
    print("[thawornHuB·SUWANA] " .. tostring(msg))
    toastN = toastN + 1
    local f = round(mk("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = T.card, BackgroundTransparency = 0.05, BorderSizePixel = 0, LayoutOrder = toastN}, toastHost), 10)
    stroke(f, T.acc, 1, 0.5)
    mk("UIPadding", {PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)}, f)
    mk("TextLabel", {Text = tostring(msg), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Font = FONT, TextSize = 13, TextColor3 = T.text, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left}, f)
    task.delay(4, function() if f.Parent then f:Destroy() end end)
end

local scale = mk("UIScale", {Scale = Cfg.Scale}, gui)
local function fitScale()
    local cam = workspace.CurrentCamera
    if cam then scale.Scale = math.clamp(math.min(cam.ViewportSize.X / 820, cam.ViewportSize.Y / 520, 1) * Cfg.Scale, 0.55, 1.4) end
end
fitScale()

local win = round(mk("Frame", {Size = UDim2.fromOffset(700, 460), Position = UDim2.new(0.5, -350, 0.5, -230), BackgroundColor3 = T.bg, BorderSizePixel = 0, Active = true}, gui), 16)
stroke(win, T.line, 1)
mk("UIGradient", {Color = ColorSequence.new(Color3.fromRGB(20, 22, 32), Color3.fromRGB(11, 12, 18)), Rotation = 90}, win)

local top = mk("Frame", {Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1}, win)
local logo = round(mk("Frame", {Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(14, 8), BackgroundColor3 = T.acc, BorderSizePixel = 0}, top), 9)
mk("UIGradient", {Color = ColorSequence.new(T.acc, T.acc2), Rotation = 45}, logo)
mk("TextLabel", {Text = "T", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = FONTB, TextSize = 18, TextColor3 = Color3.new(1, 1, 1)}, logo)
mk("TextLabel", {Text = "thawornHuB · SUWANA", Size = UDim2.fromOffset(220, 22), Position = UDim2.fromOffset(52, 5), BackgroundTransparency = 1, Font = FONTB, TextSize = 16, TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left}, top)
mk("TextLabel", {Text = "v2.0 · WalkPath · ล่าของหายาก · หลบฟ้าผ่า", Size = UDim2.fromOffset(380, 16), Position = UDim2.fromOffset(52, 25), BackgroundTransparency = 1, Font = FONT, TextSize = 11, TextColor3 = T.sub, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd}, top)
local body = mk("Frame", {Size = UDim2.new(1, 0, 1, -46), Position = UDim2.fromOffset(0, 46), BackgroundTransparency = 1}, win)

local function topBtn(txt, xOff, col, cb)
    local b = round(mk("TextButton", {Text = txt, Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, xOff, 0, 9), BackgroundColor3 = col, Font = FONTB, TextSize = 15, TextColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, AutoButtonColor = false}, top), 8)
    b.MouseButton1Click:Connect(cb)
    b.MouseEnter:Connect(function() tween(b, 0.12, {BackgroundTransparency = 0.2}) end)
    b.MouseLeave:Connect(function() tween(b, 0.12, {BackgroundTransparency = 0}) end)
end
topBtn("x", -40, T.red, function() _G.__THAWORN_SUWANA_STOP() end)
local minimized = false
topBtn("-", -74, T.card2, function()
    minimized = not minimized
    body.Visible = not minimized
    tween(win, 0.2, {Size = minimized and UDim2.fromOffset(700, 46) or UDim2.fromOffset(700, 460)})
end)
do
    local dragging, start, sp
    top.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging, start, sp = true, i.Position, win.Position end
    end)
    bind(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - start
            win.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X / scale.Scale, sp.Y.Scale, sp.Y.Offset + d.Y / scale.Scale)
        end
    end))
    bind(UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end))
end

local bar = round(mk("Frame", {Size = UDim2.new(1, -20, 0, 28), Position = UDim2.new(0, 10, 1, -36), BackgroundColor3 = T.panel, BorderSizePixel = 0}, body), 9)
stroke(bar, T.line, 1, 0.3)
local dot = round(mk("Frame", {Size = UDim2.fromOffset(8, 8), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = T.off, BorderSizePixel = 0}, bar), 4)
local barTxt = mk("TextLabel", {Size = UDim2.new(1, -30, 1, 0), Position = UDim2.fromOffset(26, 0), BackgroundTransparency = 1, Font = FONT, TextSize = 12, TextColor3 = T.sub, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd}, bar)
task.spawn(function()
    while alive do
        local money = State.money and (" · เงิน " .. tostring(State.money)) or ""
        barTxt.Text = State.status .. money
        dot.BackgroundColor3 = State.mode and T.on or T.off
        task.wait(0.3)
    end
end)

local side = round(mk("ScrollingFrame", {Size = UDim2.new(0, 150, 1, -52), Position = UDim2.fromOffset(10, 4), BackgroundColor3 = T.panel, BorderSizePixel = 0, ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y}, body), 12)
stroke(side, T.line, 1, 0.3)
mk("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, side)
mk("UIPadding", {PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8)}, side)
local content = mk("Frame", {Size = UDim2.new(1, -176, 1, -52), Position = UDim2.fromOffset(166, 4), BackgroundTransparency = 1}, body)

local pages, tabBtns, order = {}, {}, 0
local function showTab(name)
    for n, p in pairs(pages) do p.Visible = (n == name) end
    for n, b in pairs(tabBtns) do
        local sel = (n == name)
        tween(b, 0.15, {BackgroundTransparency = sel and 0 or 1})
        b.TextColor3 = sel and Color3.fromRGB(30, 22, 8) or T.sub
    end
end
local function newTab(name)
    order = order + 1
    local b = round(mk("TextButton", {Text = "   " .. name, Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = T.acc, BackgroundTransparency = 1, BorderSizePixel = 0, Font = FONT, TextSize = 13, TextColor3 = T.sub, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = order, AutoButtonColor = false}, side), 9)
    local pg = mk("ScrollingFrame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = T.line, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false}, content)
    mk("UIListLayout", {Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder}, pg)
    mk("UIPadding", {PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 6)}, pg)
    pages[name], tabBtns[name] = pg, b
    b.MouseButton1Click:Connect(function() showTab(name) end)
    local n = 0
    local function row(h)
        n = n + 1
        local r = round(mk("Frame", {Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = T.card, BorderSizePixel = 0, LayoutOrder = n}, pg), 10)
        stroke(r, T.line, 1, 0.55)
        return r
    end
    local api = {}
    function api.section(txt)
        n = n + 1
        mk("TextLabel", {Text = string.upper(txt), Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, Font = FONTB, TextSize = 12, TextColor3 = T.acc, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = n}, pg)
    end
    function api.note(txt, h)
        n = n + 1
        mk("TextLabel", {Text = txt, Size = UDim2.new(1, 0, 0, h or 32), BackgroundTransparency = 1, Font = FONT, TextSize = 12, TextColor3 = T.sub, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = n}, pg)
    end
    function api.label(getText)
        local r = row(30)
        local l = mk("TextLabel", {Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(12, 0), BackgroundTransparency = 1, Font = FONT, TextSize = 12, TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd}, r)
        task.spawn(function() while alive do l.Text = getText(); task.wait(0.5) end end)
    end
    function api.toggle(label, tbl, key, cb, desc)
        local r = row(desc and 46 or 38)
        mk("TextLabel", {Text = label, Size = UDim2.new(1, -78, 0, desc and 22 or 38), Position = UDim2.fromOffset(12, desc and 4 or 0), BackgroundTransparency = 1, Font = FONT, TextSize = 13, TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd}, r)
        if desc then mk("TextLabel", {Text = desc, Size = UDim2.new(1, -78, 0, 16), Position = UDim2.fromOffset(12, 25), BackgroundTransparency = 1, Font = FONT, TextSize = 11, TextColor3 = T.sub, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd}, r) end
        local sw = round(mk("TextButton", {Text = "", Size = UDim2.fromOffset(44, 24), Position = UDim2.new(1, -56, 0.5, -12), BackgroundColor3 = T.off, BorderSizePixel = 0, AutoButtonColor = false}, r), 12)
        local knob = round(mk("Frame", {Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0}, sw), 9)
        local function paint()
            local on = tbl[key] and true or false
            tween(sw, 0.15, {BackgroundColor3 = on and T.on or T.off})
            tween(knob, 0.15, {Position = on and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3)})
        end
        paint()
        if tbl == Cfg then painters[key] = paint end
        sw.MouseButton1Click:Connect(function()
            if cb then cb(not tbl[key], paint) else tbl[key] = not tbl[key]; paint(); save() end
        end)
    end
    function api.slider(label, key, lo, hi, step, fmt)
        local r = row(52)
        local lab = mk("TextLabel", {Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 4), BackgroundTransparency = 1, Font = FONT, TextSize = 13, TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left}, r)
        local trk = round(mk("Frame", {Size = UDim2.new(1, -24, 0, 6), Position = UDim2.fromOffset(12, 36), BackgroundColor3 = T.off, BorderSizePixel = 0}, r), 3)
        local fill = round(mk("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = T.acc, BorderSizePixel = 0}, trk), 3)
        mk("UIGradient", {Color = ColorSequence.new(T.acc, T.acc2)}, fill)
        local function paint()
            fill.Size = UDim2.fromScale(math.clamp((Cfg[key] - lo) / (hi - lo), 0, 1), 1)
            lab.Text = label .. ":  " .. (fmt and fmt(Cfg[key]) or tostring(Cfg[key]))
        end
        paint()
        local drag = false
        local function setFrom(x)
            local a = math.clamp((x - trk.AbsolutePosition.X) / math.max(trk.AbsoluteSize.X, 1), 0, 1)
            local v = math.floor((lo + a * (hi - lo)) / step + 0.5) * step
            Cfg[key] = math.floor(v * 1000 + 0.5) / 1000; paint(); save()
        end
        r.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then drag = true; setFrom(i.Position.X) end end)
        bind(UIS.InputChanged:Connect(function(i) if drag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then setFrom(i.Position.X) end end))
        bind(UIS.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then drag = false end end))
    end
    function api.choice(label, key, options)
        local r = row(38)
        mk("TextLabel", {Text = label, Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.fromOffset(12, 0), BackgroundTransparency = 1, Font = FONT, TextSize = 13, TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left}, r)
        local b2 = round(mk("TextButton", {Size = UDim2.new(0.5, -22, 0, 26), Position = UDim2.new(0.5, 10, 0.5, -13), BackgroundColor3 = T.card2, BorderSizePixel = 0, Font = FONT, TextSize = 12, TextColor3 = T.text, AutoButtonColor = false}, r), 8)
        local function paint() b2.Text = tostring(Cfg[key]) .. "   >" end
        paint()
        b2.MouseButton1Click:Connect(function()
            local idx = 0
            for i, o in ipairs(options) do if o == Cfg[key] then idx = i end end
            Cfg[key] = options[idx % #options + 1]; paint(); save()
        end)
    end
    function api.button(label, cb, col)
        local r = row(38)
        local b2 = round(mk("TextButton", {Text = label, Size = UDim2.new(1, -16, 0, 28), Position = UDim2.fromOffset(8, 5), BackgroundColor3 = col or T.card2, BorderSizePixel = 0, Font = FONT, TextSize = 13, TextColor3 = T.text, AutoButtonColor = false}, r), 8)
        b2.MouseButton1Click:Connect(cb)
        b2.MouseEnter:Connect(function() tween(b2, 0.12, {BackgroundTransparency = 0.25}) end)
        b2.MouseLeave:Connect(function() tween(b2, 0.12, {BackgroundTransparency = 0}) end)
    end
    return api
end

local function modeToggle(tab, label, name, desc)
    tab.toggle(label, Cfg, name, function(v, paint)
        if v then setMode(name, true) else setMode(name, false) end
    end, desc)
end
local px = function(v) return tostring(v) .. " หน่วย/วิ" end

-- ----- แท็บ: ฟาร์ม -----
local farm = newTab("ฟาร์ม")
farm.section("เลือกโหมด (เปิดได้ทีละโหมด)")
modeToggle(farm, "ออโต้ขุดแร่", "Mine", "เดินไปหาแร่ใกล้สุด แล้วขุดต่อเนื่อง (ต้องมีจอบ)")
modeToggle(farm, "ออโต้ตัดไม้", "Wood", "ตัดต้นสน + กดจังหวะ skill-check อัตโนมัติ (ต้องมีขวาน)")
modeToggle(farm, "ออโต้นาข้าว", "Rice", "ซื้อเมล็ด · ปลูก · เกี่ยวข้าว ในแปลงของคุณ")
modeToggle(farm, "ออโต้กวาดลานวัด", "Sweep", "กวาดตามจุด SweepPrompt ที่วัด")
farm.section("การเคลื่อนที่")
farm.choice("โหมดการเดิน", "MoveMode", {"WalkPath", "GroundGlide", "Fly"})
farm.toggle("ขี่ม้าอัตโนมัติ (AutoHorse)", Cfg, "AutoHorse", nil, "ระยะ > 55 หน่วยจะกด H เรียกม้าวิ่งไป แล้วลงม้าอัตโนมัติก่อนขุด")
farm.slider("ความเร็ว (GroundGlide / Fly)", "Speed", 20, 200, 5, px)
farm.slider("ยืนห่างจากเป้าหมาย", "StandBack", 2, 6, 0.5)
farm.toggle("Noclip (เฉพาะ GroundGlide / Fly)", Cfg, "Noclip", nil, "โหมด WalkPath ไม่ต้องใช้ Noclip")
farm.toggle("วาร์ปทันที (เสี่ยง)", Cfg, "InstantTP", nil, "ข้ามการเดิน เสี่ยงโดนตรวจจับ ปิดไว้ดีกว่า")
farm.section("พิกัดเหมืองเพิ่มเติม (เช่น เหมืองผาแดง)")
farm.button("บันทึกจุดที่ยืนเป็นเหมืองที่ 2 (ผาแดง)", function()
    local r = hrp()
    if not r then notify("ไม่พบตัวละคร"); return end
    Cfg.CustomMine = {
        set = true,
        x = math.floor(r.Position.X * 100 + 0.5) / 100,
        y = math.floor(r.Position.Y * 100 + 0.5) / 100,
        z = math.floor(r.Position.Z * 100 + 0.5) / 100,
    }
    save()
    notify(string.format("บันทึกเหมืองที่ 2 แล้ว: %.0f, %.0f, %.0f", Cfg.CustomMine.x, Cfg.CustomMine.y, Cfg.CustomMine.z))
end, T.on)
farm.button("ล้างพิกัดเหมืองที่ 2 (กลับไปใช้เฉพาะเมืองสุวรรณ)", function()
    Cfg.CustomMine = {set = false, x = 0, y = 0, z = 0}
    save()
    notify("ล้างพิกัดเหมืองที่ 2 แล้ว")
end)
farm.section("ตัวกรองแร่")
for _, id in ipairs({"copper", "iron", "gold", "diamond", "emerald"}) do
    local th = {copper = "ทองแดง", iron = "เหล็ก", gold = "ทอง", diamond = "เพชร", emerald = "มรกต"}
    farm.toggle("ขุด" .. th[id], Cfg.Ores, id, function(v, paint) Cfg.Ores[id] = v; paint(); save() end)
end

-- ----- แท็บ: นาข้าว -----
local ricetab = newTab("นาข้าว")
ricetab.section("ตั้งค่านา")
ricetab.toggle("จองแปลงว่างอัตโนมัติ", Cfg, "RiceClaim", nil, "ถ้ายังไม่มีแปลง จะปลูกในแปลงว่างเพื่อจอง")
ricetab.toggle("ปลูกข้าว", Cfg, "RicePlant")
ricetab.toggle("เกี่ยวข้าว", Cfg, "RiceHarvest")
ricetab.toggle("ซื้อเมล็ดเองเมื่อหมด", Cfg, "RiceBuySeeds", nil, "ไปที่ยุ้งฉางแล้วซื้อ rice_seed")
ricetab.slider("จำนวนเมล็ดต่อครั้ง", "SeedBuy", 5, 100, 5)
ricetab.label(function() return string.format("ในย่าม: เมล็ด %d · ข้าวเปลือก %d · ข้าวสาร %d", State.bag.rice_seed or 0, State.bag.rice_paddy or 0, State.bag.rice_milled or 0) end)

-- ----- แท็บ: ฝึกวิชา -----
local cultTab = newTab("ฝึกวิชา")
cultTab.section("ฟาร์มวิชา / ฝึกกายอัตโนมัติ")
modeToggle(cultTab, "Auto ฝึกวิชา (PhysicalCultivation)", "Cultivate", "ลงม้าอัตโนมัติแล้วฝึกกาย/นั่งสมาธิต่อเนื่อง")
cultTab.slider("ความถี่ฝึกวิชา (วิ)", "CultInterval", 0.5, 5, 0.25, function(v) return v .. " วิ" end)
cultTab.label(function()
    local c = char()
    if not c then return "สถานะร่างกาย: รอตัวละคร..." end
    return string.format(
        "HP สูงสุด: %s · ดาเมจ: %.2fx · ความเร็ว: %.2fx · สตามินา: %.2fx",
        tostring(c:GetAttribute("BodyMaxHealth") or "?"),
        tonumber(c:GetAttribute("BodyDamageMult")) or 1,
        tonumber(c:GetAttribute("CultSpeedMult")) or 1,
        tonumber(c:GetAttribute("CultStaminaMult")) or 1
    )
end)
cultTab.label(function() return "สถานะฝึกวิชา: " .. tostring(State.cultStatus) end)
cultTab.button("กดฝึกวิชา / นั่งสมาธิ 1 ครั้ง", function()
    local ok = triggerCultivateStep()
    notify(ok and "ส่งคำสั่งฝึกวิชาแล้ว" or "ไม่พบปุ่ม/Remote ฝึกวิชา")
end)
cultTab.button("เช็คสถานะคัมภีร์ (TomeShared)", function()
    if R.TomeState and R.TomeState:IsA("RemoteFunction") then
        local ok, res = pcall(function() return R.TomeState:InvokeServer() end)
        notify("TomeShared: " .. (ok and tostring(res) or "ผิดพลาด"))
    else
        notify("ไม่พบ TomeShared.GetState")
    end
end)

-- ----- แท็บ: ล่าของหายาก / บอส -----
local rareTab = newTab("ล่าของหายาก")
rareTab.section("ตามหาอัตโนมัติ (ใช้ WalkPath ไม่ลอย/ไม่วน)")
modeToggle(rareTab, "Auto ตามหาพระธุดงค์", "HuntMonk", "สแกนหา WanderingMonk เดินไปกดคุยอัตโนมัติ")
modeToggle(rareTab, "Auto ตามล่าเศษพญานาค / คัมภีร์", "HuntNaga", "สแกนหา Phayanak / SacredScripture เดินไปเก็บ")
rareTab.section("แจ้งเตือน & ป้องกัน")
rareTab.toggle("แจ้งเตือนบอส / พระธุดงค์เกิด", Cfg, "BossAlert", nil, "พญานาค · ครุฑ · เปรต · เสือสมิง · พระธุดงค์ · คัมภีร์")
rareTab.toggle("หลบฟ้าผ่าอัตโนมัติ", Cfg, "DodgeLightning", nil, "จับสัญญาณ StrikeWarning แล้วขยับหลบทันที")
rareTab.label(function() return "เหตุการณ์ล่าสุด: " .. tostring(State.lastRareEvent) end)
rareTab.button("สแกนหาพระธุดงค์ตอนนี้", function()
    local t = findRareTarget(MONK_KW)
    notify(t and string.format("พบ %s (ห่าง %.0f หน่วย)", t.name, t.dist) or "ยังไม่พบพระธุดงค์ในแมพ")
end)
rareTab.button("สแกนหาเศษพญานาค/คัมภีร์ตอนนี้", function()
    local t = findRareTarget(NAGA_KW)
    notify(t and string.format("พบ %s (ห่าง %.0f หน่วย)", t.name, t.dist) or "ยังไม่พบเศษพญานาค/คัมภีร์")
end)

-- ----- แท็บ: ขาย/รางวัล -----
local eco = newTab("ขาย / เงิน")
eco.section("ขายของ")
eco.toggle("ขายอัตโนมัติเป็นรอบ", Cfg, "AutoSell", nil, "ไปหาคนรับขายของ แล้วกดขายทั้งหมดตามเวลาที่ตั้ง")
eco.slider("ขายทุกกี่วินาที", "SellEvery", 30, 600, 15, function(v) return v .. " วิ" end)
eco.button("ไปขายของตอนนี้", function() task.spawn(function() pcall(doSell) end) end)
eco.note("ขายผ่านร้านรับซื้อ (แร่ ไม้ ข้าว ของจากสุสาน) ส่วนปลาขายที่คนรับซื้อปลา", 30)
eco.section("ร้านอีเต้อด่วน (Remote)")
eco.slider("ระดับอีเต้อ (Tier)", "PickaxeTier", 1, 6, 1)
eco.button("ซื้ออีเต้อตอนนี้", function()
    if R.BuyPickaxe then
        local ok, res = pcall(function() return R.BuyPickaxe:InvokeServer(Cfg.PickaxeTier) end)
        notify("ซื้ออีเต้อ Tier " .. Cfg.PickaxeTier .. ": " .. (ok and tostring(res) or "ผิดพลาด"))
    else notify("ไม่พบ BuyPickaxe Remote") end
end)
eco.section("ธนาคาร (Live Status)")
eco.toggle("แจ้งเตือนเมื่อห้องนิรภัยเปิด", Cfg, "BankAlert")
eco.label(function()
    local b = State.bank
    if not b then return "ธนาคาร: รอข้อมูลจากเซิร์ฟเวอร์..." end
    return string.format("ธนาคาร: %s | ตู้เปิด: %s | มีทอง: %s", tostring(b.phase), tostring(b.vaultOpen), tostring(b.hasGold))
end)
eco.section("รางวัล")
eco.toggle("รับรางวัลรายวันอัตโนมัติ", Cfg, "AutoDaily", nil, "ส่งคำขอ claimDaily ทุก 10 นาที")
eco.button("รับรางวัลรายวันตอนนี้", function() task.spawn(function() pcall(claimDaily) end) end)
eco.label(function() return "เงินปัจจุบัน: " .. tostring(State.money or "?") end)

-- ----- แท็บ: ตกปลา -----
local fishtab = newTab("ตกปลา")
fishtab.section("มินิเกมดึงปลา (ขยายกรอบ 100%)")
fishtab.toggle("ขยายกรอบเขียวเต็มราง 100%", Cfg, "FishBigZone", function(v, paint)
    Cfg.FishBigZone = v; paint(); save()
    notify(v and "เปิด: กรอบเขียวจะคลุมเต็มราง ปลาขึ้น/ลงก็โดนตลอดเวลา" or "ปิดแล้ว")
end, "ปลาว่ายไปไหนก็อยู่ในกรอบเขียวตลอดเวลา 100%")
fishtab.label(function() return FishUI.zone and "✅ เจอกรอบมินิเกมตกปลาแล้ว (พร้อมทำงาน)" or "⏳ ยังไม่เจอมินิเกม (เริ่มตกปลาให้มินิเกมขึ้น)" end)

fishtab.section("ระบบเล่นซ้ำ (Replay)")
fishtab.toggle("บันทึกการตกปลาของฉัน", Fish, "recording", function(v, paint)
    Fish.recording = v
    if v then installFishHook(); Fish.rec = {}; notify("เริ่มบันทึก — ตกปลาด้วยมือ 1 รอบ") else notify("บันทึกแล้ว " .. fishCount() .. " จังหวะ") end
    paint()
end)
fishtab.toggle("เล่นซ้ำออโต้", Cfg, "FishReplay", function(v, paint)
    if v and fishCount() == 0 then notify("ยังไม่มีข้อมูลบันทึก"); return end
    Cfg.FishReplay = v; paint()
end, "ยืนที่เดิมกับตอนบันทึก")
fishtab.button("ล้างข้อมูลที่บันทึก", function() Fish.rec = {}; notify("ล้างแล้ว") end)
fishtab.button("ดัมโครงสร้าง UI มินิเกม (สำรอง)", function() local ok, n = pcall(dumpFishUI); notify(ok and ("ดัมแล้ว " .. n .. " บรรทัด") or "ผิดพลาด") end)
fishtab.button("Sync ลอบดักปลา (TrapAction)", function()
    if R.TrapAction then pcall(function() R.TrapAction:FireServer("Sync") end); notify("ส่ง TrapAction Sync แล้ว")
    else notify("ไม่พบ TrapAction Remote") end
end)

-- ----- แท็บ: เทเลพอร์ต -----
local tp = newTab("ไปจุดต่าง ๆ")
tp.section("เลือกจุดเกิดด่วน (SpawnSelect)")
tp.button("ตั้งจุดเกิด: วัด (temple)", function()
    if R.SpawnSelect then pcall(function() R.SpawnSelect:FireServer("Choose", "temple") end); notify("เลือกจุดเกิด: วัด") end
end)
tp.button("ตั้งจุดเกิด: ท่าเรือ (port)", function()
    if R.SpawnSelect then pcall(function() R.SpawnSelect:FireServer("Choose", "port") end); notify("เลือกจุดเกิด: ท่าเรือ") end
end)
tp.section("เดิน / บินไปตามโหมดการเดินที่ตั้งไว้")
for _, e in ipairs(POIS) do tp.button(e[1], function() flyToPOI(e) end) end

-- ----- แท็บ: ESP -----
local espTab = newTab("ESP")
espTab.section("มองทะลุ")
espTab.toggle("แร่", Cfg, "ESPOre", nil, "ชื่อแร่ + ระยะ แยกสีตามชนิด")
espTab.toggle("ต้นสน", Cfg, "ESPTree")
espTab.toggle("ผู้เล่น", Cfg, "ESPPlayer")
espTab.toggle("NPC / จุดสำคัญ", Cfg, "ESPNpc", nil, "ร้านค้า คนรับซื้อ ท่าเรือ ฯลฯ")
espTab.slider("ระยะ ESP", "ESPDist", 50, 1000, 25, function(v) return v .. " หน่วย" end)

-- ----- แท็บ: ภาพ/อื่นๆ -----
local vis = newTab("ภาพ / อื่น ๆ")
vis.section("ภาพ")
vis.toggle("Fullbright (สว่างตลอด)", Cfg, "Fullbright")
vis.toggle("ลบเบลอ / ความลึกภาพ", Cfg, "NoBlur")
vis.toggle("ปรับ FOV", Cfg, "CustomFOV", function(v, paint)
    Cfg.CustomFOV = v; paint(); save()
    if not v and workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView = origFOV end
end)
vis.slider("ค่า FOV", "ViewFOV", 40, 120, 1)
vis.section("ระบบ")
vis.toggle("Anti-AFK", Cfg, "AntiAFK", nil, "กันโดนเตะเพราะไม่ขยับ")

-- ----- แท็บ: สถิติ -----
local info = newTab("สถิติ")
info.section("ผลงานรอบนี้")
info.label(function() return string.format("ขุดแร่ %d · ตัดไม้ %d (กดจังหวะ %d)", Stat.mined, Stat.chopped, Stat.press) end)
info.label(function() return string.format("ปลูก %d · เกี่ยว %d · กวาด %d · ขาย %d รอบ", Stat.planted, Stat.harvested, Stat.swept, Stat.sold) end)

-- ----- แท็บ: ตั้งค่า -----
local set = newTab("ตั้งค่า")
set.section("หน้าต่าง")
set.choice("ปุ่มซ่อน/แสดง UI", "ToggleKey", {"RightControl", "RightShift", "LeftAlt", "Insert", "Home", "End", "F4", "F6"})
set.slider("ขนาด UI", "Scale", 0.6, 1.4, 0.05, function(v) return math.floor(v * 100) .. "%" end)
set.button("ใช้ขนาดที่ตั้ง", function() fitScale() end)
set.section("ข้อมูล")
set.button("เซฟค่าตอนนี้", function() pcall(function() if writefile then writefile(SAVE, HttpS:JSONEncode(Cfg)) end end); notify("เซฟแล้ว: " .. SAVE) end)
set.button("หยุดทุกโหมด", function() setMode(nil, false) end)
set.button("ปิดสคริปต์ทั้งหมด", function() _G.__THAWORN_SUWANA_STOP() end, T.red)

-- ปุ่มลอยสำหรับมือถือ / MuMu (แตะเพื่อซ่อน-แสดง UI และลากย้ายได้)
local pill = round(mk("TextButton", {
    Name = "FloatingToggle",
    Text = "T",
    Size = UDim2.fromOffset(42, 42),
    Position = UDim2.new(0, 16, 0, 72),
    BackgroundColor3 = T.panel,
    BackgroundTransparency = 0.08,
    Font = FONTB,
    TextSize = 18,
    TextColor3 = T.acc,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Active = true,
}, gui), 21)
stroke(pill, T.acc, 1.4, 0.25)
do
    local pDrag, pMoved, pStart, pOrigin = false, false, nil, nil
    pill.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            pDrag, pMoved, pStart, pOrigin = true, false, i.Position, pill.Position
        end
    end)
    bind(UIS.InputChanged:Connect(function(i)
        if pDrag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - pStart
            if d.Magnitude > 6 then pMoved = true end
            pill.Position = UDim2.new(pOrigin.X.Scale, pOrigin.X.Offset + d.X / scale.Scale, pOrigin.Y.Scale, pOrigin.Y.Offset + d.Y / scale.Scale)
        end
    end))
    bind(UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            if pDrag and not pMoved then win.Visible = not win.Visible end
            pDrag = false
        end
    end))
end

showTab("ฟาร์ม")
bind(UIS.InputBegan:Connect(function(i, gp)
    if gp then return end
    local ok, code = pcall(function() return Enum.KeyCode[Cfg.ToggleKey] end)
    if ok and i.KeyCode == code then win.Visible = not win.Visible end
end))
win.Size = UDim2.fromOffset(700, 0)
tween(win, 0.3, {Size = UDim2.fromOffset(700, 460)})
notify("thawornHuB · SUWANA v2.0 พร้อมใช้งาน (WalkPath + ล่าของหายาก + หลบฟ้าผ่า)")