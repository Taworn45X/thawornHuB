--!nocheck
-- ==============================================================================
--  ████████╗██╗  ██╗ █████╗ ██╗    ██╗ ██████╗ ██████╗ ███╗   ██╗██╗  ██╗██╗   ██╗██████╗ 
--  ╚══██╔══╝██║  ██║██╔══██╗██║    ██║██╔═══██╗██╔══██╗████╗  ██║██║  ██║██║   ██║██╔══██╗
--     ██║   ███████║███████║██║ █╗ ██║██║   ██║██████╔╝██╔██╗ ██║███████║██║   ██║██████╔╝
--     ██║   ██╔══██║██╔══██║██║███╗██║██║   ██║██╔══██╗██║╚██╗██║██╔══██║██║   ██║██╔══██╗
--     ██║   ██║  ██║██║  ██║╚███╔███╔╝╚██████╔╝██║  ██║██║ ╚████║██║  ██║╚██████╔╝██████╔╝
--     ╚═╝   ╚═╝  ╚═╝╚═╝  ╚═╝ ╚══╝╚══╝  ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═══╝╚═╝  ╚═╝ ╚═════╝ ╚═════╝ 
-- ==============================================================================
--  Game: +1 Skipping Stones! (PlaceId: 111543903102439)
--  Suite: thawornHuB High-Performance Suite (5 Tabs / 25+ Features)
--  Engine: Adaptive Auto Progression & Dual-Engine (UI Firesignal + RemoteEvent)
-- ==============================================================================

local Players              = game:GetService("Players")
local ReplicatedStorage    = game:GetService("ReplicatedStorage")
local RunService           = game:GetService("RunService")
local VirtualUser          = game:GetService("VirtualUser")
local UserInputService     = game:GetService("UserInputService")
local VirtualInputManager  = game:GetService("VirtualInputManager")
local GuiService           = game:GetService("GuiService")
local Lighting             = game:GetService("Lighting")

local plr = Players.LocalPlayer

-- Prevent duplicate running instances
_G.__THAWORN_SKIPPINGSTONES = (_G.__THAWORN_SKIPPINGSTONES or 0) + 1
local gen = _G.__THAWORN_SKIPPINGSTONES
local function alive() return _G.__THAWORN_SKIPPINGSTONES == gen end

-- ==================== Master Configuration ====================
local CONFIG = {
	-- Master Adaptive Progression
	masterProgression      = false,
	progressionCycleTime   = 20, -- Seconds per training cycle before checking throws
	targetRebirthLevel     = 20, -- Level threshold to trigger Rebirth
	autoRebirth            = true,
	
	-- Auto Throw & Train
	autoTrain              = false,
	laneSelection          = "Auto Best", -- "Auto Best", "Lane 0 (+1)", "Lane 2 (4x)", "Lane 4 (10x)", "Lane 6 (20x)", "Lane 75 (30x+)"
	trainNoclip            = true,
	autoThrow              = false,
	throwDelay             = 0.5, -- Seconds between throws (Responsive background cadence)

	-- Stones & Pets
	autoBuyBestStone       = true,
	autoEquipBestStone     = true,
	autoEquipBestPets      = true,
	autoOpenEggs           = false,
	selectedEggTier        = "Common",

	-- Rewards & Gifts
	autoClaimPlaytimeGifts = true,
	autoClaimDaily         = true,
	autoClaimFreeReward    = true,

	-- World Advancement
	autoAdvanceWorlds      = true,

	-- Telemetry & HUD
	showHud                = true,

	-- Misc
	antiAfk                = true,
	boostFps               = false,
	walkSpeed              = 16,
	jumpPower              = 50,
}

local STATE = {
	level                  = 1,
	skill                  = "0 / 10",
	totalSkill             = 0,
	multiplier             = 1,
	rebirths               = 0,
	wins                   = 0,
	rebirthTargetLevel     = 20,
	currentRebirthLevel    = 1,
	activeLaneName         = "Auto Detect",
	currentWorld           = "World 1",
	loopState              = "Idle",
	lastThrowTime          = 0,
	lastRebirthTime        = 0,
	lastGiftClaimTime      = 0,
	equippedStone          = "Default",
}

-- Calibrated World 1 Coordinates
local COORDS = {
	LaunchZone = Vector3.new(0.00, 4.12, -7.60),   -- Main Pool โยน
	LobbySpawn = Vector3.new(0.00, 4.50, -71.60),
	StoneShop  = Vector3.new(35.0, 4.50, -45.0),
	EggShop    = Vector3.new(-35.0, 4.50, -45.0),
	-- Training Lanes from Image 2 (arranged along X axis)
	Lanes = {
		{ name = "Lane 0 (+1)",   multiplier = 1,  reqRebirth = 0, pos = Vector3.new(-43.3, 7.3, -0.6) },
		{ name = "Lane 2 (4x)",   multiplier = 4,  reqRebirth = 2, pos = Vector3.new(-29.3, 7.3, -0.6) },
		{ name = "Lane 4 (10x)",  multiplier = 10, reqRebirth = 4, pos = Vector3.new(-15.3, 7.3, -0.6) },
		{ name = "Lane 6 (20x)",  multiplier = 20, reqRebirth = 6, pos = Vector3.new(-1.3, 7.3, -0.6) }, -- kenken_00113 pos
		{ name = "Lane 75 (30x)", multiplier = 30, reqRebirth = 75, pos = Vector3.new(12.7, 7.3, -0.6) },
		{ name = "Lane Elite 1",  multiplier = 50, reqRebirth = 100, pos = Vector3.new(26.7, 7.3, -0.6) },
		{ name = "Lane Elite 2",  multiplier = 100, reqRebirth = 150, pos = Vector3.new(40.7, 7.3, -0.6) },
	}
}

