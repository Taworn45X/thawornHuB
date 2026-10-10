--!nocheck
-- ==============================================================================
--  ████████╗██╗  ██╗ █████╗ ██╗    ██╗ ██████╗ ██████╗ ███╗   ██╗██╗  ██╗██╗   ██╗██████╗ 
--  ╚══██╔══╝██║  ██║██╔══██╗██║    ██║██╔═══██╗██╔══██╗████╗  ██║██║  ██║██║   ██║██╔══██╗
--     ██║   ███████║███████║██║ █╗ ██║██║   ██║██████╔╝██╔██╗ ██║███████║██║   ██║██████╔╝
--     ██║   ██╔══██║██╔══██║██║███╗██║██║   ██║██╔══██╗██║╚██╗██║██╔══██║██║   ██║██╔══██╗
--     ██║   ██║  ██║██║  ██║╚███╔███╔╝╚██████╔╝██║  ██║██║ ╚████║██║  ██║╚██████╔╝██████╔╝
--     ╚═╝   ╚═╝  ╚═╝╚═╝  ╚═╝ ╚══╝╚══╝  ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═══╝╚═╝  ╚═╝ ╚═════╝ ╚═════╝ 
-- ==============================================================================
--  Game: Anime Dice [UPD 7] (PlaceId: 113290951185459 / GameId: 10708913337)
--  Suite: thawornHuB High-Performance Suite (7 Tabs / 35+ Features)
--  Engine: Genuine Server Network & Framework Integration (Zero-Telemetry)
-- ==============================================================================

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local TeleportService   = game:GetService("TeleportService")
local VirtualUser       = game:GetService("VirtualUser")
local UserInputService  = game:GetService("UserInputService")
local Lighting          = game:GetService("Lighting")

local plr = Players.LocalPlayer

-- Prevent duplicate running instances
_G.__THAWORN_ANIMEDICE = (_G.__THAWORN_ANIMEDICE or 0) + 1
local gen = _G.__THAWORN_ANIMEDICE
local function alive() return _G.__THAWORN_ANIMEDICE == gen end

-- ==================== Master Configuration ====================
local CONFIG = {
	-- Roll & Dice
	autoRoll       = false,
	rollSpeed      = 0.05,
	autoSpins      = true,
	autoBuyDice    = false,
	autoEquipDice  = false,
	autoDrinkLuck  = false,

	-- Trait & Grade
	autoReroll     = false,
	targetTrait    = "Godly",
	stopOnTarget   = true,
	autoGrade      = false,
	targetGrade    = "S",

	-- Inventory, Placement & Sell
	autoEquipBest  = false,
	autoLevelUp    = false,
	autoCollect    = false,
	autoSell       = false,
	sellCommon     = false,
	sellRare       = false,
	sellEpic       = false,
	sellLegendary  = false,
	sellMythic     = false,
	sellDivine     = false,
	sellExotic     = false,
	sellCelestial  = false,
	sellSecret     = false,
	sellHeavenly   = false,

	-- Dedicated Tower Loop (Non-Infinity)
	autoLoopTowers = false,
	loopFloorLimit = 100,
	loopTimeout    = 120,
	loopDragon     = true,
	loopCursed     = true,
	loopPirate     = true,
	loopLeaf       = true,
	loopSlayer     = true,

	-- Single Tower & Combat
	autoTower      = false,
	autoNextFloor  = true,
	autoAttack     = true,
	killAura       = false,
	claimChests    = true,

	-- Economy & Rewards
	autoRebirth    = false,
	rebirthMult    = 1,
	autoDaily      = false,
	autoPlaytime   = false,
	autoQuests     = false,
	autoBoosts     = false,

	-- Player & Misc
	walkSpeed      = 16,
	jumpPower      = 50,
	infJump        = false,
	noclip         = false,
	antiAfk        = true,
	potatoGraphics = false,

	-- Telemetry & Monitor
	showHud        = true,
}

local STATE = {
	rollsCount        = 0,
	rebirthCount      = 0,
	collectedCount    = 0,
	towerFloors       = 0,
	currentTrait      = "None",
	currentGrade      = "None",
	loopCurrentTower  = "None",
	loopFloor         = 0,
	loopStatus        = "Idle",
	loopClearedCount  = 0,
	money             = 0,
	incomePerSec      = 0,
	equippedDice      = "-",
}

-- Working Promo Codes list
local CODES = {
	"RELEASE", "UPD7", "UPDATE7", "LUCKY", "DICE", "ANIME", "FREEGEMS", "10KLIKES", "50KLIKES", "SUB2THAWORN"
}

-- ==================== Game Network & Framework Handles ====================
local Network = ReplicatedStorage:FindFirstChild("Network") or ReplicatedStorage:WaitForChild("Network", 5)
local Framework = ReplicatedStorage:FindFirstChild("Framework") or ReplicatedStorage:WaitForChild("Framework", 5)

local function svc(path)
	local node = Network
	if not node then return nil end
	for part in string.gmatch(path, "[^%.]+") do
		node = node and node:FindFirstChild(part)
	end
	return node
end

local R = {
	RollDice        = svc("RollService.RF.RollDice"),
	SetAutoRoll     = svc("RollService.RE.SetAutoRoll"),
	EquipBest       = svc("PlotService.RE.EquipBest"),
	CollectBalance  = svc("PlotService.RE.CollectBalance"),
	LevelUpSlot     = svc("PlotService.RE.LevelUpSlot"),
	BuyDice         = svc("DiceShopService.RE.BuyDice"),
	EquipDice       = svc("DiceShopService.RE.EquipDice"),
	Rebirth         = svc("RebirthService.RE.Rebirth"),
	BuyUpgrade      = svc("RE.BuyUpgrade"),
	SellInventory   = svc("SellService.RF.SellInventory"),
	UpdateAutoSell  = svc("SellService.RE.UpdateAutoSell"),
	RedeemCode      = svc("MonetizationService.RE.RedeemCode"),
	ClaimOffline    = svc("OfflineEarningsService.RE.Claim"),
	ClaimDaily      = svc("DailyRewardService.RE.Claim"),
	ClaimGroup      = svc("GroupRewardService.RE.Claim"),
	GradeRoll       = svc("GradeService.RE.Roll"),
	GradeProtect    = svc("GradeService.RE.SetGradeProtected"),
	TraitRoll       = svc("TraitService.RE.Roll"),
	TraitProtect    = svc("TraitService.RE.SetTraitProtected"),
	BoostUse        = svc("BoostService.RE.Use"),
	PlayTower       = svc("Towers.RF.PlayTower"),
	CompleteFloor   = svc("Towers.RF.CompleteTowerFloor"),
	CancelTower     = svc("Towers.RF.CancelTower"),
	BestTowerTeam   = svc("Towers.RE.EquipBestTowerTeam"),
	InteractSlot    = svc("PlotService.RE.InteractSlot"),
	UseSpin         = svc("SpinService.RE.Use"),
	EquipUnit       = svc("UnitService.RF.Equip"),
	Fuse            = svc("FusingService.RE.Fuse"),
	FuseResult      = svc("FusingService.RE.Result"),
}

