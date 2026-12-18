--!strict
-- All game data and layout for My Capybara Farm (Roblox remake).
-- Everything tunable lives here: tiers, prices, sell upgrades, pads, tutorial.

local Config = {}

-- ---------------------------------------------------------------------------
-- World layout (studs). The farm is the compact "smallest end" version of the
-- browser game: 3 rows of 10 capybaras (30 in total) on a 68 x 60 platform.
-- ---------------------------------------------------------------------------
Config.WORLD = {
	farm = { x0 = -34, x1 = 34, z0 = -30, z1 = 30 },
	terrace = { x0 = -34, x1 = 34, z0 = -30, z1 = -22.5, y = 1.6 },
	step = { x0 = -34, x1 = 34, z0 = -22.5, z1 = -21.5, y = 0.8 },
	island = { x = 0, z = -66, r = 14, y = 1.6 },
	farmBridge = { x0 = -3, x1 = 3, z0 = -52, z1 = -30, y = 1.6 },
	pond = { x = -27, z = 17, rx = 5.5, rz = 5.5 },
	barnBuilding = { x = 0, z = 24.5 },
}

-- Capybara tiers (same numbers as the browser game).
Config.TIERS = {
	{ tier = 1, name = "Capybara", food = "Fresh Grass", value = 1, interval = 5.0, price = 7, color = Color3.fromRGB(185, 138, 90), accent = Color3.fromRGB(124, 207, 82), foodMesh = "grass", foodTint = Color3.fromRGB(120, 215, 85), accessory = "none" },
	{ tier = 2, name = "Meadow Capybara", food = "Water Lily", value = 4, interval = 5.5, price = 40, color = Color3.fromRGB(197, 154, 104), accent = Color3.fromRGB(143, 224, 106), foodMesh = "lily", foodTint = Color3.fromRGB(255, 255, 255), accessory = "lilypad" },
	{ tier = 3, name = "River Capybara", food = "Reeds", value = 16, interval = 6.0, price = 240, color = Color3.fromRGB(169, 127, 85), accent = Color3.fromRGB(95, 191, 106), foodMesh = "reeds", foodTint = Color3.fromRGB(150, 200, 95), accessory = "reedcrown" },
	{ tier = 4, name = "Marsh Capybara", food = "Sedge Bundle", value = 70, interval = 6.5, price = 1400, color = Color3.fromRGB(156, 115, 72), accent = Color3.fromRGB(73, 168, 95), foodMesh = "grass", foodTint = Color3.fromRGB(70, 160, 80), accessory = "flower" },
	{ tier = 5, name = "Golden Capybara", food = "Golden Grass", value = 300, interval = 7.0, price = 8000, color = Color3.fromRGB(217, 169, 74), accent = Color3.fromRGB(255, 211, 77), foodMesh = "grass", foodTint = Color3.fromRGB(255, 205, 60), accessory = "goldcrown" },
	{ tier = 6, name = "Lily Capybara", food = "Lotus Bloom", value = 1300, interval = 7.5, price = 48000, color = Color3.fromRGB(201, 143, 122), accent = Color3.fromRGB(255, 143, 199), foodMesh = "lotus", foodTint = Color3.fromRGB(255, 150, 205), accessory = "lotus" },
	{ tier = 7, name = "Royal Capybara", food = "Royal Reed", value = 5500, interval = 8.0, price = 280000, color = Color3.fromRGB(169, 139, 224), accent = Color3.fromRGB(185, 140, 255), foodMesh = "reeds", foodTint = Color3.fromRGB(180, 135, 255), accessory = "royalcrown" },
	{ tier = 8, name = "Mythic Capybara", food = "Mythic Bloom", value = 24000, interval = 9.0, price = 1600000, color = Color3.fromRGB(233, 228, 245), accent = Color3.fromRGB(143, 232, 255), foodMesh = "lotus", foodTint = Color3.fromRGB(143, 232, 255), accessory = "halo" },
}

-- Capybaras bought in total (lifetime) to unlock each tier.
Config.TIER_UNLOCK = { 0, 3, 10, 25, 60, 150, 350, 800 }