-- ==================== Network Remotes ====================
local SkippingNetwork = ReplicatedStorage:FindFirstChild("SkippingNetwork")
local NetRequest      = SkippingNetwork and SkippingNetwork:FindFirstChild("Request")
local NetEvent        = SkippingNetwork and SkippingNetwork:FindFirstChild("Event")

-- ==================== Safe Helpers ====================
local function getChar()
	return plr.Character or plr.CharacterAdded:Wait()
end

local function getHRP()
	local char = getChar()
	return char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))
end

local function safeTeleport(targetPos)
	local hrp = getHRP()
	if hrp and targetPos then
		if typeof(targetPos) == "Vector3" then
			hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 2.5, 0))
		elseif typeof(targetPos) == "CFrame" then
			hrp.CFrame = targetPos + Vector3.new(0, 2.5, 0)
		end
	end
end

local function fireButton(btn)
	if not btn then return false end
	pcall(function()
		if firesignal then
			firesignal(btn.Activated)
			firesignal(btn.MouseButton1Down)
			firesignal(btn.MouseButton1Click)
			firesignal(btn.MouseButton1Up)
		end
	end)
	pcall(function()
		if getconnections then
			for _, sig in ipairs({ btn.Activated, btn.MouseButton1Down, btn.MouseButton1Click }) do
				for _, conn in ipairs(getconnections(sig)) do
					if conn.Function then
						task.spawn(conn.Function)
					elseif conn.Fire then
						conn:Fire()
					end
				end
			end
		end
	end)
	return true
end

local function parseNumber(str)
	if not str then return 0 end
	local s = tostring(str):gsub(",", ""):gsub("%s+", "")
	local num, suffix = s:match("([%d%.]+)%s*([kKmMbBtTqQqQsSoOnNdDeE]?)")
	if not num then return 0 end
	local val = tonumber(num) or 0
	suffix = suffix and suffix:upper() or ""
	if suffix == "K" then val = val * 1e3
	elseif suffix == "M" then val = val * 1e6
	elseif suffix == "B" then val = val * 1e9
	elseif suffix == "T" then val = val * 1e12
	elseif suffix == "QA" then val = val * 1e15
	elseif suffix == "QI" then val = val * 1e18
	elseif suffix == "SX" then val = val * 1e21
	elseif suffix == "SP" then val = val * 1e24
	elseif suffix == "OC" then val = val * 1e27
	elseif suffix == "NO" then val = val * 1e30
	end
	return val
end

-- ==================== UI & HUD Cache Handlers ====================
local function getHUD()
	local pgui = plr:FindFirstChild("PlayerGui")
	return pgui and pgui:FindFirstChild("SkippingHUD")
end

local function getThrowButton()
	local hud = getHUD()
	if not hud then return nil end
	local bottom = hud:FindFirstChild("HUD") and hud.HUD:FindFirstChild("Bottom")
	local prog = bottom and bottom:FindFirstChild("Progression")
	return prog and prog:FindFirstChild("Throw")
end