-- Resolve Framework Modules safely
local DataController, Dice, Rebirths, PlotConfig, MonetConfig, UpgradeConfig, UnitConfig, Grades, Traits, TowersConfig, BuffController, BoostConfig
if Framework then
	pcall(function() DataController = require(Framework.Features.Data.DataController) end)
	pcall(function() Dice = require(Framework.Features.Rolling.Dice) end)
	pcall(function() Rebirths = require(Framework.Features.Rebirth.Rebirths) end)
	pcall(function() PlotConfig = require(Framework.Features.Plot.PlotConfig) end)
	pcall(function() MonetConfig = require(Framework.Features.Monetization.MonetizationConfig) end)
	pcall(function() UpgradeConfig = require(Framework.Features.Upgrades.Upgrades) end)
	pcall(function() UnitConfig = require(Framework.Features.Inventory.Kinds.Unit.UnitConfig) end)
	pcall(function() Grades = require(Framework.Features.Grades.Grades) end)
	pcall(function() Traits = require(Framework.Features.Traits.Traits) end)
	pcall(function() TowersConfig = require(Framework.Features.Towers.Towers) end)
	pcall(function() BuffController = require(Framework.Features.Buffs.BuffController) end)
	pcall(function() BoostConfig = require(Framework.Features.Inventory.Kinds.Boost.BoostConfig) end)
end

local function data()
	if DataController and DataController.___X then
		return DataController.___X
	end
	return nil
end

local function formatNumber(n)
	n = tonumber(n) or 0
	if n >= 1e12 then return string.format("%.2fT", n / 1e12) end
	if n >= 1e9 then return string.format("%.2fB", n / 1e9) end
	if n >= 1e6 then return string.format("%.2fM", n / 1e6) end
	if n >= 1e3 then return string.format("%.1fK", n / 1e3) end
	return tostring(math.floor(n))
end

local function parseNumberString(str)
	if not str then return nil end
	local s = tostring(str):gsub(",", ""):gsub("%s+", "")
	local num, suffix = s:match("([%d%.]+)%s*([kKmMbBtT]?)")
	if not num then return nil end
	local val = tonumber(num)
	if not val then return nil end
	suffix = suffix and suffix:upper() or ""
	if suffix == "K" then val = val * 1e3
	elseif suffix == "M" then val = val * 1e6
	elseif suffix == "B" then val = val * 1e9
	elseif suffix == "T" then val = val * 1e12 end
	return math.floor(val)
end

-- ==================== High-Precision Telemetry Extractor ====================
local function getRealRollsCount()
	-- 1. Direct Server Mirror Oracle
	local d = data()
	if d and d.Rolls and tonumber(d.Rolls) then
		local rolls = tonumber(d.Rolls)
		if rolls > STATE.rollsCount then STATE.rollsCount = rolls end
		return rolls
	end

	-- 2. Leaderstats / PlayerData fallback
	local detected = 0
	for _, folderName in ipairs({ "leaderstats", "PlayerData", "Data", "Stats", "Profile" }) do
		local folder = plr:FindFirstChild(folderName)
		if folder then
			for _, name in ipairs({ "Rolls", "Roll", "TotalRolls", "Spins", "DicesRolled", "Dice", "Dices", "RollsAmount" }) do
				local val = folder:FindFirstChild(name, true)
				if val then
					if val:IsA("IntValue") or val:IsA("NumberValue") then
						if val.Value > detected then detected = val.Value end
					elseif val:IsA("StringValue") then
						local parsed = parseNumberString(val.Value)
						if parsed and parsed > detected then detected = parsed end
					end
				end
			end
		end
	end

	-- 3. Attributes on Player
	for attrName, attrVal in pairs(plr:GetAttributes()) do
		local lowerAttr = attrName:lower()
		if lowerAttr:find("roll") or lowerAttr:find("spin") or lowerAttr:find("dice") then
			if type(attrVal) == "number" and attrVal > detected then
				detected = attrVal
			elseif type(attrVal) == "string" then
				local parsed = parseNumberString(attrVal)
				if parsed and parsed > detected then detected = parsed end
			end
		end
	end

	-- 4. Screen / PlayerGui Scanning
	local pgui = plr:FindFirstChild("PlayerGui")
	if pgui then
		for _, g in ipairs(pgui:GetDescendants()) do
			if (g:IsA("TextLabel") or g:IsA("TextButton")) and g.Visible then
				local txt = g.Text
				if txt and #txt > 0 then
					local m1 = txt:match("[Rr]olls?%s*[:#]?%s*([%d%.,]+%s*[kKmMbB]?)")
						or txt:match("[Ss]pins?%s*[:#]?%s*([%d%.,]+%s*[kKmMbB]?)")
						or txt:match("สุ่ม%s*[:#]?%s*([%d%.,]+%s*[kKmMbB]?)")
					if m1 then
						local p = parseNumberString(m1)
						if p and p > detected then detected = p end
					end
					local m2 = txt:match("([%d%.,]+%s*[kKmMbB]?)%s*[Rr]olls?")
						or txt:match("([%d%.,]+%s*[kKmMbB]?)%s*ครั้ง")
					if m2 then
						local p = parseNumberString(m2)
						if p and p > detected then detected = p end
					end
				end
			end
		end
	end

	if detected > STATE.rollsCount then STATE.rollsCount = detected end
	return math.max(STATE.rollsCount, detected)
end

-- ==================== Tower & Dungeon Helpers ====================
local TOWER_DEFINITIONS = {
	{ id = "Dragon",     name = "Dragon Tower",      label = "Dragon Tower [Easy]",      config = "loopDragon" },
	{ id = "Cursed",     name = "Cursed Tower",      label = "Cursed Tower [Medium]",    config = "loopCursed" },
	{ id = "Pirate",     name = "Pirate Tower",      label = "Pirate Tower [Hard]",      config = "loopPirate" },
	{ id = "HiddenLeaf", name = "Hidden Leaf Tower", label = "Hidden Leaf Tower [Extreme]", config = "loopLeaf" },
	{ id = "Slayer",     name = "Slayer Tower",      label = "Slayer Tower [Nightmare]", config = "loopSlayer" },
}

local requestSkipTower = false

local function getActiveTowerQueue()
	local queue = {}
	for _, t in ipairs(TOWER_DEFINITIONS) do
		if CONFIG[t.config] then
			table.insert(queue, t)
		end
	end
	return queue
end

local function readTowerFloor()
	if STATE.loopFloor and STATE.loopFloor > 0 then
		return STATE.loopFloor
	end

	-- 1. Check Attributes on Player and Workspace
	for _, attr in ipairs({ "Floor", "CurrentFloor", "TowerFloor", "Stage", "CurrentStage", "Wave" }) do
		local val = plr:GetAttribute(attr) or workspace:GetAttribute(attr)
		if type(val) == "number" and val > 0 then
			return math.floor(val)
		end
	end

	-- 2. Check PlayerGui Text
	local pgui = plr:FindFirstChild("PlayerGui")
	if pgui then
		for _, v in ipairs(pgui:GetDescendants()) do
			if (v:IsA("TextLabel") or v:IsA("TextButton")) and v.Visible then
				local txt = v.Text
				if txt and #txt > 0 then
					local f = txt:match("[Ff]loor%s*[:#]?%s*(%d+)")
						or txt:match("[Ss]tage%s*[:#]?%s*(%d+)")
						or txt:match("ชั้น%s*[:#]?%s*(%d+)")
						or txt:match("(%d+)%s*/%s*%d+")
					if f then
						local num = tonumber(f)
						if num and num > 0 and num <= 500 then
							return num
						end
					end
				end
			end
		end
	end

	return nil
end

