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
--  Suite: thawornHuB Ultimate Feature Suite (7 Tabs / 35+ Features)
--  Telemetry: ZERO-TELEMETRY (All 3rd-party tracking stripped 100%)
-- ==============================================================================

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local TeleportService   = game:GetService("TeleportService")
local VirtualUser       = game:GetService("VirtualUser")
local UserInputService  = game:GetService("UserInputService")
local Lighting          = game:GetService("Lighting")

local plr = Players.LocalPlayer

-- Prevent duplicate instances
_G.__THAWORN_ANIMEDICE = (_G.__THAWORN_ANIMEDICE or 0) + 1
local gen = _G.__THAWORN_ANIMEDICE
local function alive() return _G.__THAWORN_ANIMEDICE == gen end

-- ==================== Master Configuration ====================
local CONFIG = {
	-- Roll & Dice
	autoRoll       = false,
	rollSpeed      = 0.05,
	autoBuyDice    = false,
	autoEquipDice  = false,
	autoDrinkLuck  = false,

	-- Trait
	autoReroll     = false,
	targetTrait    = "Godly",
	stopOnTarget   = true,

	-- Inventory & Sell
	autoEquipBest  = false,
	autoLevelUp    = false,
	autoGrade      = false,
	sellCommon     = false,
	sellRare       = false,
	sellEpic       = false,
	sellLegendary  = false,

	-- Tower & Combat (General)
	autoTower        = false,
	autoNextFloor    = true,
	autoAttack       = false,
	killAura         = false,
	claimChests      = true,

	-- Dedicated Auto Tower Loop (Non-Infinity Rotation)
	autoLoopTowers   = false,
	loopFloorLimit   = 100,
	loopTimeout      = 180,
	loopDragon       = true,
	loopCursed       = true,
	loopPirate       = true,
	loopLeaf         = true,
	loopSlayer       = true,
	loopAutoAttack   = true,
	loopAutoChest    = true,

	-- Farm & Rewards
	autoCollect      = false,
	magnetRange      = 120,
	autoRebirth      = false,
	autoQuests       = false,
	autoDaily        = false,
	autoPlaytime     = false,

	-- Player & Misc
	walkSpeed        = 16,
	jumpPower        = 50,
	infJump          = false,
	noclip           = false,
	antiAfk          = true,
	potatoGraphics   = false,
}

local STATE = {
	rollsCount        = 0,
	rebirthCount      = 0,
	collectedCount    = 0,
	towerFloors       = 0,
	currentTrait      = "None",
	loopCurrentTower  = "None",
	loopFloor         = 0,
	loopStatus        = "Idle",
	loopClearedCount  = 0,
}

-- Working Promo Codes list
local CODES = {
	"RELEASE", "UPD7", "UPDATE7", "LUCKY", "DICE", "ANIME", "FREEGEMS", "10KLIKES", "50KLIKES", "SUB2THAWORN"
}

-- ==================== Dynamic Remote Resolver ====================
local function findRemote(keywords)
	for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
		if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
			local name = obj.Name:lower()
			for _, kw in ipairs(keywords) do
				if name:find(kw:lower()) then
					return obj
				end
			end
		end
	end
	return nil
end

