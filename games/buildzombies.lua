--!nocheck
-- [Build and Kill Zombies] - build a car on the plot, drive it down the +X road
-- through the zombies, get paid per stud. Every lever below was measured live
-- against the server (bridge 1, 2026-09-30), nothing is assumed.
--
-- Oracle: Packets.GetData:Fire("Cash") returns the EXACT cash as a string
-- ("11339"); the leaderstat is abbreviated ("11.3K") and useless for deltas.
-- GetData("Distance") is the record. All packets are Suphi's Packet library in
-- RS.Packages.Packets - one RemoteEvent, typed arguments, no names on the wire.
--
-- What was verified:
--   * Run    SpawnCar:Fire() spawns the car at the plot and seats the driver.
--            Cash = ValidatedDistance x 4 / 10 plus zombie kills, and it is paid
--            LIVE during the run (+373 of +436 arrived before DespawnCar), so
--            ending a run early loses nothing. Fuel drains by TIME, not throttle
--            (15 -> 12.3 in 3s parked). At Fuel 0 the server stops counting.
--   * Fuel   Writing Fuel/FuelFrozen on the car (what the public "inf fuel"
--            scripts do) is client-only: ValidatedDistance froze at 433 while the
--            car kept rolling on the client. FuelTime = sum(Capacity)/sum(Drain),
--            so a Navy Barrel took one run from 15s to 135s - real, server side.
--   * Speed  The car is simulated on the client and the server validates it
--            (RunValidationConfig: strikes, 3 in 30s end the run). With a
--            TopSpeed-24 car on the open road 30, 60, 115, 120 were accepted
--            and paid in full; 160 / 200 / 250 got corrected back ("snap") and
--            the run ended. The allowance is tighter inside the zombie zones:
--            at ~2190 studs 115 was snapped and stalled at 2.1K, while 70, 90
--            and 105 all went through to the real zombie wall at 2.7K (+1.5K a
--            run instead of +1.1K). Default 100; adaptive mode drops 10 after a
--            run that snapped and fell short of 90% of the best distance.
--   * Drive  The game's own CarController drives from Humanoid.MoveDirection
--            when no key is held, and reads TopSpeed/Accel off the car's
--            attributes every step. So the script feeds Humanoid:Move() and
--            raises those two attributes locally: the game's own suspension,
--            ramps and steps do the driving, which a raw velocity write did not
--            (it stuck on the start ramp and on every step).
--   * Wall   Past ~2200 studs a starter car is stopped by zombies and killed
--            (snap + HP 97 -> 3). It is the game's real progression wall - the
--            zombies are server side (GunShot/ZombieCrushed/... are all
--            server -> client), so the only way past is a better car: weapons,
--            push bars, armour. That is what the roll/buy/build loop is for.
--   * Roll   Rolls/<Station>/Roll.ProximityPrompt, FREE, within ~5 studs, one
--            per ~2.5s (faster fires are ignored). The result is the LAST entry
--            of the RollSpin packet's list. SetRollCategories("Engine,Fuel")
--            filters the Blocks station (verified: only engines and tanks came).
--            ItemPlace.Attachment.BuyPrompt buys the shown part for its catalog
--            Cost (Navy Barrel 5250: cash 10.7K -> 5.48K, inventory +1). A rare
--            item on display blocks the next roll until RollConfirmation is
--            answered with ConfirmRollSkip(token, skip).
--   * Build  PlacePart(id, x, y, z, R, T) / RemovePart(x, y, z) on the plot grid;
--            parts are named "x,y,z" under Plot.Parts with PartId/R/T. Rules are
--            BuildUtils.CanPlace (26-neighbour touch above y=0, support slots
--            for weapons/turbo = 1 + BonusSupportSlots). Swapping SmallTank for
--            NavyBarrel at 7,1,6 was accepted.
--   * Skills BuySkill(id) costs cash (lucks_1: Luck 1 -> 1.1, cash -75). No
--            reliable owned-list read, so ownership is learned by trying.
--   * Codes  RedeemCode:Fire(code) answers {ok, summary}; CodesConfig lists them
--            with ExpiredTime / MinDistance.
--   * AFK    ClientSetupService.Misc.AfkRejoin asks the SERVER for a rejoin after
--            AfkConfig.IdleSeconds (900) without input - that rejoin hit this
--            session once. It reads the config table on every check, so setting
--            IdleSeconds to math.huge switches it off.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")

local plr = Players.LocalPlayer

_G.__BUILDZOMBIES = (_G.__BUILDZOMBIES or 0) + 1
local generation = _G.__BUILDZOMBIES

-------------------------------------------------------------------- config -----

local CONFIG = {
	auto         = false,  -- master switch

	autoRun      = true,   -- spawn, drive, end, repeat
	speed          = 125,    -- studs/s; upgraded speed (safe 120-130 studs/s)
	adaptive       = true,   -- back off after an early correction, creep back up
	ghostObstacles = true,   -- rocks/walls in front of the bumper lose collision (local)
	deleteObstacles= true,   -- true deletion/hiding of obstacles (CFrame = 0, -10000, 0 / transparency = 1)
	centerOnStart  = true,   -- lift car and align to road center on spawn
	laneOffset     = -22,    -- studs lateral offset (negative = shift LEFT towards arrow ramps)
	autoHop        = true,   -- hop/lift impulse when car progress stalls on bumps/lips
	vehicleNoclip  = true,   -- make car body/chassis non-collidable (wheels keep collision for driving)
	endOnStall   = true,   -- end the run once the distance stops growing
	stallSeconds = 3,
	zoneData     = "",     -- learned "at:spd,at:spd" speed zones; a STRING because
	                       -- UI.config only merges keys the defaults already have,
	                       -- so a table that starts empty would never load back

	autoRoll     = true,
	rollBlocks   = true,   -- Blocks station: blocks, engines, fuel, wheels
	rollWeapons  = true,   -- Weapons station: guns, push bars, launchers
	rollsPerCycle = 2,     -- rolls per station between two runs (snappy, no long idle)
	catBlock     = true,
	catEngine    = true,
	catFuel      = true,
	catWheel     = true,

	autoBuy      = true,   -- buy a rolled part when it improves the car
	holdRare     = true,   -- keep an unaffordable upgrade on display and farm for it
	holdRuns     = 10,     -- ...if it costs at most this many runs of cash

	autoBuild    = true,   -- swap better parts into the car, same cell
	addWeapons   = true,   -- fill free weapon slots with the best owned weapon

	autoSkills   = true,
	skillShare   = 0.6,    -- a skill may cost at most this share of the cash

	autoCodes    = true,
	autoQuests   = true,
	autoDrops    = true,   -- claim Loot Rain / Zeus event crates
	antiAfk      = true,

	-- Hollow Dungeon Event Automations
	autoDungeonJoin     = true,   -- Auto enter dungeon when gate opens / countdown ready
	autoDungeonRun      = true,   -- Dynamic Gate Sensor runner in Hollow Dungeon
	autoDungeonClaim    = true,   -- Auto claim rewards on "RUN OVER" screen
	autoEventMilestones = true,   -- Auto claim event mastery/milestones (Zone 2, 4, 6... 50)
	autoEventQuests     = true,   -- Auto claim event quests (zombies, distance, etc.)
	autoEventShop       = false,  -- Auto buy target item in Event Shop
	eventShopTarget     = "None", -- Target item to auto-buy
}

local STATE = {
	cash = 0, record = 0, plot = "-",
	runs = 0, runCash = 0, lastDist = 0, bestDist = 0, lastRunCash = 0,
	runStart = 0, cashStart = nil, sessionStart = os.clock(),
	snaps = 0, speedAdj = 0, cleanRuns = 0, speedZones = {}, drops = 0,
	rolls = 0, bought = 0, swaps = 0, weaponsAdded = 0, skills = 0, codes = 0,
	hold = {},             -- station -> {id, cost}
	lastRoll = {},         -- station -> id
	topSpeed = 0, fuelTime = 0, support = "-", carParts = 0,
	phase = "idle", note = "-",
}

-------------------------------------------------------------- game handles -----

local Packets      = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Packets"))
local Data         = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Data")
local PartCatalog  = require(Data:WaitForChild("PartCatalog"))
local BuildUtils   = require(ReplicatedStorage.Shared:WaitForChild("Utils"):WaitForChild("BuildUtils"))
local SkillConfig  = require(Data:WaitForChild("SkillConfig"))
local CodesConfig  = require(Data:WaitForChild("CodesConfig"))
local QuestConfig  = require(Data:WaitForChild("QuestConfig"))

local STATIONS = { Blocks = "RollBlocks", Weapons = "RollWeapons" }

local function alive() return _G.__BUILDZOMBIES == generation end

-- Packet callbacks run on the game's side and see a DIFFERENT _G: inside one,
-- _G.__BUILDZOMBIES read nil while the script's own thread read 1, so alive()
-- was false there and the inventory table never filled. Callbacks read this
-- upvalue instead, kept current from the script's own thread.
local live = true
task.spawn(function()
	while live do
		live = alive()
		task.wait(0.5)
	end
end)

local function fmt(n)
	n = tonumber(n) or 0
	local a = math.abs(n)
	if a >= 1e12 then return string.format("%.2fT", n / 1e12) end
	if a >= 1e9 then return string.format("%.2fB", n / 1e9) end
	if a >= 1e6 then return string.format("%.2fM", n / 1e6) end
	if a >= 1e3 then return string.format("%.1fK", n / 1e3) end
	return tostring(math.floor(n + 0.5))
end

local function note(text) STATE.note = text end

-- Exact cash off the server. Falls back to the last good read; the leaderstat is
-- an abbreviated string and is only a last resort.
local function readCash()
	local ok, r = pcall(function() return Packets.GetData:Fire("Cash") end)
	local n = ok and tonumber(r)
	if n then STATE.cash = n return n end
	local ls = plr:FindFirstChild("leaderstats")
	local v = ls and ls:FindFirstChild("💵 Cash")
	if v then
		local s = tostring(v.Value)
		local num, suf = s:match("([%d%.]+)(%a?)")
		local mult = ({ K = 1e3, M = 1e6, B = 1e9, T = 1e12 })[suf or ""] or 1
		if num then STATE.cash = tonumber(num) * mult end
	end
	return STATE.cash
end

local function readRecord()
	local ok, r = pcall(function() return Packets.GetData:Fire("Distance") end)
	local n = ok and tonumber(r)
	if n then STATE.record = n end
	return STATE.record
end

local function humanoid()
	local c = plr.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function myPlot()
	local plots = workspace:FindFirstChild("Game") and workspace.Game:FindFirstChild("Lobby")
		and workspace.Game.Lobby:FindFirstChild("Plots")
	if not plots then return nil end
	for _, p in ipairs(plots:GetChildren()) do
		if p:GetAttribute("OwnerUserId") == plr.UserId then return p end
	end
end

local function myCar()
	local cars = workspace:FindFirstChild("Cars")
	if not cars then return nil end
	for _, m in ipairs(cars:GetChildren()) do
		if m:GetAttribute("OwnerUserId") == plr.UserId then return m end
	end
end

------------------------------------------------------------------ inventory -----

-- InventoryChanged carries the absolute count per part id; RequestInventory makes
-- the server send every id once.
local INV = {}
local invConn = Packets.InventoryChanged.OnClientEvent:Connect(function(id, n)
	if not live then return end
	INV[id] = n
end)
pcall(function() Packets.RequestInventory:Fire() end)

----------------------------------------------------------------- part scores -----

local SCORE_STAT = {
	Engine = "TopSpeed", Fuel = "Capacity", Wheel = "Support", PushBar = "Damage",
	Gun = "DPS", Explosion = "DPS", Laser = "DPS", Beam = "DPS", Poison = "DPS",
	Turbo = "SpeedMult",
}
-- Groups a part competes in. Weapons share the support slots, so they compete
-- with each other on DPS. Turbos also take a slot but need the nitro mechanic,
-- so they are only ever upgraded in place, never added.
local WEAPON_CATS = { Gun = true, Explosion = true, Laser = true, Beam = true, Poison = true, Boost = true }
local SWAPPABLE = { Engine = true, Fuel = true, Wheel = true, PushBar = true, Block = true,
	Weapon = true, Turbo = true }

local function def(id) return PartCatalog.Parts[id] end

local function group(id)
	local d = def(id)
	if not d then return nil end
	if WEAPON_CATS[d.Category] then return "Weapon" end
	return d.Category
end

local function score(id)
	local d = def(id)
	if not d then return 0 end
	local base
	if d.Category == "Block" then
		base = d.HP or 0
	else
		local st = SCORE_STAT[d.Category]
		base = (st and d.Stats and d.Stats[st]) or 0
	end
	return base + (d.HP or 0) * 1e-4
end

local function displayName(id)
	local d = def(id)
	local ok, name = pcall(function() return PartCatalog.DisplayName(id) end)
	return (ok and type(name) == "string" and name) or (d and d.Name) or id
end

--------------------------------------------------------------------- build -----

local function readBuild()
	local plot = myPlot()
	local grid = {}
	if not plot or not plot:FindFirstChild("Parts") then return grid, plot end
	for _, m in ipairs(plot.Parts:GetChildren()) do
		local id = m:GetAttribute("PartId")
		if id then grid[m.Name] = { Id = id, R = m:GetAttribute("R") or 0, T = m:GetAttribute("T") or 0 } end
	end
	return grid, plot
end

local function supportBudget()
	local ok, n = pcall(function()
		return math.min(BuildUtils.GetSupportBudget(BuildUtils.BonusSlotsOf(plr)), BuildUtils.MAX_SUPPORT_PARTS)
	end)
	return ok and n or 1
end

local function aggregates(grid)
	local ok, agg = pcall(BuildUtils.ComputeAggregates, grid)
	return ok and agg or nil
end

-- Weakest placed score per group, plus how many of the group are placed.
local function placedByGroup(grid)
	local out = {}
	for key, cell in pairs(grid) do
		local g = group(cell.Id)
		if g then
			local s = score(cell.Id)
			local e = out[g]
			if not e then e = { min = s, n = 0, cells = {} } out[g] = e end
			if s < e.min then e.min = s end
			e.n = e.n + 1
			table.insert(e.cells, key)
		end
	end
	return out