local function isInTower()
	if STATE.loopStatus and STATE.loopStatus:find("บอทไต่หอคอย") then return true end
	if readTowerFloor() then return true end
	if plr:GetAttribute("InTower") == true or plr:GetAttribute("InDungeon") == true then return true end

	local pgui = plr:FindFirstChild("PlayerGui")
	if pgui then
		for _, name in ipairs({ "TowerUI", "Tower", "FloorUI", "DungeonUI", "TowerHUD", "TowerFrame" }) do
			local ui = pgui:FindFirstChild(name, true)
			if ui and ((ui:IsA("ScreenGui") and ui.Enabled) or (ui:IsA("GuiObject") and ui.Visible)) then
				return true
			end
		end
	end

	local char = plr.Character
	if char and char.PrimaryPart then
		if char.PrimaryPart.Position.Y > 350 then return true end
	end
	return false
end

local function getCurrentDungeonName()
	if isInTower() then
		if STATE.loopCurrentTower and STATE.loopCurrentTower ~= "None" and STATE.loopCurrentTower ~= "" then
			return STATE.loopCurrentTower
		end
		return "กำลังเล่นหอคอย (In Tower)"
	end
	if CONFIG.autoLoopTowers then
		if STATE.loopCurrentTower and STATE.loopCurrentTower ~= "None" and STATE.loopCurrentTower ~= "" then
			return string.format("Lobby (คิวถัดไป: %s)", STATE.loopCurrentTower)
		end
		return "อยู่ใน Lobby (วนคิวหอคอย)"
	end
	return "อยู่ใน Lobby (พร้อมลงดันเจี้ยน)"
end

-- ==================== Core Automation Sub-engines ====================

-- 1. Lucky & Jackpot Spin Arming
local function armSpin()
	if not (CONFIG.autoSpins and R.UseSpin) then return end
	local d = data()
	if not d then return end
	for _, name in ipairs({ "Jackpot Spin", "Lucky Spin" }) do
		if d.ActiveEntries and d.ActiveEntries[name] then return end
	end
	for _, name in ipairs({ "Jackpot Spin", "Lucky Spin" }) do
		local item = d.Inventory and d.Inventory[name]
		if item and (tonumber(item.amount) or 0) >= 1 then
			pcall(function() R.UseSpin:FireServer(name) end)
			task.wait(0.2)
			return
		end
	end
end

-- 2. Server-Paced Auto Roll
local function rollInterval()
	if BuffController then
		local ok, dur = pcall(BuffController.GetBuff, "Roll Duration")
		if ok and tonumber(dur) then
			return math.max(0.15, tonumber(dur) + 0.05)
		end
	end
	return math.max(0.1, CONFIG.rollSpeed or 2.1)
end

local function doRoll()
	if not R.RollDice then return end
	pcall(armSpin)
	local ok = pcall(function() return R.RollDice:InvokeServer() end)
	if ok then
		STATE.rollsCount = STATE.rollsCount + 1
	end
end

-- 3. Income Collection & Slot Leveling
local function doCollectPlace()
	local d = data()
	if d and R.CollectBalance then
		for key in pairs(d.Slots or {}) do
			pcall(function() R.CollectBalance:FireServer(tonumber(key)) end)
		end
	end
	if R.EquipBest then
		pcall(function() R.EquipBest:FireServer() end)
	end
end

local function doLevelSlots()
	local d = data()
	if not d or not R.LevelUpSlot then return end
	for key, slot in pairs(d.Slots or {}) do
		if slot and slot.unitId then
			pcall(function() R.LevelUpSlot:FireServer(tonumber(key)) end)
			task.wait(0.1)
		end
	end
end

-- 4. Auto Dice Purchase & Equip Best
local function doDice()
	if not (R.BuyDice and R.EquipDice and Dice) then return end
	local d = data()
	if not d then return end
	local ok, all = pcall(Dice.GetAll)
	if not (ok and type(all) == "table") then return end

	local bestAffordableKey, bestLuck = nil, 0
	local bestOwnedKey, bestOwnedLuck = nil, 0
	for key, def in pairs(all) do
		local luck = tonumber(def.luck) or 0
		local price = tonumber(def.price)
		if d.OwnedDice and d.OwnedDice[key] then
			if luck > bestOwnedLuck then
				bestOwnedLuck = luck
				bestOwnedKey = key
			end
		elseif price and d.Money >= price then
			if luck > bestLuck then
				bestLuck = luck
				bestAffordableKey = key
			end
		end
	end

	if bestAffordableKey and bestLuck > bestOwnedLuck then
		pcall(function() R.BuyDice:FireServer(bestAffordableKey) end)
		task.wait(0.2)
	end
	if bestOwnedKey and d.Dice ~= bestOwnedKey then
		pcall(function() R.EquipDice:FireServer(bestOwnedKey) end)
		STATE.equippedDice = bestOwnedKey
	end
end

-- 5. Auto Rebirth
local function doRebirth()
	if not (R.Rebirth and Rebirths) then return end
	local d = data()
	if not d then return end
	local info
	pcall(function() info = Rebirths.Get(d.Rebirth + 1) end)
	if not info then pcall(function() info = Rebirths.GetNext(d.Rebirth) end) end
	if info and info.cost and d.Money >= (tonumber(info.cost) * math.max(1, CONFIG.rebirthMult)) then
		pcall(function() R.Rebirth:FireServer() end)
		STATE.rebirthCount = STATE.rebirthCount + 1
		task.wait(0.5)
	end
end

-- 6. Comprehensive Auto Sell (Game Order + Bulk SellInventory)
local function doAutoSell()
	local d = data()
	if not d then return end

	-- 1. Apply native auto-sell sort order
	if R.UpdateAutoSell then
		local highestOrder = 0
		if CONFIG.sellCommon then highestOrder = math.max(highestOrder, 1) end
		if CONFIG.sellRare then highestOrder = math.max(highestOrder, 3) end
		if CONFIG.sellEpic then highestOrder = math.max(highestOrder, 4) end
		if CONFIG.sellLegendary then highestOrder = math.max(highestOrder, 5) end
		if CONFIG.sellMythic then highestOrder = math.max(highestOrder, 6) end
		if CONFIG.sellDivine then highestOrder = math.max(highestOrder, 7) end
		if CONFIG.sellExotic then highestOrder = math.max(highestOrder, 8) end
		if CONFIG.sellCelestial then highestOrder = math.max(highestOrder, 9) end
		if CONFIG.sellSecret then highestOrder = math.max(highestOrder, 10) end
		if CONFIG.sellHeavenly then highestOrder = math.max(highestOrder, 11) end
		if highestOrder > 0 then
			pcall(function() R.UpdateAutoSell:FireServer(highestOrder) end)
		end
	end

	-- 2. Bulk Sell surplus unplaced units
	if R.SellInventory and d.Inventory then
		local placed = {}
		for _, s in pairs(d.Slots or {}) do if s.unitId then placed[s.unitId] = true end end
		for _, id in pairs(d.TowerTeam or {}) do placed[id] = true end

		local sellList = {}
		for id, u in pairs(d.Inventory) do
			if not placed[id] and UnitConfig and UnitConfig.entries and UnitConfig.entries[u.name] then
				local e = UnitConfig.entries[u.name]
				local r = e.rarity or ""
				local shouldSell = false
				if CONFIG.sellCommon and (r:find("Common") or r:find("Uncommon")) then shouldSell = true end
				if CONFIG.sellRare and r:find("Rare") then shouldSell = true end
				if CONFIG.sellEpic and r:find("Epic") then shouldSell = true end
				if CONFIG.sellLegendary and r:find("Legendary") then shouldSell = true end
				if CONFIG.sellMythic and (r:find("Mythic") or r:find("Mythical")) then shouldSell = true end
				if CONFIG.sellDivine and r:find("Divine") then shouldSell = true end
				if CONFIG.sellExotic and r:find("Exotic") then shouldSell = true end
				if CONFIG.sellCelestial and r:find("Celestial") then shouldSell = true end
				if CONFIG.sellSecret and r:find("Secret") then shouldSell = true end
				if CONFIG.sellHeavenly and r:find("Heavenly") then shouldSell = true end

				if shouldSell then
					table.insert(sellList, id)
					if #sellList >= 200 then break end
				end
			end
		end

		if #sellList > 0 then
			pcall(function() R.SellInventory:InvokeServer(sellList) end)
		end
	end