local function updatePlayerStats()
	local hud = getHUD()
	if not hud then return end

	pcall(function()
		local bottom = hud:FindFirstChild("HUD") and hud.HUD:FindFirstChild("Bottom")
		local prog = bottom and bottom:FindFirstChild("Progression")
		if prog then
			-- Level
			local lvlLabel = prog:FindFirstChild("SkillProgress") and prog.SkillProgress:FindFirstChild("Level")
			if lvlLabel and lvlLabel.Text then
				local l = lvlLabel.Text:match("%d+")
				if l then STATE.level = tonumber(l) or STATE.level end
			end

			-- Skill
			local sklLabel = prog:FindFirstChild("SkillProgress") and prog.SkillProgress:FindFirstChild("Skill")
			if sklLabel and sklLabel.Text then
				STATE.skill = sklLabel.Text
			end

			-- Total Skill
			local totLabel = prog:FindFirstChild("Summary") and prog.Summary:FindFirstChild("TotalSkill")
			if totLabel and totLabel.Text then
				STATE.totalSkill = parseNumber(totLabel.Text)
			end

			-- Multiplier
			local multLabel = prog:FindFirstChild("Summary") and prog.Summary:FindFirstChild("Multiplier")
			if multLabel and multLabel.Text then
				local m = multLabel.Text:match("%d+")
				if m then STATE.multiplier = tonumber(m) or STATE.multiplier end
			end
		end

		-- Rebirths & Wins from FriendBoost stats (Bottom Left HUD)
		local fb = hud:FindFirstChild("HUD") and hud.HUD:FindFirstChild("FriendBoost")
		local stats = fb and fb:FindFirstChild("Stats")
		if stats then
			local rebAmt = stats:FindFirstChild("Rebirths") and stats.Rebirths:FindFirstChild("Amount")
			if rebAmt and rebAmt.Text then
				local r = rebAmt.Text:match("%d+")
				if r then STATE.rebirths = tonumber(r) end
			end
			local winAmt = stats:FindFirstChild("Wins") and stats.Wins:FindFirstChild("Amount")
			if winAmt and winAmt.Text then
				STATE.wins = parseNumber(winAmt.Text)
			end
		end

		-- Rebirth count fallback from multiplier
		if not STATE.rebirths or STATE.rebirths == 0 then
			if STATE.multiplier and STATE.multiplier > 1 then
				STATE.rebirths = STATE.multiplier - 1
			end
		end

		-- Rebirth Requirement from Overlay if open
		local rebirthPage = hud:FindFirstChild("Frames") and hud.Frames:FindFirstChild("RebirthOverlay") and hud.Frames.RebirthOverlay:FindFirstChild("RebirthPage")
		if rebirthPage then
			local reqLabel = rebirthPage:FindFirstChild("Details") and rebirthPage.Details:FindFirstChild("LevelProgress") and rebirthPage.Details.LevelProgress:FindFirstChild("Requirement")
			if reqLabel and reqLabel.Text then
				local nums = {}
				for n in reqLabel.Text:gmatch("%d+") do
					table.insert(nums, tonumber(n))
				end
				if #nums >= 2 then
					STATE.currentRebirthLevel = nums[1]
					STATE.rebirthTargetLevel = nums[2]
				elseif #nums == 1 then
					STATE.rebirthTargetLevel = nums[1]
				end
			end
		end

		-- Dynamic Rebirth Target Level fallback: (Rebirths + 1) * 20
		local expectedTarget = ((STATE.rebirths or 0) + 1) * 20
		if not STATE.rebirthTargetLevel or STATE.rebirthTargetLevel < expectedTarget then
			STATE.rebirthTargetLevel = expectedTarget
		end
	end)
end

-- ==================== Feature Engines ====================

local function triggerZoneTouch(zonePart)
	local char = getChar()
	local hrp = getHRP()
	if not zonePart or not hrp then return end

	pcall(function()
		if firetouchinterest then
			firetouchinterest(hrp, zonePart, 0)
			task.wait(0.03)
			firetouchinterest(hrp, zonePart, 1)
		end
	end)

	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:Move(Vector3.new(0, 0, 1))
		task.wait(0.04)
		hum:Move(Vector3.new(0, 0, 0))
	end
end

-- Core Background Throw Tapper (100% Background - Zero Mouse Hijacking)
local function tapThrow()
	local hud = getHUD()
	local throwBtn = getThrowButton()
	if not throwBtn then
		local pgui = plr:FindFirstChild("PlayerGui")
		throwBtn = (hud and hud:FindFirstChild("Throw", true)) or (pgui and pgui:FindFirstChild("Throw", true))
	end

	if throwBtn then
		throwBtn.Visible = true

		-- 1. firesignal on all click signals (Instant & Background)
		pcall(function()
			if firesignal then
				firesignal(throwBtn.Activated)
				firesignal(throwBtn.MouseButton1Click)
				firesignal(throwBtn.MouseButton1Down)
				task.delay(0.03, function()
					pcall(function() firesignal(throwBtn.MouseButton1Up) end)
				end)
			end
		end)

		-- 2. getconnections (Direct closure invocation on all signals)
		pcall(function()
			if getconnections then
				for _, sig in ipairs({ throwBtn.Activated, throwBtn.MouseButton1Click, throwBtn.MouseButton1Down }) do
					local conns = getconnections(sig)
					if conns and #conns > 0 then
						for _, conn in ipairs(conns) do
							if conn.Function then
								task.spawn(conn.Function)
							elseif conn.Fire then
								conn:Fire()
							end
						end
					end
				end
			end
		end)

		STATE.lastThrowTime = os.time()
	end

	-- 3. Network Remote Fallbacks
	if NetRequest then
		pcall(function() NetRequest:FireServer("Throw") end)
		pcall(function() NetRequest:FireServer("Launch") end)
	end
end

-- 1. Main Pool Throw Executor (Image 1 "โยน" Button)
local function executeThrow()
	local char = getChar()
	local hrp = getHRP()
	local world = workspace:FindFirstChild("SkippingWorlds") and (workspace.SkippingWorlds:FindFirstChild(STATE.currentWorld) or workspace.SkippingWorlds:FindFirstChild("World1"))
	local lzPart = world and world:FindFirstChild("LaunchZone")

	-- 1. Ensure position inside LaunchZone facing pool
	if hrp and (hrp.Position - COORDS.LaunchZone).Magnitude > 12 then
		hrp.CFrame = CFrame.lookAt(COORDS.LaunchZone + Vector3.new(0, 2.5, 2.0), COORDS.LaunchZone + Vector3.new(0, 2.5, 50))
		task.wait(0.15)
	end

	-- 2. Trigger zone touch
	if lzPart then
		triggerZoneTouch(lzPart)
	end