end

-- Best part of a group sitting unused in the inventory.
local function bestSpare(g, above)
	local best, bestScore = nil, above or -math.huge
	for id, n in pairs(INV) do
		if (n or 0) > 0 and group(id) == g then
			local s = score(id)
			if s > bestScore then best, bestScore = id, s end
		end
	end
	return best, bestScore
end

local function partAt(plot, key)
	local m = plot and plot:FindFirstChild("Parts") and plot.Parts:FindFirstChild(key)
	return m and m:GetAttribute("PartId")
end

local function ensureOnFoot()
	local car = myCar()
	local hum = humanoid()
	if car or (hum and hum.SeatPart) then
		pcall(function() Packets.DespawnCar:Fire() end)
		for _ = 1, 20 do
			task.wait(0.2)
			local h = humanoid()
			if not myCar() and not (h and h.SeatPart) then break end
		end
		task.wait(0.5)
	end
end

-- Swap the best spare part into the weakest cell of its group, one cell at a
-- time. The removed part goes back to the inventory, so the loop converges.
local function upgradeInPlace()
	local did = 0
	for _ = 1, 30 do
		if not alive() then break end
		local grid, plot = readBuild()
		if not plot then break end
		local target, targetId
		local bestGain = 0
		for key, cell in pairs(grid) do
			local g = group(cell.Id)
			if g and SWAPPABLE[g] then
				local cur = score(cell.Id)
				local spare, s = bestSpare(g, cur)
				if spare and s - cur > bestGain then
					bestGain = s - cur
					target, targetId = key, spare
				end
			end
		end
		if not target then break end
		local cell = grid[target]
		local x, y, z = BuildUtils.ParseKey(target)
		ensureOnFoot()
		Packets.RemovePart:Fire(x, y, z)
		task.wait(0.45)
		Packets.PlacePart:Fire(targetId, x, y, z, cell.R or 0, cell.T or 0)
		task.wait(0.8)
		if partAt(plot, target) == targetId then
			did = did + 1
			STATE.swaps = STATE.swaps + 1
			note(string.format("swapped %s -> %s", displayName(cell.Id), displayName(targetId)))
		else
			-- Put the original back so a rejected swap never leaves a hole.
			if not partAt(plot, target) then
				Packets.PlacePart:Fire(cell.Id, x, y, z, cell.R or 0, cell.T or 0)
				task.wait(0.6)
			end
			note("swap refused: " .. displayName(targetId))
			break
		end
	end
	return did
end

local NEIGH = {}
for dx = -1, 1 do for dy = -1, 1 do for dz = -1, 1 do
	if not (dx == 0 and dy == 0 and dz == 0) then table.insert(NEIGH, Vector3.new(dx, dy, dz)) end
end end end

-- A free cell for a new weapon: touching the car, above the ground, preferring a
-- cell that sits ON a part and is high up. CanPlace is the game's own rule.
local function freeCellFor(grid, plot, id)
	local dims = plot:GetAttribute("GridDims")
	local bonus = BuildUtils.BonusSlotsOf(plr)
	local more = plr:GetAttribute("TotalMorePlacement")
	local okSet, connected = pcall(BuildUtils.GetConnectedSet, grid)
	if not okSet then connected = grid end
	local best, bestScore
	for key in pairs(connected) do
		local x, y, z = BuildUtils.ParseKey(key)
		for _, o in ipairs(NEIGH) do
			local cx, cy, cz = x + o.X, y + o.Y, z + o.Z
			if cy >= 1 then
				local ck = BuildUtils.Key(cx, cy, cz)
				if not grid[ck] then
					local ok, can = pcall(BuildUtils.CanPlace, grid, id, cx, cy, cz, dims, bonus, false, more)
					if ok and can then
						local s = cy * 2 + (grid[BuildUtils.Key(cx, cy - 1, cz)] and 10 or 0)
						if not bestScore or s > bestScore then best, bestScore = { cx, cy, cz }, s end
					end
				end
			end
		end
	end
	return best
end

local function addWeapons()
	local did = 0
	for _ = 1, 12 do
		if not alive() then break end
		local grid, plot = readBuild()
		if not plot then break end
		local used = BuildUtils.CountSupportParts(grid)
		if used >= supportBudget() then break end
		local id = bestSpare("Weapon")
		if not id then break end
		local cell = freeCellFor(grid, plot, id)
		if not cell then note("no free cell for " .. displayName(id)) break end
		ensureOnFoot()
		Packets.PlacePart:Fire(id, cell[1], cell[2], cell[3], 0, 0)
		task.wait(0.8)
		if partAt(plot, BuildUtils.Key(cell[1], cell[2], cell[3])) == id then
			did = did + 1
			STATE.weaponsAdded = STATE.weaponsAdded + 1
			note("mounted " .. displayName(id))
		else
			note("mount refused: " .. displayName(id))
			break
		end
	end
	return did
end

local function refreshCarStats()
	local grid = readBuild()
	local agg = aggregates(grid)
	if agg then
		STATE.topSpeed = agg.TopSpeed or 0
		STATE.fuelTime = agg.FuelTime or 0
		STATE.carParts = agg.PartCount or 0
	end
	STATE.support = string.format("%d / %d", BuildUtils.CountSupportParts(grid), supportBudget())
end

local function doBuild()
	STATE.phase = "building"
	local n = 0
	if CONFIG.autoBuild then n = n + upgradeInPlace() end
	if CONFIG.addWeapons then n = n + addWeapons() end
	refreshCarStats()
	return n
end

---------------------------------------------------------------------- roll -----

-- Is this rolled part worth buying for the car as it stands?
local function wanted(id)
	local d = def(id)
	if not d then return false end
	local g = group(id)
	if not g or not SWAPPABLE[g] then return false end
	local grid = readBuild()
	local placed = placedByGroup(grid)
	local s = score(id)
	-- An unused spare already as good as this one makes it pointless.
	local spare, spareScore = bestSpare(g)
	if g == "Weapon" then
		local used = BuildUtils.CountSupportParts(grid)
		if used < supportBudget() and not spare then return true, "free weapon slot" end
		local e = placed.Weapon
		if e and s > e.min and not (spare and spareScore >= s) then return true, "stronger weapon" end
		return false
	end
	local e = placed[g]
	if not e then return false end
	if s > e.min and not (spare and spareScore >= s) then return true, "upgrade " .. g end
	return false
end

local function categoriesString()
	local cats = {}
	if CONFIG.catBlock then table.insert(cats, "Block") end
	if CONFIG.catEngine then table.insert(cats, "Engine") end
	if CONFIG.catFuel then table.insert(cats, "Fuel") end
	if CONFIG.catWheel then table.insert(cats, "Wheel") end
	if #cats == 0 then cats = { "Engine", "Fuel" } end
	return table.concat(cats, ",")
end

local function applyCategories()
	local want = categoriesString()
	if plr:GetAttribute("RollCategories") ~= want then
		pcall(function() Packets.SetRollCategories:Fire(want) end)
	end
end

local function walkTo(pos, radius, timeout)
	local hum = humanoid()
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if not hum or not root then return false end
	local t0 = os.clock()
	local lastIssue = 0
	while alive() and os.clock() - t0 < (timeout or 10) do
		if (root.Position - pos).Magnitude <= (radius or 4) then return true end
		-- After DespawnCar the humanoid can stay Sit=true with no seat, and
		-- MoveTo does not move a sitting humanoid ("could not reach RollBlocks").
		if hum.Sit and not hum.SeatPart then
			hum.Sit = false
			hum.Jump = true
		end
		if os.clock() - lastIssue > 1.5 then
			hum:MoveTo(pos)
			lastIssue = os.clock()
		end
		task.wait(0.15)
	end
	return (root.Position - pos).Magnitude <= (radius or 4)
end

local function stationFolder(station)
	local plot = myPlot()
	return plot and plot:FindFirstChild("Rolls") and plot.Rolls:FindFirstChild(station)
end

local function norm(s)
	s = tostring(s or ""):gsub("<[^>]->", ""):gsub("^x%d+%s*", "")
	return (s:lower():gsub("[^%a%d]", ""))
end