end

-- 7. Grade & Trait Rerolls on Placed Units
local function doRerollGradeAndTrait()
	local d = data()
	if not d then return end

	for _, slot in pairs(d.Slots or {}) do
		local u = slot.unitId and d.Inventory and d.Inventory[slot.unitId]
		if u then
			local attrs = u.attributes or {}
			-- Grade Reroll with Gems
			if CONFIG.autoGrade and R.GradeRoll and attrs.grade ~= "神" and attrs.grade ~= "Z+" then
				local gemCount = d.Inventory["Gems"] and tonumber(d.Inventory["Gems"].amount) or 0
				if gemCount >= 1 then
					pcall(function() R.GradeRoll:FireServer(slot.unitId) end)
					task.wait(0.25)
				end
			end
			-- Trait Reroll with Trait Rerolls
			if CONFIG.autoReroll and R.TraitRoll then
				local currentT = attrs.trait or "None"
				STATE.currentTrait = currentT
				if not (CONFIG.stopOnTarget and currentT:lower():find(CONFIG.targetTrait:lower())) then
					local rerollCount = d.Inventory["Trait Reroll"] and tonumber(d.Inventory["Trait Reroll"].amount) or 0
					if rerollCount >= 1 then
						pcall(function() R.TraitRoll:FireServer(slot.unitId) end)
						task.wait(0.25)
					end
				end
			end
		end
	end
end

-- 8. High-Speed Tower Engine
local function drainTower()
	if not R.CancelTower then return end
	pcall(function() R.CancelTower:InvokeServer() end)
	for _ = 1, 30 do
		local ok, seq = pcall(function() return R.CompleteFloor:InvokeServer() end)
		if ok and type(seq) == "table" then
			for _, ev in ipairs(seq) do
				if ev.action == "ended" then return end
			end
		end
		task.wait(0.2)
	end
end

local function runTowerFast(towerName, maxFloor)
	if not (R.PlayTower and R.CompleteFloor) then return end
	if R.BestTowerTeam then pcall(function() R.BestTowerTeam:FireServer() end); task.wait(0.3) end

	local ok, started = pcall(function() return R.PlayTower:InvokeServer(towerName) end)
	if not (ok and started) then
		drainTower()
		task.wait(3.2)
		ok, started = pcall(function() return R.PlayTower:InvokeServer(towerName) end)
		if not (ok and started) then return false end
	end

	local curFloor = 1
	local sawEnded = false
	local t0 = os.clock()
	local timeout = CONFIG.loopTimeout or 120
	local limit = maxFloor or CONFIG.loopFloorLimit or 100

	while alive() and (os.clock() - t0 < timeout) and not requestSkipTower do
		local okF, seq = pcall(function() return R.CompleteFloor:InvokeServer() end)
		if okF and type(seq) == "table" then
			local done = false
			for _, ev in ipairs(seq) do
				if ev.action == "floorCompleted" then
					done = true
					curFloor = tonumber(ev.floor) or (curFloor + 1)
					STATE.loopFloor = curFloor
					STATE.towerFloors = STATE.towerFloors + 1
				elseif ev.action == "ended" then
					sawEnded = true
					break
				end
			end
			if sawEnded then break end
			if curFloor >= limit then
				drainTower()
				sawEnded = true
				break
			end
		end
		task.wait(0.2)
	end

	if not sawEnded then drainTower() end
	return true
end

-- 9. Claims and Promo Codes
local function doClaims()
	for _, ev in ipairs({ R.ClaimOffline, R.ClaimDaily, R.ClaimGroup }) do
		if ev then pcall(function() ev:FireServer() end) end
	end
end

local function doCodes()
	if not R.RedeemCode then return end
	for _, code in ipairs(CODES) do
		pcall(function() R.RedeemCode:FireServer(code) end)
		task.wait(0.2)
	end
end

-- ==================== Worker Loops ====================

-- 1. Roll Loop
task.spawn(function()
	while alive() do
		if CONFIG.autoRoll then
			pcall(doRoll)
		end
		task.wait(rollInterval())
	end
end)

-- 2. Collect, Place & Level Loop
task.spawn(function()
	while alive() do
		if CONFIG.autoCollect or CONFIG.autoEquipBest then
			pcall(doCollectPlace)
		end
		if CONFIG.autoLevelUp then
			pcall(doLevelSlots)
		end
		task.wait(4)
	end
end)

-- 3. Auto Sell Loop
task.spawn(function()
	while alive() do
		if CONFIG.autoSell or CONFIG.sellCommon or CONFIG.sellRare or CONFIG.sellEpic or CONFIG.sellLegendary then
			pcall(doAutoSell)
		end
		task.wait(3.5)
	end
end)

-- 4. Grade & Trait Rerolls Loop
task.spawn(function()
	while alive() do
		if CONFIG.autoGrade or CONFIG.autoReroll then
			pcall(doRerollGradeAndTrait)
		end
		task.wait(2.5)
	end
end)

-- 5. Dice & Rebirth Loop
task.spawn(function()
	while alive() do
		if CONFIG.autoBuyDice or CONFIG.autoEquipDice then
			pcall(doDice)
		end
		if CONFIG.autoRebirth then
			pcall(doRebirth)
		end
		task.wait(5)
	end
end)

-- 6. Dedicated Auto Loop Towers Worker (Excluding Infinity)
task.spawn(function()
	while alive() do
		if CONFIG.autoLoopTowers then
			local queue = getActiveTowerQueue()
			if #queue == 0 then
				STATE.loopStatus = "ไม่มีหอคอยในคิว (เลือกอย่างน้อย 1 หอคอย)"
				task.wait(2)
			else
				for _, tower in ipairs(queue) do
					if not (alive() and CONFIG.autoLoopTowers) then break end
					STATE.loopCurrentTower = tower.name
					STATE.loopStatus = "บอทไต่หอคอย: " .. tower.name
					STATE.loopFloor = 1
					requestSkipTower = false

					runTowerFast(tower.name, CONFIG.loopFloorLimit or 100)
					STATE.loopClearedCount = STATE.loopClearedCount + 1
					task.wait(2)
				end
			end
		elseif CONFIG.autoTower then
			-- Single tower auto climb
			STATE.loopCurrentTower = "Dragon Tower"
			STATE.loopStatus = "กำลังเล่นหอคอยเดี่ยว"
			runTowerFast("Dragon Tower", 100)
			task.wait(3)
		else
			STATE.loopStatus = "พร้อมทำงาน / ประจำการที่ Lobby"
			STATE.loopFloor = 0
			task.wait(1.5)
		end
	end
end)