end

-- 2. Training Lanes Resolution (Image 2 Lanes)
local function getBestLane()
	if CONFIG.laneSelection ~= "Auto Best" then
		for _, lane in ipairs(COORDS.Lanes) do
			if lane.name == CONFIG.laneSelection then
				return lane
			end
		end
	end

	-- Current Rebirths of player (ONLY REBIRTHS UNLOCK LANES)
	local reb = STATE.rebirths or 0
	if reb <= 0 and STATE.multiplier then
		reb = math.max(0, (STATE.multiplier or 1) - 1)
	end

	local best = COORDS.Lanes[1] -- Lane 0 (+1, requires 0 rebirths)

	for _, lane in ipairs(COORDS.Lanes) do
		if reb >= lane.reqRebirth then
			best = lane
		end
	end

	return best
end

local function executeTrain()
	local lane = getBestLane()
	if not lane then return end

	STATE.activeLaneName = lane.name
	local hrp = getHRP()
	if hrp and (hrp.Position - lane.pos).Magnitude > 5 then
		hrp.CFrame = CFrame.lookAt(lane.pos + Vector3.new(0, 2.5, 0), lane.pos + Vector3.new(0, 2.5, 20))
		task.wait(0.15)
	end
end

-- 3. Rebirth Execution (Opens SideMenu & Confirms Rebirth)
local function executeRebirth()
	local hud = getHUD()
	if not hud then return false end

	pcall(function()
		-- 1. Click Left SideMenu Rebirth button
		local sideMenu = hud:FindFirstChild("HUD") and hud.HUD:FindFirstChild("Left") and hud.HUD.Left:FindFirstChild("SideMenu")
		if sideMenu then
			local rebSlot = sideMenu:FindFirstChild("RebirthSlot")
			local rebBtn = rebSlot and rebSlot:FindFirstChild("Rebirth")
			if rebBtn and rebBtn:IsA("TextButton") then
				fireButton(rebBtn)
			end
		end

		-- 2. Open Rebirth Overlay / Page
		local frames = hud:FindFirstChild("Frames")
		local overlay = frames and frames:FindFirstChild("RebirthOverlay")
		local page = overlay and overlay:FindFirstChild("RebirthPage")
		if overlay then overlay.Visible = true end
		if page then page.Visible = true end

		-- 3. Click Confirm in RebirthPage
		task.wait(0.15)
		local confirmBtn = page and page:FindFirstChild("Confirm")
		if confirmBtn and confirmBtn:IsA("TextButton") then
			fireButton(confirmBtn)
		end

		-- 4. Close Rebirth Page
		task.wait(0.15)
		local closeBtn = page and page:FindFirstChild("Close")
		if closeBtn and closeBtn:IsA("TextButton") then
			fireButton(closeBtn)
		elseif overlay then
			overlay.Visible = false
		end

		-- 5. Bottom HUD AutoRebirth button
		local autoRebirthBtn = hud:FindFirstChild("HUD") and hud.HUD:FindFirstChild("Bottom") and hud.HUD.Bottom:FindFirstChild("AutoRebirth")
		if autoRebirthBtn and autoRebirthBtn:IsA("TextButton") then
			fireButton(autoRebirthBtn)
		end

		-- 6. Remote fallback
		if NetRequest then
			NetRequest:FireServer("Rebirth")
		end
	end)

	STATE.lastRebirthTime = os.time()
	return true
end

-- 4. Stones Shop Auto Buy & Equip
local function scanAndUpgradeStones()
	local hud = getHUD()
	if not hud then return end

	-- 1. Scan Stones Shop to Buy & Equip
	local shop = hud:FindFirstChild("Frames") and hud.Frames:FindFirstChild("ShopOverlay") and hud.Frames.ShopOverlay:FindFirstChild("StonesShop")
	local itemsFrame = shop and (shop:FindFirstChild("Cards") or shop:FindFirstChild("Content") or shop:FindFirstChild("Items") or shop)
	if itemsFrame then
		pcall(function()
			local bestEquipBtn = nil
			local bestBuyBtn = nil

			for _, item in ipairs(itemsFrame:GetDescendants()) do
				if item:IsA("TextButton") and item.Name == "PurchaseOrEquip" then
					local txt = item.Text:upper()
					if txt:find("EQUIP") and not txt:find("EQUIPPED") then
						bestEquipBtn = item
					elseif txt:find("BUY") then
						bestBuyBtn = item
					end
				end
			end

			if CONFIG.autoBuyBestStone and bestBuyBtn then
				fireButton(bestBuyBtn)
			end

			if CONFIG.autoEquipBestStone and bestEquipBtn then
				fireButton(bestEquipBtn)
			end
		end)
	end

	-- 2. Scan Stones Inventory to Equip
	pcall(function()
		local inv = hud:FindFirstChild("Frames") and hud.Frames:FindFirstChild("InventoryOverlay") and hud.Frames.InventoryOverlay:FindFirstChild("InventoryPage")
		local stonesInv = inv and inv:FindFirstChild("StonesPage")
		if stonesInv then
			for _, item in ipairs(stonesInv:GetDescendants()) do
				if item:IsA("TextButton") and (item.Name == "Equip" or item.Name == "PurchaseOrEquip") then
					local txt = item.Text:upper()
					if txt:find("EQUIP") and not txt:find("EQUIPPED") then
						fireButton(item)
						break
					end
				end
			end
		end
	end)