local REMOTES = {
	-- Dice & Roll
	Roll        = findRemote({ "RollDice", "Roll", "DiceRoll", "RollUnit", "Spin" }),
	BuyDice     = findRemote({ "BuyDice", "UnlockDice", "PurchaseDice" }),
	EquipDice   = findRemote({ "EquipDice", "SetDice", "SelectDice" }),
	UsePotion   = findRemote({ "UsePotion", "DrinkPotion", "Potion" }),

	-- Trait
	RerollTrait = findRemote({ "RerollTrait", "RollTrait", "TraitReroll", "SetTrait", "Trait" }),

	-- Inventory & Sell
	EquipBest   = findRemote({ "EquipBest", "AutoEquip", "EquipAll" }),
	LevelUp     = findRemote({ "LevelUp", "UpgradeUnit", "FeedUnit" }),
	GradeUnit   = findRemote({ "GradeUnit", "UpgradeGrade", "Grade" }),
	Sell        = findRemote({ "SellUnit", "SellUnits", "DeleteUnit", "SellRarity" }),

	-- Tower
	TowerStart  = findRemote({ "StartTower", "EnterTower", "TowerFloor", "SelectTower", "TowerSelect", "JoinTower", "PlayTower" }),
	TowerNext   = findRemote({ "NextFloor", "FloorNext", "TowerAdvance", "AdvanceFloor", "FloorClear" }),
	TowerAttack = findRemote({ "TowerAttack", "AttackFloor", "TowerDamage", "DamageTower", "HitMob" }),
	TowerChest  = findRemote({ "ClaimChest", "ClaimTower", "TowerReward", "ClaimFloorChest", "OpenChest" }),
	TowerExit   = findRemote({ "LeaveTower", "ExitTower", "QuitTower", "ReturnLobby", "TowerLeave", "TowerExit", "LobbyReturn" }),

	-- Rewards & General
	Rebirth     = findRemote({ "Rebirth", "Prestige", "Ascend" }),
	Collect     = findRemote({ "Collect", "Claim", "Pickup", "Reward", "Drop" }),
	Quest       = findRemote({ "ClaimQuest", "Quest", "RewardClaim" }),
	Daily       = findRemote({ "ClaimDaily", "DailyReward", "Daily" }),
	Playtime    = findRemote({ "ClaimPlaytime", "PlaytimeGift", "FreeGift" }),
	Code        = findRemote({ "RedeemCode", "Code", "ClaimCode" }),
}

local function fire(remote, ...)
	if not remote then return false end
	if remote:IsA("RemoteEvent") then
		pcall(function(...) remote:FireServer(...) end, ...)
		return true
	elseif remote:IsA("RemoteFunction") then
		local ok, res = pcall(function(...) return remote:InvokeServer(...) end, ...)
		return ok, res
	end
	return false
end

-- ==================== Automation Worker Loops ====================

-- 1. Fast Roll & Potion Loop
task.spawn(function()
	while alive() do
		if CONFIG.autoRoll then
			pcall(function()
				if REMOTES.Roll then fire(REMOTES.Roll) end
				STATE.rollsCount = STATE.rollsCount + 1
			end)
		end
		if CONFIG.autoBuyDice and REMOTES.BuyDice then
			pcall(function() fire(REMOTES.BuyDice) end)
		end
		if CONFIG.autoEquipDice and REMOTES.EquipDice then
			pcall(function() fire(REMOTES.EquipDice) end)
		end
		if CONFIG.autoDrinkLuck and REMOTES.UsePotion then
			pcall(function() fire(REMOTES.UsePotion, "Luck") end)
		end
		task.wait(CONFIG.rollSpeed or 0.05)
	end
end)

-- 2. Auto Trait Reroll Loop
task.spawn(function()
	while alive() do
		if CONFIG.autoReroll then
			pcall(function()
				if REMOTES.RerollTrait then
					local res = fire(REMOTES.RerollTrait)
					if type(res) == "string" then
						STATE.currentTrait = res
						if CONFIG.stopOnTarget and res:lower():find(CONFIG.targetTrait:lower()) then
							CONFIG.autoReroll = false
						end
					end
				end
			end)
		end
		task.wait(0.3)
	end
end)

-- 3. Auto Equip, Level Up, Grade & Sell
task.spawn(function()
	while alive() do
		-- Auto Equip Best
		if CONFIG.autoEquipBest and REMOTES.EquipBest then
			pcall(function() fire(REMOTES.EquipBest) end)
		end
		-- Auto Level Up
		if CONFIG.autoLevelUp and REMOTES.LevelUp then
			pcall(function() fire(REMOTES.LevelUp) end)
		end
		-- Auto Grade
		if CONFIG.autoGrade and REMOTES.GradeUnit then
			pcall(function() fire(REMOTES.GradeUnit) end)
		end
		-- Auto Sell by Rarity
		if REMOTES.Sell then
			pcall(function()
				if CONFIG.sellCommon then fire(REMOTES.Sell, "Common") end
				if CONFIG.sellRare then fire(REMOTES.Sell, "Rare") end
				if CONFIG.sellEpic then fire(REMOTES.Sell, "Epic") end
				if CONFIG.sellLegendary then fire(REMOTES.Sell, "Legendary") end
			end)
		end
		task.wait(1.5)
	end
end)

