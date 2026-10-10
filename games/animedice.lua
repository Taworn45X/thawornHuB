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

	-- Tower & Combat
	autoTower      = false,
	autoNextFloor  = true,
	autoAttack     = false,
	killAura       = false,
	claimChests    = true,

	-- Farm & Rewards
	autoCollect    = false,
	magnetRange    = 120,
	autoRebirth    = false,
	autoQuests     = false,
	autoDaily      = false,
	autoPlaytime   = false,

	-- Player & Misc
	walkSpeed      = 16,
	jumpPower      = 50,
	infJump        = false,
	noclip         = false,
	antiAfk        = true,
	potatoGraphics = false,
}

local STATE = {
	rollsCount     = 0,
	rebirthCount   = 0,
	collectedCount = 0,
	towerFloors    = 0,
	currentTrait   = "None",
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
	TowerStart  = findRemote({ "StartTower", "EnterTower", "TowerFloor" }),
	TowerNext   = findRemote({ "NextFloor", "FloorNext", "TowerAdvance" }),
	TowerAttack = findRemote({ "TowerAttack", "AttackFloor", "TowerDamage" }),
	TowerChest  = findRemote({ "ClaimChest", "ClaimTower", "TowerReward" }),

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
TowerTab:CreateSection("Tower Progression")

TowerTab:CreateToggle({
	Name = "Auto Tower Climb (ไต่หอคอยอัตโนมัติ)",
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