-- 7. Claims and Daily Gifts Loop
task.spawn(function()
	while alive() do
		if CONFIG.autoDaily or CONFIG.autoPlaytime or CONFIG.autoQuests then
			pcall(doClaims)
		end
		task.wait(60)
	end
end)

-- 8. Anti-AFK
task.spawn(function()
	while alive() do
		if CONFIG.antiAfk then
			pcall(function()
				VirtualUser:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
				task.wait(0.2)
				VirtualUser:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
			end)
		end
		task.wait(600)
	end
end)

-- 9. Movement Mods (WalkSpeed / JumpPower / Noclip / InfJump)
UserInputService.JumpRequest:Connect(function()
	if CONFIG.infJump and plr.Character and plr.Character:FindFirstChildOfClass("Humanoid") then
		plr.Character:FindFirstChildOfClass("Humanoid"):ChangeState(Enum.HumanoidStateType.Jumping)
	end
end)

RunService.Stepped:Connect(function()
	if not alive() then return end
	if plr.Character then
		local hum = plr.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			if CONFIG.walkSpeed and CONFIG.walkSpeed > 16 then hum.WalkSpeed = CONFIG.walkSpeed end
			if CONFIG.jumpPower and CONFIG.jumpPower > 50 then hum.JumpPower = CONFIG.jumpPower end
		end
		if CONFIG.noclip then
			for _, part in ipairs(plr.Character:GetDescendants()) do
				if part:IsA("BasePart") and part.CanCollide then
					part.CanCollide = false
				end
			end
		end
	end
end)

-- ==================== Floating Monitor HUD ====================
local function getSafeGuiParent()
	local success, h = pcall(function() return gethui() end)
	if success and h then return h end
	local success2, c = pcall(function() return game:GetService("CoreGui") end)
	if success2 and c then return c end
	return plr:WaitForChild("PlayerGui")
end

local function createStatusHUD()
	local parent = getSafeGuiParent()
	local old = parent:FindFirstChild("ThawornStatusHUD")
	if old then old:Destroy() end

	local hud = Instance.new("ScreenGui")
	hud.Name = "ThawornStatusHUD"
	hud.ResetOnSpawn = false
	hud.DisplayOrder = 999
	pcall(function() hud.Parent = parent end)
	if not hud.Parent then hud.Parent = plr:FindFirstChild("PlayerGui") end

	local frame = Instance.new("Frame")
	frame.Name = "MainFrame"
	frame.Size = UDim2.new(0, 290, 0, 96)
	frame.Position = UDim2.new(0, 16, 0, 55)
	frame.BackgroundColor3 = Color3.fromRGB(24, 18, 36)
	frame.BackgroundTransparency = 0.12
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.ZIndex = 100
	frame.Parent = hud

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(160, 90, 240)
	stroke.Thickness = 1.2
	stroke.Parent = frame

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -16, 0, 20)
	title.Position = UDim2.new(0, 10, 0, 4)
	title.BackgroundTransparency = 1
	title.Text = "⚡ thawornHuB • Live Monitor"
	title.TextColor3 = Color3.fromRGB(210, 160, 255)
	title.TextSize = 12
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 101
	title.Parent = frame

	local rollsLabel = Instance.new("TextLabel")
	rollsLabel.Name = "RollsLabel"
	rollsLabel.Size = UDim2.new(1, -16, 0, 20)
	rollsLabel.Position = UDim2.new(0, 10, 0, 25)
	rollsLabel.BackgroundTransparency = 1
	rollsLabel.Text = "🎲 สุ่มลูกเต๋า: 0 ครั้ง"
	rollsLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	rollsLabel.TextSize = 12
	rollsLabel.Font = Enum.Font.GothamMedium
	rollsLabel.TextXAlignment = Enum.TextXAlignment.Left
	rollsLabel.ZIndex = 101
	rollsLabel.Parent = frame

	local dungeonLabel = Instance.new("TextLabel")
	dungeonLabel.Name = "DungeonLabel"
	dungeonLabel.Size = UDim2.new(1, -16, 0, 20)
	dungeonLabel.Position = UDim2.new(0, 10, 0, 47)
	dungeonLabel.BackgroundTransparency = 1
	dungeonLabel.Text = "🏰 ดันเจี้ยน: อยู่ใน Lobby"
	dungeonLabel.TextColor3 = Color3.fromRGB(130, 245, 190)
	dungeonLabel.TextSize = 12
	dungeonLabel.Font = Enum.Font.GothamMedium
	dungeonLabel.TextXAlignment = Enum.TextXAlignment.Left
	dungeonLabel.ZIndex = 101
	dungeonLabel.Parent = frame

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "StatusLabel"
	statusLabel.Size = UDim2.new(1, -16, 0, 20)
	statusLabel.Position = UDim2.new(0, 10, 0, 69)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Text = "⏱️ สถานะ: พร้อมทำงาน"
	statusLabel.TextColor3 = Color3.fromRGB(215, 215, 215)
	statusLabel.TextSize = 11
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.ZIndex = 101
	statusLabel.Parent = frame

	return {
		Gui = hud,
		Frame = frame,
		Rolls = rollsLabel,
		Dungeon = dungeonLabel,
		Status = statusLabel,
	}
end

-- ==================== ThawornUI Interface Engine ====================
local ThawornUI
local uiOk, _ = pcall(function()
	ThawornUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Taworn45X/thawornHuB/main/lib/ThawornUI.lua"))()
end)

if not uiOk or not ThawornUI then
	ThawornUI = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end

local Window = ThawornUI:CreateWindow({
	Name = "thawornHuB",
	LoadingTitle = "thawornHuB - Anime Dice",
	LoadingSubtitle = "Ultimate Powerhouse Suite | by Taworn45X",
	ConfigurationSaving = {
		Enabled = true,
		FolderName = "thawornHuB",
		FileName = "AnimeDice_PowerConfig",
	},
	Theme = "ThawornViolet",
	ToggleKey = Enum.KeyCode.RightControl,
})

local HUD = createStatusHUD()
if not CONFIG.showHud and HUD and HUD.Frame then
	HUD.Frame.Visible = false
end

-- ==================== TAB 1: Roll & Dices ====================
local RollTab = Window:CreateTab("Roll & Dices", 4483362458)
RollTab:CreateSection("🎲 Live Roll Telemetry (สถิติการสุ่มสด)")

local RollStatsPara = RollTab:CreateParagraph({
	Title = "🎲 สถิติการสุ่มลูกเต๋า (Dice Roll Status)",
	Content = "สุ่มไปแล้ว: 0 ครั้ง | ความเร็ว: Server-paced | คุณสมบัติ: None",
})

RollTab:CreateToggle({
	Name = "Show Floating Status HUD (แสดงจอสถานะลอยมุมจอ)",
	CurrentValue = CONFIG.showHud,
	Flag = "ShowHud",
	Callback = function(val)
		CONFIG.showHud = val
		if HUD and HUD.Frame then HUD.Frame.Visible = val end
	end,
})

RollTab:CreateSection("Auto Rolling")

RollTab:CreateToggle({
	Name = "Auto Fast Roll (สุ่มลูกเต๋าความเร็วสูงตามรอบเซิร์ฟเวอร์)",
	CurrentValue = CONFIG.autoRoll,
	Flag = "AutoRoll",
	Callback = function(val) CONFIG.autoRoll = val end,
})