end

-- 5. Pet Best Equip
local function equipBestPets()
	local hud = getHUD()
	if not hud then return end

	pcall(function()
		local inv = hud:FindFirstChild("Frames") and hud.Frames:FindFirstChild("InventoryOverlay") and hud.Frames.InventoryOverlay:FindFirstChild("InventoryPage")
		if inv then
			local equipBestBtn = inv:FindFirstChild("EquipBest", true)
			if equipBestBtn and equipBestBtn:IsA("TextButton") and equipBestBtn.Visible then
				fireButton(equipBestBtn)
			end
		end
	end)
end

-- 6. Claim Free Rewards & Playtime Gifts
local function claimAllRewards()
	local hud = getHUD()
	if not hud then return end

	pcall(function()
		-- 12 Playtime Gifts
		if CONFIG.autoClaimPlaytimeGifts then
			local gifts = hud:FindFirstChild("Frames") and hud.Frames:FindFirstChild("GiftsOverlay") and hud.Frames.GiftsOverlay:FindFirstChild("GiftsPage")
			if gifts then
				for _, d in ipairs(gifts:GetDescendants()) do
					if d:IsA("TextButton") and d.Name == "Claim" and d.Visible then
						fireButton(d)
					end
				end
			end
		end

		-- Daily Reward
		if CONFIG.autoClaimDaily then
			local daily = hud:FindFirstChild("Frames") and hud.Frames:FindFirstChild("DailyOverlay") and hud.Frames.DailyOverlay:FindFirstChild("DailyPage")
			if daily then
				for _, d in ipairs(daily:GetDescendants()) do
					if d:IsA("TextButton") and (d.Name:find("Claim") or (d:FindFirstChild("Title") and d.Title.Text:find("Claim"))) and d.Visible then
						fireButton(d)
					end
				end
			end
		end

		-- Free Reward (+10K Skill)
		if CONFIG.autoClaimFreeReward then
			local free = hud:FindFirstChild("Frames") and hud.Frames:FindFirstChild("FreeRewardOverlay") and hud.Frames.FreeRewardOverlay:FindFirstChild("FreeRewardPage")
			if free then
				for _, d in ipairs(free:GetDescendants()) do
					if d:IsA("TextButton") and d.Visible then
						fireButton(d)
					end
				end
			end
		end
	end)
end

-- 7. World Advancement (World 1 -> 6)
local function checkWorldAdvancement()
	local hud = getHUD()
	if not hud then return end

	pcall(function()
		local worlds = hud:FindFirstChild("Frames") and hud.Frames:FindFirstChild("WorldsOverlay") and hud.Frames.WorldsOverlay:FindFirstChild("WorldsPage")
		if worlds then
			local content = worlds:FindFirstChild("Content")
			if content then
				for i = 6, 2, -1 do
					local wFrame = content:FindFirstChild("World" .. tostring(i))
					if wFrame then
						local tpBtn = wFrame:FindFirstChild("Teleport")
						if tpBtn and tpBtn.Visible and tpBtn:FindFirstChild("Title") and tpBtn.Title.Text == "Teleport" then
							fireButton(tpBtn)
							STATE.currentWorld = "World " .. tostring(i)
							break
						end
					end
				end
			end
		end
	end)
end

-- ==================== Dedicated Background Throw Worker ====================
task.spawn(function()
	while alive() do
		if CONFIG.masterProgression or CONFIG.autoTrain or CONFIG.autoThrow then
			pcall(tapThrow)
		end
		task.wait(CONFIG.throwDelay or 0.5)
	end
end)

