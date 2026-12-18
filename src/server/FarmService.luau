--!strict
-- Server-side farm state and simulation: buying, producing, the conveyor belt,
-- the collection pile, the barn sell queue, merging, riding and premium unlocks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.CapybaraFarm.Shared.Config)
local Format = require(ReplicatedStorage.CapybaraFarm.Shared.Format)
local TemplateStore = require(script.Parent.TemplateStore)

local FarmService = {}

local S: any -- shared state (see freshState)
local runtimeFolder: Folder
local capyFolder: Folder
local itemFolder: Folder
local pileFolder: Folder

local capys: { [number]: any } = {} -- uid -> entry
local belt: { any } = {}
local pileVisual: { Model } = {}
local pileSig = ""
local bags: { [Player]: { tiers: { number } } } = {}
local riding: { [Player]: number } = {} -- rider -> uid
local rideInput: { [Player]: { dir: Vector2, t: number } } = {}
local mountCooldown: { [Player]: number } = {}

local fx: any = {
	toast = function(_player: Player?, _text: string, _tone: string?) end,
	popup = function(_player: Player?, _pos: Vector3, _text: string, _tone: string?) end,
	sfx = function(_name: string, _player: Player?) end,
	openPremium = function(_player: Player, _key: string?) end,
}
local liveTime = 0

-- ---------------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------------
local function freshState()
	return {
		money = 10,
		buyTier = 1,
		sellLevel = 0,
		barnPending = 0,
		barnCash = 0,
		pile = {} :: { number },
		owned = {} :: { { uid: number, tier: number } },
		stowed = {} :: { number },
		nextUid = 1,
		prem = { autoCollect = false, autoLoot = false, doubleMoney = false },
		tutorialStep = 0,
		tutorial = { collect = 0, sold = 0, barnCollected = 0, merges = 0, ridden = false },
		stats = { earned = 0, collected = 0, soldFood = 0, merged = 0, bought = 0 },
	}
end

function FarmService.getState()
	return S
end

function FarmService.setFx(newFx)
	fx = newFx
end

function FarmService.init()
	local worldRoot = Workspace:FindFirstChild("CapybaraFarm")
	assert(worldRoot, "CapybaraFarm world missing")

	runtimeFolder = worldRoot:FindFirstChild("Runtime") or Instance.new("Folder")
	runtimeFolder.Name = "Runtime"
	runtimeFolder.Parent = worldRoot
	runtimeFolder:ClearAllChildren()
	capyFolder = Instance.new("Folder")
	capyFolder.Name = "Capybaras"
	capyFolder.Parent = runtimeFolder
	itemFolder = Instance.new("Folder")
	itemFolder.Name = "BeltItems"
	itemFolder.Parent = runtimeFolder
	pileFolder = Instance.new("Folder")
	pileFolder.Name = "Pile"
	pileFolder.Parent = runtimeFolder

	S = freshState()
	capys = {}
	belt = {}
	pileVisual = {}
	pileSig = ""
end

-- ---------------------------------------------------------------------------
-- Load / save
-- ---------------------------------------------------------------------------
function FarmService.exportSave()
	return {
		money = S.money,
		buyTier = S.buyTier,
		sellLevel = S.sellLevel,
		barnPending = S.barnPending,
		barnCash = S.barnCash,
		pile = S.pile,
		owned = S.owned,
		stowed = S.stowed,
		nextUid = S.nextUid,
		prem = S.prem,
		tutorialStep = S.tutorialStep,
		tutorial = S.tutorial,
		stats = S.stats,
	}
end

function FarmService.importSave(data: any)
	if type(data) ~= "table" then
		return
	end
	local fresh = freshState()
	for key, value in pairs(data) do
		if fresh[key] ~= nil and type(value) == type(fresh[key]) then
			fresh[key] = value
		elseif key == "owned" and type(value) == "table" then
			fresh.owned = value
		elseif key == "pile" and type(value) == "table" then
			fresh.pile = value
		elseif key == "stowed" and type(value) == "table" then
			fresh.stowed = value
		end
	end
	if type(fresh.prem) ~= "table" then
		fresh.prem = freshState().prem
	end
	for k, v in pairs(freshState().prem) do
		if fresh.prem[k] == nil then
			fresh.prem[k] = v
		end
	end
	if type(fresh.tutorial) ~= "table" then
		fresh.tutorial = freshState().tutorial
	end
	if type(fresh.stats) ~= "table" then
		fresh.stats = freshState().stats
	end
	if #fresh.owned > Config.MAX_CAPYS then
		for i = #fresh.owned, Config.MAX_CAPYS + 1, -1 do
			table.remove(fresh.owned, i)
		end
	end
	S = fresh
	FarmService.sync()