local function editDistance(a, b)
	if math.abs(#a - #b) > 3 then return 99 end
	local prev = {}
	for j = 0, #b do prev[j] = j end
	for i = 1, #a do
		local cur = { [0] = i }
		for j = 1, #b do
			local cost = (a:sub(i, i) == b:sub(j, j)) and 0 or 1
			cur[j] = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
		end
		prev = cur
	end
	return prev[#b]
end

-- The label is not the catalog name verbatim: blocks read "x5 Carbon Fiber
-- Slab", and Double Barrels is displayed as "Double arrels". Compare loosely.
local function showing(st, id)
	local lbl = st:FindFirstChild("Info") and st.Info:FindFirstChild("ItemName")
	if not lbl or lbl.Text == "???" then return false end
	local a, b = norm(lbl.Text), norm(displayName(id))
	return a == b or a:find(b, 1, true) ~= nil or b:find(a, 1, true) ~= nil or editDistance(a, b) <= 2
end

local function buyShown(st, id)
	local prompt = st:FindFirstChild("ItemPlace") and st.ItemPlace:FindFirstChild("Attachment")
		and st.ItemPlace.Attachment:FindFirstChild("BuyPrompt")
	if not prompt then return false end
	-- The prompt reaches 5 studs; the pedestal itself cannot be walked closer than
	-- ~4.4, so a 4.3 radius burned the whole walk timeout on every purchase.
	local itemPos = st.ItemPlace:IsA("BasePart") and st.ItemPlace.Position or st.ItemPlace:GetPivot().Position
	walkTo(itemPos, 4.8, 3)
	-- The prompt only switches on once the spin animation finishes
	local t0 = os.clock()
	while os.clock() - t0 < 3 and not (prompt.Enabled and showing(st, id)) do task.wait(0.08) end
	if not (prompt.Enabled and showing(st, id)) then return false end
	local d = def(id)
	local cost = d and d.Cost or 0
	local before = INV[id] or 0
	local cashBefore = readCash()
	fireproximityprompt(prompt)
	-- Snappy inventory & cash verification
	local ok = false
	for i = 1, 10 do
		task.wait(0.1)
		if (INV[id] or 0) > before then ok = true break end
		if cost > 0 then
			local drop = cashBefore - readCash()
			if drop >= cost * 0.75 and drop <= cost * 1.25 then ok = true break end
		end
	end
	if ok then
		STATE.bought = STATE.bought + 1
		note(string.format("bought %s for %s", displayName(id), fmt(cashBefore - readCash())))
	end
	return ok
end

-- The game asks "skip this Legendary item?" before a roll replaces a rare part,
-- and an answer sent at once jammed the station: every later roll was ignored
-- with no packet back (the dialog runs a 3s RollCooldown first). The question
-- is a plain player setting (SettingsConfig: RollConfirmation, "Off" is valid),
-- so it is switched off and holding is done by leaving the station alone.
local function applySettings()
	pcall(function()
		local s = Packets.LoadSettings:Fire()
		if type(s) ~= "table" then s = {} end
		if s.RollConfirmation ~= "Off" then
			s.RollConfirmation = "Off"
			Packets.SaveSettings:Fire(s)
		end
	end)
end
task.spawn(applySettings)

-- Fallback if the setting ever comes back: answer only after the cooldown.
local confirmConn = Packets.RollConfirmation.OnClientEvent:Connect(function(_, station, id, token)
	if not live then return end
	local hold = STATE.hold[station]
	local keep = hold and hold.id == id
	task.delay(3.5, function()
		pcall(function() Packets.ConfirmRollSkip:Fire(token, not keep) end)
	end)
end)

-- Event drops. Loot Rain (every hour at minute 20 for 5 min: cash 50-500,
-- boosts, parts, weapons) and Zeus strikes drop crates that the CLIENT claims:
-- the game's own code checks the touch locally and then sends
-- LiveEventClientSignal{eventName, action = "claimDrop", args = {id}}. The
-- crate is announced by LiveEventSignal (action "crate" / "strike", with id and
-- fall time), so every one is claimed after it lands, wherever the car is.
-- Fuel Surge cans need nothing: the server credits them to the car itself
-- (measured: "fuelCan" signals with our userId while parked on the plot).
local dropSeen = {}
local dropConn = Packets.LiveEventSignal.OnClientEvent:Connect(function(msg)
	if not live or not CONFIG.autoDrops or type(msg) ~= "table" then return end
	local ev, act = msg.eventName, msg.action
	if not ((ev == "lootRain" and act == "crate") or (ev == "zeusAbuse" and act == "strike")) then return end
	for _, a in ipairs(type(msg.args) == "table" and msg.args or {}) do
		if type(a) == "table" and type(a.id) == "number" and not dropSeen[ev .. a.id] then
			local id = a.id
			dropSeen[ev .. id] = true
			task.delay((tonumber(a.fall) or 1.5) + 0.4 + math.random() * 0.8, function()
				if not live then return end
				pcall(function()
					Packets.LiveEventClientSignal:Fire({ eventName = ev, action = "claimDrop", args = { id } })
				end)
				STATE.drops = STATE.drops + 1
			end)
		end
	end
end)

local function rollStation(station, manual)
	local st = stationFolder(station)
	if not st or not st:FindFirstChild("Roll") then return end

	-- A held upgrade blocks the station until it is affordable or gone.
	local hold = STATE.hold[station]
	if hold then
		if not showing(st, hold.id) then
			STATE.hold[station] = nil
		elseif readCash() >= hold.cost then
			ensureOnFoot()
			if buyShown(st, hold.id) then STATE.hold[station] = nil end
			return
		else
			return
		end
	end

	ensureOnFoot()
	if station == STATIONS.Blocks then applyCategories() end
	if not walkTo(st.Roll.Position, 4, 10) then note("could not reach " .. station) return end

	local result
	local conn = Packets.RollSpin.OnClientEvent:Connect(function(_, stName, list)
		if stName == station and type(list) == "table" then result = list[#list] end
	end)
	local misses = 0
	for _ = 1, math.max(1, CONFIG.rollsPerCycle) do
		if not (alive() and (manual or (CONFIG.auto and CONFIG.autoRoll))) then break end
		result = nil
		local t0 = os.clock()
		fireproximityprompt(st.Roll.ProximityPrompt)
		repeat task.wait(0.05) until result or os.clock() - t0 > 2.5
		if not result then
			misses = misses + 1
			if misses >= 2 then note(station .. " is not answering, skipped") break end
		else
			misses = 0
		end
		if result then
			STATE.rolls = STATE.rolls + 1
			STATE.lastRoll[station] = result
			local want, why = wanted(result)
			if want and CONFIG.autoBuy then
				local d = def(result)
				local cost = d and d.Cost or math.huge
				task.wait(0.2)
				if readCash() >= cost then
					buyShown(st, result)
					walkTo(st.Roll.Position, 4, 3)
				elseif CONFIG.holdRare and cost <= STATE.cash + math.max(STATE.lastRunCash, 100) * CONFIG.holdRuns then
					STATE.hold[station] = { id = result, cost = cost }
					note(string.format("holding %s (%s) - %s", displayName(result), fmt(cost), why or ""))
					break
				end
			end
		end
		task.wait(0.5)
	end
	conn:Disconnect()
end

local function doRolls(manual)
	STATE.phase = "rolling"
	if CONFIG.rollBlocks then rollStation(STATIONS.Blocks, manual) end
	if CONFIG.rollWeapons then rollStation(STATIONS.Weapons, manual) end
end

---------------------------------------------------------------------- run -----

local function targetSpeed(serverTop)
	local s = math.max(40, CONFIG.speed + (CONFIG.adaptive and STATE.speedAdj or 0))
	-- A car that is legitimately faster than the slider keeps its own speed.
	return math.max(s, serverTop or 0)
end

local BIND = "ThawornBKZ" .. generation

-- Obstacles. Every good run used to end at exactly 2676 studs: a rock pile
-- ~16 studs tall stands on the road there and the car wedged itself into it.
-- Steering around such piles (lane planning over raycasts) was tried and made
-- runs SHORTER - the lane changes drove into zombie packs and terrace edges. So
-- the car keeps its own straight line and whatever a box sweep finds in front
-- of the bumper, above ground level, has its collision switched off locally.
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true -- already-ghosted parts drop out by themselves

local function refreshRayFilter()
	local list = {}
	for _, name in ipairs({ "Cars", "ClientZombies", "ClientBosses", "ClientEffects", "Vfx" }) do
		local f = workspace:FindFirstChild(name)
		if f then table.insert(list, f) end
	end
	if plr.Character then table.insert(list, plr.Character) end
	rayParams.FilterDescendantsInstances = list
end

-- The sweep: a car-wide box starting 4 studs above the ground under the car,
-- pushed 45 studs forward. The ground and anything the wheels roll over stay
-- solid; every part it touches is made non-collidable (locally - nobody else
-- sees it) and remembered so it can be restored when the run ends.
local ghosted = {}

-- World-space extents of a (possibly rotated) part.
local function extents(part)
	local cf, s = part.CFrame, part.Size
	local function ext(v)
		return math.abs(cf.RightVector:Dot(v)) * s.X / 2 + math.abs(cf.UpVector:Dot(v)) * s.Y / 2
			+ math.abs(cf.LookVector:Dot(v)) * s.Z / 2
	end
	return ext(Vector3.xAxis), ext(Vector3.yAxis), ext(Vector3.zAxis)
end

-- ==================== Full Obstacle Ghosting Engine ====================
-- Rule: ALL obstacles (rocks, walls, fences, pillars, barricades, other cars)
-- pass through completely EXCEPT Zombies! Zombies stay solid to crush & earn cash.
-- Road slabs, ramps, and terrain below wheels are strictly preserved so car never drops.

-- ==================== High-Precision Obstacle Removal Engine ====================
-- Rule: ALL obstacles (rocks, walls, fences, pillars, barricades, other cars)
-- are ghosted / deleted EXCEPT Zombies! Zombies stay solid to crush & earn cash.
-- Road slabs, ramps, and driving ground under wheels are strictly preserved.

local function isZombie(p)
	if not p or not p.Parent then return false end
	local m = p:FindFirstAncestorOfClass("Model")
	if m then
		local mn = m.Name:lower()
		if mn:find("zombie") or mn:find("boss") or mn:find("undead") or mn:find("mutant") then return true end
		local mp = m.Parent and m.Parent.Name or ""
		if mp == "ClientZombies" or mp == "ClientBosses" or mp == "Zombies" or mp == "Bosses" then
			return true
		end
		if m:FindFirstChildOfClass("Humanoid") and m ~= plr.Character and not Players:GetPlayerFromCharacter(m) then
			return true
		end
	end
	local pn = p.Parent and p.Parent.Name or ""
	if pn == "ClientZombies" or pn == "ClientBosses" or pn == "Zombies" or pn == "Bosses" then
		return true
	end
	return false
end

local activeGroundParts = {}

local function isRoadOrFloor(part, groundY)
	if not part or not part:IsA("BasePart") then return false end
	if activeGroundParts[part] then return true end
	if part:IsA("Terrain") then return true end

	local pName = part.Name:lower()

	-- Live DarkDex DataModel Match:
	-- StartStage uses Model 'RoadGround' and Parts 'RoadGround'
	-- Stage_1 uses Model 'Geometry' and Parts 'Batch_114', 'Batch_115', etc.
	if pName:find("roadground") or pName:find("batch_") or pName:find("geometry") then
		return true
	end
	if part:FindFirstAncestor("Geometry") or part:FindFirstAncestor("RoadGround") then
		return true
	end

	local hx, hy, hz = extents(part)
	local wHoriz = math.min(hx, hz) * 2
	local lHoriz = math.max(hx, hz) * 2

	-- 1. Pure road keywords on part name
	local isPureRoad = pName:find("road") or pName:find("floor") or pName:find("track") 
		or pName:find("runway") or pName:find("ground") or pName:find("ramp") 
		or pName:find("street") or pName:find("start") or pName:find("exit")
		or pName:find("entrance") or pName:find("driveway") or pName:find("plot")
		or pName:find("bridge") or pName:find("path") or pName:find("checkered")
		or pName:find("finish") or pName:find("baseplate") or pName:find("terrain")
		or pName:find("grass") or pName:find("highway") or pName:find("surface")
		or pName:find("lane") or pName:find("asphalt") or pName:find("pavement")
		or pName:find("slab") or pName:find("tile") or pName:find("cross")

	if isPureRoad then
		if not pName:find("barricade") and not pName:find("barrier") and not pName:find("sawhorse") and not pName:find("jersey") and not pName:find("blocker") then
			return true
		end
	end

	-- 2. Ancestor indicates road, street, highway, ramp, track, bridge, geometry
	local parent = part.Parent
	local parentName = parent and parent.Name:lower() or ""
	local m = part:FindFirstAncestorOfClass("Model")
	local mName = m and m.Name:lower() or ""
	local ancestorName = parentName .. " " .. mName
	if ancestorName:find("road") or ancestorName:find("track") or ancestorName:find("floor")
		or ancestorName:find("ramp") or ancestorName:find("bridge") or ancestorName:find("plot")
		or ancestorName:find("driveway") or ancestorName:find("exit") or ancestorName:find("ground")
		or ancestorName:find("street") or ancestorName:find("highway") or ancestorName:find("asphalt")
		or ancestorName:find("geometry") or ancestorName:find("roadground") then
		if wHoriz >= 6 or lHoriz >= 12 then
			return true
		end
	end

	-- 3. Any Large Driving Surface / Highway Slab in World Space (Width >= 8, Length >= 14)
	if (wHoriz >= 8 and lHoriz >= 14) or (lHoriz >= 20 and hy <= 3.0) then
		if math.abs(part.CFrame.UpVector.Y) > 0.20 then
			return true
		end
	end

	-- 4. Driving surface directly beneath wheels
	if groundY and (part.Position.Y + hy <= groundY + 1.5) then
		if wHoriz >= 6 or lHoriz >= 10 then
			return true
		end
	end

	return false
end

local function isExplicitObstacle(part)
	if not part or not part:IsA("BasePart") then return false end
	local pName = part.Name:lower()

	-- Live DarkDex Geometry Immunity: RoadGround, Geometry, Batch_ are NEVER obstacles!
	if pName:find("roadground") or pName:find("batch_") or pName:find("geometry") then
		return false
	end
	if part:FindFirstAncestor("Geometry") or part:FindFirstAncestor("RoadGround") then
		return false
	end

	local hx, hy, hz = extents(part)
	local wHoriz = math.min(hx, hz) * 2
	local lHoriz = math.max(hx, hz) * 2

	-- Wide road slabs (width >= 8, length >= 14, or flat slab >= 20) are NEVER obstacles!
	if (wHoriz >= 8 and lHoriz >= 14) or (lHoriz >= 20 and hy <= 3.0) then
		return false
	end

	-- If named after road, ramp, floor, bridge, street, exit, driveway, asphalt -> NEVER an obstacle!
	if pName:find("road") or pName:find("floor") or pName:find("ramp") 
		or pName:find("track") or pName:find("bridge") or pName:find("exit")
		or pName:find("entrance") or pName:find("street") or pName:find("highway")
		or pName:find("lane") or pName:find("ground") or pName:find("driveway")
		or pName:find("path") or pName:find("surface") or pName:find("asphalt") then
		return false
	end

	-- 1. Hazard keywords on the part itself (Note: never treat raw "concrete" as hazard; roads are concrete!)
	local isPartHazard = pName:find("barricade") or pName:find("barrier") 
		or pName:find("jersey") or pName:find("sawhorse") or pName:find("detour")
		or pName:find("roadblock") or pName:find("blocker") or pName:find("traffic_cone")
		or pName:find("cone") or pName:find("rock") or pName:find("stone")
		or pName:find("boulder") or pName:find("rubble") or pName:find("debris")
		or pName:find("spike") or pName:find("crane") or pName:find("scaffold")
		or pName:find("barrel") or pName:find("crate") or pName:find("tree")
		or pName:find("log") or pName:find("wreck") or pName:find("trash")
		or pName:find("hazard") or pName:find("obstacle")
		or pName:find("concrete_barrier") or pName:find("concrete_divider") or pName:find("concrete_block")

	if isPartHazard then
		return true
	end

	-- 2. Hazard keywords on the parent Model (must be narrow obstacle size)
	local m = part:FindFirstAncestorOfClass("Model")
	local mName = m and m.Name:lower() or ""
	local pParentName = part.Parent and part.Parent.Name:lower() or ""
	local modelCheck = mName .. " " .. pParentName
	local isModelHazard = modelCheck:find("barricade") or modelCheck:find("barrier")
		or modelCheck:find("jersey") or modelCheck:find("sawhorse") or modelCheck:find("roadblock")
		or modelCheck:find("rock") or modelCheck:find("boulder") or modelCheck:find("debris")
		or modelCheck:find("crane") or modelCheck:find("scaffold") or modelCheck:find("obstacle")
		or modelCheck:find("construction")

	if isModelHazard then
		if wHoriz <= 10 then
			return true
		end
	end

	-- 3. Blue pond water detection (Pond in the middle of road at ~952)
	if part.Color.B > 0.6 and part.Color.B > (part.Color.R + 0.15) and part.Color.B > (part.Color.G + 0.15) then
		if not pName:find("road") and not pName:find("floor") then
			return true
		end
	end

	return false
end

local function isObstacle(p, groundY)
	if not p or not p:IsA("BasePart") then return false end
	if not p.Parent then return false end
	if isZombie(p) then return false end

	-- Exclude local player character
	if plr.Character and p:IsDescendantOf(plr.Character) then return false end

	-- Exclude local player vehicle
	local car = myCar()
	if car and p:IsDescendantOf(car) then return false end

	-- Exclude plot floor / baseplate / workshop
	local plot = myPlot()
	if plot then
		if p == plot or p:IsDescendantOf(plot) or p.Name:lower():find("base") or p.Name:lower():find("grid") then
			return false
		end
	end

	-- 1. ABSOLUTE ROAD IMMUNITY: Confirmed road, floor, ramp, plot, or exit: NEVER DELETE / GHOST!
	if isRoadOrFloor(p, groundY) then
		return false
	end

	-- Hollow Dungeon Portal Immunity: Keep portal visible and solid for trigger, but ghost posts
	if p:FindFirstAncestor("HollowPortals") then
		pcall(function()
			if p.Name ~= "Trigger" and p.CanCollide then
				p.CanCollide = false
			end
		end)
		return false
	end

	-- 2. Explicit obstacle hazard check (Rocks, Barricades, Cranes, Construction Props, Pond)
	if isExplicitObstacle(p) then
		return true
	end

	return false
end

local originalCFrames = {}
local originalTransparency = {}
local ghostConnections = {}

local function ghostPart(p)
	if not p or not p:IsA("BasePart") then return end
	if not p.Parent then return end

	-- Fail-safe: NEVER ghost RoadGround, Geometry, Batch_ or HollowPortals!
	local pn = p.Name:lower()
	if pn:find("roadground") or pn:find("batch_") or pn:find("geometry") then
		return
	end
	if p:FindFirstAncestor("Geometry") or p:FindFirstAncestor("RoadGround") or p:FindFirstAncestor("HollowPortals") then
		return
	end

	local hx, hy, hz = extents(p)
	local wHoriz = math.min(hx, hz) * 2
	local lHoriz = math.max(hx, hz) * 2
	if (wHoriz >= 8 and lHoriz >= 14) or (lHoriz >= 20 and hy <= 3.0) then
		return
	end

	if not originalCFrames[p] then
		originalCFrames[p] = p.CFrame
		originalTransparency[p] = p.Transparency
	end

	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	ghosted[p] = true
	STATE.ghosted = (STATE.ghosted or 0) + 1

	if CONFIG.deleteObstacles then
		pcall(function()
			p.Transparency = 1
			-- Lift +300 Y into the sky
			local orig = originalCFrames[p] or p.CFrame
			p.CFrame = orig + Vector3.new(0, 300, 0)
		end)
	else
		pcall(function()
			if p.Transparency < 0.5 then
				p.Transparency = 0.7
			end
		end)
	end

	-- Continuous lock: If server replication or game scripts try to reset CanCollide or CFrame:
	if not ghostConnections[p] then
		local conns = {}
		conns[1] = p:GetPropertyChangedSignal("CanCollide"):Connect(function()
			if p.CanCollide and ghosted[p] then
				p.CanCollide = false
				p.CanTouch = false
				p.CanQuery = false
			end
		end)
		if CONFIG.deleteObstacles then
			conns[2] = p:GetPropertyChangedSignal("CFrame"):Connect(function()
				if ghosted[p] and originalCFrames[p] then
					local skyCF = originalCFrames[p] + Vector3.new(0, 300, 0)
					if (p.Position - skyCF.Position).Magnitude > 5 then
						pcall(function()
							p.CFrame = skyCF
							p.Transparency = 1
							p.CanCollide = false
						end)
					end
				end
			end)
		end
		ghostConnections[p] = conns
	end
end

local function ghostAround(pp, axis, groundY)
	if not CONFIG.ghostObstacles then return end
	local myCarModel = myCar()
	local flatAxis = Vector3.new(axis.X, 0, axis.Z).Unit
	local refGround = groundY or (pp.Position.Y - 2.5)

	-- Elevate scan box strictly ABOVE the road surface:
	-- Box height 12 studs; bottom sits at refGround + 1.2 studs (completely clears road!)
	local boxH = 12
	local centerY = refGround + 1.2 + (boxH / 2)
	local center = Vector3.new(pp.Position.X, centerY, pp.Position.Z) + flatAxis * 38
	local box = CFrame.lookAt(center, center + flatAxis)

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local excludes = {}
	if plr.Character then table.insert(excludes, plr.Character) end
	if myCarModel then table.insert(excludes, myCarModel) end
	params.FilterDescendantsInstances = excludes

	for _, p in ipairs(workspace:GetPartBoundsInBox(box, Vector3.new(34, boxH, 75), params)) do
		if isObstacle(p, refGround) then
			ghostPart(p)
		end
	end
end

local function clearAllStageObstacles()
	local count = 0
	local stages = (workspace:FindFirstChild("Game") and workspace.Game:FindFirstChild("Stages")) 
		or workspace:FindFirstChild("Stages") 
		or workspace
	for _, p in ipairs(stages:GetDescendants()) do
		if p:IsA("BasePart") and isExplicitObstacle(p) and not isRoadOrFloor(p) and not isZombie(p) then
			ghostPart(p)
			count = count + 1
		end
	end
	return count
end

local function restoreGhosts()
	for p, conns in pairs(ghostConnections) do
		for _, c in ipairs(conns) do
			pcall(function() c:Disconnect() end)
		end
	end
	table.clear(ghostConnections)

	for part in pairs(ghosted) do
		pcall(function()
			part.CanCollide = true
			part.CanTouch = true
			part.CanQuery = true
			if originalCFrames[part] then
				part.CFrame = originalCFrames[part]
			end
			if originalTransparency[part] then
				part.Transparency = originalTransparency[part]
			end
		end)
	end
	table.clear(ghosted)
	table.clear(originalCFrames)
	table.clear(originalTransparency)
	table.clear(activeGroundParts)
end

-- Continuous Obstacle Removal & Ghosting Background Worker (12.5 Hz)
task.spawn(function()
	while alive() do
		if CONFIG.ghostObstacles then
			pcall(function()
				local car = myCar()
				if car and car.PrimaryPart then
					local pp = car.PrimaryPart
					local axis = car:GetAttribute("RunAxis") or pp.CFrame.LookVector
					axis = Vector3.new(axis.X, 0, axis.Z)
					axis = axis.Magnitude > 0 and axis.Unit or Vector3.new(1, 0, 0)

					local down = workspace:Raycast(pp.Position + Vector3.new(0, 2, 0), Vector3.new(0, -35, 0), rayParams)
					local groundY = down and down.Position.Y or (pp.Position.Y - 2.5)
					if down and down.Instance then activeGroundParts[down.Instance] = true end

					local f1 = workspace:Raycast(pp.Position + axis * 30 + Vector3.new(0, 8, 0), Vector3.new(0, -45, 0), rayParams)
					if f1 and f1.Instance then activeGroundParts[f1.Instance] = true end
					local f2 = workspace:Raycast(pp.Position + axis * 65 + Vector3.new(0, 12, 0), Vector3.new(0, -55, 0), rayParams)
					if f2 and f2.Instance then activeGroundParts[f2.Instance] = true end

					-- Safety Auto-Restore: Un-ghost any part that is confirmed to be road or floor
					for p in pairs(ghosted) do
						if isRoadOrFloor(p, groundY) then
							pcall(function()
								p.CanCollide = true
								p.CanTouch = true
								p.CanQuery = true
								if originalCFrames[p] then p.CFrame = originalCFrames[p] end
								if originalTransparency[p] then p.Transparency = originalTransparency[p] end
								if ghostConnections[p] then
									for _, c in ipairs(ghostConnections[p]) do c:Disconnect() end
									ghostConnections[p] = nil
								end
								ghosted[p] = nil
							end)
						end
					end

					ghostAround(pp, axis, groundY)
				end
			end)
		end
		task.wait(0.08)
	end
end)

-- Workspace / Stages Stream-In & Respawn Listener
local stageDescConn
pcall(function()
	local stages = (workspace:FindFirstChild("Game") and workspace.Game:FindFirstChild("Stages")) 
		or workspace:FindFirstChild("Stages") 
		or workspace
	stageDescConn = stages.DescendantAdded:Connect(function(desc)
		if not CONFIG.ghostObstacles then return end
		if desc:IsA("BasePart") then
			task.defer(function()
				if not desc.Parent then return end
				local car = myCar()
				local pp = car and car.PrimaryPart
				if pp then
					local dist = (desc.Position - pp.Position).Magnitude
					if dist <= 120 and isObstacle(desc) then
						ghostPart(desc)
					end
				end
			end)
		end
	end)
end)

-- Center detection: Finds road center line Z from Stage geometry or Lobby
local function getRoadCenterZ()
	local gameF = workspace:FindFirstChild("Game")
	local stagesF = gameF and gameF:FindFirstChild("Stages")
	if stagesF then
		for _, name in ipairs({ "StartStage", "Stage_1", "Stage_0", "Start", "StartRamp" }) do
			local s = stagesF:FindFirstChild(name)
			if s then
				-- 1. Check for RoadGround (seen in StartStage screenshot!)
				local rg = s:FindFirstChild("RoadGround")
				if rg then
					if rg:IsA("BasePart") then return rg.Position.Z, true end
					if rg:IsA("Model") then
						local pcf = rg:GetPivot()
						if pcf and pcf.Position then return pcf.Position.Z, true end
					end
					for _, p in ipairs(rg:GetChildren()) do
						if p:IsA("BasePart") then return p.Position.Z, true end
					end
				end
				-- 2. Check for Geometry (seen in Stage_1 screenshot!)
				local geom = s:FindFirstChild("Geometry")
				if geom then
					if geom:IsA("Model") then
						local pcf = geom:GetPivot()
						if pcf and pcf.Position then return pcf.Position.Z, true end
					end
					for _, p in ipairs(geom:GetChildren()) do
						if p:IsA("BasePart") then
							local hx, hy, hz = extents(p)
							if math.max(hx, hz) * 2 > 20 then
								return p.Position.Z, true
							end
						end
					end
				end
				-- 3. Check descendants
				for _, p in ipairs(s:GetDescendants()) do
					if p:IsA("BasePart") then
						local pn = p.Name:lower()
						if (pn:find("road") or pn:find("floor") or pn:find("batch_") or pn:find("geometry") or pn:find("slab")) and math.max(p.Size.X, p.Size.Z) > 25 then
							return p.Position.Z, true
						end
					end
				end
			end
		end
		for _, s in ipairs(stagesF:GetChildren()) do
			local rg = s:FindFirstChild("RoadGround")
			if rg then
				if rg:IsA("BasePart") then return rg.Position.Z, true end
				if rg:IsA("Model") then
					local pcf = rg:GetPivot()
					if pcf and pcf.Position then return pcf.Position.Z, true end
				end
				for _, p in ipairs(rg:GetChildren()) do
					if p:IsA("BasePart") then return p.Position.Z, true end
				end
			end
			local geom = s:FindFirstChild("Geometry")
			if geom then
				if geom:IsA("Model") then
					local pcf = geom:GetPivot()
					if pcf and pcf.Position then return pcf.Position.Z, true end
				end
				for _, p in ipairs(geom:GetChildren()) do
					if p:IsA("BasePart") then return p.Position.Z, true end
				end
			end
			for _, p in ipairs(s:GetDescendants()) do
				if p:IsA("BasePart") then
					local pn = p.Name:lower()
					if (pn:find("floor") or pn:find("road") or pn:find("batch_") or pn:find("track") or pn:find("slab")) and math.max(p.Size.X, p.Size.Z) > 50 then
						return p.Position.Z, true
					end
				end
			end
		end
	end
	local lobby = gameF and gameF:FindFirstChild("Lobby")
	if lobby then
		for _, p in ipairs(lobby:GetDescendants()) do
			if p:IsA("BasePart") then
				local pn = p.Name:lower()
				if (pn:find("road") or pn:find("track") or pn:find("ramp")) and p.Size.X > 30 then
					return p.Position.Z, true
				end
			end
		end
	end
	return 0, false
end

local function findHollowPortal()
	local hp = workspace:FindFirstChild("HollowPortals")
	if hp then
		for _, portal in ipairs(hp:GetChildren()) do
			if portal:IsA("Model") or portal:IsA("BasePart") then
				local trigger = portal:FindFirstChild("Trigger")
				if trigger and trigger:IsA("BasePart") then
					return trigger.Position, trigger, portal
				end
				local pane = portal:FindFirstChild("Pane")
				if pane and pane:IsA("BasePart") then
					return pane.Position, pane, portal
				end
				local root = portal:FindFirstChild("Root")
				if root and root:IsA("BasePart") then
					return root.Position, root, portal
				end
				local pcf = portal:GetPivot()
				if pcf then
					return pcf.Position, nil, portal
				end
			end
		end
	end

	for _, obj in ipairs(workspace:GetChildren()) do
		local nl = obj.Name:lower()
		if nl:find("portal") or nl:find("hollow") then
			local tr = obj:FindFirstChild("Trigger")
			if tr and tr:IsA("BasePart") then
				return tr.Position, tr, obj
			end
			local pcf = obj:IsA("Model") and obj:GetPivot() or (obj:IsA("BasePart") and obj.CFrame)
			if pcf then
				return pcf.Position, nil, obj
			end
		end
	end

	return nil, nil, nil
end

local function doRun(manual)
	STATE.phase = "driving"
	ensureOnFoot()
	local cash0 = readCash()
	pcall(function() Packets.SpawnCar:Fire() end)
	local car
	for _ = 1, 60 do
		task.wait(0.1)
		car = myCar()
		if car and car.PrimaryPart then break end
	end
	if not (car and car.PrimaryPart) then note("car did not spawn") return end

	local pp = car.PrimaryPart
	local axis = car:GetAttribute("RunAxis") or Vector3.new(1, 0, 0)
	axis = Vector3.new(axis.X, 0, axis.Z)
	axis = axis.Magnitude > 0 and axis.Unit or Vector3.new(1, 0, 0)
	local side = Vector3.new(-axis.Z, 0, axis.X)
	local origin = car:GetAttribute("RunOrigin") or pp.Position

	-- Vehicle Hybrid Noclip: Disable CanCollide on all body/plow/weapon/seat parts
	-- ONLY wheels keep collision so the car stays solid on the road surface!
	local function applyVehicleNoclip()
		if not CONFIG.vehicleNoclip or not car or not car.Parent then return end
		pcall(function()
			for _, p in ipairs(car:GetDescendants()) do
				if p:IsA("BasePart") then
					local pn = p.Name:lower()
					local parentName = p.Parent and p.Parent.Name:lower() or ""
					local isWheel = pn:find("wheel") or pn:find("tire") or parentName:find("wheel") or parentName:find("tire")
					local isSkidPlate = (p == pp) or pn:find("chassis") or pn:find("floor") or pn:find("skid") or pn:find("base") or pn:find("bottom")
					if not isWheel and not isSkidPlate and p.CanCollide then
						p.CanCollide = false
					end
				end
			end
			if plr.Character then
				for _, p in ipairs(plr.Character:GetDescendants()) do
					if p:IsA("BasePart") and p.CanCollide then
						p.CanCollide = false
					end
				end
			end
		end)
	end
	applyVehicleNoclip()
-- ==================== 1. Clear Spawn Bubble & Initial Lift ====================
	-- Clear all obstacles and plot props around spawn bubble (70 studs) so car never clips plot fences or roll stands
	if CONFIG.ghostObstacles then
		pcall(function()
			local spawnParams = OverlapParams.new()
			spawnParams.FilterType = Enum.RaycastFilterType.Exclude
			spawnParams.FilterDescendantsInstances = { plr.Character, car }
			for _, p in ipairs(workspace:GetPartBoundsInRadius(pp.Position, 70, spawnParams)) do
				if isObstacle(p) then
					ghostPart(p)
				end
			end
		end)
	end

	-- Initial Unstuck Lift on Spawn: Lift car slightly (+4.5 studs) off plot floor so tires never catch on plot lip
	pcall(function()
		pp.CFrame = pp.CFrame + Vector3.new(0, 4.5, 0)
	end)
	task.wait(0.05)

	-- ==================== 2. Launch Phase: Drive Straight Forward Out of Plot FIRST ====================
	-- Drive straight forward along axis out of plot and past the Hollow Dungeon Event booth (at least 75 studs)
	local hum = humanoid()
	local serverTop = car:GetAttribute("TopSpeed") or 0
	local spd = targetSpeed(serverTop)
	local accel = math.max(car:GetAttribute("Accel") or 0, 65)

	if car:GetAttribute("TopSpeed") ~= spd then car:SetAttribute("TopSpeed", spd) end
	if (car:GetAttribute("Accel") or 0) < accel then car:SetAttribute("Accel", accel) end

	local launchStart = os.clock()
	local launchOrigin = pp.Position
	local launchStallTicks = 0
	local lastLaunchPos = pp.Position

	while alive() and car.Parent and os.clock() - launchStart < 3.0 do
		if hum then hum:Move(axis, false) end

		-- Active straight propulsion out of the plot (zero lateral drift!)
		local curVel = pp.AssemblyLinearVelocity
		local forwardSpeed = math.max(math.abs(curVel:Dot(axis)), 65)
		pp.AssemblyLinearVelocity = axis * forwardSpeed + Vector3.new(0, curVel.Y, 0)

		if CONFIG.ghostObstacles then
			local launchCenter = pp.Position + axis * 25 + Vector3.new(0, 3, 0)
			local launchCF = CFrame.lookAt(launchCenter, launchCenter + axis)
			for _, p in ipairs(workspace:GetPartBoundsInBox(launchCF, Vector3.new(35, 25, 60))) do
				if isObstacle(p) then ghostPart(p) end
			end
		end

		local forwardDist = (pp.Position - launchOrigin):Dot(axis)
		local deltaLaunch = (pp.Position - lastLaunchPos):Dot(axis)
		lastLaunchPos = pp.Position

		-- If blocked at the plot/booth lip during launch (>0.3s stall): Super Hop Over Obstacle!
		if deltaLaunch < 0.2 then
			launchStallTicks = launchStallTicks + 1
			if launchStallTicks >= 6 then
				pcall(function()
					-- Lift high (+14 studs) and leap forward (+35 studs) over event props/fences!
					pp.CFrame = pp.CFrame + Vector3.new(0, 14, 0) + axis * 35
					pp.AssemblyLinearVelocity = axis * 70 + Vector3.new(0, 25, 0)
				end)
				launchStallTicks = 0
			end
		else
			launchStallTicks = 0
		end

		-- Once cleared past plot and Hollow Dungeon booth (>= 75 studs forward): proceed to road!
		if forwardDist >= 75 then
			break
		end
		task.wait(0.05)
	end

	-- ==================== 3. Road Centering (After Reaching Road) ====================
	local rawOrigin = car:GetAttribute("RunOrigin")
	local centerZ = rawOrigin and rawOrigin.Z or pp.Position.Z
	if CONFIG.centerOnStart then
		local detectedCenterZ, foundRoad = getRoadCenterZ()
		if foundRoad then
			centerZ = detectedCenterZ
		elseif detectedCenterZ and math.abs(detectedCenterZ - pp.Position.Z) < 400 then
			centerZ = detectedCenterZ
		elseif rawOrigin then
			centerZ = rawOrigin.Z
		end

		-- Sample exact road surface at (X, centerZ) so vehicle lands smoothly without bottom-out or drop
		local curCF = car:GetPivot()
		local sampleY = curCF.Position.Y + 20
		local roadProbe = workspace:Raycast(Vector3.new(curCF.Position.X, sampleY, centerZ), Vector3.new(0, -50, 0), rayParams)
		local targetRoadY = roadProbe and roadProbe.Position.Y or (lastGround or curCF.Position.Y)

		-- Once safely on the open road: smoothly align to road center at proper ground height
		pcall(function()
			local flatAxis = Vector3.new(axis.X, 0, axis.Z).Unit
			local targetPos = Vector3.new(curCF.Position.X, targetRoadY + 2.5, centerZ)
			car:PivotTo(CFrame.lookAt(targetPos, targetPos + flatAxis))
			pp.AssemblyAngularVelocity = Vector3.zero
			local curVel = pp.AssemblyLinearVelocity
			pp.AssemblyLinearVelocity = flatAxis * 65 + Vector3.new(0, 0, 0)
		end)
	end
	origin = Vector3.new(pp.Position.X, pp.Position.Y, centerZ)

	-- Pre-declare t0 and driving state in proper scope before RenderStep binding
	local t0 = os.clock()
	local snaps, lastP = 0, nil
	local bestBefore = STATE.bestDist
	local targetLat = CONFIG.laneOffset or -22
	local stallTicks = 0
	local driving = true

	refreshRayFilter()
	local initialRay = workspace:Raycast(pp.Position + Vector3.new(0, 2, 0), Vector3.new(0, -25, 0), rayParams)
	local lastGround = initialRay and initialRay.Position.Y or (pp.Position.Y - 2.5)
	if initialRay and initialRay.Instance then activeGroundParts[initialRay.Instance] = true end

	task.spawn(function()
		while driving and pp.Parent do
			pcall(function()
				local down = workspace:Raycast(pp.Position + Vector3.new(0, 2, 0), Vector3.new(0, -25, 0), rayParams)
				if down then
					lastGround = down.Position.Y
					if down.Instance then activeGroundParts[down.Instance] = true end
					-- Lookahead raycasts to protect upcoming ramps and terrain
					local f1 = workspace:Raycast(pp.Position + axis * 30 + Vector3.new(0, 10, 0), Vector3.new(0, -40, 0), rayParams)
					if f1 and f1.Instance then activeGroundParts[f1.Instance] = true end
					local f2 = workspace:Raycast(pp.Position + axis * 65 + Vector3.new(0, 15, 0), Vector3.new(0, -50, 0), rayParams)
					if f2 and f2.Instance then activeGroundParts[f2.Instance] = true end

					ghostAround(pp, axis, down.Position.Y)
				end
			end)
			task.wait(0.08)
		end
	end)

	-- ==================== 4. Real-Time Bumper Shield (Heartbeat Guard) ====================
	local bumperParams = OverlapParams.new()
	bumperParams.FilterType = Enum.RaycastFilterType.Exclude
	local bumpExcludes = {}
	if plr.Character then table.insert(bumpExcludes, plr.Character) end
	if car then table.insert(bumpExcludes, car) end
	bumperParams.FilterDescendantsInstances = bumpExcludes

	local bumperConn = RunService.Heartbeat:Connect(function()
		if not driving or not pp.Parent then return end
		pcall(function()
			local flatAxis = Vector3.new(axis.X, 0, axis.Z).Unit
			local refGround = lastGround or (pp.Position.Y - 2.5)

			-- 1. Anti-Nose-Dive & Anti-Fall Floor Guard (Runs every heartbeat!)
			local curCF = car:GetPivot()
			local curPos = curCF.Position
			local look = curCF.LookVector
			local carSize = car:GetExtentsSize()
			local halfLength = math.clamp(carSize.Z * 0.5, 4, 20)

			-- Probe ground height directly at front nose / bumper
			local nosePos = curPos + look * halfLength
			local noseRay = workspace:Raycast(nosePos + Vector3.new(0, 5, 0), Vector3.new(0, -15, 0), rayParams)
			local roadAtNose = noseRay and noseRay.Position.Y or refGround

			local noseFloor = roadAtNose + 0.8
			local centerFloor = refGround + 0.8
			local nosePen = noseFloor - nosePos.Y
			local centerPen = centerFloor - curPos.Y
			local pen = math.max(nosePen, centerPen)

			if pen > 0 then
				-- Vehicle nose or body penetrated/dipped into road: lift it up immediately!
				car:PivotTo(curCF + Vector3.new(0, pen + 0.5, 0))
				local v = pp.AssemblyLinearVelocity
				pp.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, 15), v.Z)
				local w = pp.AssemblyAngularVelocity
				pp.AssemblyAngularVelocity = Vector3.new(0, w.Y, 0)
			end

			-- Active Pitch Leveler: prevent nose dive into road
			if look.Y < -0.12 and (curPos.Y - refGround < 4.5) then
				local flatLook = Vector3.new(look.X, 0, look.Z).Unit
				car:PivotTo(CFrame.lookAt(curPos, curPos + flatLook))
				local w = pp.AssemblyAngularVelocity
				pp.AssemblyAngularVelocity = Vector3.new(0, w.Y, 0)
			end

			-- 2. Obstacle Ghosting
			if CONFIG.ghostObstacles then
				local boxH = 10
				local centerY = refGround + 1.2 + (boxH / 2)
				local bCenter = Vector3.new(pp.Position.X, centerY, pp.Position.Z) + flatAxis * 20
				local bCF = CFrame.lookAt(bCenter, bCenter + flatAxis)
				for _, p in ipairs(workspace:GetPartBoundsInBox(bCF, Vector3.new(30, boxH, 45), bumperParams)) do
					if isObstacle(p, refGround) then
						ghostPart(p)
					end
				end
			end

			-- 3. Vehicle Noclip
			if CONFIG.vehicleNoclip then
				applyVehicleNoclip()
			end
		end)
	end)

	-- Speed zones
	local zones = STATE.speedZones
	local function zoneSpeed(along)
		local cur = along > 3000 and math.floor(spd * 0.85) or spd
		if CONFIG.adaptive then
			for _, z in ipairs(zones) do
				if along > z.at - 250 and along < z.at + 400 and z.spd < cur then cur = z.spd end
			end
		end
		return cur
	end
	local function onSnap(along, cur)
		if not CONFIG.adaptive then return end
		for _, z in ipairs(zones) do
			if math.abs(z.at - along) < 150 then
				z.spd = math.max(math.floor(math.min(z.spd, cur) * 0.85), 45)
				return
			end
		end
		table.insert(zones, { at = along, spd = math.max(math.floor(cur * 0.85), 45) })
	end

	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Last.Value, function()
		if not pp.Parent then return end
		-- If in Dungeon, suspend Overworld steering to prevent lateral drift
		if pp.Position.Y > 400 or (isDungeonActive and isDungeonActive()) then return end
		local nowAlong = (pp.Position - origin):Dot(axis)
		local cur = zoneSpeed(nowAlong)
		if car:GetAttribute("TopSpeed") ~= cur then car:SetAttribute("TopSpeed", cur) end
		if (car:GetAttribute("Accel") or 0) < accel then car:SetAttribute("Accel", accel) end
		local hum = humanoid()
		if not hum then return end
		local rel = pp.Position - origin
		local along = rel:Dot(axis)
		local currentTargetLat = CONFIG.laneOffset or targetLat or -22
		local err = currentTargetLat - rel:Dot(side)

		-- Plot/Booth Exit Clearance Guard:
		-- If forward distance from launch is still < 75 studs, ONLY drive forward! Never shove car into event booth!
		local launchCleared = (pp.Position - launchOrigin):Dot(axis) >= 75
		if not launchCleared then
			hum:Move(axis, false)
		else
			-- Active Hollow Dungeon Portal Seeker
			local portalPos, portalTrigger, portalModel = nil, nil, nil
			if CONFIG.auto and CONFIG.autoDungeonJoin then
				portalPos, portalTrigger, portalModel = findHollowPortal()
			end

			local isSeekingPortal = false
			if portalPos then
				local distAhead = (portalPos - pp.Position):Dot(axis)
				local distTotal = (portalPos - pp.Position).Magnitude
				if distAhead > -25 and distAhead < 500 then
					isSeekingPortal = true
					local portalLat = (portalPos - origin):Dot(side)
					local pErr = portalLat - rel:Dot(side)

					-- Slow down slightly on final approach (within 120 studs) for perfect entry
					if distAhead > 0 and distAhead < 120 then
						if car:GetAttribute("TopSpeed") > 75 then car:SetAttribute("TopSpeed", 75) end
					end

					-- Proportional steering towards portal center
					local k = math.clamp(pErr * 0.18, -2.5, 2.5)
					local moveDir = (axis + side * k).Unit
					hum:Move(moveDir, false)

					-- Active Lateral Assist: physically slide car directly into portal opening
					local curVel = pp.AssemblyLinearVelocity
					local forwardComp = curVel:Dot(axis)
					local latForce = math.clamp(pErr * 5.5, -95, 95)
					pp.AssemblyLinearVelocity = axis * forwardComp + side * latForce + Vector3.new(0, curVel.Y, 0)

					-- Trigger TouchInterest when in close proximity (< 45 studs)
					if distTotal < 45 and portalTrigger then
						pcall(function()
							if firetouchinterest then
								firetouchinterest(pp, portalTrigger, 0)
								firetouchinterest(pp, portalTrigger, 1)
								if plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") then
									firetouchinterest(plr.Character.HumanoidRootPart, portalTrigger, 0)
									firetouchinterest(plr.Character.HumanoidRootPart, portalTrigger, 1)
								end
							end
						end)
					end
				end
			end

			if not isSeekingPortal then
				-- Responsive Proportional Steering (Scale smoothly up to +/- 2.5 lateral ratio)
				local k = math.clamp(err * 0.12, -2.5, 2.5)
				local moveDir = (axis + side * k).Unit
				hum:Move(moveDir, false)

				-- Active Lateral Assist: physically slide the car into the desired lane
				if math.abs(err) > 2 then
					local curVel = pp.AssemblyLinearVelocity
					local forwardComp = curVel:Dot(axis)
					local latForce = math.clamp(err * 4.5, -95, 95)
					pp.AssemblyLinearVelocity = axis * forwardComp + side * latForce + Vector3.new(0, curVel.Y, 0)
				end
			end
		end

		-- Supercharged Hop Unstuck Engine:
		if CONFIG.autoHop and (os.clock() - t0 > 1.2) then
			if lastP and math.abs(along - lastP) < 0.35 then
				stallTicks = (stallTicks or 0) + 1
				if stallTicks >= 6 then -- Stalled for ~0.1s
					pcall(function()
						-- 1. Lift car up (+8 studs) and boost forward (+12 studs)
						local hopDir = axis
						pp.CFrame = pp.CFrame + Vector3.new(0, 8.0, 0) + hopDir * 12
						-- 2. Powerful upward + forward impulse
						pp.AssemblyLinearVelocity = Vector3.new(0, 45, 0) + hopDir * 85
						-- 3. Clear any obstacle near the bumper immediately
						local bumpCenter = pp.Position + axis * 15
						for _, p in ipairs(workspace:GetPartBoundsInRadius(bumpCenter, 30)) do
							if isObstacle(p, lastGround) then
								ghostPart(p)
							end
						end
					end)
					stallTicks = 0
				end
			else
				stallTicks = 0
			end
		end

		lastP = along
	end)

	local lastVd, lastGrow = 0, os.clock()
	while alive() and car.Parent and (manual or (CONFIG.auto and CONFIG.autoRun)) do
		task.wait(0.25)
		-- Seamless hand-off if car teleports into Hollow Dungeon
		if pp.Position.Y > 400 or (isDungeonActive and isDungeonActive()) then
			note("car transitioned to hollow dungeon - handing over to dungeon runner")
			break
		end
		local vd = car:GetAttribute("ValidatedDistance") or 0
		if vd > lastVd + 1 then lastVd, lastGrow = vd, os.clock() end
		STATE.lastDist = vd
		if (car:GetAttribute("Fuel") or 1) <= 0 then task.wait(1) break end
		-- Fell through track / ended run
		if pp.Position.Y < lastGround - 40 then
			note("car fell below track - ending run")
			break
		end
		if CONFIG.endOnStall and os.clock() - t0 > 5 and os.clock() - lastGrow > CONFIG.stallSeconds then break end
		if os.clock() - t0 > 400 then break end
	end
	driving = false
	pcall(function() bumperConn:Disconnect() end)
	RunService:UnbindFromRenderStep(BIND)
	local dist = car:GetAttribute("ValidatedDistance") or lastVd
	pcall(function() Packets.DespawnCar:Fire() end)
	task.wait(1.5)

	local gained = readCash() - cash0
	STATE.runs = STATE.runs + 1
	STATE.lastDist = dist
	STATE.lastRunCash = math.max(gained, 0)
	STATE.runCash = STATE.runCash + math.max(gained, 0)
	if dist > STATE.bestDist then STATE.bestDist = dist end
	STATE.snaps = snaps

	-- A clean run lets every learned zone creep back up 5 studs/s, so a zone
	-- that was slowed by bad luck (a zombie pack) does not stay slow forever.
	if CONFIG.adaptive and snaps == 0 then
		for _, z in ipairs(STATE.speedZones) do z.spd = math.min(z.spd + 5, spd) end
	end
	local parts = {}
	for _, z in ipairs(STATE.speedZones) do table.insert(parts, string.format("%d:%d", math.floor(z.at), math.floor(z.spd))) end
	CONFIG.zoneData = table.concat(parts, ",")
	note(string.format("run %d: %s studs, +%s cash at %s studs/s", STATE.runs, fmt(dist), fmt(gained), fmt(spd)))