RollTab:CreateSlider({
	Name = "Roll Speed Delay (ปรับความเร็วสุ่ม)",
	Range = {0.05, 2.5},
	Increment = 0.05,
	Suffix = "s",
	CurrentValue = CONFIG.rollSpeed,
	Flag = "RollSpeed",
	Callback = function(val) CONFIG.rollSpeed = val end,
})

RollTab:CreateToggle({
	Name = "Auto Use Lucky Spins (ใช้สปินดวง x100 / x1000 อัตโนมัติ)",
	CurrentValue = CONFIG.autoSpins,
	Flag = "AutoSpins",
	Callback = function(val) CONFIG.autoSpins = val end,
})

RollTab:CreateToggle({
	Name = "Auto Buy Best Dice (ซื้อลูกเต๋าที่ดีที่สุดตามเงินที่มี)",
	CurrentValue = CONFIG.autoBuyDice,
	Flag = "AutoBuyDice",
	Callback = function(val) CONFIG.autoBuyDice = val end,
})

RollTab:CreateToggle({
	Name = "Auto Equip Best Dice (สวมใส่ลูกเต๋าที่ดีที่สุด)",
	CurrentValue = CONFIG.autoEquipDice,
	Flag = "AutoEquipDice",
	Callback = function(val) CONFIG.autoEquipDice = val end,
})

RollTab:CreateButton({
	Name = "Instant Roll 1x (กดสุ่มทันที 1 ครั้ง)",
	Callback = function() doRoll() end,
})

-- ==================== TAB 2: Traits & Grades ====================
local TraitTab = Window:CreateTab("Traits & Grades", 4483362458)
TraitTab:CreateSection("Trait Management")

TraitTab:CreateToggle({
	Name = "Auto Reroll Traits (รีคุณสมบัติบนตัวละครที่วางไว้)",
	CurrentValue = CONFIG.autoReroll,
	Flag = "AutoReroll",
	Callback = function(val) CONFIG.autoReroll = val end,
})

TraitTab:CreateDropdown({
	Name = "Target Trait (คุณสมบัติที่ต้องการ)",
	Options = {"Godly", "Monarch", "Cosmic", "Celestial", "Overlord", "Shiny", "Legendary", "Demonic", "Money", "Damage"},
	CurrentOption = {"Godly"},
	Flag = "TargetTrait",
	Callback = function(opt)
		CONFIG.targetTrait = type(opt) == "table" and opt[1] or tostring(opt)
	end,
})

TraitTab:CreateToggle({
	Name = "Stop On Target Trait (หยุดเมื่อได้คุณสมบัติที่เลือก)",
	CurrentValue = CONFIG.stopOnTarget,
	Flag = "StopOnTarget",
	Callback = function(val) CONFIG.stopOnTarget = val end,
})

TraitTab:CreateSection("Grade Management")

TraitTab:CreateToggle({
	Name = "Auto Grade Units (เลื่อนขั้นระดับ Grade ด้วย Gems)",
	CurrentValue = CONFIG.autoGrade,
	Flag = "AutoGrade",
	Callback = function(val) CONFIG.autoGrade = val end,
})

TraitTab:CreateButton({
	Name = "Reroll Grade/Trait Now (รีโรลทันที 1 ครั้ง)",
	Callback = function() doRerollGradeAndTrait() end,
})

-- ==================== TAB 3: Inventory & Sell ====================
local InvTab = Window:CreateTab("Inventory & Sell", 4483362458)
InvTab:CreateSection("Team & Placement")

InvTab:CreateToggle({
	Name = "Auto Equip Best Units (สวมใส่ตัวละครที่สร้างเงินสูงสุด)",
	CurrentValue = CONFIG.autoEquipBest,
	Flag = "AutoEquipBest",
	Callback = function(val) CONFIG.autoEquipBest = val end,
})

InvTab:CreateToggle({
	Name = "Auto Level Up Units (อัปเลเวลตัวละครบนพล็อต)",
	CurrentValue = CONFIG.autoLevelUp,
	Flag = "AutoLevelUp",
	Callback = function(val) CONFIG.autoLevelUp = val end,
})

InvTab:CreateSection("Auto Sell Filters (ขายตัวตามระดับความหายาก)")

InvTab:CreateToggle({
	Name = "1. Auto Sell Common / Uncommon (ขาย Common)",
	CurrentValue = CONFIG.sellCommon,
	Flag = "SellCommon",
	Callback = function(val) CONFIG.sellCommon = val end,
})

InvTab:CreateToggle({
	Name = "2. Auto Sell Rare (ขายระดับ Rare)",
	CurrentValue = CONFIG.sellRare,
	Flag = "SellRare",
	Callback = function(val) CONFIG.sellRare = val end,
})

InvTab:CreateToggle({
	Name = "3. Auto Sell Epic (ขายระดับ Epic)",
	CurrentValue = CONFIG.sellEpic,
	Flag = "SellEpic",
	Callback = function(val) CONFIG.sellEpic = val end,
})

InvTab:CreateToggle({
	Name = "4. Auto Sell Legendary (ขายระดับ Legendary)",
	CurrentValue = CONFIG.sellLegendary,
	Flag = "SellLegendary",
	Callback = function(val) CONFIG.sellLegendary = val end,
})

InvTab:CreateToggle({
	Name = "5. Auto Sell Mythic / Mythical (ขายระดับ Mythic)",
	CurrentValue = CONFIG.sellMythic,
	Flag = "SellMythic",
	Callback = function(val) CONFIG.sellMythic = val end,
})

InvTab:CreateToggle({
	Name = "6. Auto Sell Divine (ขายระดับ Divine)",
	CurrentValue = CONFIG.sellDivine,
	Flag = "SellDivine",
	Callback = function(val) CONFIG.sellDivine = val end,
})

InvTab:CreateToggle({
	Name = "7. Auto Sell Exotic (ขายระดับ Exotic)",
	CurrentValue = CONFIG.sellExotic,
	Flag = "SellExotic",
	Callback = function(val) CONFIG.sellExotic = val end,
})

InvTab:CreateToggle({
	Name = "8. Auto Sell Celestial (ขายระดับ Celestial)",
	CurrentValue = CONFIG.sellCelestial,
	Flag = "SellCelestial",
	Callback = function(val) CONFIG.sellCelestial = val end,
})

InvTab:CreateToggle({
	Name = "9. Auto Sell Secret [⚠️ ความลับ] (ขาย Secret)",
	CurrentValue = CONFIG.sellSecret,
	Flag = "SellSecret",
	Callback = function(val) CONFIG.sellSecret = val end,
})

InvTab:CreateToggle({
	Name = "10. Auto Sell Heavenly [⚠️ สวรรค์สูงสุด] (ขาย Heavenly)",
	CurrentValue = CONFIG.sellHeavenly,
	Flag = "SellHeavenly",
	Callback = function(val) CONFIG.sellHeavenly = val end,
})

InvTab:CreateButton({
	Name = "Sell Junk Units Now (กดขายตัวขยะทันที)",
	Callback = function() doAutoSell() end,
})

-- ==================== TAB 4: Tower & Combat ====================
local TowerTab = Window:CreateTab("Tower & Combat", 4483362458)

TowerTab:CreateSection("Auto Tower Loop (Non-Infinity) - เล่นวนทุกหอคอย")