-- ==================== Main Progression Loop Engine ====================
task.spawn(function()
	local loopTick = 0
	while alive() do
		task.wait(0.5)
		loopTick = loopTick + 1
		updatePlayerStats()

		-- Background Claim Rewards every 5 seconds
		if loopTick % 10 == 0 then
			claimAllRewards()
			equipBestPets()
			scanAndUpgradeStones()
			if CONFIG.autoAdvanceWorlds then
				checkWorldAdvancement()
			end
		end

		-- Master Progression Logic
		if CONFIG.masterProgression then
			-- Rebirth handling: if level reached target, trigger rebirth every 3s (non-blocking!)
			if CONFIG.autoRebirth and STATE.level >= STATE.rebirthTargetLevel then
				if os.time() - (STATE.lastRebirthTime or 0) >= 3 then
					STATE.loopState = "⚡ Rebirthing (" .. tostring(STATE.level) .. "/" .. tostring(STATE.rebirthTargetLevel) .. ")"
					executeRebirth()
				end
			end

			-- Dynamic active progression based on level
			if STATE.level < STATE.rebirthTargetLevel then
				-- Need more level -> Train in Best Lane
				STATE.loopState = "🏋️ Auto Training [" .. STATE.activeLaneName .. "]"
				executeTrain()
			else
				-- Max Level reached! -> Throw at Main Pool for massive Wins!
				STATE.loopState = "🎯 Auto Throwing (Main Pool - Max Level)"
				executeThrow()
			end
		elseif CONFIG.autoTrain then
			STATE.loopState = "🏋️ Standalone Training"
			executeTrain()
		elseif CONFIG.autoThrow then
			STATE.loopState = "🎯 Standalone Throwing"
			executeThrow()
		else
			STATE.loopState = "Idle (Paused)"
		end
	end
end)

-- ==================== Floating Status HUD ====================
local function createStatusHUD()
	local pgui = plr:WaitForChild("PlayerGui")
	local old = pgui:FindFirstChild("ThawornSkippingHUD")
	if old then old:Destroy() end

	local screen = Instance.new("ScreenGui")
	screen.Name = "ThawornSkippingHUD"
	screen.ResetOnSpawn = false
	screen.Parent = pgui

	local frame = Instance.new("Frame")
	frame.Name = "MainFrame"
	frame.Size = UDim2.new(0, 240, 0, 115)
	frame.Position = UDim2.new(0, 15, 0.5, -60)
	frame.BackgroundColor3 = Color3.fromRGB(18, 14, 28)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = screen

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(150, 75, 255)
	stroke.Thickness = 1.5
	stroke.Parent = frame

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 24)
	title.BackgroundTransparency = 1
	title.Text = "⚡ thawornHuB | Skipping Stones"
	title.TextColor3 = Color3.fromRGB(220, 190, 255)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 12
	title.Parent = frame

	local status = Instance.new("TextLabel")
	status.Size = UDim2.new(1, -16, 0, 20)
	status.Position = UDim2.new(0, 8, 0, 28)
	status.BackgroundTransparency = 1
	status.Text = "Status: Idle"
	status.TextColor3 = Color3.fromRGB(255, 255, 255)
	status.Font = Enum.Font.GothamMedium
	status.TextSize = 11
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.Parent = frame

	local level = Instance.new("TextLabel")
	level.Size = UDim2.new(1, -16, 0, 20)
	level.Position = UDim2.new(0, 8, 0, 50)
	level.BackgroundTransparency = 1
	level.Text = "Level: 1 | Multiplier: x1"
	level.TextColor3 = Color3.fromRGB(180, 255, 180)
	level.Font = Enum.Font.Gotham
	level.TextSize = 11
	level.TextXAlignment = Enum.TextXAlignment.Left
	level.Parent = frame

	local lane = Instance.new("TextLabel")
	lane.Size = UDim2.new(1, -16, 0, 20)
	lane.Position = UDim2.new(0, 8, 0, 72)
	lane.BackgroundTransparency = 1
	lane.Text = "Lane: Lane 0 (+1)"
	lane.TextColor3 = Color3.fromRGB(255, 220, 140)
	lane.Font = Enum.Font.Gotham
	lane.TextSize = 11
	lane.TextXAlignment = Enum.TextXAlignment.Left
	lane.Parent = frame

	task.spawn(function()
		while alive() and screen and screen.Parent do
			task.wait(0.5)
			status.Text = "State: " .. tostring(STATE.loopState)
			level.Text = "Level: " .. tostring(STATE.level) .. " | Multiplier: x" .. tostring(STATE.multiplier)
			lane.Text = "Lane: " .. tostring(STATE.activeLaneName) .. " (" .. tostring(STATE.currentWorld) .. ")"
		end
	end)

	return screen
end

-- ==================== ThawornUI / Rayfield Interface ====================
local ThawornUI
local uiOk, _ = pcall(function()
	ThawornUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Taworn45X/thawornHuB/main/lib/ThawornUI.lua"))()
end)

if not uiOk or not ThawornUI then
	ThawornUI = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end

local Window = ThawornUI:CreateWindow({
	Name = "thawornHuB",
	LoadingTitle = "thawornHuB - +1 Skipping Stones!",
	LoadingSubtitle = "Adaptive Auto Progression Suite | by Taworn45X",
	ConfigurationSaving = {
		Enabled = true,
		FolderName = "thawornHuB",
		FileName = "SkippingStones_PowerConfig",
	},
	Theme = "Amethyst",
	ToggleKey = Enum.KeyCode.RightControl,
})

local floatingHud = createStatusHUD()
if not CONFIG.showHud and floatingHud then
	floatingHud.Enabled = false
end