end

------------------------------------------------------------------- skills -----

-- Permanent upgrades, most useful first: weapon slots, damage, car health, luck,
-- golden/rainbow rolls, then placement. Paint and plot expansion are left out.
local SKILL_ORDER = {
	"moreweapon_1", "lucks_1", "lucks_2", "moreweapon_2", "lucks_3", "lucks_4",
	"weapondamage_1", "moreweapon_3", "goldenroll_1", "lucks_5", "lucks_6",
	"goldenroll_2", "moreweapon_4", "goldenroll_3", "plot_portal", "moreplacement_1",
	"moreluck_portal", "lucks_7", "goldenroll_4", "goldenroll_5", "rainbowroll_1",
	"rainbowroll_2", "rainbowroll_3", "lucks_8", "rainbowroll_4", "lucks_9",
	"moreplacement_2", "goldenroll_6", "weapondamage_2", "lucks_10", "rainbowroll_5",
	"moreweapon_5", "lucks_11", "goldenroll_7", "lucks_12", "carhealth_1",
	"rainbowroll_6", "lucks_13", "lucks_14", "weapondamage_3", "moreweapon_6",
	"moreplacement_3", "carhealth_2", "moreweapon_7", "weapondamage_4", "carhealth_3",
	"moreplacement_4", "weapondamage_5", "moreplacement_5", "weapondamage_6",
}
local skillOwned = { start = true, moreluck_root = true, plotskill_root = true }
local skillTried = {}