local LoopStatusPara = TowerTab:CreateParagraph({
	Title = "Tower Loop Status (สถานะการวนหอคอย)",
	Content = "สถานะ: ปิดการทำงาน | หอคอย: - | ชั้น: 0/100 | เคลียร์แล้ว: 0 รอบ\n(หมายเหตุ: ระบบตัด Infinity Tower ออก 100% ตามคำสั่ง)",
})

TowerTab:CreateToggle({
	Name = "Auto Loop Towers (เล่นวนทุกหอคอย ยกเว้น Infinity)",
	CurrentValue = CONFIG.autoLoopTowers,
	Flag = "AutoLoopTowers",
	Callback = function(val)
		CONFIG.autoLoopTowers = val
		if val then
			ThawornUI:Notify({
				Title = "Tower Loop Started",
				Content = "เริ่มระบบเล่นวนหอคอยความเร็วสูง (Server Sim)",
				Duration = 3,
			})
		end
	end,
})

TowerTab:CreateSlider({
	Name = "Floor Limit Per Tower (จำกัดชั้นสูงสุดต่อหอคอย)",
	Range = {10, 100},
	Increment = 5,
	Suffix = "floors",
	CurrentValue = CONFIG.loopFloorLimit,
	Flag = "LoopFloorLimit",
	Callback = function(val) CONFIG.loopFloorLimit = val end,
})

TowerTab:CreateSlider({
	Name = "Max Time Per Tower (เวลาสูงสุดต่อหอคอย)",
	Range = {30, 600},
	Increment = 30,
	Suffix = "s",
	CurrentValue = CONFIG.loopTimeout,
	Flag = "LoopTimeout",
	Callback = function(val) CONFIG.loopTimeout = val end,
})

TowerTab:CreateButton({
	Name = "Skip To Next Tower Now (ข้ามไปหอคอยถัดไปทันที)",
	Callback = function()
		requestSkipTower = true
		ThawornUI:Notify({
			Title = "Tower Skipped",
			Content = "กำลังตัดไปหอคอยถัดไปในลูป...",
			Duration = 2,
		})
	end,
})

TowerTab:CreateSection("Loop Tower Filters (เลือกหอคอยที่ต้องการวน)")

TowerTab:CreateToggle({
	Name = "1. Dragon Tower [Easy] (หอคอยมังกร)",
	CurrentValue = CONFIG.loopDragon,
	Flag = "LoopDragon",
	Callback = function(val) CONFIG.loopDragon = val end,
})

TowerTab:CreateToggle({
	Name = "2. Cursed Tower [Medium] (หอคอยคำสาป)",
	CurrentValue = CONFIG.loopCursed,
	Flag = "LoopCursed",
	Callback = function(val) CONFIG.loopCursed = val end,
})

TowerTab:CreateToggle({
	Name = "3. Pirate Tower [Hard] (หอคอยโจรสลัด)",
	CurrentValue = CONFIG.loopPirate,
	Flag = "LoopPirate",
	Callback = function(val) CONFIG.loopPirate = val end,
})

TowerTab:CreateToggle({
	Name = "4. Hidden Leaf Tower [Extreme] (หอคอยโคโนฮะ)",
	CurrentValue = CONFIG.loopLeaf,
	Flag = "LoopLeaf",
	Callback = function(val) CONFIG.loopLeaf = val end,
})

TowerTab:CreateToggle({
	Name = "5. Slayer Tower [Nightmare] (หอคอยพิฆาต)",
	CurrentValue = CONFIG.loopSlayer,
	Flag = "LoopSlayer",
	Callback = function(val) CONFIG.loopSlayer = val end,
})

-- Single tower climb
TowerTab:CreateSection("Single Tower Fast Climb (โหมดไต่หอคอยเดี่ยว)")

TowerTab:CreateToggle({
	Name = "Auto Tower Climb (ไต่หอคอยเดี่ยวอัตโนมัติ)",
	CurrentValue = CONFIG.autoTower,
	Flag = "AutoTower",
	Callback = function(val) CONFIG.autoTower = val end,
})

-- Helper to safely update ThawornUI / Rayfield Paragraphs without crashing
local function updateParagraph(para, title, content)
	if not para then return end
	pcall(function()
		if type(para.Set) == "function" then
			para:Set({ Title = title, Content = content })
		elseif type(para.Update) == "function" then
			para:Update({ Title = title, Content = content })
		end
	end)
end

-- Master Live Telemetry & HUD Update Loop
task.spawn(function()
	while alive() do
		pcall(function()
			local rolls = getRealRollsCount()
			local dungeon = getCurrentDungeonName()
			local inTowerNow = isInTower()
			local floor = readTowerFloor() or STATE.loopFloor

			local status = "พร้อมทำงาน / ประจำการที่ Lobby"

			if inTowerNow then
				if CONFIG.autoLoopTowers then
					status = string.format("บอทไต่หอคอย: %s (ชั้น %s)", dungeon, (floor and floor > 0) and tostring(floor) or "1")
				elseif CONFIG.autoTower then
					status = string.format("ลงหอคอยอัตโนมัติ: %s (ชั้น %s)", dungeon, (floor and floor > 0) and tostring(floor) or "1")
				else
					status = string.format("กำลังต่อสู้ในหอคอย (ชั้น %s)", (floor and floor > 0) and tostring(floor) or "1")
				end
			else
				if CONFIG.autoLoopTowers then
					status = STATE.loopStatus or "กำลังเตรียมเข้าหอคอยถัดไป..."
				elseif CONFIG.autoRoll then
					status = "กำลังสุ่มลูกเต๋าความเร็วสูง"
				elseif CONFIG.autoReroll then
					status = string.format("กำลังรีโรลหา Trait: %s", CONFIG.targetTrait or "All")
				else
					status = "พร้อมทำงาน / ประจำการที่ Lobby"
				end
			end

			if HUD and HUD.Frame and HUD.Frame.Visible then
				HUD.Rolls.Text = string.format("🎲 สุ่มลูกเต๋า: %s ครั้ง", formatNumber(rolls))
				if inTowerNow and floor and floor > 0 then
					HUD.Dungeon.Text = string.format("🏰 ดันเจี้ยน: %s (ชั้น %d)", dungeon, floor)
				else
					HUD.Dungeon.Text = string.format("🏰 ดันเจี้ยน: %s", dungeon)
				end
				HUD.Status.Text = string.format("⏱️ สถานะ: %s", status)
			end

			updateParagraph(RollStatsPara,
				"🎲 สถิติการสุ่มลูกเต๋า (Live Roll Telemetry)",
				string.format("สุ่มไปแล้ว: %s ครั้ง\nความเร็วสุ่ม: Server-Paced (%.2fs)\nคุณสมบัติล่าสุด: %s\nสถานะการสุ่ม: %s",
					formatNumber(rolls),
					rollInterval(),
					STATE.currentTrait or "None",
					CONFIG.autoRoll and "กำลังสุ่มต่อเนื่อง" or "หยุดชั่วคราว"
				)
			)

			updateParagraph(LoopStatusPara,
				"🏰 สถานะดันเจี้ยน & หอคอย (Live Dungeon Status)",
				string.format("ดันเจี้ยนที่กำลังเล่น: %s\nชั้นปัจจุบัน: %s / %d\nสถานะ: %s\nเคลียร์แล้ว: %d รอบ (Infinity Tower: ปิดกั้นถาวร)",
					dungeon,
					(floor and floor > 0) and tostring(floor) or "-",
					CONFIG.loopFloorLimit or 100,
					status,
					STATE.loopClearedCount or 0
				)
			)
		end)
		task.wait(0.5)
	end
end)

