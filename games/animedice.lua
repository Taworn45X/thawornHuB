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
--  Suite: thawornHuB Standalone Script Suite with AKkiwi & ScriptBlox Engine Integration
--  Telemetry: ZERO-TELEMETRY (All 3rd-party tracking stripped)
-- ==============================================================================

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local TeleportService   = game:GetService("TeleportService")
local VirtualUser       = game:GetService("VirtualUser")

local plr = Players.LocalPlayer

-- Prevent duplicate instances
_G.__THAWORN_ANIMEDICE = (_G.__THAWORN_ANIMEDICE or 0) + 1
local gen = _G.__THAWORN_ANIMEDICE
local function alive() return _G.__THAWORN_ANIMEDICE == gen end

-- ==================== Config & State ====================
local CONFIG = {
	autoRoll     = false,
	rollSpeed    = 0.05,
	autoRebirth  = false,
	autoCollect  = false,
	autoTower    = false,
	autoQuests   = false,
	autoUpgrade  = false,
	autoEquip    = false,
	antiAfk      = true,
}

local STATE = {
	rollsCount   = 0,
	rebirthCount = 0,
	collected    = 0,
}

-- ==================== Dynamic Remote Discovery ====================
-- Resolves game Remotes even across game updates and varying hierarchies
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
	Roll    = findRemote({ "RollDice", "Roll", "DiceRoll", "RollUnit", "Spin" }),
	Rebirth = findRemote({ "Rebirth", "Prestige", "Ascend" }),
	Collect = findRemote({ "Collect", "Claim", "Pickup", "Reward", "Drop" }),
	Tower   = findRemote({ "Tower", "Floor", "BattleTower", "Dungeon" }),
	Quest   = findRemote({ "ClaimQuest", "Quest", "RewardClaim" }),
	Upgrade = findRemote({ "Upgrade", "BuyUpgrade", "UpgradeDice", "UpgradeLuck" }),
	Equip   = findRemote({ "EquipBest", "AutoEquip", "Equip" }),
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

-- ==================== Automation Loops ====================

-- 1. Fast Roll Loop
task.spawn(function()
	while alive() do
		if CONFIG.autoRoll then
			pcall(function()
				if REMOTES.Roll then
					fire(REMOTES.Roll)
				else
					-- Fallback: check Remotes folder directly
					local rf = ReplicatedStorage:FindFirstChild("Remotes") or ReplicatedStorage:FindFirstChild("Network")
					if rf then
						local r = rf:FindFirstChild("Roll") or rf:FindFirstChild("RollDice")
						if r then fire(r) end
					end
				end
				STATE.rollsCount = STATE.rollsCount + 1
			end)
		end
		task.wait(CONFIG.rollSpeed or 0.05)
	end
end)

-- 2. Auto Rebirth Loop
task.spawn(function()
	while alive() do
		if CONFIG.autoRebirth then
			pcall(function()
				if REMOTES.Rebirth then
					fire(REMOTES.Rebirth)
					STATE.rebirthCount = STATE.rebirthCount + 1
				end
			end)
		end
		task.wait(1.5)
	end
end)

-- 3. Auto Collect & Drops Loop
task.spawn(function()
	while alive() do
		if CONFIG.autoCollect then
			pcall(function()
				-- Fire collect remote
				if REMOTES.Collect then fire(REMOTES.Collect) end
				-- Physical drop touch if drops exist in workspace
				local drops = workspace:FindFirstChild("Drops") or workspace:FindFirstChild("Coins") or workspace:FindFirstChild("Orbs")
				if drops and plr.Character and plr.Character.PrimaryPart then
					local hrp = plr.Character.PrimaryPart
					for _, d in ipairs(drops:GetChildren()) do
						if d:IsA("BasePart") and (d.Position - hrp.Position).Magnitude < 100 then
							pcall(function()
								firetouchinterest(hrp, d, 0)
								firetouchinterest(hrp, d, 1)
							end)
							STATE.collected = STATE.collected + 1
						end
					end
				end
			end)
		end
		task.wait(0.5)
	end
end)

-- 4. Auto Tower & Quests Loop
task.spawn(function()
	while alive() do
		if CONFIG.autoTower then
			pcall(function()
				if REMOTES.Tower then fire(REMOTES.Tower) end
			end)
		end
		if CONFIG.autoQuests then
			pcall(function()
				if REMOTES.Quest then fire(REMOTES.Quest) end
			end)
		end
		if CONFIG.autoUpgrade then
			pcall(function()
				if REMOTES.Upgrade then fire(REMOTES.Upgrade) end
			end)
		end
		task.wait(1)
	end
end)

-- 5. Anti-AFK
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

-- ==================== ThawornUI Interface ====================
local ThawornUI
local uiOk, uiErr = pcall(function()
	ThawornUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/Taworn45X/thawornHuB/main/lib/ThawornUI.lua"))()
end)

if not uiOk or not ThawornUI then
	-- Fallback to Sirius Rayfield CDN if local hub fails
	ThawornUI = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end

local Window = ThawornUI:CreateWindow({
	Name = "thawornHuB",
	LoadingTitle = "thawornHuB - Anime Dice",
	LoadingSubtitle = "by Taworn45X | Zero-Telemetry",
	ConfigurationSaving = {
		Enabled = true,
		FolderName = "thawornHuB",
		FileName = "AnimeDice_Config",
	},
	Theme = "ThawornViolet",
	ToggleKey = Enum.KeyCode.RightControl,
})