local function skillNode(id)
	return SkillConfig.ById and SkillConfig.ById[id]
end

local function doSkills()
	for _, id in ipairs(SKILL_ORDER) do
		if not alive() then return end
		local node = skillNode(id)
		if node and not skillOwned[id] then
			local parent = node.Parent
			local rootOk = parent == nil or skillOwned[parent]
			local cost = node.Cost or 0
			if rootOk then
				local cash = readCash()
				if cost <= 0 or cost <= cash * CONFIG.skillShare then
					pcall(function() Packets.BuySkill:Fire(id) end)
					task.wait(0.2)
					local after = readCash()
					skillOwned[id] = true -- bought now, or already owned before
					if cost > 0 and cash - after >= cost * 0.9 then
						STATE.skills = STATE.skills + 1
						note("skill " .. id .. " for " .. fmt(cost))
					end
				else
					return -- next one in priority is not affordable yet; save for it
				end
			end
		end
	end
end

------------------------------------------------------------- codes, quests -----

local codeDone = {}
local function doCodes()
	local now = os.time()
	local record = readRecord()
	for code, cfg in pairs(CodesConfig) do
		if type(cfg) == "table" and cfg.Active and not codeDone[code]
			and (not cfg.ExpiredTime or cfg.ExpiredTime > now)
			and (not cfg.MinDistance or record >= cfg.MinDistance) then
			codeDone[code] = true
			local ok, r = pcall(function() return Packets.RedeemCode:Fire(code) end)
			if ok and type(r) == "table" and r.ok then
				STATE.codes = STATE.codes + 1
				note("code " .. code .. ": " .. tostring(r.summary))
			end
			task.wait(0.5)
		end
	end