-- ==================== TAB 1: 🎯 Auto Progression ====================
local ProgTab = Window:CreateTab("Auto Progression", 4483362458)
ProgTab:CreateSection("🎯 Adaptive Auto Progression (ระบบพัฒนาอัตโนมัติตามความเก่ง)")

ProgTab:CreateToggle({
	Name = "Master Auto Progression (ลูปอัจฉริยะ: ฝึก -> โยน -> จุติ -> ซื้อหิน)",
	CurrentValue = CONFIG.masterProgression,
	Flag = "MasterProgressionToggle",
	Callback = function(val)
		CONFIG.masterProgression = val
	end,
})

ProgTab:CreateSlider({
	Name = "Training Cycle Time (เวลาฝึกก่อนสลับไปโยนหิน: วินาที)",
	Range = { 5, 60 },
	Increment = 5,
	Suffix = "s",
	CurrentValue = CONFIG.progressionCycleTime,
	Flag = "CycleTimeSlider",
	Callback = function(val)
		CONFIG.progressionCycleTime = val
	end,
})

ProgTab:CreateToggle({
	Name = "Auto Rebirth (จุติทันทีเมื่อถึงเป้าหมายเพื่อเพิ่มตัวคูณ)",
	CurrentValue = CONFIG.autoRebirth,
	Flag = "AutoRebirthToggle",
	Callback = function(val)
		CONFIG.autoRebirth = val
	end,
})

ProgTab:CreateSection("🏋️ Auto Train (สระฝึกฝนในภาพที่ 2)")

ProgTab:CreateToggle({
	Name = "Standalone Auto Train (ยืนฟาร์มสระฝึกตลอดเวลา)",
	CurrentValue = CONFIG.autoTrain,
	Flag = "AutoTrainToggle",
	Callback = function(val)
		CONFIG.autoTrain = val
	end,
})

ProgTab:CreateDropdown({
	Name = "Select Training Lane (เลือกลู่ฝึกฝน)",
	Options = { "Auto Best", "Lane 0 (+1)", "Lane 2 (4x)", "Lane 4 (10x)", "Lane 6 (20x)", "Lane 75 (30x)" },
	CurrentOption = { CONFIG.laneSelection },
	MultipleOptions = false,
	Flag = "LaneSelectDropdown",
	Callback = function(opt)
		CONFIG.laneSelection = typeof(opt) == "table" and opt[1] or opt
	end,
})

ProgTab:CreateSection("🎯 Auto Throw (สระหลัก - กดปุ่ม 'โยน' ในภาพที่ 1)")

ProgTab:CreateToggle({
	Name = "Standalone Auto Throw (กดปุ่ม 'โยน' ที่สระหลักตลอดเวลา)",
	CurrentValue = CONFIG.autoThrow,
	Flag = "AutoThrowToggle",
	Callback = function(val)
		CONFIG.autoThrow = val
	end,
})

ProgTab:CreateSlider({
	Name = "Throw Delay (ความหน่วงการโยนป้องกันการขัดจังหวะ: วินาที)",
	Range = { 0.2, 2.0 },
	Increment = 0.1,
	Suffix = "s",
	CurrentValue = CONFIG.throwDelay,
	Flag = "ThrowDelaySlider",
	Callback = function(val)
		CONFIG.throwDelay = val
	end,
})

ProgTab:CreateButton({
	Name = "🎯 Test Throw Now (ทดสอบโยนเบื้องหลัง 1 ครั้ง)",
	Callback = function()
		tapThrow()
	end,
})

-- ==================== TAB 2: 🪨 Stones & Pets ====================
local ShopTab = Window:CreateTab("Stones & Pets", 4483362458)
ShopTab:CreateSection("🪨 Stone Equipment (ร้านหินและพลังสกิล)")

ShopTab:CreateToggle({
	Name = "Auto Buy Best Stone (ซื้อหินที่ดีที่สุดอัตโนมัติเมื่อ Wins พอ)",
	CurrentValue = CONFIG.autoBuyBestStone,
	Flag = "AutoBuyStoneToggle",
	Callback = function(val)
		CONFIG.autoBuyBestStone = val
	end,
})

ShopTab:CreateToggle({
	Name = "Auto Equip Best Stone (สวมใส่หินที่ดีที่สุดเสมอ)",
	CurrentValue = CONFIG.autoEquipBestStone,
	Flag = "AutoEquipStoneToggle",
	Callback = function(val)
		CONFIG.autoEquipBestStone = val
	end,
})

ShopTab:CreateSection("🐾 Pets & Eggs (สัตว์เลี้ยงและการสุ่มไข่)")

ShopTab:CreateToggle({
	Name = "Auto Equip Best Pets (สวมใส่สัตว์เลี้ยงที่เก่งที่สุด)",
	CurrentValue = CONFIG.autoEquipBestPets,
	Flag = "AutoEquipPetsToggle",
	Callback = function(val)
		CONFIG.autoEquipBestPets = val
	end,
})

-- ==================== TAB 3: 🎁 Free Rewards & Gifts ====================
local GiftTab = Window:CreateTab("Rewards & Gifts", 4483362458)
GiftTab:CreateSection("🎁 Automatic Rewards (รับของฟรีอัตโนมัติ)")