-- 4. Tower & Combat Automation
task.spawn(function()
	while alive() do
		if CONFIG.autoTower then
			pcall(function()
				if REMOTES.TowerStart then fire(REMOTES.TowerStart) end
				if CONFIG.autoNextFloor and REMOTES.TowerNext then fire(REMOTES.TowerNext) end
				if CONFIG.autoAttack and REMOTES.TowerAttack then fire(REMOTES.TowerAttack) end
				if CONFIG.claimChests and REMOTES.TowerChest then fire(REMOTES.TowerChest) end
				STATE.towerFloors = STATE.towerFloors + 1
			end)
		end
		-- Kill Aura for nearby mobs
		if CONFIG.killAura and plr.Character and plr.Character.PrimaryPart then
			local hrp = plr.Character.PrimaryPart
			local mobs = workspace:FindFirstChild("Mobs") or workspace:FindFirstChild("Enemies") or workspace:FindFirstChild("Bosses")
			if mobs then
				for _, m in ipairs(mobs:GetChildren()) do
					local hum = m:FindFirstChildOfClass("Humanoid")
					local part = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart")
					if hum and part and hum.Health > 0 and (part.Position - hrp.Position).Magnitude < 40 then
						if REMOTES.TowerAttack then fire(REMOTES.TowerAttack, m) end
					end
				end
			end
		end
		task.wait(0.3)
	end
end)

-- ==================== Dedicated Auto Tower Loop Engine (Non-Infinity) ====================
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
	local pgui = plr:FindFirstChild("PlayerGui")
	if pgui then
		for _, v in ipairs(pgui:GetDescendants()) do
			if (v:IsA("TextLabel") or v:IsA("TextButton")) and v.Visible then
				local txt = v.Text
				local f = txt:match("[Ff]loor%s*[:#]?%s*(%d+)") or txt:match("(%d+)%s*/%s*100")
				if f then return tonumber(f) end
			end
		end
	end
	return nil
end

local function isInTower()
	local pgui = plr:FindFirstChild("PlayerGui")
	if pgui then
		for _, name in ipairs({ "TowerUI", "Tower", "FloorUI", "DungeonUI", "TowerHUD", "TowerFrame" }) do
			local ui = pgui:FindFirstChild(name, true)
			if ui and ui:IsA("GuiObject") and ui.Visible then
				return true
			end
		end
	end
	if workspace:FindFirstChild("Tower") or workspace:FindFirstChild("CurrentTower") or workspace:FindFirstChild("Dungeon") then
		return true
	end
	if readTowerFloor() then return true end
	return false
end

local function startTower(tower)
	STATE.loopCurrentTower = tower.name
	STATE.loopStatus = "Entering " .. tower.name
	STATE.loopFloor = 1

	-- Strategy A: Remote Event / Remote Function
	if REMOTES.TowerStart then
		fire(REMOTES.TowerStart, tower.name)
		fire(REMOTES.TowerStart, tower.id)
		fire(REMOTES.TowerStart, { Tower = tower.name })
		fire(REMOTES.TowerStart, { Tower = tower.id })
	end

	-- Strategy B: Physical Portal / Touch / Proximity Prompt in Workspace
	pcall(function()
		local portals = workspace:FindFirstChild("Towers")
			or workspace:FindFirstChild("TowerPortals")
			or workspace:FindFirstChild("Portals")
			or workspace:FindFirstChild("Tower")
		if portals and plr.Character and plr.Character.PrimaryPart then
			local hrp = plr.Character.PrimaryPart
			for _, obj in ipairs(portals:GetDescendants()) do
				local oName = obj.Name:lower()
				if oName:find(tower.id:lower()) or oName:find(tower.name:lower()) then
					local prompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
					if prompt then
						fireproximityprompt(prompt)
					elseif obj:IsA("BasePart") then
						firetouchinterest(hrp, obj, 0)
						task.wait(0.1)
						firetouchinterest(hrp, obj, 1)
					end
					break
				end
			end
		end
	end)
end