end

local function doQuests()
	for _, q in ipairs(QuestConfig.Quests or {}) do
		pcall(function() Packets.ClaimQuest:Fire(q.Id) end)
		task.wait(0.2)
	end
	pcall(function() Packets.ClaimOffline:Fire() end)
end

---------------------------------------------------- hollow dungeon & event -----

local EVENT_SHOP_ITEMS = {
	["Hollow Blaster (15.0K)"] = { parent = "Big", name = "Big", cost = 15000 },
	["Bone Ram"]               = { parent = "Small", name = "BoneRam", cost = 1000 },
	["Graveyard Wheel"]        = { parent = "Small", name = "GraveyardWheel", cost = 1000 },
	["Soul Lantern Fuel"]      = { parent = "Small", name = "SoulLanternFuel", cost = 1500 },
	["Spectral Wheel"]         = { parent = "Small", name = "SpectralWheel", cost = 2000 },
	["Bone Repeater"]          = { parent = "Small", name = "BoneRepeater", cost = 2500 },
	["Phantom Turbo"]          = { parent = "Small", name = "PhantomTurbo", cost = 5000 },
	["Crypt Engine"]           = { parent = "Small", name = "CryptEngine", cost = 7500 },
}

local function isDungeonActive()
	local hd = plr.PlayerGui:FindFirstChild("HollowDungeon")
	if hd then
		local runGui = hd:FindFirstChild("Run")
		if runGui and runGui.Visible then return true end
		local resGui = hd:FindFirstChild("Results")
		if resGui and resGui.Visible then return true end
	end
	local hr = workspace:FindFirstChild("HollowRuns")
	if hr and #hr:GetChildren() > 0 then return true end
	return false
end

local function isGateAhead(pp)
	-- 1. Lookahead Raycast 38 studs forward (-Z)
	local rayStart = pp.Position + Vector3.new(0, 3.5, 0)
	local rayDir = Vector3.new(0, 0, -38)
	local hit = workspace:Raycast(rayStart, rayDir, rayParams)
	if hit and hit.Instance then
		local hn = hit.Instance.Name:lower()
		local pn = hit.Instance.Parent and hit.Instance.Parent.Name:lower() or ""
		if hn:find("gate") or hn:find("leaf") or hn:find("sign") or hn:find("door") or pn:find("gate") then
			return true, hit.Distance
		end
	end

	-- 2. Direct inspection of workspace.HollowRuns Zone Gate Leaves
	local hr = workspace:FindFirstChild("HollowRuns")
	if hr then
		for _, zone in ipairs(hr:GetChildren()) do
			local gate = zone:FindFirstChild("Gate")
			if gate then
				local lLeaf = gate:FindFirstChild("Left Gate Leaf")
				local rLeaf = gate:FindFirstChild("Right Gate Leaf")
				for _, leaf in ipairs({lLeaf, rLeaf}) do
					if leaf and leaf:IsA("BasePart") and leaf.CanCollide then
						local dz = pp.Position.Z - leaf.Position.Z
						if dz > 0 and dz < 42 and math.abs(pp.Position.X - leaf.Position.X) < 25 then
							return true, dz
						end
					end
				end
			end
		end
	end
	return false, 0
end

local function claimDungeonResults()
	local hd = plr.PlayerGui:FindFirstChild("HollowDungeon")
	if hd and hd:FindFirstChild("Results") and hd.Results.Visible then
		local closeBtn = hd.Results:FindFirstChild("Contents")
			and hd.Results.Contents:FindFirstChild("Buttons")
			and hd.Results.Contents.Buttons:FindFirstChild("Close")
		if closeBtn and closeBtn.Visible then
			pcall(function()
				if firesignal then firesignal(closeBtn.Activated) end
			end)
			pcall(function()
				local vim = game:GetService("VirtualInputManager")
				local pos = closeBtn.AbsolutePosition + closeBtn.AbsoluteSize / 2
				vim:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 1)
				task.wait(0.05)
				vim:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 1)
			end)
			note("claimed hollow dungeon rewards")
			return true
		end
	end
	return false
end

local function tryJoinDungeon()
	local mg = plr.PlayerGui:FindFirstChild("MainGui")
	if mg and mg:FindFirstChild("HUD") then
		local dBtn = mg.HUD:FindFirstChild("DungeonButton")
		if dBtn and dBtn.Visible then
			local alert = dBtn:FindFirstChild("Alert")
			local cd = mg.HUD:FindFirstChild("DungeonCountdown")
			local timer = cd and cd:FindFirstChild("Countdown") and cd.Countdown:FindFirstChild("Timer")
			local timerText = timer and timer.Text or ""
			local isReady = (alert and alert.Visible)
				or timerText:lower():find("ready")
				or timerText:lower():find("open")
				or timerText:lower():find("now")
				or timerText:lower():find("start")

			if isReady then
				pcall(function()
					if firesignal then firesignal(dBtn.Activated) end
				end)
				pcall(function()
					local vim = game:GetService("VirtualInputManager")
					local pos = dBtn.AbsolutePosition + dBtn.AbsoluteSize / 2
					vim:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 1)
					task.wait(0.05)
					vim:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 1)
				end)
				note("activated dungeon entry button")
				return true
			end
		end
	end
	return false
end

local function claimEventMilestones()
	local mg = plr.PlayerGui:FindFirstChild("MainGui")
	local em = mg and mg:FindFirstChild("Menu") and mg.Menu:FindFirstChild("EventMenu")
	if not em then return end
	local mastery = em:FindFirstChild("Contents") and em.Contents:FindFirstChild("Mastery")
	local scroll = mastery and mastery:FindFirstChild("ScrollingFrame")
	if not scroll then return end
	for _, child in ipairs(scroll:GetChildren()) do
		if child.Name:sub(1, 6) == "Reward" then
			local claimBtn = child:FindFirstChild("Claim")
			if claimBtn and claimBtn:IsA("ImageButton") and claimBtn.Visible then
				pcall(function()
					if firesignal then firesignal(claimBtn.Activated) end
				end)
			end
		end
	end
end

local function claimEventQuests()
	local mg = plr.PlayerGui:FindFirstChild("MainGui")
	local em = mg and mg:FindFirstChild("Menu") and mg.Menu:FindFirstChild("EventMenu")
	if not em then return end
	local quests = em:FindFirstChild("Contents") and em.Contents:FindFirstChild("Quests")
	local scroll = quests and quests:FindFirstChild("ScrollingFrame")
	local qFolder = scroll and scroll:FindFirstChild("Quests")
	if not qFolder then return end
	for _, qFrame in ipairs(qFolder:GetChildren()) do
		if qFrame:IsA("Frame") then
			local claimBtn = qFrame:FindFirstChild("Claim") or qFrame:FindFirstChild("ClaimButton")
			if claimBtn and claimBtn:IsA("ImageButton") and claimBtn.Visible then
				pcall(function()
					if firesignal then firesignal(claimBtn.Activated) end
				end)
			end
		end
	end
end

local function readCryptTokens()
	local mg = plr.PlayerGui:FindFirstChild("MainGui")
	local em = mg and mg:FindFirstChild("Menu") and mg.Menu:FindFirstChild("EventMenu")
	local tb = em and em:FindFirstChild("TokenBalance")
	if tb then
		local txt = tb:FindFirstChildWhichIsA("TextLabel", true)
		if txt and txt.Text then
			local numStr = txt.Text:gsub("[^%d%.]", "")
			local val = tonumber(numStr) or 0
			if txt.Text:upper():find("K") then val = val * 1000 end
			if txt.Text:upper():find("M") then val = val * 1000000 end
			return val
		end
	end
	return 0
end

local function buyEventShopTarget()
	local targetKey = CONFIG.eventShopTarget
	if not targetKey or targetKey == "None" then return end
	local info = EVENT_SHOP_ITEMS[targetKey]
	if not info then return end

	local tokens = readCryptTokens()
	if tokens < info.cost then return end

	local mg = plr.PlayerGui:FindFirstChild("MainGui")
	local em = mg and mg:FindFirstChild("Menu") and mg.Menu:FindFirstChild("EventMenu")
	local shop = em and em:FindFirstChild("Contents") and em.Contents:FindFirstChild("EventShop")
	if not shop then return end

	local pFrame = shop:FindFirstChild(info.parent)
	if not pFrame then return end

	local itemContainer = (info.parent == "Big") and pFrame or pFrame:FindFirstChild(info.name)
	if not itemContainer then return end

	local buyBtn = itemContainer:FindFirstChild("BuyButton")
	if buyBtn and buyBtn:IsA("ImageButton") and buyBtn.Visible then
		pcall(function()
			if firesignal then firesignal(buyBtn.Activated) end
		end)
		pcall(function()
			local vim = game:GetService("VirtualInputManager")
			local pos = buyBtn.AbsolutePosition + buyBtn.AbsoluteSize / 2
			vim:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 1)
			task.wait(0.05)
			vim:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 1)
		end)
		note("bought event item: " .. targetKey)
		task.wait(1)
	end