GiftTab:CreateToggle({
	Name = "Auto Claim 12 Playtime Gifts (เคลมของขวัญออนไลน์ 12 ขั้น)",
	CurrentValue = CONFIG.autoClaimPlaytimeGifts,
	Flag = "ClaimGiftsToggle",
	Callback = function(val)
		CONFIG.autoClaimPlaytimeGifts = val
	end,
})

GiftTab:CreateToggle({
	Name = "Auto Claim Daily Rewards (เคลมของขวัญล็อกอินรายวัน)",
	CurrentValue = CONFIG.autoClaimDaily,
	Flag = "ClaimDailyToggle",
	Callback = function(val)
		CONFIG.autoClaimDaily = val
	end,
})

GiftTab:CreateToggle({
	Name = "Auto Claim Free Rewards (เคลมรางวัลพิเศษ +10K Skill)",
	CurrentValue = CONFIG.autoClaimFreeReward,
	Flag = "ClaimFreeToggle",
	Callback = function(val)
		CONFIG.autoClaimFreeReward = val
	end,
})

GiftTab:CreateButton({
	Name = "Instant Claim All Rewards Now (กดเคลมทุกรางวัลทันที)",
	Callback = function()
		claimAllRewards()
		equipBestPets()
		scanAndUpgradeStones()
	end,
})

-- ==================== TAB 4: 🌍 Worlds & Teleports ====================
local WorldTab = Window:CreateTab("Worlds & TP", 4483362458)
WorldTab:CreateSection("🌍 Worlds (การข้ามโลก World 1 - 6)")

WorldTab:CreateToggle({
	Name = "Auto Advance Worlds (ข้ามโลกอัตโนมัติเมื่อระยะทางขว้างถึงเกณฑ์)",
	CurrentValue = CONFIG.autoAdvanceWorlds,
	Flag = "AutoAdvanceWorldToggle",
	Callback = function(val)
		CONFIG.autoAdvanceWorlds = val
	end,
})

WorldTab:CreateSection("🚀 Instant Waypoints (วาร์ปไปยังจุดสำคัญ)")

WorldTab:CreateButton({
	Name = "TP to Launch Zone (สระโยนหลัก)",
	Callback = function()
		safeTeleport(COORDS.LaunchZone)
	end,
})

WorldTab:CreateButton({
	Name = "TP to Best Training Lane (สระฝึกที่ดีที่สุด)",
	Callback = function()
		local best = getBestLane()
		if best then safeTeleport(best.pos) end
	end,
})

WorldTab:CreateButton({
	Name = "TP to Stones Shop (ร้านค้าหิน)",
	Callback = function()
		safeTeleport(COORDS.StoneShop)
	end,
})

WorldTab:CreateButton({
	Name = "TP to Egg Shop (ร้านไข่)",
	Callback = function()
		safeTeleport(COORDS.EggShop)
	end,
})

WorldTab:CreateButton({
	Name = "TP to Lobby Spawn (จุดเกิด)",
	Callback = function()
		safeTeleport(COORDS.LobbySpawn)
	end,
})

-- ==================== TAB 5: ⚡ Misc & Settings ====================
local MiscTab = Window:CreateTab("Misc & Settings", 4483362458)
MiscTab:CreateSection("⚡ Player & Utility")

MiscTab:CreateToggle({
	Name = "Show Floating Status HUD (แสดงจอสถานะลอยมุมจอ)",
	CurrentValue = CONFIG.showHud,
	Flag = "ShowHudToggle",
	Callback = function(val)
		CONFIG.showHud = val
		if floatingHud then floatingHud.Enabled = val end
	end,
})

MiscTab:CreateToggle({
	Name = "Anti-AFK (ป้องกันหลุดออกจากเกม 20 นาที)",
	CurrentValue = CONFIG.antiAfk,
	Flag = "AntiAfkToggle",
	Callback = function(val)
		CONFIG.antiAfk = val
	end,
})

MiscTab:CreateSlider({
	Name = "WalkSpeed (ความเร็วเดิน)",
	Range = { 16, 120 },
	Increment = 2,
	CurrentValue = CONFIG.walkSpeed,
	Flag = "WalkSpeedSlider",
	Callback = function(val)
		CONFIG.walkSpeed = val
		pcall(function()
			local char = getChar()
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then hum.WalkSpeed = val end
		end)
	end,
})

MiscTab:CreateSlider({
	Name = "JumpPower (แรงกระโดด)",
	Range = { 50, 200 },
	Increment = 5,
	CurrentValue = CONFIG.jumpPower,
	Flag = "JumpPowerSlider",
	Callback = function(val)
		CONFIG.jumpPower = val
		pcall(function()
			local char = getChar()
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then hum.JumpPower = val end
		end)
	end,
})

-- Anti-AFK Connection
plr.Idled:Connect(function()
	if CONFIG.antiAfk then
		pcall(function()
			VirtualUser:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
			task.wait(0.5)
			VirtualUser:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
		end)
	end
end)