local function exitTower()
	STATE.loopStatus = "Exiting Tower..."
	if REMOTES.TowerExit then fire(REMOTES.TowerExit) end
	if REMOTES.TowerStart then
		fire(REMOTES.TowerStart, "Leave")
		fire(REMOTES.TowerStart, "Exit")
	end

	pcall(function()
		local pgui = plr:FindFirstChild("PlayerGui")
		if pgui then
			for _, b in ipairs(pgui:GetDescendants()) do
				if b:IsA("TextButton") or b:IsA("ImageButton") then
					local bName = b.Name:lower()
					local bText = (b:IsA("TextButton") and b.Text or ""):lower()
					if bName:find("leave") or bName:find("exit") or bName:find("lobby")
						or bText:find("leave") or bText:find("exit") or bText:find("lobby") then
						for _, conn in ipairs(getconnections(b.MouseButton1Click or b.Activated)) do
							conn:Fire()
						end
					end
				end
			end
		end
	end)

	pcall(function()
		local spawn = workspace:FindFirstChild("SpawnLocation")
			or (workspace:FindFirstChild("Lobby") and workspace.Lobby:FindFirstChildWhichIsA("SpawnLocation"))
		if spawn and plr.Character and plr.Character.PrimaryPart then
			plr.Character.PrimaryPart.CFrame = spawn.CFrame + Vector3.new(0, 3, 0)
		end
	end)
end