end

local function doDungeonRun()
	STATE.phase = "dungeon"
	note("entering hollow dungeon wave runner")
	local car = myCar()
	for _ = 1, 30 do
		if car and car.PrimaryPart then break end
		task.wait(0.2)
		car = myCar()
	end
	if not (car and car.PrimaryPart) then
		task.wait(1)
		return
	end
	local pp = car.PrimaryPart
	local DUNGEON_BIND = "ThawornDungeon" .. generation
	local axis = Vector3.new(0, 0, -1) -- Forward in dungeon is -Z
	local side = Vector3.new(1, 0, 0)  -- Lateral is +X
	local centerTargetX = 2000.0       -- Center lane of dungeon
	local dungeonSpeed = 80            -- Smooth speed between gates

	local running = true
	local lastGround = 600.0

	-- Dungeon bumper guard
	local dGuard = RunService.Heartbeat:Connect(function()
		if not running or not pp.Parent then return end
		pcall(function()
			local curCF = car:GetPivot()
			local curPos = curCF.Position
			local look = curCF.LookVector

			-- Sample ground
			local down = workspace:Raycast(curPos + Vector3.new(0, 5, 0), Vector3.new(0, -25, 0), rayParams)
			if down then lastGround = down.Position.Y end

			local pen = (lastGround + 1.2) - curPos.Y
			if pen > 0 then
				car:PivotTo(curCF + Vector3.new(0, pen + 0.3, 0))
				local v = pp.AssemblyLinearVelocity
				pp.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, 10), v.Z)
			end

			-- Active Pitch Leveler
			if look.Y < -0.15 and (curPos.Y - lastGround < 4.0) then
				local flatLook = Vector3.new(look.X, 0, look.Z).Unit
				car:PivotTo(CFrame.lookAt(curPos, curPos + flatLook))
			end

			if CONFIG.vehicleNoclip then
				applyVehicleNoclip()
			end
		end)
	end)

	RunService:BindToRenderStep(DUNGEON_BIND, Enum.RenderPriority.Last.Value, function()
		if not pp.Parent then return end
		local hum = humanoid()
		if not hum then return end

		local blocked, distToGate = isGateAhead(pp)
		if blocked then
			-- GATE CLOSED: Stop car immediately and let weapons shoot!
			hum:Move(Vector3.zero, false)
			local curV = pp.AssemblyLinearVelocity
			pp.AssemblyLinearVelocity = Vector3.new(0, curV.Y, 0)
			if car:GetAttribute("TopSpeed") ~= 0 then car:SetAttribute("TopSpeed", 0) end
		else
			-- GATE OPEN: Accelerate forward along -Z towards next zone!
			local err = centerTargetX - pp.Position.X -- Lateral error (X)
			local k = math.clamp(err * 0.15, -1.5, 1.5)
			local moveDir = (axis + side * k).Unit
			hum:Move(moveDir, false)

			if car:GetAttribute("TopSpeed") ~= dungeonSpeed then car:SetAttribute("TopSpeed", dungeonSpeed) end
			if (car:GetAttribute("Accel") or 0) < 55 then car:SetAttribute("Accel", 55) end

			-- Active lateral assist along X
			if math.abs(err) > 1.5 then
				local curV = pp.AssemblyLinearVelocity
				local forwardComp = curV:Dot(axis)
				pp.AssemblyLinearVelocity = axis * forwardComp + side * math.clamp(err * 3.5, -60, 60) + Vector3.new(0, curV.Y, 0)
			end
		end
	end)

	-- Wait until dungeon finishes or player exits back to Overworld
	local dungeonStart = os.clock()
	while alive() and car.Parent do
		task.wait(0.3)
		-- Check for Results (RUN OVER)
		local hd = plr.PlayerGui:FindFirstChild("HollowDungeon")
		if hd and hd:FindFirstChild("Results") and hd.Results.Visible then
			note("hollow dungeon complete - claiming rewards")
			task.wait(0.5)
			claimDungeonResults()
			task.wait(1.5)
			break
		end

		-- Check if player already left dungeon (teleported back to Overworld Y < 350)
		if pp.Position.Y < 350 and not isDungeonActive() then
			note("exited hollow dungeon - returning to overworld")
			break
		end

		-- Safety timeout 600s
		if os.clock() - dungeonStart > 600 then break end
	end

	running = false
	pcall(function() dGuard:Disconnect() end)
	pcall(function() RunService:UnbindFromRenderStep(DUNGEON_BIND) end)
	task.wait(1)
end

------------------------------------------------------------------ anti afk -----

local function applyAntiAfk()
	pcall(function()
		local cfg = require(Data:WaitForChild("AfkConfig"))
		cfg.IdleSeconds = CONFIG.antiAfk and math.huge or 900
	end)
end
applyAntiAfk()

local idleConn = plr.Idled:Connect(function()
	if not (live and CONFIG.antiAfk) then return end
	pcall(function()
		local vu = game:GetService("VirtualUser")
		vu:CaptureController()
		vu:ClickButton2(Vector2.new())
	end)
end)

------------------------------------------------------------------- debug -----

_G.__BUILDZOMBIES_DBG = {
	CONFIG = CONFIG, STATE = STATE, INV = INV,
	readCash = readCash, readRecord = readRecord, readBuild = readBuild,
	doRun = doRun, doRolls = doRolls, rollStation = rollStation, doBuild = doBuild,
	upgradeInPlace = upgradeInPlace, addWeapons = addWeapons, wanted = wanted,
	doSkills = doSkills, doCodes = doCodes, doQuests = doQuests,
	score = score, group = group, bestSpare = bestSpare, freeCellFor = freeCellFor,
	skillOwned = skillOwned, targetSpeed = targetSpeed,
	applyGhosts = applyGhosts, restoreGhosts = restoreGhosts, isObstacle = isObstacle, refreshRayFilter = refreshRayFilter,
}

--------------------------------------------------------------------- loops -----

-- Main Orchestrator Loop
task.spawn(function()
	readCash()
	readRecord()
	refreshCarStats()
	while alive() do
		if CONFIG.auto then
			local car = myCar()
			local pp = car and car.PrimaryPart
			if isDungeonActive() or (pp and pp.Position.Y > 400) then
				STATE.phase = "dungeon"
				local ok, err = pcall(doDungeonRun)
				if not ok then
					note("dungeon error: " .. tostring(err))
					task.wait(2)
				end
			else
				if CONFIG.autoRoll then pcall(doRolls) end
				if CONFIG.autoBuild or CONFIG.addWeapons then pcall(doBuild) end
				if CONFIG.autoSkills then pcall(doSkills) end
				if CONFIG.autoRun then
					local ok, err = pcall(doRun)
					if not ok then
						RunService:UnbindFromRenderStep(BIND)
						note("run error: " .. tostring(err))
						task.wait(2)
					end
				else
					task.wait(1)
				end
			end
		else
			STATE.phase = "idle"
			task.wait(1)
		end
	end
	pcall(function() RunService:UnbindFromRenderStep(BIND) end)
	pcall(function() invConn:Disconnect() end)
	pcall(function() confirmConn:Disconnect() end)
	pcall(function() dropConn:Disconnect() end)
	pcall(function() idleConn:Disconnect() end)
	pcall(function() if stageDescConn then stageDescConn:Disconnect() end end)
end)

-- Hollow Dungeon Event Background Watcher
task.spawn(function()
	task.wait(2)
	while alive() do
		pcall(function()
			if CONFIG.auto and CONFIG.autoDungeonJoin then
				tryJoinDungeon()
			end
			if CONFIG.auto and CONFIG.autoDungeonClaim then
				claimDungeonResults()
			end
			if CONFIG.auto and CONFIG.autoEventMilestones then
				claimEventMilestones()
			end
			if CONFIG.auto and CONFIG.autoEventQuests then
				claimEventQuests()
			end
			if CONFIG.auto and CONFIG.autoEventShop and CONFIG.eventShopTarget ~= "None" then
				buyEventShopTarget()
			end
		end)
		task.wait(1.0)
	end
end)

-- Codes and Quests Background Loop
task.spawn(function()
	task.wait(5)
	while alive() do
		if CONFIG.auto and CONFIG.autoCodes then pcall(doCodes) end
		if CONFIG.auto and CONFIG.autoQuests then pcall(doQuests) end
		task.wait(120)
	end
end)

----------------------------------------------------------------- thawornHuB UI -----

-- Load ThawornUI Engine (Local or Remote Fallback)
local ThawornUI
if isfile and isfile("ThawornUI.lua") then
	pcall(function() ThawornUI = loadstring(readfile("ThawornUI.lua"))() end)
end
if not ThawornUI then
	local ok, res = pcall(function()
		return loadstring(game:HttpGet("https://raw.githubusercontent.com/Taworn45X/thawornHuB/main/lib/ThawornUI.lua"))()
	end)
	if ok and res then ThawornUI = res end
end
if not ThawornUI then
	local ok, res = pcall(function()
		return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
	end)
	if ok and res then ThawornUI = res end
end
if not ThawornUI then
	ThawornUI = _G.ThawornUI or _G.Rayfield
end
if not ThawornUI then
	error("[thawornHuB] Failed to initialize UI Engine.")
end

local Window = ThawornUI:CreateWindow({
	Name = "thawornHuB ⚡ | Build to Kill Zombies",
	LoadingTitle = "thawornHuB",
	LoadingSubtitle = "Build to Kill Zombies",
	Theme = "Amethyst", -- Sleek Dark Violet / Neon Accent
	ConfigurationSaving = {
		Enabled = true,
		FolderName = "thawornHuB",
		FileName = "BuildZombiesConfig"
	},
	KeySystem = false,
})

-- TAB 1: Auto Farm
local FarmTab = Window:CreateTab("Auto Farm", 4483362458)
FarmTab:CreateSection("Master Control")

FarmTab:CreateToggle({
	Name = "Auto Farm (Master Switch)",
	CurrentValue = CONFIG.auto,
	Flag = "MasterAuto",
	Callback = function(val)
		CONFIG.auto = val
	end,
})

FarmTab:CreateSection("Driving Settings")

FarmTab:CreateToggle({
	Name = "Auto Drive (Spawn -> Run -> Reset Loop)",
	CurrentValue = CONFIG.autoRun,
	Flag = "AutoRun",
	Callback = function(val)
		CONFIG.autoRun = val
	end,
})

FarmTab:CreateSlider({
	Name = "Car Speed (studs/s)",
	Range = {40, 160},
	Increment = 5,
	Suffix = " studs/s",
	CurrentValue = CONFIG.speed,
	Flag = "CarSpeed",
	Callback = function(val)
		CONFIG.speed = val
	end,
})

FarmTab:CreateToggle({
	Name = "Adaptive Speed (Auto Brake on Server Snaps)",
	CurrentValue = CONFIG.adaptive,
	Flag = "AdaptiveSpeed",
	Callback = function(val)
		CONFIG.adaptive = val
	end,
})

FarmTab:CreateToggle({
	Name = "Ghost & Delete Obstacles (ลบ/ทะลุสิ่งกีดขวาง ยกเว้นซอมบี้)",
	CurrentValue = CONFIG.ghostObstacles,
	Flag = "GhostObstacles",
	Callback = function(val)
		CONFIG.ghostObstacles = val
		if not val then restoreGhosts() end
	end,
})

FarmTab:CreateToggle({
	Name = "True Delete Mode (ลบสิ่งกีดขวางให้หายไปเลย 100%)",
	CurrentValue = CONFIG.deleteObstacles,
	Flag = "DeleteObstacles",
	Callback = function(val)
		CONFIG.deleteObstacles = val
	end,
})

FarmTab:CreateButton({
	Name = "Clean All Road Obstacles Now (ลบสิ่งกีดขวางทั้งด่านทันที)",
	Callback = function()
		local count = clearAllStageObstacles()
		Rayfield:Notify({
			Title = "thawornHuB",
			Content = string.format("ลบสิ่งกีดขวางบนเส้นทางเรียบร้อย (%d ชิ้น)", count),
			Duration = 3,
		})
	end,
})

FarmTab:CreateToggle({
	Name = "Center & Lift Car on Start (ยกรถเริ่มตรงกลาง)",
	CurrentValue = CONFIG.centerOnStart,
	Flag = "CenterOnStart",
	Callback = function(val)
		CONFIG.centerOnStart = val
	end,
})

FarmTab:CreateSlider({
	Name = "Lane Shift (เยิบซ้าย < 0 / เยิบขวา > 0)",
	Range = {-120, 120},
	Increment = 2,
	Suffix = " studs",
	CurrentValue = CONFIG.laneOffset,
	Flag = "LaneOffset",
	Callback = function(val)
		CONFIG.laneOffset = val
	end,
})

FarmTab:CreateToggle({
	Name = "Auto Hop Unstuck (กระโดดข้ามขอบหินเมื่อติด)",
	CurrentValue = CONFIG.autoHop,
	Flag = "AutoHop",
	Callback = function(val)
		CONFIG.autoHop = val
	end,
})

FarmTab:CreateToggle({
	Name = "Vehicle Body Noclip (ตัวรถทะลุสิ่งกีดขวาง - ล้อเหยียบพื้น)",
	CurrentValue = CONFIG.vehicleNoclip,
	Flag = "VehicleNoclip",
	Callback = function(val)
		CONFIG.vehicleNoclip = val
	end,
})