function Config.tierDef(tier: number)
	tier = math.clamp(tier, 1, #Config.TIERS)
	return Config.TIERS[tier]
end

-- ---------------------------------------------------------------------------
-- Farm rows: 3 rows of 10 slots (30 capybaras max)
-- ---------------------------------------------------------------------------
Config.SLOTS_PER_ROW = 10
Config.MAX_CAPYS = 30
Config.SLOT_X0 = -18.9
Config.SLOT_DX = 4.2
Config.ROW_A = { z = -19.4, y = 0 }
Config.ROW_B = { z = -24.8, y = 1.6 }
Config.ROW_C = { z = -28.2, y = 1.6 }

function Config.slotPos(i: number)
	if i < Config.SLOTS_PER_ROW then
		return Vector3.new(Config.SLOT_X0 + i * Config.SLOT_DX, Config.ROW_A.y, Config.ROW_A.z)
	elseif i < Config.SLOTS_PER_ROW * 2 then
		local k = i - Config.SLOTS_PER_ROW
		return Vector3.new(Config.SLOT_X0 + k * Config.SLOT_DX, Config.ROW_B.y, Config.ROW_B.z)
	end
	local k = i - Config.SLOTS_PER_ROW * 2
	return Vector3.new(Config.SLOT_X0 + k * Config.SLOT_DX, Config.ROW_C.y, Config.ROW_C.z)
end

-- Conveyor belt (food hops onto the feeder belt, rides to x = 0, then slides
-- down the central belt onto the collection pile).
Config.BELT = {
	feederZ = -15.6,
	feederY = 0.5,
	x0 = -25,
	x1 = 25,
	centralZ0 = -15.6,
	centralZ1 = -7.0,
	halfW = 1.6,
	speed = 8.0,
	maxItems = 45,
}

Config.PILE = { x = 0, z = -3.8, r = 4.6, max = 200 }

-- Interaction pads (all auto-trigger when a player steps onto them).
Config.POS = {
	spawn = { x = 0, z = 4.4 },
	pile = { x = Config.PILE.x, z = Config.PILE.z, r = Config.PILE.r },
	merge = { x = 17.5, z = -4.0, r = 4.0 },
	upgradeTier = { x = -18.5, z = -5.0, r = 4.0 },
	barn = { x = 0, z = 14.0, r = 4.6 },
	board = { x = -12.0, z = 14.0, r = 4.2 },
	autoCollect = { x = 12.0, z = 10.0, r = 3.2 },
	buyPads = {
		{ id = "buy1", count = 1, x = -19.6, z = 3.0, r = 3.0 },
		{ id = "buy5", count = 5, x = -13.2, z = 3.0, r = 3.0 },
		{ id = "autoloot", count = 0, x = -6.8, z = 3.0, r = 3.0, premium = "autoLoot" },
		{ id = "buy10", count = 10, x = 6.8, z = 3.0, r = 3.0 },
		{ id = "buy25", count = 25, x = 13.2, z = 3.0, r = 3.0 },
	},
}

-- Sell-rate upgrades: the barn queue converts food value to cash at this rate.
Config.SELL_UPGRADES = {
	{ rate = 1, cost = 0, label = "Base" },
	{ rate = 2, cost = 60, label = "+1 per second" },
	{ rate = 4, cost = 500, label = "+2 per second" },
	{ rate = 8, cost = 4000, label = "+4 per second" },
	{ rate = 16, cost = 30000, label = "+8 per second" },
	{ rate = 32, cost = 200000, label = "+16 per second" },
	{ rate = 64, cost = 1500000, label = "+32 per second" },
}

Config.RIDE_INCOME = 2 -- $ per second of sell rate while riding a capybara
Config.FRIEND_BOOST = 0.25 -- +25% cash per visiting farmer
Config.FRIEND_BOOST_MAX = 1.0

Config.WALK_SPEED = 14
Config.RIDE_SPEED = 22
-- Yaw applied to capybara models when they sit in their row (the Cube 3D mesh
-- faces +Z, so 0 makes them face the conveyor belt).
Config.CAPY_YAW = 0
Config.MOUNT_RADIUS = 2.0

-- ---- Premium (testable with free "Dev unlock" buttons, like the browser game) --
Config.PREMIUM = {
	doubleMoney = { label = "2X Money", price = "$2.99", desc = "Permanently doubles the value of every food deposit (sell queue and Auto Loot)." },
	autoCollect = { label = "Auto Collect", price = "$1.99", desc = "Automatically collects food from the conveyor pile." },
	autoLoot = { label = "Auto Loot", price = "$1.99", desc = "Automatically sells food straight from the conveyor." },
}

Config.CASH_PACKS = {
	{ id = "pack100", amount = 100, label = "$100", price = "$0.99" },
	{ id = "pack5k", amount = 5000, label = "$5.00K", price = "$4.99" },
	{ id = "pack250k", amount = 250000, label = "$250.00K", price = "$19.99" },
}

-- ---- Tutorial -------------------------------------------------------------
Config.TUTORIAL = {
	{
		id = "buy1",
		title = "Buy your first Capybara",
		text = "Step onto the Buy 1 Capybara pad — it buys straight away",
		target = function(_state)
			return Vector3.new(Config.POS.buyPads[1].x, 0.4, Config.POS.buyPads[1].z)
		end,
		done = function(s)
			return #s.owned >= 1
		end,
	},
	{
		id = "collect",
		title = "Collect Capybara Food",
		text = "Step onto the food pile at the end of the conveyor to collect it",
		target = function(_state)
			return Vector3.new(Config.PILE.x, 0.4, Config.PILE.z)
		end,
		progress = function(s)
			return string.format(" (%d/3)", math.min(3, s.tutorial.collect))
		end,
		done = function(s)
			return s.tutorial.collect >= 3
		end,
	},
	{
		id = "sell",
		title = "Sell Capybara Food",
		text = "Carry your food to the barn pad — it joins the sell queue",
		target = function(_state)
			return Vector3.new(Config.POS.barn.x, 0.4, Config.POS.barn.z)
		end,
		done = function(s)
			return s.tutorial.sold >= 1
		end,
	},
	{
		id = "cash",
		title = "Collect Cash from the Barn",
		text = "Wait for the queue to sell, then step on the barn pad again to collect the cash",
		target = function(_state)
			return Vector3.new(Config.POS.barn.x, 0.4, Config.POS.barn.z)
		end,
		done = function(s)
			return s.tutorial.barnCollected >= 1
		end,
	},
	{
		id = "buy2",
		title = "Buy a second Capybara",
		text = "Step on the Buy pad again — you need two of the same tier to merge",
		target = function(_state)
			return Vector3.new(Config.POS.buyPads[1].x, 0.4, Config.POS.buyPads[1].z)
		end,
		done = function(s)
			return #s.owned >= 2
		end,
	},
	{
		id = "merge",
		title = "Merge two Capybaras",
		text = "Step onto the Merge pad to combine two Capybaras into a higher tier",
		target = function(_state)
			return Vector3.new(Config.POS.merge.x, 0.4, Config.POS.merge.z)
		end,
		done = function(s)
			return s.tutorial.merges >= 1
		end,
	},
	{
		id = "ride",
		title = "Ride a Capybara",
		text = "Walk into a Capybara to hop on — riding earns $2 per second (Space hops off)",
		target = function(s)
			if #s.owned > 0 then
				local p = Config.slotPos(0)
				return Vector3.new(p.X, 1.0, p.Z)
			end
			return Vector3.new(Config.POS.buyPads[1].x, 0.4, Config.POS.buyPads[1].z)
		end,
		done = function(s)
			return s.tutorial.ridden == true
		end,
	},
}

-- ---- Floating world labels (drawn by the client in screen space) ---------------
-- Same text the browser game pinned to each pad: title / price / sub.
Config.LABELS = {
	{ id = "buy1", pos = Vector3.new(-19.6, 4.5, 3.0), w = 190, h = 82, maxDist = 42 },
	{ id = "buy5", pos = Vector3.new(-13.2, 4.5, 3.0), w = 190, h = 82, maxDist = 42 },
	{ id = "autoloot", pos = Vector3.new(-6.8, 4.5, 3.0), w = 190, h = 82, maxDist = 42 },
	{ id = "buy10", pos = Vector3.new(6.8, 4.5, 3.0), w = 190, h = 82, maxDist = 42 },
	{ id = "buy25", pos = Vector3.new(13.2, 4.5, 3.0), w = 190, h = 82, maxDist = 42 },
	{ id = "merge", pos = Vector3.new(17.5, 5.2, -4.0), w = 170, h = 56, maxDist = 42 },
	{ id = "upgradeTier", pos = Vector3.new(-18.5, 5.6, -5.0), w = 210, h = 90, maxDist = 42 },
	{ id = "autoCollect", pos = Vector3.new(12.0, 4.5, 10.0), w = 190, h = 82, maxDist = 42 },
	{ id = "barn", pos = Vector3.new(0, 4.6, 14.0), w = 200, h = 82, maxDist = 42 },
	{ id = "pile", pos = Vector3.new(0, 4.4, -3.8), w = 180, h = 72, maxDist = 38 },
	{ id = "board", pos = Vector3.new(-12.0, 6.9, 13.4), w = 280, h = 196, maxDist = 55, fixed = true },
	{ id = "island", pos = Vector3.new(0, 11.0, -66), w = 260, h = 72, maxDist = 95, fixed = true },
}

-- ---- Ground / walkable areas ----------------------------------------------
-- Returns the height of the ground at (x, z), or nil when that spot is not
-- walkable (used by the ridden capybara, which slides along the ground).
function Config.groundY(x: number, z: number): number?
	local W = Config.WORLD
	local T = W.terrace
	if x >= T.x0 + 0.6 and x <= T.x1 - 0.6 and z >= T.z0 + 0.6 and z <= T.z1 - 0.2 then
		return T.y
	end
	local S = W.step
	if x >= S.x0 + 0.6 and x <= S.x1 - 0.6 and z >= S.z0 - 0.2 and z <= S.z1 + 0.2 then
		return S.y
	end
	local F = W.farm
	if x >= F.x0 + 0.9 and x <= F.x1 - 0.9 and z >= F.z0 + 0.9 and z <= F.z1 - 0.9 then
		return 0
	end
	local B = W.farmBridge
	if x >= B.x0 + 0.5 and x <= B.x1 - 0.5 and z >= B.z0 - 0.6 and z <= B.z1 + 1.2 then
		return B.y
	end
	local I = W.island
	if math.floor((x - I.x) ^ 2 + (z - I.z) ^ 2) <= (I.r - 0.6) ^ 2 then
		return I.y
	end
	return nil
end

return Config
