--!strict
-- My Capybara Farm — server entry point. Builds the world, wires the remotes,
-- loads and saves the shared co-op farm and runs the game loop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")

local Config = require(ReplicatedStorage.CapybaraFarm.Shared.Config)
local Format = require(ReplicatedStorage.CapybaraFarm.Shared.Format)
local TemplateStore = require(script.Parent.TemplateStore)
local WorldBuilder = require(script.Parent.WorldBuilder)
local FarmService = require(script.Parent.FarmService)
local PadService = require(script.Parent.PadService)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- ---------------------------------------------------------------------------
-- Templates, world, remotes
-- ---------------------------------------------------------------------------
TemplateStore.init()

local farmRS = ReplicatedStorage:FindFirstChild("CapybaraFarm")
if not farmRS then
	farmRS = Instance.new("Folder")
	farmRS.Name = "CapybaraFarm"
	farmRS.Parent = ReplicatedStorage
end

local function ensureFolder(parent: Instance, name: string): Folder
	local f = parent:FindFirstChild(name)
	if f and not f:IsA("Folder") then
		f:Destroy()
		f = nil
	end
	if not f then
		local nf = Instance.new("Folder")
		nf.Name = name
		nf.Parent = parent
		f = nf
	end
	local folder = f :: Folder
	folder:ClearAllChildren()
	return folder
end

local stateFolder = ensureFolder(farmRS, "State")
local remotes = ensureFolder(farmRS, "Remotes")

local function newRemote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local fxRemote = newRemote("Fx")
local actionRemote = newRemote("Action")
local rideRemote = newRemote("Ride")

local function sendFx(player: Player?, payload: any)
	if player then
		if player.Parent then
			fxRemote:FireClient(player, payload)
		end
	else
		fxRemote:FireAllClients(payload)
	end
end

local world = WorldBuilder.build()
FarmService.init()
PadService.init(world)

FarmService.setFx({
	toast = function(player, text, tone)
		sendFx(player, { kind = "toast", text = text, tone = tone or "" })
	end,
	popup = function(player, pos, text, tone)
		sendFx(player, { kind = "popup", pos = pos, text = text, tone = tone or "" })
	end,
	sfx = function(name, player)
		sendFx(player, { kind = "sfx", name = name })
	end,
	openPremium = function(player, key)
		sendFx(player, { kind = "openPremium", key = key or "" })
	end,
})
PadService.openPremium = function(player, key)
	sendFx(player, { kind = "openPremium", key = key or "" })
end
PadService.activeToast = function(player, text, tone)
	sendFx(player, { kind = "toast", text = text, tone = tone or "good" })
end

-- ---------------------------------------------------------------------------
-- Saving (the farm is shared co-op, so one save per server)
-- ---------------------------------------------------------------------------
local DATA_KEY = "capybara_farm_coop_v1"
local dataStore: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("CapybaraFarm")
	end)
	if ok then
		dataStore = result
	end
end

local function loadGame()
	if not dataStore then
		return
	end
	local ok, data = pcall(function()
		return (dataStore :: DataStore):GetAsync(DATA_KEY)
	end)
	if ok and data then
		local ok2, err = pcall(function()
			FarmService.importSave(data)
		end)
		if not ok2 then
			warn("[CapybaraFarm] could not import save: " .. tostring(err))
		end
	elseif not ok then
		warn("[CapybaraFarm] DataStore load failed (Studio needs API access on): " .. tostring(data))
	end
end

local function saveGame()
	if not dataStore then
		return
	end
	local ok, err = pcall(function()
		(dataStore :: DataStore):SetAsync(DATA_KEY, FarmService.exportSave())
	end)
	if not ok then
		warn("[CapybaraFarm] DataStore save failed: " .. tostring(err))
	end
end

loadGame()
FarmService.sync()
FarmService.publish(true)

-- ---------------------------------------------------------------------------
-- Players
-- ---------------------------------------------------------------------------
local function placeCharacter(player: Player, character: Model)
	local hum = character:WaitForChild("Humanoid") :: Humanoid
	hum.WalkSpeed = Config.WALK_SPEED
	hum.UseJumpPower = true
	hum.JumpPower = 50
	local _hrp = character:WaitForChild("HumanoidRootPart")
	task.defer(function()
		if character.Parent and player.Character == character then
			character:PivotTo(CFrame.new(Config.POS.spawn.x, 3.4, Config.POS.spawn.z))
		end
	end)
	hum.Died:Connect(function()
		FarmService.dismount(player, true)
	end)
end