end

-- ---------------------------------------------------------------------------
-- Small helpers
-- ---------------------------------------------------------------------------
local function clampPile()
	local max = Config.PILE.max
	while #S.pile > max do
		table.remove(S.pile, 1)
	end
end

function FarmService.sellRate(): number
	return Config.SELL_UPGRADES[S.sellLevel + 1].rate
end

function FarmService.moneyMult(): number
	return S.prem.doubleMoney and 2 or 1
end

function FarmService.friendBoost(): number
	local others = math.max(0, #Players:GetPlayers() - 1)
	return 1 + math.min(Config.FRIEND_BOOST_MAX, Config.FRIEND_BOOST * others)
end

function FarmService.ridingCount(): number
	local n = 0
	for _, uid in pairs(riding) do
		if capys[uid] then
			n += 1
		end
	end
	return n
end

function FarmService.bag(player: Player)
	local b = bags[player]
	if not b then
		b = { tiers = {} }
		bags[player] = b
	end
	return b
end

function FarmService.carriedValue(player: Player): number
	local v = 0
	for _, tier in ipairs(FarmService.bag(player).tiers) do
		v += Config.tierDef(tier).value
	end
	return v
end

function FarmService.pileValue(): number
	local v = 0
	for _, tier in ipairs(S.pile) do
		v += Config.tierDef(tier).value
	end
	return v
end

function FarmService.isRiding(player: Player): boolean
	return riding[player] ~= nil
end

local function playerPos(player: Player): Vector3
	local char = player.Character
	if char then
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return hrp.Position
		end
	end
	return Vector3.new(Config.POS.spawn.x, 3, Config.POS.spawn.z)
end

FarmService.playerPos = playerPos

local function humanoidOf(player: Player): Humanoid?
	local char = player.Character
	if char then
		return char:FindFirstChildOfClass("Humanoid")
	end
	return nil
end

-- ---------------------------------------------------------------------------
-- Capybara instances
-- ---------------------------------------------------------------------------
local function makeCapybaraModel(tier: number): Model
	local model = TemplateStore.capybara(tier):Clone()
	model.Parent = capyFolder
	return model
end

function FarmService.sync()
	local seen: { [number]: boolean } = {}
	for i, c in ipairs(S.owned) do
		seen[c.uid] = true
		local e = capys[c.uid]
		local p = Config.slotPos(i - 1)
		if not e then
			local def = Config.tierDef(c.tier)
			local model = makeCapybaraModel(c.tier)
			model.Name = "Capybara_" .. tostring(c.uid)
			model:PivotTo(CFrame.new(p) * CFrame.Angles(0, Config.CAPY_YAW, 0))
			e = {
				uid = c.uid,
				tier = c.tier,
				model = model,
				slot = i,
				x = p.X,
				z = p.Z,
				baseY = p.Y,
				yaw = Config.CAPY_YAW,
				timer = math.random() * def.interval * 0.7,
				eat = 0,
				pop = 0,
				phase = math.random() * 6.28,
				popping = false,
			}
			capys[c.uid] = e
		else
			if e.tier ~= c.tier then
				e.model:Destroy()
				local model = makeCapybaraModel(c.tier)
				model.Name = "Capybara_" .. tostring(c.uid)
				model:PivotTo(CFrame.new(e.x, e.baseY, e.z) * CFrame.Angles(0, e.yaw, 0))
				e.model = model
				e.tier = c.tier
				e.pop = 1
				e.eat = 1.2
				local def = Config.tierDef(c.tier)
				FarmService.burst(Vector3.new(e.x, e.baseY + 1.4, e.z), def.accent, 16)
			end
			e.slot = i
			-- a ridden capybara stays where its rider is; the rest go to their slot
			local ridden = false
			for _, uid in pairs(riding) do
				if uid == c.uid then
					ridden = true
				end
			end
			if not ridden and (e.x ~= p.X or e.z ~= p.Z or e.baseY ~= p.Y) then
				e.x, e.z, e.baseY = p.X, p.Z, p.Y
				e.yaw = Config.CAPY_YAW
				e.model:PivotTo(CFrame.new(e.x, e.baseY, e.z) * CFrame.Angles(0, e.yaw, 0))
			end
		end
	end
	for uid, e in pairs(capys) do
		if not seen[uid] then
			e.model:Destroy()
			capys[uid] = nil
		end
	end
end

-- Particle bursts made of small neon balls (merge, tier-up, celebrations).
local bursts: { any } = {}
function FarmService.burst(pos: Vector3, color: Color3, count: number)
	for _ = 1, math.min(count, 14) do
		local p = Instance.new("Part")
		p.Name = "Spark"
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(0.34, 0.34, 0.34)
		p.Color = color
		p.Material = Enum.Material.Neon
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CFrame = CFrame.new(pos)
		p.Parent = runtimeFolder
		local a = math.random() * math.pi * 2
		local sp = 3 + math.random() * 5
		table.insert(bursts, {
			part = p,
			vel = Vector3.new(math.cos(a) * sp * 0.6, 5 + math.random() * 5, math.sin(a) * sp * 0.6),
			life = 0.55 + math.random() * 0.45,
			max = 1,
		})
	end
end

-- ---------------------------------------------------------------------------
-- Food items on the conveyor
-- ---------------------------------------------------------------------------
local function spawnFood(e: any)
	local tier = e.tier
	local model = TemplateStore.food(tier):Clone()
	model.Name = "Food_" .. tostring(tier)
	model.Parent = itemFolder
	local from = Vector3.new(e.x, e.baseY + 1.55, e.z + 1.45)
	local to = Vector3.new(e.x, Config.BELT.feederY + 0.02, Config.BELT.feederZ)
	model:PivotTo(CFrame.new(from))
	model:ScaleTo(0.05)
	table.insert(belt, {
		tier = tier,
		model = model,
		phase = 1,
		t = 0,
		from = from,
		to = to,
		x = to.X,
		z = to.Z,
	})
end

local function rebuildPileVisual()
	local pile = S.pile
	local sig = tostring(#pile) .. "|" .. tostring(#pile > 0 and (pile[#pile] + pile[1] * 10) or 0)
	if sig == pileSig then
		return
	end
	pileSig = sig
	for _, m in ipairs(pileVisual) do
		m:Destroy()
	end
	pileVisual = {}
	local show = math.min(#pile, 22)
	for i = 1, show do
		local tier = pile[#pile - i + 1]
		local m = TemplateStore.food(tier):Clone()
		m.Parent = pileFolder
		local a = (i - 1) * 2.4
		local r = 0.6 + math.sqrt(i - 1) * 0.95
		m:PivotTo(CFrame.new(Config.PILE.x + math.cos(a) * r, 0.53 + (i % 4) * 0.12, Config.PILE.z + math.sin(a) * r) * CFrame.Angles(0, a, 0))
		m:ScaleTo(0.78)
		table.insert(pileVisual, m)
	end
end

FarmService.rebuildPile = rebuildPileVisual

-- ---------------------------------------------------------------------------
-- Economy actions
-- ---------------------------------------------------------------------------
function FarmService.buy(player: Player, count: number)
	count = math.clamp(math.floor(count or 1), 1, 100)
	local def = Config.tierDef(S.buyTier)
	local price = def.price * count
	if #S.owned + count > Config.MAX_CAPYS then
		fx.toast(player, "Farm is full! Merge Capybaras to make room.", "bad")
		fx.sfx("error", player)
		return false
	end
	if S.money < price then
		fx.toast(player, "Not enough money! You need " .. Format.money(price) .. ".", "bad")
		fx.sfx("error", player)
		return false
	end
	S.money -= price
	for _ = 1, count do
		table.insert(S.owned, { uid = S.nextUid, tier = S.buyTier })
		S.nextUid += 1
	end
	S.stats.bought += count
	FarmService.sync()
	fx.sfx("buy", player)
	fx.popup(player, playerPos(player) + Vector3.new(0, 4.2, 0), "-" .. Format.money(price), "spend")
	fx.toast(player, string.format("Bought %d %s%s!", count, def.name, count > 1 and "s" or ""), "good")
	return true
end

function FarmService.upgradeBuyTier(player: Player)
	if S.buyTier >= #Config.TIERS then
		fx.toast(player, "Already at the highest buy tier!", "bad")
		fx.sfx("error", player)
		return false
	end
	local nextTier = S.buyTier + 1
	local need = Config.TIER_UNLOCK[nextTier]
	if S.stats.bought < need then
		fx.toast(player, string.format("Buy %d Capybaras in total to unlock %s. You have bought %d.", need, Config.tierDef(nextTier).name, S.stats.bought), "bad")
		fx.sfx("error", player)
		return false
	end
	S.buyTier = nextTier
	fx.sfx("unlock", player)
	fx.toast(player, "Buy tier upgraded → " .. Config.tierDef(nextTier).name .. "!", "good")
	fx.popup(player, Vector3.new(Config.POS.upgradeTier.x, 4.6, Config.POS.upgradeTier.z), "Tier " .. tostring(nextTier) .. "!", "gain")
	return true
end

function FarmService.upgradeSell(player: Player)
	local up = Config.SELL_UPGRADES[S.sellLevel + 2]
	if not up then
		fx.toast(player, "Sell rate is maxed out!", "bad")
		fx.sfx("error", player)
		return false
	end
	if S.money < up.cost then
		fx.toast(player, string.format("Need %s to upgrade the sell rate.", Format.money(up.cost)), "bad")
		fx.sfx("error", player)
		return false
	end
	S.money -= up.cost
	S.sellLevel += 1
	fx.sfx("unlock", player)
	fx.toast(player, string.format("Sell rate upgraded: $%d per second!", up.rate), "good")
	fx.popup(player, Vector3.new(Config.POS.board.x, 8.4, Config.POS.board.z), "$" .. tostring(up.rate) .. "/s!", "gain")
	return true
end

function FarmService.collectPile(player: Player): number
	if #S.pile == 0 then
		return 0
	end
	local bag = FarmService.bag(player)
	local n = #S.pile
	for _, tier in ipairs(S.pile) do
		table.insert(bag.tiers, tier)
	end
	table.clear(S.pile)
	S.tutorial.collect = math.min(3, S.tutorial.collect + n)
	S.stats.collected += n
	pileSig = "force"
	rebuildPileVisual()
	fx.sfx("collect", player)
	fx.popup(player, Vector3.new(Config.PILE.x, 3.4, Config.PILE.z), "+" .. tostring(n) .. " food", "collect")
	return n
end

function FarmService.sellCarried(player: Player)
	local bag = FarmService.bag(player)
	local n = #bag.tiers
	if n == 0 then
		fx.toast(player, "You are not carrying any food. Collect some from the conveyor pile first.", "bad")
		fx.sfx("error", player)
		return false
	end
	local value = FarmService.carriedValue(player) * FarmService.moneyMult() * FarmService.friendBoost()
	table.clear(bag.tiers)
	S.barnPending += value
	S.stats.soldFood += n
	S.tutorial.sold += 1
	fx.sfx("deposit", player)
	fx.popup(player, Vector3.new(Config.POS.barn.x, 4.2, Config.POS.barn.z), Format.money(value) .. " queued", "collect")
	fx.toast(player, string.format("Queued %d Capybara food (%s) — it sells at $%d/s, collect the cash at the barn.", n, Format.money(value), FarmService.sellRate()), "good")
	return true
end

function FarmService.collectBarn(player: Player)
	if S.barnCash < 1 then
		fx.toast(player, "The barn has no cash yet — food sales build up cash here.", "bad")
		fx.sfx("error", player)
		return false
	end
	local amount = S.barnCash
	S.barnCash = 0
	S.money += amount
	S.stats.earned += amount
	S.tutorial.barnCollected += 1
	fx.sfx("coin", player)
	fx.popup(player, Vector3.new(Config.POS.barn.x, 4.4, Config.POS.barn.z), "+" .. Format.money(amount), "gain")
	return true
end

function FarmService.addBarnTick(dt: number, ridingBonus: number)
	if S.barnPending <= 0 then
		return 0
	end
	local rate = FarmService.sellRate() + ridingBonus
	local drain = math.min(S.barnPending, rate * dt)
	S.barnPending -= drain
	S.barnCash += drain
	return drain
end

function FarmService.addMoney(amount: number)
	S.money += amount
	S.stats.earned += amount
end

function FarmService.autoSellPile(maxItems: number): number
	if #S.pile == 0 then
		return 0
	end
	local value = 0
	local taken = math.min(maxItems, #S.pile)
	for _ = 1, taken do
		local tier = table.remove(S.pile, 1)
		value += Config.tierDef(tier).value
	end
	value = value * FarmService.moneyMult() * FarmService.friendBoost()
	S.money += value
	S.stats.earned += value
	S.stats.soldFood += taken
	pileSig = "force"
	rebuildPileVisual()
	return value
end

-- Auto Collect: moves pile food into the bag of the player nearest the pile.
function FarmService.autoCollectPile(maxItems: number): (number, Player?)
	if #S.pile == 0 then
		return 0, nil
	end
	local best: Player? = nil
	local bestD = math.huge
	local pilePos = Vector3.new(Config.PILE.x, 0, Config.PILE.z)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then
			local d = (playerPos(plr) - pilePos).Magnitude
			if d < bestD then
				bestD = d
				best = plr
			end
		end
	end
	if not best then
		return 0, nil
	end
	local bag = FarmService.bag(best)
	local taken = math.min(maxItems, #S.pile)
	for _ = 1, taken do
		local tier = table.remove(S.pile, 1)
		table.insert(bag.tiers, tier)
	end
	S.tutorial.collect = math.min(3, S.tutorial.collect + taken)
	S.stats.collected += taken
	pileSig = "force"
	rebuildPileVisual()
	fx.sfx("collect", best)
	fx.popup(best, Vector3.new(Config.PILE.x, 3.2, Config.PILE.z), "+" .. tostring(taken) .. " food", "collect")
	return taken, best
end

function FarmService.canMerge(): boolean
	for tier = 1, #Config.TIERS - 1 do
		local n = 0
		for _, c in ipairs(S.owned) do
			if c.tier == tier then
				n += 1
			end
		end
		if n >= 2 then
			return true
		end
	end
	return false
end

-- Hop onto the nearest free capybara that the farmer touches.
function FarmService.tryMountNear(player: Player, pos: Vector3)
	if riding[player] then
		return
	end
	if (mountCooldown[player] or 0) > liveTime then
		return
	end
	local best: number? = nil
	local bestD = Config.MOUNT_RADIUS
	for uid, e in pairs(capys) do
		local dx, dz = pos.X - e.x, pos.Z - e.z
		local d = math.sqrt(dx * dx + dz * dz)
		if d <= bestD then
			local taken = false
			for _, ruid in pairs(riding) do
				if ruid == uid then
					taken = true
				end
			end
			if not taken then
				best = uid
				bestD = d
			end
		end
	end
	if best then
		FarmService.mount(player, best)
	end
end

function FarmService.mergeHighest(player: Player)
	if riding[player] then
		fx.toast(player, "Hop off before merging!", "bad")
		return false
	end
	for tier = #Config.TIERS, 1, -1 do
		local matches: { number } = {}
		for i, c in ipairs(S.owned) do
			if c.tier == tier then
				table.insert(matches, i)
				if #matches == 2 then
					break
				end
			end
		end
		if #matches >= 2 then
			if tier >= #Config.TIERS then
				fx.toast(player, "Max tier reached — those Capybaras are already Mythic!", "bad")
				return false
			end
			local first, second = matches[1], matches[2]
			if first > second then
				first, second = second, first
			end
			local merged = { uid = S.nextUid, tier = tier + 1 }
			S.nextUid += 1
			table.remove(S.owned, second)
			table.remove(S.owned, first)
			table.insert(S.owned, merged)
			S.tutorial.merges += 1
			S.stats.merged += 1
			FarmService.sync()
			fx.sfx("merge", player)
			local def = Config.tierDef(tier + 1)
			fx.toast(player, string.format("Merged two %ss → %s!", Config.tierDef(tier).name, def.name), "good")
			fx.popup(player, playerPos(player) + Vector3.new(0, 4.4, 0), def.name .. "!", "gain")
			FarmService.burst(Vector3.new(Config.POS.merge.x, 1.6, Config.POS.merge.z), def.accent, 20)
			local last = Config.slotPos(#S.owned - 1)
			FarmService.burst(Vector3.new(last.X, last.Y + 1.4, last.Z), def.accent, 14)
			return true
		end
	end
	fx.toast(player, "You need two Capybaras of the same tier to merge.", "bad")
	return false
end

-- ---------------------------------------------------------------------------
-- Riding
-- ---------------------------------------------------------------------------
function FarmService.mount(player: Player, uid: number): boolean
	if riding[player] then
		return false
	end
	if (mountCooldown[player] or 0) > liveTime then
		return false
	end
	local e = capys[uid]
	if not e then
		return false
	end
	for _, other in pairs(riding) do
		if other == uid then
			return false
		end
	end
	local char = player.Character
	local hum = humanoidOf(player)
	if not char or not hum then
		return false
	end
	local seat = e.model:FindFirstChild("Seat")
	if not seat or not seat:IsA("Seat") then
		return false
	end
	local seatPart = seat :: Seat
	if seatPart.Occupant ~= nil then
		return false
	end
	-- Seat:Sit is the way to seat a character (Humanoid has no Sit method)
	seatPart:Sit(hum)
	if seatPart.Occupant ~= hum then
		return false
	end
	riding[player] = uid
	S.tutorial.ridden = true
	fx.sfx("mount", player)
	local def = Config.tierDef(e.tier)
	fx.toast(player, string.format("You are riding a %s! (+$%d/s — press Space or Hop Off to hop off)", def.name, Config.RIDE_INCOME), "good")
	return true
end

function FarmService.dismount(player: Player, silent: boolean?)
	local uid = riding[player]
	if not uid then
		return false
	end
	riding[player] = nil
	-- a seat has a 3 second re-sit cooldown for the same character
	mountCooldown[player] = liveTime + 3.2
	rideInput[player] = nil
	local e = capys[uid]
	local hum = humanoidOf(player)
	if hum then
		-- jumping / removing the seat weld stands the character up
		if e then
			-- destroying the SeatWeld stands the character up (Seat.Occupant is read-only)
			local seat = e.model:FindFirstChild("Seat")
			if seat then
				local weld = seat:FindFirstChild("SeatWeld")
				if weld then
					weld:Destroy()
				end
			end
		end
		hum.Sit = false
		hum.Jump = true
	end
	local char = player.Character
	if e and char then
		-- put the farmer down next to the capybara and the capybara back in its row
		task.defer(function()
			if char.Parent then
				local base = Vector3.new(e.x, e.baseY, e.z)
				char:PivotTo(CFrame.new(base + Vector3.new(0, 3.2, 3.0)))
			end
		end)
	end
	if e then
		local p = Config.slotPos(e.slot - 1)
		e.x, e.z, e.baseY = p.X, p.Z, p.Y
		e.yaw = Config.CAPY_YAW
		e.timer = e.timer
		e.model:PivotTo(CFrame.new(e.x, e.baseY, e.z) * CFrame.Angles(0, e.yaw, 0))
	end
	if not silent then
		fx.sfx("collect", player)
	end
	return true
end

function FarmService.stow(player: Player)
	local uid = riding[player]
	if not uid then
		return false
	end
	local idx = nil
	for i, c in ipairs(S.owned) do
		if c.uid == uid then
			idx = i
			break
		end
	end
	if not idx then
		return false
	end
	local tier = S.owned[idx].tier
	FarmService.dismount(player, true)
	table.remove(S.owned, idx)
	table.insert(S.stowed, tier)
	FarmService.sync()
	fx.sfx("collect", player)
	fx.toast(player, string.format("Stowed away a %s. It stopped producing until you bring it back.", Config.tierDef(tier).name), "good")
	return true
end

function FarmService.unstow(player: Player)
	if #S.stowed == 0 then
		fx.toast(player, "No stowed Capybaras.", "bad")
		fx.sfx("error", player)
		return false
	end
	if #S.owned >= Config.MAX_CAPYS then
		fx.toast(player, "Farm is full! Merge capybaras to make room.", "bad")
		fx.sfx("error", player)
		return false
	end
	local tier = table.remove(S.stowed)
	table.insert(S.owned, { uid = S.nextUid, tier = tier })
	S.nextUid += 1
	FarmService.sync()
	fx.sfx("buy", player)
	fx.toast(player, "Brought back a " .. Config.tierDef(tier).name .. "!", "good")
	return true
end

function FarmService.setRideInput(player: Player, dir: Vector2)
	-- The client sends its steering direction ~20 times a second (zero when the
	-- keys are released); each input is valid for a short window.
	rideInput[player] = { dir = dir, t = liveTime }
end

function FarmService.releasePlayer(player: Player)
	if riding[player] then
		FarmService.dismount(player, true)
	end
	bags[player] = nil
	rideInput[player] = nil
	mountCooldown[player] = nil
end

-- ---------------------------------------------------------------------------
-- Premium (dev unlocks, same as the browser game)
-- ---------------------------------------------------------------------------
function FarmService.unlockPremium(player: Player, key: string)
	local def = Config.PREMIUM[key]
	if not def then
		return false
	end
	if S.prem[key] then
		fx.toast(player, def.label .. " is already unlocked!", "good")
		return false
	end
	S.prem[key] = true
	fx.sfx("unlock", player)
	fx.toast(player, def.label .. " unlocked (dev unlock)!", "good")
	return true
end

function FarmService.claimPack(player: Player, id: string)
	for _, pack in ipairs(Config.CASH_PACKS) do
		if pack.id == id then
			FarmService.addMoney(pack.amount)
			fx.sfx("coin", player)
			fx.toast(player, string.format("Dev claim: +%s (cash packs are a dev placeholder until payments are connected)", Format.money(pack.amount)), "good")
			fx.popup(player, playerPos(player) + Vector3.new(0, 4.2, 0), "+" .. Format.money(pack.amount), "gain")
			return true
		end
	end
	return false
end

function FarmService.reset(player: Player)
	FarmService.dismount(player, true)
	local keep = S.prem
	S = freshState()
	S.prem = keep
	for _, plr in ipairs(Players:GetPlayers()) do
		if bags[plr] then
			table.clear(bags[plr].tiers)
		end
	end
	pileSig = "force"
	rebuildPileVisual()
	FarmService.sync()
	fx.sfx("unlock", player)
	fx.toast(player, "Progress reset. Fresh farm, fresh $10!", "good")
end

-- ---------------------------------------------------------------------------
-- Tutorial
-- ---------------------------------------------------------------------------
function FarmService.advanceTutorial()
	local changed = false
	while S.tutorialStep < #Config.TUTORIAL do
		local step = Config.TUTORIAL[S.tutorialStep + 1]
		if step.done(S) then
			S.tutorialStep += 1
			changed = true
		else
			break
		end
	end
	return changed
end

function FarmService.tutorialInfo()
	local step = Config.TUTORIAL[S.tutorialStep + 1]
	if not step then
		return nil
	end
	return {
		step = step,
		index = S.tutorialStep,
		progress = step.progress and step.progress(S) or "",
		target = step.target(S),
	}
end

-- ---------------------------------------------------------------------------
-- Per-frame simulation
-- ---------------------------------------------------------------------------
function FarmService.update(dt: number, t: number)
	liveTime = t
	local BELT = Config.BELT
	local PILE = Config.PILE

	-- capybaras: production + idle animation
	for uid, e in pairs(capys) do
		local ridden = false
		for _, ruid in pairs(riding) do
			if ruid == uid then
				ridden = true
			end
		end
		if not ridden then
			local def = Config.tierDef(e.tier)
			e.timer += dt
			if e.timer >= def.interval then
				if #belt < BELT.maxItems and #S.pile < PILE.max then
					e.timer = 0
					e.eat = 1.1
					spawnFood(e)
				else
					e.timer = def.interval
				end
			end
			if e.eat > 0 then
				e.eat = math.max(0, e.eat - dt)
			end
			if e.pop > 0 then
				e.pop = math.max(0, e.pop - dt * 2.4)
			end
			local bob = math.sin(t * 2 + e.phase) * 0.06
			local tilt = 0
			if e.eat > 0 then
				tilt = -0.12 * math.sin(math.min(1, e.eat) * math.pi)
			end
			e.model:PivotTo(CFrame.new(e.x, e.baseY + bob, e.z) * CFrame.Angles(tilt, e.yaw, 0))
			-- pop scale on a fresh merge
			if e.pop > 0 then
				e.model:ScaleTo(1 + math.sin(e.pop * math.pi) * 0.3)
				e.popping = true
			elseif e.popping then
				e.popping = false
				e.model:ScaleTo(1)
			end
		end
	end

	-- ridden capybaras follow the client's ride input
	for player, uid in pairs(riding) do
		local e = capys[uid]
		local hum = humanoidOf(player)
		if not e or not hum then
			riding[player] = nil
			rideInput[player] = nil
		else
			local inp = rideInput[player]
			local dir: Vector2? = nil
			if inp and (liveTime - inp.t) <= 0.3 then
				dir = inp.dir
			end
			if dir and dir.Magnitude > 0.08 then
				dir = dir.Unit
				local step = Config.RIDE_SPEED * dt
				local nx, nz = e.x + dir.X * step, e.z + dir.Y * step
				local gy = Config.groundY(nx, nz)
				if gy then
					e.x, e.z, e.baseY = nx, nz, gy
				else
					gy = Config.groundY(nx, e.z)
					if gy then
						e.x, e.baseY = nx, gy
					end
					gy = Config.groundY(e.x, nz)
					if gy then
						e.z, e.baseY = nz, gy
					end
				end
				e.yaw = math.atan2(dir.X, dir.Y) + Config.CAPY_YAW
			end
			local bob = math.sin(t * 9) * 0.08
			e.model:PivotTo(CFrame.new(e.x, e.baseY + bob, e.z) * CFrame.Angles(math.sin(t * 4.5) * 0.03, e.yaw, 0))
		end
	end

	-- belt items
	for i = #belt, 1, -1 do
		local it = belt[i]
		if it.phase == 1 then
			it.t += dt * 3.4
			local k = math.min(1, it.t)
			local arc = math.sin(k * math.pi) * 1.4
			local pos = it.from:Lerp(it.to, k) + Vector3.new(0, arc, 0)
			it.model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, t * 3, 0))
			it.model:ScaleTo(math.max(0.05, k * 1.7))
			if k >= 1 then
				it.phase = 2
				it.x = it.to.X
				it.z = BELT.feederZ
				it.model:ScaleTo(1)
			end
		elseif it.phase == 2 then
			local dir = it.x > 0.4 and -1 or (it.x < -0.4 and 1 or 0)
			it.x += dir * BELT.speed * dt
			if dir == 0 or math.abs(it.x) <= 0.8 then
				it.x = 0
				it.z = BELT.feederZ
				it.phase = 3
			end
			local y = BELT.feederY + 0.02 + math.sin(t * 5 + i) * 0.02
			it.model:PivotTo(CFrame.new(it.x, y, it.z) * CFrame.Angles(0, i * 0.7, 0))
		else
			it.z += BELT.speed * dt
			local y = BELT.feederY + 0.02 + math.sin(t * 5 + i) * 0.02
			it.model:PivotTo(CFrame.new(0, y, it.z) * CFrame.Angles(0, t * 1.2 + i, 0))
			if it.z >= BELT.centralZ1 then
				it.model:Destroy()
				table.remove(belt, i)
				if #S.pile < PILE.max then
					table.insert(S.pile, it.tier)
				end
			end
		end
	end

	rebuildPileVisual()

	-- particle bursts
	for i = #bursts, 1, -1 do
		local b = bursts[i]
		b.life -= dt
		if b.life <= 0 then
			b.part:Destroy()
			table.remove(bursts, i)
		else
			b.vel += Vector3.new(0, -26 * dt, 0)
			local p = b.part.Position + b.vel * dt
			if p.Y < 0.25 then
				p = Vector3.new(p.X, 0.25, p.Z)
				b.vel = Vector3.new(b.vel.X * 0.6, math.abs(b.vel.Y) * 0.35, b.vel.Z * 0.6)
			end
			b.part.CFrame = CFrame.new(p) * CFrame.Angles(t * 4, t * 3, 0)
			b.part.Transparency = math.clamp(1 - b.life / 0.35, 0, 1)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Replicated state (attributes on ReplicatedStorage.CapybaraFarm.State)
-- ---------------------------------------------------------------------------
local lastAttrs: { [string]: any } = {}

function FarmService.publish(force: boolean?)
	local folder = ReplicatedStorage.CapybaraFarm:FindFirstChild("State")
	if not folder then
		return
	end
	local function setAttr(name: string, value: any)
		if not force and lastAttrs[name] == value then
			return
		end
		lastAttrs[name] = value
		folder:SetAttribute(name, value)
	end
	setAttr("Money", math.floor(S.money))
	setAttr("BuyTier", S.buyTier)
	setAttr("SellLevel", S.sellLevel)
	setAttr("SellRate", FarmService.sellRate())
	setAttr("BarnPending", math.floor(S.barnPending))
	setAttr("BarnCash", math.floor(S.barnCash))
	setAttr("PileCount", #S.pile)
	setAttr("OwnedCount", #S.owned)
	setAttr("StowedCount", #S.stowed)
	setAttr("FriendBoost", math.floor(FarmService.friendBoost() * 100 + 0.5))
	setAttr("Online", #Players:GetPlayers())
	setAttr("PremDoubleMoney", S.prem.doubleMoney)
	setAttr("PremAutoCollect", S.prem.autoCollect)
	setAttr("PremAutoLoot", S.prem.autoLoot)
	setAttr("TutorialStep", S.tutorialStep)
	setAttr("StatsEarned", math.floor(S.stats.earned))
	setAttr("StatsSoldFood", math.floor(S.stats.soldFood))
	setAttr("StatsMerged", S.stats.merged)
	setAttr("StatsBought", S.stats.bought)
	local counts: { [number]: number } = {}
	local stowedCounts: { [number]: number } = {}
	for _, c in ipairs(S.owned) do
		counts[c.tier] = (counts[c.tier] or 0) + 1
	end
	for _, tier in ipairs(S.stowed) do
		stowedCounts[tier] = (stowedCounts[tier] or 0) + 1
	end
	for tier = 1, #Config.TIERS do
		setAttr("Owned" .. tier, counts[tier] or 0)
		setAttr("Stowed" .. tier, stowedCounts[tier] or 0)
	end
	local tut = FarmService.tutorialInfo()
	setAttr("TutorialTitle", tut and tut.step.title or "")
	setAttr("TutorialText", tut and tut.step.text or "")
	setAttr("TutorialProgress", tut and tut.progress or "")

	local stowedCount = #S.stowed
	for _, plr in ipairs(Players:GetPlayers()) do
		local bag = FarmService.bag(plr)
		local bc, bv = #bag.tiers, FarmService.carriedValue(plr)
		if plr:GetAttribute("BagCount") ~= bc then
			plr:SetAttribute("BagCount", bc)
		end
		if plr:GetAttribute("BagValue") ~= bv then
			plr:SetAttribute("BagValue", bv)
		end
		local r = riding[plr] ~= nil
		if plr:GetAttribute("Riding") ~= r then
			plr:SetAttribute("Riding", r)
		end
		if plr:GetAttribute("StowedCount") ~= stowedCount then
			plr:SetAttribute("StowedCount", stowedCount)
		end
	end
end

return FarmService