FarmTab:CreateButton({
	Name = "Lift & Center Car Now (ยกรถไปตรงกลางทันที)",
	Callback = function()
		local car = myCar()
		if car and car.PrimaryPart then
			local pp = car.PrimaryPart
			local centerZ, foundRoad = getRoadCenterZ()
			local axis = car:GetAttribute("RunAxis") or Vector3.new(1, 0, 0)
			axis = Vector3.new(axis.X, 0, axis.Z)
			axis = axis.Magnitude > 0 and axis.Unit or Vector3.new(1, 0, 0)
			local curCF = car:GetPivot()

			-- Detect if car is currently at plot / near spawn:
			local rawOrigin = car:GetAttribute("RunOrigin")
			local distFromOrigin = rawOrigin and (pp.Position - rawOrigin):Dot(axis) or 0
			local isAtPlot = distFromOrigin < 75 or (car:GetAttribute("ValidatedDistance") or 0) == 0

			-- Sample exact road height at (curCF.Position.X, centerZ)
			local sampleY = curCF.Position.Y + 20
			local roadProbe = workspace:Raycast(Vector3.new(curCF.Position.X, sampleY, centerZ), Vector3.new(0, -50, 0), rayParams)
			local roadY = roadProbe and roadProbe.Position.Y or curCF.Position.Y

			-- If at plot: lift high (+18 studs) and push forward (+55 studs) over event booth directly onto road!
			-- If already on road: gently place onto road at +2.5 studs to prevent bounce or plunge!
			local liftHeight = isAtPlot and 18.0 or 2.5
			local forwardNudge = isAtPlot and (axis * 55) or Vector3.new(0, 0, 0)
			local targetPos = Vector3.new(curCF.Position.X, roadY + liftHeight, centerZ) + forwardNudge
			local flatAxis = Vector3.new(axis.X, 0, axis.Z).Unit

			pcall(function()
				car:PivotTo(CFrame.lookAt(targetPos, targetPos + flatAxis))
				pp.AssemblyAngularVelocity = Vector3.zero
				pp.AssemblyLinearVelocity = flatAxis * 55 + Vector3.new(0, isAtPlot and 5 or 0, 0)
			end)
			Rayfield:Notify({
				Title = "thawornHuB",
				Content = string.format("ยกรถลอยข้ามไปตรงกลางเรียบร้อย (Z: %.1f%s)", centerZ, isAtPlot and " | ข้ามซุ้มกิจกรรม" or ""),
				Duration = 3,
				Image = 4483362458,
			})
		else
			Rayfield:Notify({
				Title = "thawornHuB",
				Content = "ไม่พบรถในขณะนี้ กรุณาเรียกรถก่อน",
				Duration = 3,
				Image = 4483362458,
			})
		end
	end,
})

FarmTab:CreateToggle({
	Name = "End Run on Stall (Zombies Stop Car)",
	CurrentValue = CONFIG.endOnStall,
	Flag = "EndOnStall",
	Callback = function(val)
		CONFIG.endOnStall = val
	end,
})

FarmTab:CreateButton({
	Name = "Drive Once (Manual Run)",
	Callback = function()
		task.spawn(doRun, true)
	end,
})

-- TAB: Hollow Event
local EventTab = Window:CreateTab("🎃 Hollow Event", 4483362458)
EventTab:CreateSection("Hollow Dungeon Automation")

EventTab:CreateToggle({
	Name = "Auto Join Dungeon (เข้าดันเจี้ยนอัตโนมัติเมื่อเปิด)",
	CurrentValue = CONFIG.autoDungeonJoin,
	Flag = "AutoDungeonJoin",
	Callback = function(val)
		CONFIG.autoDungeonJoin = val
	end,
})

EventTab:CreateToggle({
	Name = "Auto Wave Runner (Dynamic Gate Sensor เคลียร์เวฟ)",
	CurrentValue = CONFIG.autoDungeonRun,
	Flag = "AutoDungeonRun",
	Callback = function(val)
		CONFIG.autoDungeonRun = val
	end,
})

EventTab:CreateToggle({
	Name = "Auto Claim Rewards (กดรับรางวัล CLAIM อัตโนมัติ)",
	CurrentValue = CONFIG.autoDungeonClaim,
	Flag = "AutoDungeonClaim",
	Callback = function(val)
		CONFIG.autoDungeonClaim = val
	end,
})

EventTab:CreateButton({
	Name = "Enter Hollow Dungeon Now (กดเข้าดันเจี้ยนทันที)",
	Callback = function()
		local joined = tryJoinDungeon()
		Rayfield:Notify({
			Title = "thawornHuB",
			Content = joined and "ส่งคำสั่งเข้าดันเจี้ยนเรียบร้อย" or "ปุ่มดันเจี้ยนยังไม่พร้อมใช้งาน",
			Duration = 3,
			Image = 4483362458,
		})
	end,
})

EventTab:CreateSection("Event Milestones & Quests")

EventTab:CreateToggle({
	Name = "Auto Claim Milestones (รับของรางวัล Zone 2-50)",
	CurrentValue = CONFIG.autoEventMilestones,
	Flag = "AutoEventMilestones",
	Callback = function(val)
		CONFIG.autoEventMilestones = val
	end,
})

EventTab:CreateToggle({
	Name = "Auto Claim Quests (รับรางวัลเควสต์กิจกรรม)",
	CurrentValue = CONFIG.autoEventQuests,
	Flag = "AutoEventQuests",
	Callback = function(val)
		CONFIG.autoEventQuests = val
	end,
})

EventTab:CreateButton({
	Name = "Claim All Event Rewards Now (กดรับรางวัลทั้งหมดทันที)",
	Callback = function()
		claimEventMilestones()
		claimEventQuests()
		claimDungeonResults()
		Rayfield:Notify({
			Title = "thawornHuB",
			Content = "กดรับรางวัลกิจกรรมทั้งหมดเรียบร้อย",
			Duration = 3,
			Image = 4483362458,
		})
	end,
})

EventTab:CreateSection("Event Shop Automation")

EventTab:CreateToggle({
	Name = "Auto Buy Shop (ซื้อไอเทมอัตโนมัติเมื่อเหรียญพอ)",
	CurrentValue = CONFIG.autoEventShop,
	Flag = "AutoEventShop",
	Callback = function(val)
		CONFIG.autoEventShop = val
	end,
})

EventTab:CreateDropdown({
	Name = "Target Item to Buy (เลือกไอเทมที่จะซื้อ)",
	Options = {
		"None",
		"Hollow Blaster (15.0K)",
		"Crypt Engine",
		"Phantom Turbo",
		"Bone Repeater",
		"Spectral Wheel",
		"Soul Lantern Fuel",
		"Graveyard Wheel",
		"Bone Ram",
	},
	CurrentOption = { CONFIG.eventShopTarget },
	Flag = "EventShopTarget",
	Callback = function(opt)
		CONFIG.eventShopTarget = type(opt) == "table" and opt[1] or opt
	end,
})

EventTab:CreateButton({
	Name = "Buy Target Item Now (กดซื้อไอเทมเป้าหมายทันที)",
	Callback = function()
		buyEventShopTarget()
		Rayfield:Notify({
			Title = "thawornHuB",
			Content = "ส่งคำขอซื้อไอเทมเป้าหมายเรียบร้อย",
			Duration = 3,
			Image = 4483362458,
		})
	end,
})

-- TAB 2: Roll & Buy
local RollTab = Window:CreateTab("Roll & Buy", 4483362458)
RollTab:CreateSection("Roll Automation")

RollTab:CreateToggle({
	Name = "Auto Roll Machines",
	CurrentValue = CONFIG.autoRoll,
	Flag = "AutoRoll",
	Callback = function(val)
		CONFIG.autoRoll = val
	end,
})

RollTab:CreateToggle({
	Name = "Roll Blocks Station (Engines/Tanks/Wheels)",
	CurrentValue = CONFIG.rollBlocks,
	Flag = "RollBlocks",
	Callback = function(val)
		CONFIG.rollBlocks = val
	end,
})

RollTab:CreateToggle({
	Name = "Roll Weapons Station (Guns/Bars/Launchers)",
	CurrentValue = CONFIG.rollWeapons,
	Flag = "RollWeapons",
	Callback = function(val)
		CONFIG.rollWeapons = val
	end,
})

RollTab:CreateSlider({
	Name = "Rolls Per Cycle",
	Range = {1, 30},
	Increment = 1,
	Suffix = " rolls",
	CurrentValue = CONFIG.rollsPerCycle,
	Flag = "RollsPerCycle",
	Callback = function(val)
		CONFIG.rollsPerCycle = val
	end,
})

RollTab:CreateSection("Buying & Holding")

RollTab:CreateToggle({
	Name = "Auto Buy Upgrades (Stat Improvement Only)",
	CurrentValue = CONFIG.autoBuy,
	Flag = "AutoBuy",
	Callback = function(val)
		CONFIG.autoBuy = val
	end,
})

RollTab:CreateToggle({
	Name = "Hold Rare Upgrades (Save Cash While Farming)",
	CurrentValue = CONFIG.holdRare,
	Flag = "HoldRare",
	Callback = function(val)
		CONFIG.holdRare = val
	end,
})

RollTab:CreateSlider({
	Name = "Hold Threshold (Max Runs of Cash)",
	Range = {1, 50},
	Increment = 1,
	Suffix = " runs",
	CurrentValue = CONFIG.holdRuns,
	Flag = "HoldRuns",
	Callback = function(val)
		CONFIG.holdRuns = val
	end,
})

RollTab:CreateButton({
	Name = "Roll Now (Manual Cycle)",
	Callback = function()
		task.spawn(doRolls, true)
	end,
})

-- TAB 3: Auto Build
local BuildTab = Window:CreateTab("Auto Build", 4483362458)
BuildTab:CreateSection("Vehicle Customization")

BuildTab:CreateToggle({
	Name = "Auto Equip Best Parts (Upgrade in Place)",
	CurrentValue = CONFIG.autoBuild,
	Flag = "AutoBuild",
	Callback = function(val)
		CONFIG.autoBuild = val
	end,
})

BuildTab:CreateToggle({
	Name = "Mount Weapons to Free Slots",
	CurrentValue = CONFIG.addWeapons,
	Flag = "AddWeapons",
	Callback = function(val)
		CONFIG.addWeapons = val
	end,
})

BuildTab:CreateButton({
	Name = "Apply Upgrades Now",
	Callback = function()
		task.spawn(doBuild)
	end,
})

-- TAB 4: Skills & Rewards
local RewardTab = Window:CreateTab("Skills & Rewards", 4483362458)
RewardTab:CreateSection("Skill Progression")

RewardTab:CreateToggle({
	Name = "Auto Buy Skill Tree",
	CurrentValue = CONFIG.autoSkills,
	Flag = "AutoSkills",
	Callback = function(val)
		CONFIG.autoSkills = val
	end,
})

RewardTab:CreateSlider({
	Name = "Max Cash Budget Share (%)",
	Range = {10, 100},
	Increment = 5,
	Suffix = "%",
	CurrentValue = math.floor(CONFIG.skillShare * 100),
	Flag = "SkillShare",
	Callback = function(val)
		CONFIG.skillShare = val / 100
	end,
})

RewardTab:CreateButton({
	Name = "Buy Skills Now",
	Callback = function()
		task.spawn(doSkills)
	end,
})

RewardTab:CreateSection("Gifts & Extras")

RewardTab:CreateToggle({
	Name = "Auto Redeem Active Codes",
	CurrentValue = CONFIG.autoCodes,
	Flag = "AutoCodes",
	Callback = function(val)
		CONFIG.autoCodes = val
	end,
})

RewardTab:CreateToggle({
	Name = "Auto Claim Quests & Offline Cash",
	CurrentValue = CONFIG.autoQuests,
	Flag = "AutoQuests",
	Callback = function(val)
		CONFIG.autoQuests = val
	end,
})

RewardTab:CreateToggle({
	Name = "Claim Event Crates (Loot Rain / Zeus)",
	CurrentValue = CONFIG.autoDrops,
	Flag = "AutoDrops",
	Callback = function(val)
		CONFIG.autoDrops = val
	end,
})

RewardTab:CreateToggle({
	Name = "Anti-AFK (Bypass 15-Minute Rejoin)",
	CurrentValue = CONFIG.antiAfk,
	Flag = "AntiAfk",
	Callback = function(val)
		CONFIG.antiAfk = val
		applyAntiAfk()
	end,
})

RewardTab:CreateButton({
	Name = "Redeem Codes Now",
	Callback = function()
		task.spawn(doCodes)
	end,
})

-- TAB 5: Live Stats
local StatsTab = Window:CreateTab("Statistics", 4483362458)
StatsTab:CreateSection("Live Telemetry")

local StatPara = StatsTab:CreateParagraph({
	Title = "Session Overview",
	Content = "Loading live data...",
})

local VehiclePara = StatsTab:CreateParagraph({
	Title = "Vehicle Specs",
	Content = "Loading car data...",
})

task.spawn(function()
	while alive() do
		local hours = math.max((os.clock() - STATE.sessionStart) / 3600, 1 / 3600)
		local perHour = STATE.runCash / hours
		
		StatPara:Set({
			Title = "Session Overview",
			Content = string.format("Cash: %s\nRecord Distance: %s studs\nRuns Completed: %d\nEarned This Session: %s (+%s/h)\nPhase: %s",
				fmt(STATE.cash), fmt(math.max(STATE.record, STATE.bestDist)), STATE.runs, fmt(STATE.runCash), fmt(perHour), STATE.phase)
		})

		VehiclePara:Set({
			Title = "Vehicle Specs",
			Content = string.format("Top Speed: %s studs/s\nFuel Lifetime: %ss\nPlaced Parts: %d\nWeapons Mounted: %s",
				fmt(STATE.topSpeed), fmt(STATE.fuelTime), STATE.carParts, STATE.support)
		})
		task.wait(2)
	end
end)

ThawornUI:Notify({
	Title = "thawornHuB ⚡",
	Content = "Build to Kill Zombies Suite Loaded Successfully!",
	Duration = 5,
	Image = 4483362458,
})