local function onPlayerAdded(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	stats.Parent = player
	local cash = Instance.new("IntValue")
	cash.Name = "Cash"
	cash.Value = math.floor(FarmService.getState().money)
	cash.Parent = stats
	player:SetAttribute("BagCount", 0)
	player:SetAttribute("BagValue", 0)
	player:SetAttribute("Riding", false)
	player:SetAttribute("StowedCount", #FarmService.getState().stowed)
	player:SetAttribute("Sound", true)

	player.CharacterAdded:Connect(function(character)
		placeCharacter(player, character)
	end)
	if player.Character then
		placeCharacter(player, player.Character)
	end

	sendFx(nil, { kind = "toast", text = player.DisplayName .. " joined the farm!", tone = "good" })
	task.delay(1.5, function()
		FarmService.publish()
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	PadService.releasePlayer(player)
	FarmService.releasePlayer(player)
	FarmService.publish()
end)

actionRemote.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
	if type(action) ~= "string" then
		return
	end
	if action == "Buy" then
		FarmService.buy(player, tonumber(arg) or 1)
	elseif action == "UpgradeTier" then
		FarmService.upgradeBuyTier(player)
	elseif action == "UpgradeSell" then
		FarmService.upgradeSell(player)
	elseif action == "UnlockPremium" then
		FarmService.unlockPremium(player, tostring(arg))
	elseif action == "Pack" then
		FarmService.claimPack(player, tostring(arg))
	elseif action == "Stow" then
		FarmService.stow(player)
	elseif action == "Unstow" then
		FarmService.unstow(player)
	elseif action == "Dismount" then
		FarmService.dismount(player)
	elseif action == "Reset" then
		FarmService.reset(player)
		saveGame()
	end
end)

rideRemote.OnServerEvent:Connect(function(player: Player, dir: any)
	if typeof(dir) ~= "Vector2" then
		return
	end
	local m = dir.Magnitude
	if m > 1 then
		dir = dir / m
	end
	FarmService.setRideInput(player, dir)
end)

-- ---------------------------------------------------------------------------
-- Sign board / pad labels
-- ---------------------------------------------------------------------------
local function updateLabels()
	local S = FarmService.getState()
	local gold = rgb(255, 226, 120)
	local red = rgb(255, 110, 110)
	local green = rgb(140, 255, 150)
	local d = Config.tierDef(S.buyTier)

	-- every floating label is four attributes the client draws in screen space
	local function setL(id: string, title: string, price: string, sub: string, color: Color3)
		stateFolder:SetAttribute(id .. "_t", title)
		stateFolder:SetAttribute(id .. "_p", price)
		stateFolder:SetAttribute(id .. "_s", sub)
		stateFolder:SetAttribute(id .. "_c", color)
	end

	for _, pad in ipairs(Config.POS.buyPads) do
		if pad.premium then
			if S.prem[pad.premium] then
				setL(pad.id, "Auto Loot", "UNLOCKED", "", green)
			else
				setL(pad.id, "Auto Loot", "PREMIUM " .. Config.PREMIUM.autoLoot.price, "", gold)
			end
		else
			local price = d.price * pad.count
			local full = #S.owned + pad.count > Config.MAX_CAPYS
			local poor = S.money < price
			setL(pad.id, string.format("Buy %d %s", pad.count, d.name), Format.money(price), "", (full or poor) and red or gold)
		end
	end

	setL("merge", "Merge!", "", "", gold)

	if S.buyTier < #Config.TIERS then
		local nextT = S.buyTier + 1
		local need = Config.TIER_UNLOCK[nextT]
		local have = math.min(S.stats.bought, need)
		local ready = S.stats.bought >= need
		setL("upgradeTier", "Upgrade Buy Tier", string.format("%s ▸ %s", d.name, Config.tierDef(nextT).name),
			string.format("%d / %d bought", have, need), ready and gold or rgb(230, 230, 230))
	else
		setL("upgradeTier", "Upgrade Buy Tier", "MAX — every tier unlocked!", "", gold)
	end

	if S.prem.autoCollect then
		setL("autoCollect", "Auto Collect", "UNLOCKED", "", green)
	else
		setL("autoCollect", "Auto Collect", "PREMIUM " .. Config.PREMIUM.autoCollect.price, "", gold)
	end

	local carriedCount, carriedValue = 0, 0
	for _, plr in ipairs(Players:GetPlayers()) do
		carriedCount += #FarmService.bag(plr).tiers
		carriedValue += FarmService.carriedValue(plr) * FarmService.moneyMult() * FarmService.friendBoost()
	end
	local riding = FarmService.ridingCount() > 0
	if carriedCount > 0 then
		setL("barn", "Sell Capybara Food", "+" .. Format.money(carriedValue), string.format("%d food in your bag", carriedCount), gold)
	elseif S.barnCash >= 1 then
		setL("barn", "Collect Cash", Format.money(S.barnCash), "sold and waiting", gold)
	elseif S.barnPending >= 1 then
		local rate = FarmService.sellRate() + (riding and Config.RIDE_INCOME or 0)
		setL("barn", "Selling Capybara Food", Format.money(S.barnPending), string.format("$%d per second", rate), gold)
	else
		setL("barn", "Deposit Capybara Food", "Sell your bag here", "", rgb(240, 240, 240))
	end

	do
		local nextUp = Config.SELL_UPGRADES[S.sellLevel + 2]
		local boostPct = math.floor((FarmService.friendBoost() - 1) * 100 + 0.5)
		local revealed = #S.pile > 0 or S.stats.soldFood > 0 or carriedCount > 0
		local pileTxt = revealed and tostring(#S.pile) or "?"
		local sub = string.format(
			"%s\nSell queue: %s @ $%d/s\n+$%d per second while riding\nCash ready: %s",
			boostPct > 0 and string.format("(Friend Boost +%d%%)", boostPct) or "(No Friend Boost)",
			Format.money(S.barnPending), FarmService.sellRate(), Config.RIDE_INCOME, Format.money(S.barnCash)
		)
		local nextTxt = nextUp and string.format("%s — %s", nextUp.label, Format.money(nextUp.cost)) or "Sell rate MAX"
		setL("board", "Selling Capybara Food", "🌿 " .. pileTxt, sub .. "\n" .. nextTxt, gold)
	end

	if #S.pile > 0 then
		setL("pile", "Capybara Food", tostring(#S.pile), "", gold)
	else
		setL("pile", "Collection Pile", "", "Food piles up here", rgb(240, 240, 240))
	end

	setL("island", "Central Island", "", "Walk over the bridge to say hi", gold)
end

updateLabels()

-- ---------------------------------------------------------------------------
-- Main loop
-- ---------------------------------------------------------------------------
local t = 0
local labelT = 0
local pubT = 0
local saveT = 0
local autoCollectT = 0
local autoLootT = 0

RunService.Heartbeat:Connect(function(dt: number)
	dt = math.min(dt, 0.1)
	t += dt
	local S = FarmService.getState()

	-- the barn's sell queue converts to cash at the sell rate (riding adds +$2/s each)
	FarmService.addBarnTick(dt, Config.RIDE_INCOME * FarmService.ridingCount())
	FarmService.update(dt, t)
	PadService.tick(t)

	-- Auto Collect: fills your bag from the pile
	if S.prem.autoCollect then
		autoCollectT += dt
		if autoCollectT >= 0.45 then
			autoCollectT = 0
			FarmService.autoCollectPile(5)
		end
	end
	-- Auto Loot: sells straight from the pile
	if S.prem.autoLoot then
		autoLootT += dt
		if autoLootT >= 0.8 then
			autoLootT = 0
			local value = FarmService.autoSellPile(8)
			if value > 0 then
				sendFx(nil, { kind = "sfx", name = "coin" })
				sendFx(nil, { kind = "popup", pos = Vector3.new(Config.PILE.x, 3.4, Config.PILE.z), text = "+" .. Format.money(value), tone = "gain" })
			end
		end
	end

	FarmService.advanceTutorial()

	-- tutorial arrow (points from the farmer to the current goal)
	local tut = FarmService.tutorialInfo()
	if tut then
		local best: Player? = nil
		local bestD = math.huge
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr.Character then
				local pos = FarmService.playerPos(plr)
				local d2 = (pos - tut.target).Magnitude
				if d2 < bestD then
					bestD = d2
					best = plr
				end
			end
		end
		if best then
			local pos = FarmService.playerPos(best)
			local gy = Config.groundY(pos.X, pos.Z) or math.max(0, pos.Y - 3)
			WorldBuilder.updateArrow(world, Vector3.new(pos.X, gy, pos.Z), tut.target, bestD > 3.6, t)
		else
			WorldBuilder.updateArrow(world, Vector3.zero, Vector3.zero, false, t)
		end
	else
		WorldBuilder.updateArrow(world, Vector3.zero, Vector3.zero, false, t)
	end

	WorldBuilder.updateStripes(world, dt)
	WorldBuilder.updateSwimmers(world, dt, t)

	pubT += dt
	if pubT >= 0.1 then
		pubT = 0
		FarmService.publish()
		for _, plr in ipairs(Players:GetPlayers()) do
			local ls = plr:FindFirstChild("leaderstats")
			local cash = ls and ls:FindFirstChild("Cash")
			if cash and cash:IsA("IntValue") then
				cash.Value = math.floor(S.money)
			end
		end
	end

	labelT += dt
	if labelT >= 0.25 then
		labelT = 0
		updateLabels()
	end

	saveT += dt
	if saveT >= 25 then
		saveT = 0
		saveGame()
	end
end)

game:BindToClose(function()
	saveGame()
	task.wait(0.6)
end)