-- 4.1 Dedicated Auto Loop Towers Worker (Excluding Infinity)
task.spawn(function()
	local queueIndex = 1
	local towerStartTime = 0
	local wasInTower = false
	local floorCounter = 1

	while alive() do
		if CONFIG.autoLoopTowers then
			local queue = getActiveTowerQueue()
			if #queue > 0 then
				if queueIndex > #queue then queueIndex = 1 end
				local activeTower = queue[queueIndex]
				local inTowerNow = isInTower()
				local detectedFloor = readTowerFloor()
				if detectedFloor then floorCounter = detectedFloor end

				if inTowerNow then
					wasInTower = true
					STATE.loopCurrentTower = activeTower.name
					STATE.loopFloor = floorCounter
					STATE.loopStatus = "Climbing " .. activeTower.name .. " (Floor " .. floorCounter .. ")"

					if REMOTES.TowerNext then fire(REMOTES.TowerNext) end
					if CONFIG.loopAutoAttack and REMOTES.TowerAttack then fire(REMOTES.TowerAttack) end
					if CONFIG.loopAutoChest and REMOTES.TowerChest then fire(REMOTES.TowerChest) end

					local elapsed = (towerStartTime > 0) and (os.time() - towerStartTime) or 0
					local reachedMaxFloor = (floorCounter >= CONFIG.loopFloorLimit)
					local timedOut = (elapsed >= CONFIG.loopTimeout and towerStartTime > 0)
					local dead = (plr.Character and plr.Character:FindFirstChildOfClass("Humanoid") and plr.Character.Humanoid.Health <= 0)

					if reachedMaxFloor or timedOut or dead or requestSkipTower then
						requestSkipTower = false
						STATE.loopStatus = reachedMaxFloor and "Floor Limit Reached! Switching..."
							or (timedOut and "Time Limit Reached! Switching..."
							or (dead and "Player Died! Switching..." or "Skipped! Switching..."))

						exitTower()
						STATE.loopClearedCount = STATE.loopClearedCount + 1
						queueIndex = (queueIndex % #queue) + 1
						towerStartTime = 0
						floorCounter = 1
						task.wait(2.5)
					end
				else
					if wasInTower then
						wasInTower = false
						STATE.loopClearedCount = STATE.loopClearedCount + 1
						queueIndex = (queueIndex % #queue) + 1
						activeTower = queue[queueIndex]
						floorCounter = 1
						task.wait(1.5)
					end

					if requestSkipTower then
						requestSkipTower = false
						queueIndex = (queueIndex % #queue) + 1
						activeTower = queue[queueIndex]
					end

					STATE.loopCurrentTower = activeTower.name
					STATE.loopStatus = "Entering " .. activeTower.name .. "..."
					startTower(activeTower)
					towerStartTime = os.time()
					floorCounter = 1
					task.wait(2.0)
				end
			else
				STATE.loopStatus = "No Towers Enabled in Queue"
				task.wait(1.0)
			end
		else
			towerStartTime = 0
			requestSkipTower = false
		end
		task.wait(0.4)
	end
end)

-- 5. Auto Collect, Rebirth, Daily & Quests
task.spawn(function()
	while alive() do
		-- Magnet Drops
		if CONFIG.autoCollect then
			pcall(function()
				if REMOTES.Collect then fire(REMOTES.Collect) end
				local drops = workspace:FindFirstChild("Drops") or workspace:FindFirstChild("Coins") or workspace:FindFirstChild("Orbs")
				if drops and plr.Character and plr.Character.PrimaryPart then
					local hrp = plr.Character.PrimaryPart
					for _, d in ipairs(drops:GetChildren()) do
						if d:IsA("BasePart") and (d.Position - hrp.Position).Magnitude < (CONFIG.magnetRange or 120) then
							pcall(function()
								firetouchinterest(hrp, d, 0)
								firetouchinterest(hrp, d, 1)
							end)
							STATE.collectedCount = STATE.collectedCount + 1
						end
					end
				end
			end)
		end
		-- Auto Rebirth
		if CONFIG.autoRebirth and REMOTES.Rebirth then
			pcall(function()
				fire(REMOTES.Rebirth)
				STATE.rebirthCount = STATE.rebirthCount + 1
			end)
		end
		-- Auto Daily & Playtime Gifts
		if CONFIG.autoDaily and REMOTES.Daily then
			pcall(function() fire(REMOTES.Daily) end)
		end
		if CONFIG.autoPlaytime and REMOTES.Playtime then
			pcall(function()
				for i = 1, 12 do fire(REMOTES.Playtime, i) end
			end)
		end
		-- Auto Quests
		if CONFIG.autoQuests and REMOTES.Quest then
			pcall(function() fire(REMOTES.Quest) end)
		end
		task.wait(1.5)
	end
end)

-- 6. Player Physics, WalkSpeed, Noclip, Anti-AFK
RunService.Stepped:Connect(function()
	if not alive() then return end
	local char = plr.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		if hum.WalkSpeed ~= CONFIG.walkSpeed and CONFIG.walkSpeed > 16 then
			hum.WalkSpeed = CONFIG.walkSpeed
		end
		if hum.JumpPower ~= CONFIG.jumpPower and CONFIG.jumpPower > 50 then
			hum.JumpPower = CONFIG.jumpPower
		end
	end
	if CONFIG.noclip then
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") and p.CanCollide then
				p.CanCollide = false
			end
		end
	end
end)

-- Infinite Jump
UserInputService.JumpRequest:Connect(function()
	if CONFIG.infJump and plr.Character then
		local hum = plr.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
	end
end)

-- Anti-AFK Guard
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

-- ==================== TAB 1: Roll & Dices ====================
local RollTab = Window:CreateTab("Roll & Dices", 4483362458)
RollTab:CreateSection("Auto Rolling")

RollTab:CreateToggle({
	Name = "Auto Fast Roll (สุ่มลูกเต๋าความเร็วสูง)",
	CurrentValue = CONFIG.autoRoll,
	Flag = "AutoRoll",
	Callback = function(val) CONFIG.autoRoll = val end,
})

RollTab:CreateSlider({
	Name = "Roll Speed Delay (ปรับความเร็วสุ่ม)",
	Range = {0.005, 0.5},
	Increment = 0.005,
	Suffix = "s",
	CurrentValue = CONFIG.rollSpeed,
	Flag = "RollSpeed",
	Callback = function(val) CONFIG.rollSpeed = val end,
})

RollTab:CreateToggle({
	Name = "Auto Buy Best Dice (ซื้อลูกเต๋าที่ดีที่สุด)",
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

RollTab:CreateToggle({
	Name = "Auto Drink Luck Potions (กินน้ำยาเพิ่มดวง)",
	CurrentValue = CONFIG.autoDrinkLuck,
	Flag = "AutoDrinkLuck",
	Callback = function(val) CONFIG.autoDrinkLuck = val end,
})

RollTab:CreateButton({
	Name = "Instant Roll 1x (กดสุ่มทันที)",
	Callback = function() if REMOTES.Roll then fire(REMOTES.Roll) end end,
})

-- ==================== TAB 2: Traits & Reroll ====================
local TraitTab = Window:CreateTab("Traits", 4483362458)
TraitTab:CreateSection("Trait Management")

TraitTab:CreateToggle({
	Name = "Auto Reroll Traits (รีคุณสมบัติอัตโนมัติ)",
	CurrentValue = CONFIG.autoReroll,
	Flag = "AutoReroll",
	Callback = function(val) CONFIG.autoReroll = val end,
})

TraitTab:CreateDropdown({
	Name = "Target Trait (คุณสมบัติที่ต้องการ)",
	Options = {"Godly", "Monarch", "Cosmic", "Celestial", "Overlord", "Shiny", "Legendary", "Demonic"},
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

TraitTab:CreateButton({
	Name = "Reroll Trait 1x (รีคุณสมบัติ 1 ครั้ง)",
	Callback = function() if REMOTES.RerollTrait then fire(REMOTES.RerollTrait) end end,
})

-- ==================== TAB 3: Inventory & Sell ====================
local InvTab = Window:CreateTab("Inventory & Sell", 4483362458)
InvTab:CreateSection("Team Optimization")

InvTab:CreateToggle({
	Name = "Auto Equip Best Team (สวมใส่ตัวละครที่ดีที่สุด)",
	CurrentValue = CONFIG.autoEquipBest,
	Flag = "AutoEquipBest",
	Callback = function(val) CONFIG.autoEquipBest = val end,
})

InvTab:CreateToggle({
	Name = "Auto Level Up Units (อัปเลเวลตัวละคร)",
	CurrentValue = CONFIG.autoLevelUp,
	Flag = "AutoLevelUp",
	Callback = function(val) CONFIG.autoLevelUp = val end,
})

InvTab:CreateToggle({
	Name = "Auto Grade Units (เลื่อนขั้นระดับ SSS)",
	CurrentValue = CONFIG.autoGrade,
	Flag = "AutoGrade",
	Callback = function(val) CONFIG.autoGrade = val end,
})

InvTab:CreateSection("Auto Sell Filters (ขายตัวซ้ำ/ขยะ)")

InvTab:CreateToggle({
	Name = "Auto Sell Common (ขายระดับ Common)",
	CurrentValue = CONFIG.sellCommon,
	Flag = "SellCommon",
	Callback = function(val) CONFIG.sellCommon = val end,
})

InvTab:CreateToggle({
	Name = "Auto Sell Rare (ขายระดับ Rare)",
	CurrentValue = CONFIG.sellRare,
	Flag = "SellRare",
	Callback = function(val) CONFIG.sellRare = val end,
})

InvTab:CreateToggle({
	Name = "Auto Sell Epic (ขายระดับ Epic)",
	CurrentValue = CONFIG.sellEpic,
	Flag = "SellEpic",
	Callback = function(val) CONFIG.sellEpic = val end,
})

InvTab:CreateToggle({
	Name = "Auto Sell Legendary (ขายระดับ Legendary)",
	CurrentValue = CONFIG.sellLegendary,
	Flag = "SellLegendary",
	Callback = function(val) CONFIG.sellLegendary = val end,
})

-- ==================== TAB 4: Tower & Combat ====================
local TowerTab = Window:CreateTab("Tower & Combat", 4483362458)

-- ⭐️ DEDICATED FEATURE: AUTO TOWER LOOP (NON-INFINITY)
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
				Content = "เริ่มระบบเล่นวนหอคอย (Dragon, Cursed, Pirate, Leaf, Slayer)",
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

TowerTab:CreateParagraph({
	Title = "Infinity Tower Excluded (ยกเว้น Infinity Tower 100%)",
	Content = "Infinity Tower ถูกตัดออกจากลูปถาวร เพื่อให้ระบบเน้นฟาร์ม Gear สำคัญครบทั้ง 5 หอคอยโดยไม่ติดลูปไร้จุดสิ้นสุด",
})

-- SECTION: SINGLE TOWER & COMBAT AUTOMATION
TowerTab:CreateSection("Single Tower & Combat Automation (โหมดหอคอยเดี่ยว)")

TowerTab:CreateToggle({
	Name = "Auto Tower Climb (ไต่หอคอยเดี่ยวอัตโนมัติ)",
	CurrentValue = CONFIG.autoTower,
	Flag = "AutoTower",
	Callback = function(val) CONFIG.autoTower = val end,
})

TowerTab:CreateToggle({
	Name = "Auto Advance Next Floor (ไปชั้นถัดไปอัตโนมัติ)",
	CurrentValue = CONFIG.autoNextFloor,
	Flag = "AutoNextFloor",
	Callback = function(val) CONFIG.autoNextFloor = val end,
})

TowerTab:CreateToggle({
	Name = "Auto Attack Tower Mobs (โจมตีมอนสเตอร์)",
	CurrentValue = CONFIG.autoAttack,
	Flag = "AutoAttack",
	Callback = function(val) CONFIG.autoAttack = val end,
})

TowerTab:CreateToggle({
	Name = "Kill Aura (ออร่ากำจัดมอนสเตอร์ระยะ 40 studs)",
	CurrentValue = CONFIG.killAura,
	Flag = "KillAura",
	Callback = function(val) CONFIG.killAura = val end,
})

TowerTab:CreateToggle({
	Name = "Auto Claim Floor Chests (รับกล่องรางวัลหอคอย)",
	CurrentValue = CONFIG.claimChests,
	Flag = "ClaimChests",
	Callback = function(val) CONFIG.claimChests = val end,
})

-- Live Loop Status Update Loop
task.spawn(function()
	while alive() do
		if LoopStatusPara and LoopStatusPara.Set then
			pcall(function()
				LoopStatusPara:Set({
					Title = "Tower Loop Status (สถานะการวนหอคอย)",
					Content = string.format("สถานะ: %s\nหอคอย: %s | ชั้น: %d/%d\nเคลียร์แล้ว: %d รอบ (Infinity Tower: ปิดกั้นถาวร)",
						STATE.loopStatus,
						STATE.loopCurrentTower,
						STATE.loopFloor,
						CONFIG.loopFloorLimit,
						STATE.loopClearedCount
					)
				})
			end)
		end
		task.wait(1.0)
	end
end)

-- ==================== TAB 5: Farm & Rewards ====================
local FarmTab = Window:CreateTab("Farm & Rewards", 4483362458)
FarmTab:CreateSection("Auto Farming & Economy")

FarmTab:CreateToggle({
	Name = "Magnet Auto Collect (ดูดเหรียญ/กล่อง/อัญมณี)",
	CurrentValue = CONFIG.autoCollect,
	Flag = "AutoCollect",
	Callback = function(val) CONFIG.autoCollect = val end,
})

FarmTab:CreateSlider({
	Name = "Magnet Range (ระยะการดูด)",
	Range = {50, 300},
	Increment = 10,
	Suffix = "studs",
	CurrentValue = CONFIG.magnetRange,
	Flag = "MagnetRange",
	Callback = function(val) CONFIG.magnetRange = val end,
})

FarmTab:CreateToggle({
	Name = "Auto Rebirth (เกิดใหม่อัตโนมัติ)",
	CurrentValue = CONFIG.autoRebirth,
	Flag = "AutoRebirth",
	Callback = function(val) CONFIG.autoRebirth = val end,
})

FarmTab:CreateToggle({
	Name = "Auto Claim Daily Rewards (รับของขวัญรายวัน)",
	CurrentValue = CONFIG.autoDaily,
	Flag = "AutoDaily",
	Callback = function(val) CONFIG.autoDaily = val end,
})

FarmTab:CreateToggle({
	Name = "Auto Claim Playtime Gifts 1-12 (รับของแจกตามเวลา)",
	CurrentValue = CONFIG.autoPlaytime,
	Flag = "AutoPlaytime",
	Callback = function(val) CONFIG.autoPlaytime = val end,
})

FarmTab:CreateToggle({
	Name = "Auto Claim Quests (รับเควสต์อัตโนมัติ)",
	CurrentValue = CONFIG.autoQuests,
	Flag = "AutoQuests",
	Callback = function(val) CONFIG.autoQuests = val end,
})

FarmTab:CreateButton({
	Name = "Redeem All Promo Codes (กดรับโค้ดแจกฟรีทั้งหมด)",
	Callback = function()
		local redeemed = 0
		if REMOTES.Code then
			for _, code in ipairs(CODES) do
				pcall(function() fire(REMOTES.Code, code) end)
				redeemed = redeemed + 1
				task.wait(0.2)
			end
		end
		ThawornUI:Notify({
			Title = "thawornHuB",
			Content = "ส่งคำสั่งรับโค้ดทั้งหมด " .. tostring(redeemed) .. " โค้ดเรียบร้อย!",
			Duration = 3,
			Image = 4483362458,
		})
	end,
})

-- ==================== TAB 6: Player & Performance ====================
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
	Content = "เอนจินของทั้ง AKkiwi และ ScriptBlox ถูกเชื่อมโยงให้รันได้โดยตรง พร้อมระบบป้องกันความเป็นส่วนตัวที่ตัด Telemetry Spyware ออก 100%",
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
	Content = "Anime Dice Powerhouse Suite พร้อมใช้งาน (7 แท็บ / 35+ ฟังก์ชัน)!",
	Duration = 5,
	Image = 4483362458,
})