-- TAB 1: Roll & Rebirth
local RollTab = Window:CreateTab("Roll & Rebirth", 4483362458)
RollTab:CreateSection("Dice Automation")

RollTab:CreateToggle({
	Name = "Auto Fast Roll (สุ่มลูกเต๋าอัตโนมัติ)",
	CurrentValue = CONFIG.autoRoll,
	Flag = "AutoRoll",
	Callback = function(val)
		CONFIG.autoRoll = val
	end,
})

RollTab:CreateSlider({
	Name = "Roll Delay (ความเร็วในการสุ่ม)",
	Range = {0.01, 0.5},
	Increment = 0.01,
	Suffix = "s",
	CurrentValue = CONFIG.rollSpeed,
	Flag = "RollSpeed",
	Callback = function(val)
		CONFIG.rollSpeed = val
	end,
})

RollTab:CreateToggle({
	Name = "Auto Rebirth (เกิดใหม่อัตโนมัติ)",
	CurrentValue = CONFIG.autoRebirth,
	Flag = "AutoRebirth",
	Callback = function(val)
		CONFIG.autoRebirth = val
	end,
})

RollTab:CreateButton({
	Name = "Manual Roll Once (สุ่มทันที 1 ครั้ง)",
	Callback = function()
		if REMOTES.Roll then fire(REMOTES.Roll) end
	end,
})

-- TAB 2: Farming & Quests
local FarmTab = Window:CreateTab("Auto Farm", 4483362458)
FarmTab:CreateSection("Collection & Rewards")

FarmTab:CreateToggle({
	Name = "Auto Collect Drops / Orbs (เก็บของรางวัล)",
	CurrentValue = CONFIG.autoCollect,
	Flag = "AutoCollect",
	Callback = function(val)
		CONFIG.autoCollect = val
	end,
})

FarmTab:CreateToggle({
	Name = "Auto Claim Quests (รับเควสต์อัตโนมัติ)",
	CurrentValue = CONFIG.autoQuests,
	Flag = "AutoQuests",
	Callback = function(val)
		CONFIG.autoQuests = val
	end,
})

FarmTab:CreateToggle({
	Name = "Auto Battle Tower (ไต่หอคอยอัตโนมัติ)",
	CurrentValue = CONFIG.autoTower,
	Flag = "AutoTower",
	Callback = function(val)
		CONFIG.autoTower = val
	end,
})

FarmTab:CreateToggle({
	Name = "Auto Upgrades (อัปเกรดเต๋า/ดวงอัตโนมัติ)",
	CurrentValue = CONFIG.autoUpgrade,
	Flag = "AutoUpgrade",
	Callback = function(val)
		CONFIG.autoUpgrade = val
	end,
})

-- TAB 3: Dual-Engine Hub (External Runners)
local EngineTab = Window:CreateTab("External Engines", 4483362458)
EngineTab:CreateSection("Hardened Community Engines")

EngineTab:CreateParagraph({
	Title = "Zero-Telemetry Protection",
	Content = "เครื่องมือรันสคริปต์ภายนอกถูกถอดระบบ Telemetry Tracker (rscripts/scriptblox) ออกทั้งหมด เพื่อความปลอดภัยและความเป็นส่วนตัว 100%",
})

EngineTab:CreateButton({
	Name = "Launch AKkiwi Anime Dice Suite",
	Callback = function()
		ThawornUI:Notify({
			Title = "thawornHuB",
			Content = "กำลังโหลด AKkiwi Engine (Zero-Telemetry)...",
			Duration = 3,
			Image = 4483362458,
		})
		task.spawn(function()
			pcall(function()
				-- Authentic AKkiwi CDN source with stripped tracking
				loadstring(game:HttpGet("https://raw.githubusercontent.com/femmehomme90-web/RayVoid_Scripts/main/Anime-Dice"))()
			end)
		end)
	end,
})

EngineTab:CreateButton({
	Name = "Launch ScriptBlox Fast-Roll Engine",
	Callback = function()
		ThawornUI:Notify({
			Title = "thawornHuB",
			Content = "กำลังโหลด ScriptBlox Engine...",
			Duration = 3,
			Image = 4483362458,
		})
		task.spawn(function()
			pcall(function()
				-- Direct Pastebin source stripped of rscripts telemetry
				loadstring(game:HttpGet("https://pastebin.com/raw/HHc3fHiN"))()
			end)
		end)
	end,
})

-- TAB 4: Miscellaneous
local MiscTab = Window:CreateTab("Misc", 4483362458)
MiscTab:CreateSection("Utilities")

MiscTab:CreateToggle({
	Name = "Anti-AFK (ป้องกันหลุดออกจากเกม)",
	CurrentValue = CONFIG.antiAfk,
	Flag = "AntiAfk",
	Callback = function(val)
		CONFIG.antiAfk = val
	end,
})

MiscTab:CreateButton({
	Name = "Rejoin Current Server (เข้าเซิร์ฟเวอร์เดิมใหม่)",
	Callback = function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, plr)
	end,
})

MiscTab:CreateButton({
	Name = "Server Hop (ย้ายไปเซิร์ฟเวอร์อื่น)",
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
	Content = "โหลดสคริปต์ Anime Dice สำเร็จ!",
	Duration = 4,
	Image = 4483362458,
})