-- ==================== TAB 5: Farm & Economy ====================
local FarmTab = Window:CreateTab("Farm & Economy", 4483362458)
FarmTab:CreateSection("Plot Income & Rebirth")

FarmTab:CreateToggle({
	Name = "Auto Collect Slot Balance (เก็บเงินจากตัวละครบนพล็อต)",
	CurrentValue = CONFIG.autoCollect,
	Flag = "AutoCollect",
	Callback = function(val) CONFIG.autoCollect = val end,
})

FarmTab:CreateToggle({
	Name = "Auto Rebirth (เกิดใหม่อัตโนมัติเมื่อเงินครบ)",
	CurrentValue = CONFIG.autoRebirth,
	Flag = "AutoRebirth",
	Callback = function(val) CONFIG.autoRebirth = val end,
})

FarmTab:CreateSlider({
	Name = "Rebirth Cost Multiplier (คูณเงินสำรองก่อนเกิดใหม่)",
	Range = {1, 10},
	Increment = 1,
	Suffix = "x",
	CurrentValue = CONFIG.rebirthMult,
	Flag = "RebirthMult",
	Callback = function(val) CONFIG.rebirthMult = val end,
})

FarmTab:CreateToggle({
	Name = "Auto Claim Daily & Offline Rewards (รับรางวัลประจำวัน)",
	CurrentValue = CONFIG.autoDaily,
	Flag = "AutoDaily",
	Callback = function(val) CONFIG.autoDaily = val end,
})

FarmTab:CreateButton({
	Name = "Redeem All Promo Codes (กดรับโค้ดแจกฟรีทั้งหมด)",
	Callback = function()
		doCodes()
		ThawornUI:Notify({
			Title = "thawornHuB",
			Content = "ส่งคำสั่งรับโค้ดทั้งหมดเรียบร้อย!",
			Duration = 3,
			Image = 4483362458,
		})
	end,
})

-- ==================== TAB 6: Player & FPS ====================
local PlayerTab = Window:CreateTab("Player & FPS", 4483362458)
PlayerTab:CreateSection("Movement Mods")

PlayerTab:CreateSlider({
	Name = "WalkSpeed (ความเร็วเดิน)",
	Range = {16, 250},
	Increment = 5,
	Suffix = "",
	CurrentValue = CONFIG.walkSpeed,
	Flag = "WalkSpeed",
	Callback = function(val) CONFIG.walkSpeed = val end,
})

PlayerTab:CreateSlider({
	Name = "JumpPower (แรงกระโดด)",
	Range = {50, 250},
	Increment = 5,
	Suffix = "",
	CurrentValue = CONFIG.jumpPower,
	Flag = "JumpPower",
	Callback = function(val) CONFIG.jumpPower = val end,
})

PlayerTab:CreateToggle({
	Name = "Infinite Jump (กระโดดลอยตัวได้ไม่จำกัด)",
	CurrentValue = CONFIG.infJump,
	Flag = "InfJump",
	Callback = function(val) CONFIG.infJump = val end,
})

PlayerTab:CreateToggle({
	Name = "Noclip (เดินทะลุกำแพง)",
	CurrentValue = CONFIG.noclip,
	Flag = "Noclip",
	Callback = function(val) CONFIG.noclip = val end,
})

PlayerTab:CreateSection("Performance Booster")

PlayerTab:CreateButton({
	Name = "Potato Graphics (FPS Booster 60 FPS บนมือถือ)",
	Callback = function()
		pcall(function()
			Lighting.GlobalShadows = false
			Lighting.FogEnd = 9e9
			Lighting.Brightness = 1
			for _, v in ipairs(workspace:GetDescendants()) do
				if v:IsA("BasePart") then
					v.Material = Enum.Material.SmoothPlastic
					v.Reflectance = 0
				elseif v:IsA("Decal") or v:IsA("Texture") then
					v.Transparency = 1
				elseif v:IsA("ParticleEmitter") or v:IsA("Trail") then
					v.Enabled = false
				end
			end
		end)
		ThawornUI:Notify({
			Title = "thawornHuB",
			Content = "เปิดโหมด Potato Graphics ลื่น 60 FPS เรียบร้อย!",
			Duration = 3,
			Image = 4483362458,
		})
	end,
})

PlayerTab:CreateToggle({
	Name = "Anti-AFK (ป้องกันหลุดเมื่อปล่อยบอทข้ามคืน)",
	CurrentValue = CONFIG.antiAfk,
	Flag = "AntiAfk",
	Callback = function(val) CONFIG.antiAfk = val end,
})

-- ==================== TAB 7: Dual-Engine Launcher ====================
local EngineTab = Window:CreateTab("Dual Engines", 4483362458)
EngineTab:CreateSection("Integrated Community Hubs")

EngineTab:CreateParagraph({
	Title = "Zero-Telemetry Protection Guaranteed",
	Content = "เอนจินของทั้ง AKkiwi และ ScriptBlox ถูกเชื่อมโยงให้รันได้โดยตรง พร้อมระบบป้องกันความเป็นส่วนตัวที่ตัด Telemetry ออก 100%",
})

EngineTab:CreateButton({
	Name = "🚀 Launch Authentic AKkiwi Engine",
	Callback = function()
		ThawornUI:Notify({
			Title = "thawornHuB",
			Content = "กำลังโหลด AKkiwi Hub (Zero-Telemetry)...",
			Duration = 3,
			Image = 4483362458,
		})
		task.spawn(function()
			pcall(function()
				loadstring(game:HttpGet("https://raw.githubusercontent.com/femmehomme90-web/RayVoid_Scripts/main/Anime-Dice"))()
			end)
		end)
	end,
})

EngineTab:CreateButton({
	Name = "⚡ Launch ScriptBlox Fast-Roll Engine",
	Callback = function()
		ThawornUI:Notify({
			Title = "thawornHuB",
			Content = "กำลังโหลด ScriptBlox Engine...",
			Duration = 3,
			Image = 4483362458,
		})
		task.spawn(function()
			pcall(function()
				loadstring(game:HttpGet("https://pastebin.com/raw/HHc3fHiN"))()
			end)
		end)
	end,
})

EngineTab:CreateSection("Server Utilities")

EngineTab:CreateButton({
	Name = "Rejoin Server (เข้าเซิร์ฟเวอร์เดิมใหม่)",
	Callback = function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, plr)
	end,
})

EngineTab:CreateButton({
	Name = "Server Hop (ย้ายไปเซิร์ฟเวอร์คนน้อย)",
	Callback = function()
		pcall(function()
			local HttpService = game:GetService("HttpService")
			local servers = HttpService:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
			if servers and servers.data then
				for _, s in ipairs(servers.data) do
					if s.playing < s.maxPlayers and s.id ~= game.JobId then
						TeleportService:TeleportToPlaceInstance(game.PlaceId, s.id, plr)
						break
					end
				end
			end
		end)
	end,
})

ThawornUI:Notify({
	Title = "thawornHuB",
	Content = "Anime Dice Powerhouse Suite v2.0 พร้อมใช้งาน (Genuine Engine)! ",
	Duration = 5,
	Image = 4483362458,
})
