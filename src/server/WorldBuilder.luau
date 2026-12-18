--!strict
-- Builds the whole compact farm map: platform, terrace, conveyor belts,
-- pads, barn, sell board, pond, fence, Central Island, bridge and decor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage.CapybaraFarm.Shared.Config)
local TemplateStore = require(script.Parent.TemplateStore)

local WorldBuilder = {}

local function hypot(a: number, b: number): number
	return math.sqrt(a * a + b * b)
end

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function part(parent: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		p[k] = v
	end
	if props.Parent == nil then
		p.Parent = parent
	end
	return p
end

local function disc(parent: Instance, diameter: number, thickness: number, center: Vector3, color: Color3, props: { [string]: any }?): Part
	local p = part(parent, {
		Name = "Disc",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(thickness, diameter, diameter),
		CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
	})
	if props then
		for k, v in pairs(props) do
			p[k] = v
		end
	end
	return p
end

-- ---------------------------------------------------------------------------
-- Pads
-- ---------------------------------------------------------------------------
local function buildPad(world, parent: Instance, id: string, x: number, z: number, topColor: Color3, innerColor: Color3, y: number?)
	y = y or 0
	local group = Instance.new("Folder")
	group.Name = "Pad_" .. id
	group.Parent = parent

	part(group, { Name = "PadBase", Size = Vector3.new(6.4, 0.2, 6.4), CFrame = CFrame.new(x, y + 0.1, z), Color = rgb(107, 74, 47) })
	part(group, { Name = "PadTop", Size = Vector3.new(5.4, 0.14, 5.4), CFrame = CFrame.new(x, y + 0.27, z), Color = topColor })
	part(group, { Name = "PadInner", Size = Vector3.new(4.4, 0.1, 4.4), CFrame = CFrame.new(x, y + 0.37, z), Color = innerColor })

	-- glowing ring that lights up when a player steps on the pad
	local ring = {}
	for _, d in ipairs({
		{ Vector3.new(6.9, 0.07, 0.26), Vector3.new(x, y + 0.45, z - 3.25) },
		{ Vector3.new(6.9, 0.07, 0.26), Vector3.new(x, y + 0.45, z + 3.25) },
		{ Vector3.new(0.26, 0.07, 6.9), Vector3.new(x - 3.25, y + 0.45, z) },
		{ Vector3.new(0.26, 0.07, 6.9), Vector3.new(x + 3.25, y + 0.45, z) },
	}) do
		local bar = part(group, {
			Name = "Ring",
			Size = d[1],
			CFrame = CFrame.new(d[2]),
			Color = rgb(255, 227, 106),
			Material = Enum.Material.Neon,
			Transparency = 0.65,
			CanCollide = false,
		})
		table.insert(ring, bar)
	end

	local pad = { id = id, x = x, z = z, r = 3.0, ring = ring, active = false }
	world.pads[id] = pad
	return pad
end

-- ---------------------------------------------------------------------------
-- Build
-- ---------------------------------------------------------------------------
function WorldBuilder.build()
	local world: any = { pads = {}, root = Instance.new("Folder") }
	local existing = workspace:FindFirstChild("CapybaraFarm")
	if existing then
		existing:Destroy()
	end
	-- remove the template place's baseplate and spawn so our own ocean and pads show
	for _, name in ipairs({ "Baseplate", "SpawnLocation" }) do
		local old = workspace:FindFirstChild(name)
		if old and old:IsA("BasePart") then
			old:Destroy()
		end
	end
	world.root.Name = "CapybaraFarm"
	world.root.Parent = workspace
	local root: Folder = world.root

	local W = Config.WORLD
	local POS = Config.POS
	local BELT = Config.BELT
	local PILE = Config.PILE

	-- daylight -----------------------------------------------------------------
	Lighting.ClockTime = 14.2
	Lighting.Brightness = 1.6
	Lighting.ExposureCompensation = -0.3
	Lighting.Ambient = rgb(104, 108, 122)
	Lighting.OutdoorAmbient = rgb(132, 136, 152)
	Lighting.FogColor = rgb(190, 224, 250)
	Lighting.FogEnd = 900
	Lighting.GeographicLatitude = 24
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4

	-- sea ------------------------------------------------------------------------
	part(root, {
		Name = "Ocean",
		Size = Vector3.new(900, 1.2, 900),
		CFrame = CFrame.new(0, -2.8, -20),
		Color = rgb(63, 169, 230),
		Transparency = 0.12,
		Reflectance = 0.08,
		CanCollide = false,
		CanQuery = false,
		Material = Enum.Material.SmoothPlastic,
	})

	-- farm platform ---------------------------------------------------------------
	local F = W.farm
	local farmW, farmD = F.x1 - F.x0, F.z1 - F.z0
	part(root, { Name = "PlatformDirt", Size = Vector3.new(farmW, 4.2, farmD), CFrame = CFrame.new(0, -2.1, 0), Color = rgb(150, 104, 62) })
	part(root, { Name = "Grass", Size = Vector3.new(farmW + 0.2, 0.2, farmD + 0.2), CFrame = CFrame.new(0, -0.1, 0), Color = rgb(142, 216, 90) })

	-- terrace (rows B + C) -----------------------------------------------------------
	local T = W.terrace
	local S = W.step
	part(root, { Name = "TerraceDirt", Size = Vector3.new(T.x1 - T.x0, 1.52, T.z1 - T.z0), CFrame = CFrame.new(0, 0.76, (T.z0 + T.z1) / 2), Color = rgb(150, 104, 62) })
	part(root, { Name = "TerraceGrass", Size = Vector3.new(T.x1 - T.x0, 0.08, T.z1 - T.z0), CFrame = CFrame.new(0, T.y - 0.04, (T.z0 + T.z1) / 2), Color = rgb(142, 216, 90) })
	part(root, { Name = "StepDirt", Size = Vector3.new(S.x1 - S.x0, 0.72, S.z1 - S.z0), CFrame = CFrame.new(0, 0.36, (S.z0 + S.z1) / 2), Color = rgb(150, 104, 62) })
	part(root, { Name = "StepGrass", Size = Vector3.new(S.x1 - S.x0, 0.08, S.z1 - S.z0), CFrame = CFrame.new(0, S.y - 0.04, (S.z0 + S.z1) / 2), Color = rgb(142, 216, 90) })

	-- grass tufts (a light scatter, keeps the low-poly grass feel) -------------------
	local tufts = Instance.new("Folder")
	tufts.Name = "Tufts"
	tufts.Parent = root
	local rng = Random.new(7)
	for _ = 1, 54 do
		local x = -31 + rng:NextNumber() * 62
		local z = -19 + rng:NextNumber() * 46
		local blocked = math.abs(x) < 6 and z > -17 and z < 8
			or (math.abs(x - POS.merge.x) < 5.5 and math.abs(z - POS.merge.z) < 5.5)
			or (math.abs(x - POS.upgradeTier.x) < 5.5 and math.abs(z - POS.upgradeTier.z) < 5.5)
			or (math.abs(x - POS.board.x) < 7 and math.abs(z - POS.board.z) < 6)
			or (math.abs(x) < 7 and z > 7)
			or (hypot(x - W.pond.x, z - W.pond.z) < 8)
		for _, pad in ipairs(POS.buyPads) do
			if hypot(x - pad.x, z - pad.z) < 5 then
				blocked = true
			end
		end
		if not blocked then
			local s = 0.5 + rng:NextNumber() * 0.6
			part(tufts, {
				Name = "Tuft",
				Size = Vector3.new(0.16 * s, 0.5 * s, 0.16 * s),
				CFrame = CFrame.new(x, 0.24 * s, z) * CFrame.Angles(0, rng:NextNumber() * 6.28, 0),
				Color = rgb(111, 201, 74),
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
			})
		end
	end

	-- conveyor belts -------------------------------------------------------------------
	local beltFolder = Instance.new("Folder")
	beltFolder.Name = "Belts"
	beltFolder.Parent = root
	local beltLen = BELT.x1 - BELT.x0
	local beltHalf = BELT.halfW
	local beltTop = BELT.feederY
	part(beltFolder, {
		Name = "FeederBelt",
		Size = Vector3.new(beltLen, 0.16, beltHalf * 2),
		CFrame = CFrame.new((BELT.x0 + BELT.x1) / 2, beltTop - 0.08, BELT.feederZ),
		Color = rgb(74, 58, 41),
	})
	for _, z in ipairs({ BELT.feederZ - beltHalf, BELT.feederZ + beltHalf }) do
		part(beltFolder, {
			Name = "FeederRail",
			Size = Vector3.new(beltLen + 0.6, 0.62, 0.4),
			CFrame = CFrame.new((BELT.x0 + BELT.x1) / 2, 0.36, z),
			Color = rgb(107, 74, 47),
		})
	end
	local cLen = BELT.centralZ1 - BELT.centralZ0
	part(beltFolder, {
		Name = "CentralBelt",
		Size = Vector3.new(beltHalf * 2, 0.16, cLen),
		CFrame = CFrame.new(0, beltTop - 0.08, (BELT.centralZ0 + BELT.centralZ1) / 2),
		Color = rgb(74, 58, 41),
	})
	for _, x in ipairs({ -beltHalf, beltHalf }) do
		part(beltFolder, {
			Name = "CentralRail",
			Size = Vector3.new(0.4, 0.62, cLen + 0.8),
			CFrame = CFrame.new(x, 0.36, (BELT.centralZ0 + BELT.centralZ1) / 2 - 0.2),
			Color = rgb(107, 74, 47),
		})
	end
	part(beltFolder, { Name = "Junction", Size = Vector3.new(beltHalf * 2 + 0.7, 0.2, beltHalf * 2 + 0.7), CFrame = CFrame.new(0, beltTop - 0.12, BELT.feederZ), Color = rgb(107, 74, 47) })
	for x = -22, 22, 4.4 do
		for _, z in ipairs({ BELT.feederZ - beltHalf - 0.25, BELT.feederZ + beltHalf + 0.25 }) do
			part(beltFolder, {
				Name = "BeltPost",
				Size = Vector3.new(0.36, 0.8, 0.36),
				CFrame = CFrame.new(x, 0.36, z),
				Color = rgb(122, 84, 51),
				CanCollide = false,
			})
		end
	end

	-- moving chevron stripes on the belts (WorldBuilder.updateBeltStripes animates them)
	local stripes = {}
	for _, side in ipairs({ -1, 1 }) do
		for i = 0, 9 do
			local stripe = part(beltFolder, {
				Name = "Stripe",
				Size = Vector3.new(0.5, 0.06, beltHalf * 2 - 0.28),
				CFrame = CFrame.new(side * (1.6 + i * 2.5), beltTop + 0.01, BELT.feederZ),
				Color = rgb(143, 106, 69),
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
			})
			table.insert(stripes, { part = stripe, axis = "x", side = side, t = 1.6 + i * 2.5, span = 24.9, z = BELT.feederZ })
		end
	end
	for i = 0, 2 do
		local stripe = part(beltFolder, {
			Name = "Stripe",
			Size = Vector3.new(beltHalf * 2 - 0.28, 0.06, 0.5),
			CFrame = CFrame.new(0, beltTop + 0.01, BELT.centralZ0 + 1.2 + i * 2.9),
			Color = rgb(143, 106, 69),
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
		table.insert(stripes, { part = stripe, axis = "z", side = 1, t = 1.2 + i * 2.9, span = cLen - 0.6, z = 0 })
	end
	world.stripes = stripes

	-- collection pile pad --------------------------------------------------------------
	local padFolder = Instance.new("Folder")
	padFolder.Name = "Pads"
	padFolder.Parent = root
	disc(padFolder, 9.8, 0.36, Vector3.new(PILE.x, 0.18, PILE.z), rgb(107, 74, 47))
	disc(padFolder, 8.8, 0.16, Vector3.new(PILE.x, 0.38, PILE.z), rgb(159, 224, 106))
	disc(padFolder, 6.4, 0.1, Vector3.new(PILE.x, 0.47, PILE.z), rgb(142, 216, 90))
	local pileRing = disc(padFolder, 9.2, 0.05, Vector3.new(PILE.x, 0.5, PILE.z), rgb(99, 199, 68), { Material = Enum.Material.Neon, Transparency = 0.5, CanCollide = false })
	world.pads["pile"] = { id = "pile", x = PILE.x, z = PILE.z, r = PILE.r, ring = { pileRing }, active = false, flat = true }

	-- buy pads ----------------------------------------------------------------------------
	local orange = rgb(244, 138, 34)
	for _, pad in ipairs(POS.buyPads) do
		local top = pad.premium and rgb(255, 208, 56) or orange
		local inner = pad.premium and rgb(255, 226, 130) or rgb(255, 168, 62)
		local p = buildPad(world, padFolder, pad.id, pad.x, pad.z, top, inner)
		p.count = pad.count
		p.premium = pad.premium
	end

	-- merge pad (stone with a capybara face) -------------------------------------------------
	do
		buildPad(world, padFolder, "merge", POS.merge.x, POS.merge.z, rgb(111, 116, 128), rgb(138, 144, 160)).r = POS.merge.r
		part(padFolder, { Name = "MergeFace", Size = Vector3.new(3.0, 2.2, 0.6), CFrame = CFrame.new(POS.merge.x, 0.75, POS.merge.z - 0.9) * CFrame.Angles(math.rad(-16), 0, 0), Color = rgb(185, 138, 90), CanCollide = false, Shape = Enum.PartType.Ball })
			for _, sx in ipairs({ -1, 1 }) do
			part(padFolder, { Name = "MergeEar", Size = Vector3.new(0.5, 0.5, 0.4), CFrame = CFrame.new(POS.merge.x + sx * 0.85, 1.75, POS.merge.z - 1.05), Color = rgb(138, 92, 52), Shape = Enum.PartType.Ball, CanCollide = false })
			part(padFolder, { Name = "MergeEye", Size = Vector3.new(0.3, 0.3, 0.3), CFrame = CFrame.new(POS.merge.x + sx * 0.55, 1.02, POS.merge.z - 0.55), Color = rgb(42, 27, 18), Shape = Enum.PartType.Ball, CanCollide = false })
		end
		part(padFolder, { Name = "MergeSnout", Size = Vector3.new(1.3, 0.6, 0.5), CFrame = CFrame.new(POS.merge.x, 0.62, POS.merge.z + 0.15), Color = rgb(208, 160, 108), Shape = Enum.PartType.Ball, CanCollide = false })
	end

	-- upgrade buy tier pad (blue with arrow + golden capybara statue) ---------------------------
	do
		buildPad(world, padFolder, "upgradeTier", POS.upgradeTier.x, POS.upgradeTier.z, rgb(79, 179, 240), rgb(159, 220, 255))
		local x, z = POS.upgradeTier.x, POS.upgradeTier.z
		part(padFolder, { Name = "ArrowShaft", Size = Vector3.new(0.9, 0.12, 1.7), CFrame = CFrame.new(x + 0.4, 0.46, z + 1.8), Color = rgb(255, 255, 255), CanCollide = false })
		part(padFolder, { Name = "ArrowTip", Size = Vector3.new(1.5, 0.14, 1.5), CFrame = CFrame.new(x + 0.4, 0.46, z + 0.7) * CFrame.Angles(0, math.rad(45), 0), Color = rgb(255, 255, 255), CanCollide = false })
		-- golden capybara statue on a pedestal
		local sx, sz = x - 2.3, z - 1.4
		part(padFolder, { Name = "StatueBase", Size = Vector3.new(2.0, 0.5, 2.0), CFrame = CFrame.new(sx, 0.25, sz), Color = rgb(107, 74, 47), CanCollide = false })
		part(padFolder, { Name = "StatueBody", Size = Vector3.new(1.3, 1.1, 1.9), CFrame = CFrame.new(sx, 1.05, sz), Color = rgb(255, 207, 61), Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, CanCollide = false })
		part(padFolder, { Name = "StatueHead", Size = Vector3.new(0.9, 0.85, 0.85), CFrame = CFrame.new(sx, 1.5, sz + 1.0), Color = rgb(255, 207, 61), Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, CanCollide = false })
		for _, s in ipairs({ -1, 1 }) do
			part(padFolder, { Name = "StatueEar", Size = Vector3.new(0.32, 0.4, 0.28), CFrame = CFrame.new(sx + s * 0.4, 2.0, sz + 0.8), Color = rgb(255, 207, 61), Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, CanCollide = false })
		end
	end

	-- auto collect (premium) pad ---------------------------------------------------------------
	do
		local p = buildPad(world, padFolder, "autoCollect", POS.autoCollect.x, POS.autoCollect.z, rgb(255, 217, 74), rgb(255, 236, 150))
		p.r = POS.autoCollect.r
		p.premium = "autoCollect"
	end

	-- barn pad (hay) -------------------------------------------------------------------------------
	do
		local p = buildPad(world, padFolder, "barn", POS.barn.x, POS.barn.z, rgb(138, 92, 52), rgb(242, 193, 78))
		part(padFolder, { Name = "HayPad", Size = Vector3.new(5.0, 0.12, 5.0), CFrame = CFrame.new(POS.barn.x, 0.42, POS.barn.z), Color = rgb(255, 217, 90), CanCollide = false })
		p.r = POS.barn.r
	end

	-- spawn pad: an invisible SpawnLocation on top of a matching golden pad
	do
		part(padFolder, { Name = "SpawnBase", Size = Vector3.new(6.4, 0.2, 6.4), CFrame = CFrame.new(POS.spawn.x, 0.1, POS.spawn.z), Color = rgb(107, 74, 47) })
		part(padFolder, { Name = "SpawnTop", Size = Vector3.new(5.4, 0.14, 5.4), CFrame = CFrame.new(POS.spawn.x, 0.27, POS.spawn.z), Color = rgb(255, 208, 56) })
		part(padFolder, { Name = "SpawnInner", Size = Vector3.new(4.4, 0.1, 4.4), CFrame = CFrame.new(POS.spawn.x, 0.37, POS.spawn.z), Color = rgb(255, 236, 150) })
		-- an arrow pointing at the farm so new farmers know which way to go
		part(padFolder, { Name = "SpawnArrow", Size = Vector3.new(0.7, 0.08, 1.6), CFrame = CFrame.new(POS.spawn.x, 0.44, POS.spawn.z - 1.4), Color = rgb(122, 84, 51), CanCollide = false })
		part(padFolder, { Name = "SpawnArrowTip", Size = Vector3.new(1.4, 0.08, 1.4), CFrame = CFrame.new(POS.spawn.x, 0.44, POS.spawn.z - 2.3) * CFrame.Angles(0, math.rad(45), 0), Color = rgb(122, 84, 51), CanCollide = false })
		local spawnLocation = Instance.new("SpawnLocation")
		spawnLocation.Name = "Spawn"
		spawnLocation.Size = Vector3.new(5.8, 0.4, 5.8)
		spawnLocation.CFrame = CFrame.new(POS.spawn.x, 0.22, POS.spawn.z) * CFrame.Angles(0, math.pi, 0)
		spawnLocation.Anchored = true
		spawnLocation.Transparency = 1
		spawnLocation.CanCollide = false
		spawnLocation.Neutral = true
		spawnLocation.Duration = 0
		spawnLocation.Parent = root
		world.spawn = spawnLocation
	end

	-- barn building --------------------------------------------------------------------------------
	local barnFolder = Instance.new("Folder")
	barnFolder.Name = "Barn"
	barnFolder.Parent = root
	local BB = W.barnBuilding
	local barnMesh = TemplateStore.prop("barn", 11)
	if barnMesh then
		barnMesh.Name = "BarnMesh"
		barnMesh.CFrame = CFrame.new(BB.x, 5.5, BB.z)
		barnMesh.Parent = barnFolder
	else
		local wood = rgb(185, 119, 63)
		part(barnFolder, { Name = "BarnBody", Size = Vector3.new(13, 8, 9), CFrame = CFrame.new(BB.x, 4, BB.z), Color = wood })
		part(barnFolder, { Name = "BarnRoofL", Size = Vector3.new(7.8, 0.7, 10), CFrame = CFrame.new(BB.x - 3.4, 9.6, BB.z) * CFrame.Angles(0, 0, math.rad(42)), Color = rgb(216, 68, 60) })
		part(barnFolder, { Name = "BarnRoofR", Size = Vector3.new(7.8, 0.7, 10), CFrame = CFrame.new(BB.x + 3.4, 9.6, BB.z) * CFrame.Angles(0, 0, math.rad(-42)), Color = rgb(216, 68, 60) })
		part(barnFolder, { Name = "BarnDoor", Size = Vector3.new(4.6, 5.6, 0.6), CFrame = CFrame.new(BB.x, 2.8, BB.z - 4.4), Color = rgb(75, 46, 24) })
	end
	-- hay bales + lanterns at the barn door (in front of the building)
	for _, x in ipairs({ -3.2, 3.2 }) do
		part(barnFolder, { Name = "LanternPost", Size = Vector3.new(0.44, 3.4, 0.44), CFrame = CFrame.new(BB.x + x, 1.7, BB.z - 5.2), Color = rgb(122, 84, 51) })
		part(barnFolder, { Name = "Lantern", Size = Vector3.new(0.8, 0.9, 0.8), CFrame = CFrame.new(BB.x + x, 3.6, BB.z - 5.2), Color = rgb(255, 224, 138), Material = Enum.Material.Neon })
		part(barnFolder, { Name = "LanternCap", Size = Vector3.new(1.1, 0.5, 1.1), CFrame = CFrame.new(BB.x + x, 4.2, BB.z - 5.2), Color = rgb(216, 68, 60) })
	end
	part(barnFolder, { Name = "HayBale", Size = Vector3.new(2.6, 1.5, 1.6), CFrame = CFrame.new(BB.x - 5.4, 0.75, BB.z - 5.6) * CFrame.Angles(0, 0.3, 0), Color = rgb(242, 193, 78) })
	part(barnFolder, { Name = "HayBale2", Size = Vector3.new(1.8, 1.0, 1.3), CFrame = CFrame.new(BB.x + 5.6, 0.5, BB.z - 5.8) * CFrame.Angles(0, -0.4, 0), Color = rgb(255, 217, 90) })

	-- sell-rate sign board --------------------------------------------------------------------------
	local boardFolder = Instance.new("Folder")
	boardFolder.Name = "SellBoard"
	boardFolder.Parent = root
	do
		local bx, bz = POS.board.x, POS.board.z
		part(boardFolder, { Name = "BoardPostL", Size = Vector3.new(0.4, 5.6, 0.4), CFrame = CFrame.new(bx - 2.7, 2.8, bz), Color = rgb(138, 92, 52) })
		part(boardFolder, { Name = "BoardPostR", Size = Vector3.new(0.4, 5.6, 0.4), CFrame = CFrame.new(bx + 2.7, 2.8, bz), Color = rgb(138, 92, 52) })
		part(boardFolder, { Name = "BoardFrame", Size = Vector3.new(6.4, 3.8, 0.4), CFrame = CFrame.new(bx, 4.9, bz), Color = rgb(138, 92, 52) })
		part(boardFolder, { Name = "BoardPaper", Size = Vector3.new(5.7, 3.1, 0.5), CFrame = CFrame.new(bx, 4.9, bz), Color = rgb(244, 227, 193) })
		part(boardFolder, { Name = "BoardRoof", Size = Vector3.new(6.8, 0.44, 1.1), CFrame = CFrame.new(bx, 7.0, bz), Color = rgb(138, 92, 52) })
	end

	-- fence ---------------------------------------------------------------------------------------------
	local fenceFolder = Instance.new("Folder")
	fenceFolder.Name = "Fence"
	fenceFolder.Parent = root
	local postColor, railColor = rgb(138, 92, 52), rgb(154, 106, 60)
	local function fenceRun(x0: number, z0: number, x1: number, z1: number)
		local len = hypot(x1 - x0, z1 - z0)
		local mid = Vector3.new((x0 + x1) / 2, 0, (z0 + z1) / 2)
		local alongX = math.abs(x1 - x0) > math.abs(z1 - z0)
		local size = alongX and Vector3.new(len, 0.22, 0.28) or Vector3.new(0.28, 0.22, len)
		for _, y in ipairs({ 1.0, 1.7 }) do
			part(fenceFolder, { Name = "Rail", Size = size, CFrame = CFrame.new(mid.X, y, mid.Z), Color = railColor })
		end
	end
	local function fencePosts(x0: number, z0: number, x1: number, z1: number, gap: { [number]: boolean }?)
		local len = hypot(x1 - x0, z1 - z0)
		local n = math.max(1, math.floor(len / 4 + 0.5))
		for i = 0, n do
			local t = i / n
			local x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
			if not (gap and math.abs(z + 30) < 2.2 and math.abs(x) < 3.4) then
				part(fenceFolder, { Name = "FencePost", Size = Vector3.new(0.36, 2.4, 0.36), CFrame = CFrame.new(x, 1.2, z), Color = postColor })
			end
		end
	end
	local fx0, fx1, fz0, fz1 = F.x0, F.x1, F.z0, F.z1
	fenceRun(fx0, fz0, fx0, fz1); fencePosts(fx0, fz0, fx0, fz1)
	fenceRun(fx1, fz0, fx1, fz1); fencePosts(fx1, fz0, fx1, fz1)
	fenceRun(fx0, fz1, fx1, fz1); fencePosts(fx0, fz1, fx1, fz1)
	fenceRun(fx0, fz0, -3, fz0); fenceRun(3, fz0, fx1, fz0)
	fencePosts(fx0, fz0, -3, fz0, { [1] = true }); fencePosts(3, fz0, fx1, fz0, { [1] = true })

	-- pond -------------------------------------------------------------------------------------------------
	local pondFolder = Instance.new("Folder")
	pondFolder.Name = "Pond"
	pondFolder.Parent = root
	local pond = W.pond
	disc(pondFolder, (pond.rx + 1.4) * 2, 2.4, Vector3.new(pond.x, -0.78, pond.z), rgb(201, 165, 106))
	disc(pondFolder, (pond.rx + 0.7) * 2, 0.5, Vector3.new(pond.x, 0.28, pond.z), rgb(220, 192, 136))
	disc(pondFolder, pond.rx * 2, 0.5, Vector3.new(pond.x, 0.4, pond.z), rgb(63, 169, 230), { Transparency = 0.2, Reflectance = 0.12, Name = "PondWater" })
	for i = 1, 6 do
		local a = i * 1.7 + 0.4
		local lp = disc(pondFolder, 1.1 + (i % 3) * 0.35, 0.08, Vector3.new(pond.x + math.cos(a) * (pond.rx - 1.6), 0.48, pond.z + math.sin(a) * (pond.rz - 1.6)), rgb(79, 191, 88), { CanCollide = false })
		lp.CFrame = lp.CFrame * CFrame.Angles(0, a, 0)
		part(pondFolder, { Name = "PondBloom", Size = Vector3.new(0.34, 0.26, 0.34), CFrame = CFrame.new(pond.x + math.cos(a) * (pond.rx - 1.6) + 0.2, 0.62, pond.z + math.sin(a) * (pond.rz - 1.6) + 0.2), Color = rgb(255, 240, 250), Shape = Enum.PartType.Ball, CanCollide = false })
	end
	for i = 1, 4 do
		local a = i * 1.5 + 1.2
		local rx, rz = pond.x + math.cos(a) * (pond.rx + 0.4), pond.z + math.sin(a) * (pond.rz + 0.4)
		part(pondFolder, { Name = "PondRock", Size = Vector3.new(1.6, 1.2, 1.4), CFrame = CFrame.new(rx, 0.4, rz) * CFrame.Angles(0, i, 0), Color = rgb(154, 160, 168), Shape = Enum.PartType.Ball, CanCollide = false })
	end
	local reedMesh = TemplateStore.prop("grass", 2.4)
	if reedMesh then
		for i = 1, 4 do
			local a = i * 1.55 + 0.7
			local r = reedMesh:Clone()
			r.Name = "PondReeds"
			r.CFrame = CFrame.new(pond.x + math.cos(a) * (pond.rx + 0.2), 0.4 + r.Size.Y * 0.4, pond.z + math.sin(a) * (pond.rz + 0.2)) * CFrame.Angles(0, a * 2, 0)
			r.CanCollide = false
			r.Parent = pondFolder
		end
	end

	-- swimming capybaras in the pond (WorldBuilder.updateSwimmers animates them)
	world.swimmers = {}
	for i, tier in ipairs({ 2, 3, 4 }) do
		local m = TemplateStore.capybara(tier):Clone()
		m.Name = "Swimmer" .. tier
		local k = (0.78 + (tier - 1) * 0.034) / 0.78
		m:PivotTo(CFrame.new(pond.x, 0.75, pond.z) * CFrame.Angles(0, i * 2.1, 0))
		if tier == 2 then
			-- pond swimmers are a little smaller so they sit low in the water
			m:ScaleTo(k * 0.72)
		end
		m.Parent = pondFolder
		table.insert(world.swimmers, { model = m, cx = pond.x, cz = pond.z, rx = pond.rx - 2.2, rz = pond.rz - 1.8, a = i * 2.1, speed = 0.32 + i * 0.08, dir = (i % 2 == 0) and 1 or -1, tier = tier })
	end

	-- Central Island + bridges ---------------------------------------------------------------------------------
	local islandFolder = Instance.new("Folder")
	islandFolder.Name = "CentralIsland"
	islandFolder.Parent = root
	local I = W.island
	disc(islandFolder, (I.r + 1.4) * 2, 4.4, Vector3.new(I.x, I.y - 2.2, I.z), rgb(150, 104, 62))
	disc(islandFolder, I.r * 2 + 0.6, 0.2, Vector3.new(I.x, I.y - 0.1, I.z), rgb(142, 216, 90))
	disc(islandFolder, 7.2, 0.2, Vector3.new(I.x, I.y + 0.06, I.z), rgb(217, 207, 174))
	disc(islandFolder, 4.4, 0.4, Vector3.new(I.x, I.y + 0.3, I.z), rgb(185, 179, 164))
	-- golden statue on the island plaza
	do
		local m = TemplateStore.capybara(5):Clone()
		m.Name = "IslandStatue"
		m:PivotTo(CFrame.new(I.x, I.y + 0.5, I.z) * CFrame.Angles(0, math.rad(180), 0))
		m:ScaleTo(1.1)
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") and d.Name ~= "Root" and d.Name ~= "Seat" then
				d.Color = rgb(255, 207, 61)
				d.Material = Enum.Material.Neon
				d.CanTouch = false
			end
		end
		m.Parent = islandFolder
	end
	-- island trees & flowers
	local treeMesh = TemplateStore.prop("tree", 6.4)
	local spots = { { -8, 4 }, { 7, 5 }, { -6, -7 }, { 8, -4 }, { 0, 9 }, { -9.5, -1.5 } }
	for i, s in ipairs(spots) do
		local tx, tz = I.x + s[1], I.z + s[2]
		if treeMesh then
			local t = treeMesh:Clone()
			t.Name = "IslandTree"
			t.CFrame = CFrame.new(tx, I.y + t.Size.Y * 0.5 - 0.1, tz) * CFrame.Angles(0, i * 1.3, 0)
			t.Parent = islandFolder
		else
			part(islandFolder, { Name = "Trunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.6, 0.7, 0.7), CFrame = CFrame.new(tx, I.y + 1.3, tz) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(138, 90, 54) })
			part(islandFolder, { Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.new(3.2, 2.8, 3.2), CFrame = CFrame.new(tx, I.y + 3.4, tz), Color = rgb(95, 191, 75) })
		end
	end
	for i = 1, 14 do
		local a = (i / 14) * math.pi * 2
		part(islandFolder, { Name = "IslandFlower", Size = Vector3.new(0.34, 0.7, 0.34), CFrame = CFrame.new(I.x + math.cos(a) * 10.6, I.y + 0.35, I.z + math.sin(a) * 10.6), Color = rgb(79, 174, 79), CanCollide = false })
		part(islandFolder, { Name = "IslandBloom", Size = Vector3.new(0.5, 0.42, 0.5), CFrame = CFrame.new(I.x + math.cos(a) * 10.6, I.y + 0.76, I.z + math.sin(a) * 10.6), Color = (i % 3 == 0) and rgb(255, 143, 199) or (i % 3 == 1 and rgb(255, 217, 74) or rgb(185, 140, 255)), Shape = Enum.PartType.Ball, CanCollide = false })
	end
	for i = 1, 4 do
		local a = (i / 4) * math.pi * 2 + math.pi / 4
		local lx, lz = I.x + math.cos(a) * 5.2, I.z + math.sin(a) * 5.2
		part(islandFolder, { Name = "LampPost", Size = Vector3.new(0.3, 3.4, 0.3), CFrame = CFrame.new(lx, I.y + 1.7, lz), Color = rgb(90, 58, 34) })
		part(islandFolder, { Name = "LampLight", Size = Vector3.new(0.7, 0.7, 0.7), CFrame = CFrame.new(lx, I.y + 3.6, lz), Color = rgb(255, 224, 138), Material = Enum.Material.Neon, CanCollide = false })
		part(islandFolder, { Name = "LampRoof", Size = Vector3.new(0.9, 0.5, 0.9), CFrame = CFrame.new(lx, I.y + 4.2, lz), Color = rgb(216, 68, 60), CanCollide = false })
	end

	-- farm bridge to the island
	local bridgeFolder = Instance.new("Folder")
	bridgeFolder.Name = "Bridges"
	bridgeFolder.Parent = root
	do
		local B = W.farmBridge
		local len = B.z1 - B.z0
		local width = B.x1 - B.x0
		local midZ = (B.z0 + B.z1) / 2
		part(bridgeFolder, { Name = "BridgeDeck", Size = Vector3.new(width, 0.34, len), CFrame = CFrame.new(0, B.y - 0.17, midZ), Color = rgb(169, 118, 74) })
		for i = 0, math.floor(len / 1.5) do
			local z = B.z0 + 0.6 + i * 1.5
			part(bridgeFolder, { Name = "Plank", Size = Vector3.new(width, 0.08, 0.16), CFrame = CFrame.new(0, B.y + 0.01, z), Color = rgb(134, 90, 52), CanCollide = false })
		end
		for _, x in ipairs({ -width / 2, width / 2 }) do
			part(bridgeFolder, { Name = "BridgeBeam", Size = Vector3.new(0.35, 0.4, len), CFrame = CFrame.new(x, B.y - 0.6, midZ), Color = rgb(122, 79, 44) })
			for i = 0, 5 do
				local z = B.z0 + (i / 5) * len
				part(bridgeFolder, { Name = "BridgePost", Size = Vector3.new(0.42, 1.5, 0.42), CFrame = CFrame.new(x, B.y + 0.75, z), Color = rgb(122, 79, 44) })
			end
			part(bridgeFolder, { Name = "BridgeRailTop", Size = Vector3.new(0.24, 0.24, len), CFrame = CFrame.new(x, B.y + 1.4, midZ), Color = rgb(154, 106, 60) })
			part(bridgeFolder, { Name = "BridgeRailLow", Size = Vector3.new(0.18, 0.18, len), CFrame = CFrame.new(x, B.y + 0.8, midZ), Color = rgb(134, 90, 52) })
		end
	end

	-- banks, huts, windmill, trees, bushes, flowers, rocks (decor outside the farm)
	local decorFolder = Instance.new("Folder")
	decorFolder.Name = "Decor"
	decorFolder.Parent = root
	local banks = {
		{ x = -43, z = 12, r = 7.5, kind = 0 },
		{ x = -44, z = -14, r = 8.0, kind = 1 },
		{ x = 43, z = 10, r = 7.5, kind = 2 },
		{ x = 43, z = -15, r = 8.0, kind = 0 },
	}
	for i, b in ipairs(banks) do
		disc(decorFolder, (b.r + 1.6) * 2, 3.0, Vector3.new(b.x, -1.0, b.z), rgb(150, 104, 62))
		disc(decorFolder, b.r * 2, 0.24, Vector3.new(b.x, 0.46, b.z), rgb(142, 216, 90))
		for j = 1, 3 do
			local a = (j / 3) * math.pi * 2 + i * 1.3
			local tx, tz = b.x + math.cos(a) * (b.r - 2.4), b.z + math.sin(a) * (b.r - 2.4)
			if treeMesh then
				local t = treeMesh:Clone()
				t.Name = "Tree"
				t.CFrame = CFrame.new(tx, 0.6 + t.Size.Y * 0.5, tz) * CFrame.Angles(0, a * 2, 0)
				t.Parent = decorFolder
			else
				part(decorFolder, { Name = "Trunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.2, 0.8, 0.8), CFrame = CFrame.new(tx, 2.2, tz) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(138, 90, 54) })
				part(decorFolder, { Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.new(4.0, 3.4, 4.0), CFrame = CFrame.new(tx, 4.6, tz), Color = rgb(95, 191, 75) })
				part(decorFolder, { Name = "Leaves2", Shape = Enum.PartType.Ball, Size = Vector3.new(2.6, 2.4, 2.6), CFrame = CFrame.new(tx + 1.2, 3.4, tz + 0.8), Color = rgb(121, 211, 93) })
			end
		end
		for j = 1, 3 do
			local a = j * 2.1 + i
			local bx, bz = b.x + math.cos(a) * (b.r - 1.2), b.z + math.sin(a) * (b.r - 1.2)
			part(decorFolder, { Name = "Bush", Shape = Enum.PartType.Ball, Size = Vector3.new(1.9, 1.5, 1.8), CFrame = CFrame.new(bx, 1.2, bz), Color = rgb(79, 174, 79), CanCollide = false })
			part(decorFolder, { Name = "Flower", Size = Vector3.new(0.26, 0.6, 0.26), CFrame = CFrame.new(bx + 1.1, 0.8, bz - 0.5), Color = rgb(79, 174, 79), CanCollide = false })
			part(decorFolder, { Name = "Bloom", Shape = Enum.PartType.Ball, Size = Vector3.new(0.46, 0.4, 0.46), CFrame = CFrame.new(bx + 1.1, 1.16, bz - 0.5), Color = (j % 2 == 0) and rgb(255, 217, 74) or rgb(185, 140, 255), CanCollide = false })
		end
	end

	-- windmill on the west bank
	do
		local wm = TemplateStore.prop("windmill", 10)
		if wm then
			wm.CFrame = CFrame.new(-43.5, 0.6 + wm.Size.Y * 0.5, -15.5) * CFrame.Angles(0, math.rad(25), 0)
			wm.Parent = decorFolder
		else
			part(decorFolder, { Name = "WindmillTower", Shape = Enum.PartType.Cylinder, Size = Vector3.new(7, 4.6, 4.6), CFrame = CFrame.new(-42, 0.6 + 3.5, -16) * CFrame.Angles(0, 0, math.rad(90)), Color = rgb(244, 230, 207) })
			part(decorFolder, { Name = "WindmillRoof", Shape = Enum.PartType.Ball, Size = Vector3.new(4.6, 3.0, 4.6), CFrame = CFrame.new(-42, 0.6 + 8.4, -16), Color = rgb(216, 68, 60) })
			for i = 0, 3 do
				local a = i * math.pi / 2
				part(decorFolder, { Name = "Sail", Size = Vector3.new(0.3, 4.0, 1.2), CFrame = CFrame.new(-42 + math.cos(a) * 1.6, 0.6 + 5.6 + math.sin(a) * 1.6, -14.2) * CFrame.Angles(0, 0, a), Color = rgb(250, 240, 220), CanCollide = false })
			end
		end
	end

	-- capybara huts on the east bank
	for i, spot in ipairs({ { 41.5, 9.5, -1.15 }, { 43.5, -15.5, -2.2 } }) do
		local x, z, yaw = spot[1], spot[2], spot[3]
		local hut = Instance.new("Folder")
		hut.Name = "Hut" .. i
		hut.Parent = decorFolder
		part(hut, { Name = "HutFloor", Size = Vector3.new(4.4, 0.3, 4.4), CFrame = CFrame.new(x, 0.75, z) * CFrame.Angles(0, yaw, 0), Color = rgb(169, 118, 74) })
		for _, cx in ipairs({ -1.7, 1.7 }) do
			for _, cz in ipairs({ -1.7, 1.7 }) do
				local off = CFrame.new(x, 0.6, z) * CFrame.Angles(0, yaw, 0) * Vector3.new(cx, 0, cz)
				part(hut, { Name = "HutPost", Size = Vector3.new(0.3, 2.4, 0.3), CFrame = CFrame.new(off.X, 2.1, off.Z), Color = rgb(138, 92, 52) })
			end
		end
		part(hut, { Name = "HutRoofL", Size = Vector3.new(2.7, 0.26, 4.9), CFrame = CFrame.new(x, 3.9, z) * CFrame.Angles(0, yaw, 0) * CFrame.new(-1.2, 0, 0) * CFrame.Angles(0, 0, math.rad(-34)), Color = rgb(217, 179, 106) })
		part(hut, { Name = "HutRoofR", Size = Vector3.new(2.7, 0.26, 4.9), CFrame = CFrame.new(x, 3.9, z) * CFrame.Angles(0, yaw, 0) * CFrame.new(1.2, 0, 0) * CFrame.Angles(0, 0, math.rad(34)), Color = rgb(217, 179, 106) })
		part(hut, { Name = "HutHay", Size = Vector3.new(1.9, 1.0, 1.3), CFrame = CFrame.new(x, 1.4, z) * CFrame.Angles(0, yaw, 0), Color = rgb(242, 193, 78) })
	end

	-- rocks near the shore
	for i, r in ipairs({ { -38, -33 }, { 38, -33 }, { -39, 34 }, { 39, 34 }, { -40, 2 }, { 40, 0 }, { 0, -86 } }) do
		local rock = part(decorFolder, { Name = "ShoreRock", Shape = Enum.PartType.Ball, Size = Vector3.new(4.2 + i % 3, 3.2 + i % 2, 3.9), CFrame = CFrame.new(r[1], -1.4, r[2]) * CFrame.Angles(0, i * 1.7, 0), Color = rgb(154, 160, 168), CanCollide = false })
		rock.Parent = decorFolder
	end

	-- clouds -------------------------------------------------------------------------------------------------------
	local cloudFolder = Instance.new("Folder")
	cloudFolder.Name = "Clouds"
	cloudFolder.Parent = root
	local cloudSpots = { { -120, 62, -150 }, { -40, 72, -210 }, { 60, 56, -160 }, { 140, 68, -90 }, { -160, 52, 10 }, { 110, 64, 60 }, { -60, 78, 120 }, { 30, 58, 150 } }
	for i, c in ipairs(cloudSpots) do
		for j = 1, 3 do
			local s = 12 + (j % 2) * 6 + (i % 3) * 2
			part(cloudFolder, {
				Name = "Cloud",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(s * 1.5, s * 0.8, s),
				CFrame = CFrame.new(c[1] + (j - 2) * 11, c[2] + (j == 2 and 3 or 0), c[3] + (j % 2) * 6),
				Color = rgb(255, 255, 255),
				Transparency = 0.08,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
			})
		end
	end

	-- tutorial chevrons (a row of green V arrows pointing at the next goal)
	do
		local arrow = Instance.new("Model")
		arrow.Name = "TutorialArrow"
		arrow.Parent = root
		local arrowRoot = part(root, { Name = "ArrowRoot", Size = Vector3.new(0.4, 0.4, 0.4), CFrame = CFrame.new(0, -40, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		arrowRoot.Parent = arrow
		arrow.PrimaryPart = arrowRoot
		for i = 1, 4 do
			local z = -(2.0 + i * 1.1)
			for _, sx in ipairs({ -1, 1 }) do
				local bar = part(arrow, {
					Name = "Chevron",
					Size = Vector3.new(1.5, 0.12, 0.34),
					CFrame = CFrame.new(sx * 0.38, 0, z) * CFrame.Angles(0, math.rad(sx * -45), 0),
					Color = rgb(130, 255, 92),
					Material = Enum.Material.Neon,
					Transparency = 0.15,
					CanCollide = false,
					CanQuery = false,
					CanTouch = false,
				})
				bar.Parent = arrow
			end
		end
		world.arrow = arrow
		world.arrowRoot = arrowRoot
		world.arrowVisible = false
		world.arrowParts = {}
		for _, d in ipairs(arrow:GetDescendants()) do
			if d:IsA("BasePart") and d.Name == "Chevron" then
				table.insert(world.arrowParts, d)
			end
		end
	end

	return world
end

function WorldBuilder.updateArrow(world, fromPos: Vector3, targetPos: Vector3, visible: boolean, t: number)
	local arrow = world.arrow
	if not arrow then
		return
	end
	if not visible then
		if world.arrowVisible then
			world.arrowVisible = false
			world.arrow:PivotTo(CFrame.new(0, -40, 0))
		end
		return
	end
	world.arrowVisible = true
	local dx, dz = targetPos.X - fromPos.X, targetPos.Z - fromPos.Z
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 0.1 then
		world.arrow:PivotTo(CFrame.new(0, -40, 0))
		return
	end
	local base = CFrame.new(fromPos.X, fromPos.Y + 0.22, fromPos.Z)
	world.arrow:PivotTo(base * CFrame.lookAt(Vector3.zero, Vector3.new(dx, 0, dz)))
	-- pulse the chevrons
	local parts = world.arrowParts
	for i, bar in ipairs(parts) do
		local wave = 0.5 + 0.5 * math.sin(t * 5 - i * 0.5)
		bar.Transparency = 1 - (0.35 + wave * 0.5)
	end
end

-- ---------------------------------------------------------------------------
-- Per-frame animation helpers (called from the server loop)
-- ---------------------------------------------------------------------------
function WorldBuilder.updateStripes(world, dt: number)
	local BELT = Config.BELT
	for _, s in ipairs(world.stripes) do
		if s.axis == "x" then
			s.t = s.t + BELT.speed * dt
			if s.t > s.span then
				s.t = s.t - s.span
			end
			local x = s.side * s.t
			s.part.CFrame = CFrame.new(x, BELT.feederY + 0.01, s.z)
		else
			s.t = s.t + BELT.speed * dt
			if s.t > s.span then
				s.t = s.t - s.span
			end
			s.part.CFrame = CFrame.new(0, BELT.feederY + 0.01, BELT.centralZ0 + s.t)
		end
	end
end

function WorldBuilder.updateSwimmers(world, dt: number, t: number)
	for _, s in ipairs(world.swimmers) do
		s.a = s.a + s.speed * s.dir * dt
		local x = s.cx + math.cos(s.a) * s.rx
		local z = s.cz + math.sin(s.a) * s.rz
		local bob = math.sin(t * 1.5 + s.a * 2) * 0.12
		local yaw = math.atan2(-math.sin(s.a) * s.dir * s.rx, math.cos(s.a) * s.dir * s.rz)
		s.model:PivotTo(CFrame.new(x, 0.78 + bob, z) * CFrame.Angles(math.sin(t * 1.1 + s.a) * 0.05, yaw, math.cos(t * 0.9 + s.a) * 0.04))
	end
end

return WorldBuilder
