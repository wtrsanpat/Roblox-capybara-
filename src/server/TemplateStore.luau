--!strict
-- Builds the reusable capybara / food / prop templates from the Cube 3D meshes
-- (ReplicatedStorage.CapybaraFarmModels) and keeps part-based fallbacks so the
-- game still works if a mesh is missing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.CapybaraFarm.Shared.Config)

local TemplateStore = {}

local Templates = ServerStorage.CapybaraFarm.Templates

-- Raw Cube 3D capybara mesh extents (studs, as imported from the GLB).
local RAW_LEN = 1.88
local TARGET_LEN = 3.2 -- tier 1 capybara length in studs

-- Where the face is on the Cube 3D mesh, relative to the mesh centre (in raw
-- mesh units: 1.0 = RAW_LEN long). The head (and ears) is on the +Z end.
local EYE = { x = 0.19, y = 0.13, z = 0.86, r = 0.085 }

local rawMeshes: { [string]: MeshPart } = {}
local capyTemplates: { [number]: Model } = {}
local foodTemplates: { [number]: Model } = {}

local function newPart(props): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = 0
	for k, v in pairs(props) do
		p[k] = v
	end
	return p
end

local function ballPart(diameter: number, center: CFrame, color: Color3, material: Enum.Material?, transparency: number?): Part
	return newPart({
		Name = "Ball",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(diameter, diameter, diameter),
		CFrame = center,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		Transparency = transparency or 0,
	})
end

local function discPart(diameter: number, thickness: number, center: CFrame, color: Color3, material: Enum.Material?, transparency: number?): Part
	-- A flat cylinder whose round faces point up / down.
	return newPart({
		Name = "Disc",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(thickness, diameter, diameter),
		CFrame = center * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		Transparency = transparency or 0,
	})
end

local function conePart(diameter: number, height: number, center: CFrame, color: Color3, material: Enum.Material?): Part
	return newPart({
		Name = "Cone",
		Shape = Enum.PartType.Ball,
		-- A ball squashed into a point-ish bud reads as a low-poly cone.
		Size = Vector3.new(diameter, height, diameter),
		CFrame = center,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	})
end

-- ---------------------------------------------------------------------------
-- Raw Cube 3D meshes
-- ---------------------------------------------------------------------------
function TemplateStore.mesh(name: string): MeshPart?
	return rawMeshes[name]
end

function TemplateStore.init()
	local folder = ReplicatedStorage:FindFirstChild("CapybaraFarmModels")
	if folder then
		for _, child in ipairs(folder:GetChildren()) do
			local found: MeshPart? = nil
			if child:IsA("MeshPart") then
				found = child
			else
				found = child:FindFirstChildWhichIsA("MeshPart", true)
			end
			if found then
				local base = string.lower(child.Name)
				-- Strip the export suffixes so both "capybara" and "capybara_1" work.
				local key = base:match("^(.-)[_%-]?%d*$") or base
				rawMeshes[key] = found
				rawMeshes[base] = found
			end
		end
	end
	-- Hide the raw uploads; the game only uses the templates in ServerStorage.
	if folder and folder:IsA("Folder") then
		folder.Parent = ServerStorage
	end
	Templates:ClearAllChildren()
end

-- ---------------------------------------------------------------------------
-- Capybara models
-- ---------------------------------------------------------------------------
local function addEyes(model: Model, k: number, h: number)
	local dark = Color3.fromRGB(28, 20, 14)
	for _, sx in ipairs({ -1, 1 }) do
		local eyePos = Vector3.new(sx * EYE.x * k, h * 0.5 + EYE.y * k, EYE.z * k)
		local eye = ballPart(EYE.r * 2 * k, CFrame.new(eyePos), dark)
		eye.Name = "Eye"
		eye.Parent = model
		local shine = ballPart(EYE.r * 0.7 * k, CFrame.new(eyePos + Vector3.new(-sx * 0.02 * k, 0.03 * k, 0.05 * k)), Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic)
		shine.Name = "EyeShine"
		shine.Parent = model
	end
	-- little dark nostrils on the snout tip
	for _, sx in ipairs({ -1, 1 }) do
		local nose = ballPart(EYE.r * 0.9 * k, CFrame.new(Vector3.new(sx * 0.07 * k, h * 0.5 - 0.02 * k, 0.95 * k)), dark)
		nose.Name = "Nostril"
		nose.Parent = model
	end
	-- pink blush patches on the cheeks
	local blush = Color3.fromRGB(240, 143, 143)
	for _, sx in ipairs({ -1, 1 }) do
		local b = ballPart(0.16 * k, CFrame.new(Vector3.new(sx * 0.30 * k, h * 0.5 + 0.02 * k, 0.74 * k)), blush, Enum.Material.SmoothPlastic, 0.25)
		b.Name = "Blush"
		b.Parent = model
	end
end

local function addAccessory(model: Model, kind: string, def, k: number, h: number, top: number)
	if kind == "none" then
		return
	end
	local headZ = 0.52 * k
	local headY = top - 0.12 * k
	local accent = def.accent
	local gold = Color3.fromRGB(255, 207, 61)
	local goldDark = Color3.fromRGB(224, 169, 28)

	if kind == "lilypad" then
		local pad = discPart(0.62 * k, 0.07 * k, CFrame.new(0, top + 0.06 * k, headZ * 0.75), Color3.fromRGB(89, 196, 90))
		pad.Name = "LilyPadHat"
		pad.Parent = model
		local bloom = ballPart(0.2 * k, CFrame.new(0.1 * k, top + 0.16 * k, headZ * 0.75 + 0.06 * k), Color3.fromRGB(255, 244, 251))
		bloom.Name = "LilyBloom"
		bloom.Parent = model
		local core = ballPart(0.1 * k, CFrame.new(0.1 * k, top + 0.2 * k, headZ * 0.75 + 0.06 * k), Color3.fromRGB(255, 217, 90))
		core.Name = "LilyCore"
		core.Parent = model
	elseif kind == "reedcrown" then
		for i = 1, 5 do
			local a = (i / 5) * math.pi * 2
			local x, z = math.cos(a) * 0.26 * k, headZ + math.sin(a) * 0.2 * k
			local reed = newPart({
				Name = "ReedCrownStem",
				Size = Vector3.new(0.07 * k, 0.62 * k, 0.07 * k),
				CFrame = CFrame.new(x, top + 0.26 * k, z) * CFrame.Angles(math.sin(a) * 0.16, 0, -math.cos(a) * 0.16),
				Color = Color3.fromRGB(200, 163, 92),
			})
			reed.Parent = model
			local tip = ballPart(0.13 * k, CFrame.new(x * 1.6, top + 0.6 * k, headZ + (z - headZ) * 1.5), Color3.fromRGB(138, 90, 43))
			tip.Name = "ReedCrownTip"
			tip.Parent = model
		end
	elseif kind == "flower" then
		local cx, cy, cz = 0.28 * k, top - 0.05 * k, headZ + 0.1 * k
		for i = 1, 5 do
			local a = (i / 5) * math.pi * 2
			local petal = ballPart(0.2 * k, CFrame.new(cx + math.cos(a) * 0.16 * k, cy, cz + math.sin(a) * 0.16 * k), Color3.fromRGB(255, 143, 199))
			petal.Name = "FlowerPetal"
			petal.Parent = model
		end
		local core = ballPart(0.18 * k, CFrame.new(cx, cy + 0.04 * k, cz), Color3.fromRGB(255, 217, 90))
		core.Name = "FlowerCore"
		core.Parent = model
		local leaf = discPart(0.3 * k, 0.06 * k, CFrame.new(-0.3 * k, top - 0.1 * k, headZ + 0.12 * k), Color3.fromRGB(89, 196, 90))
		leaf.Name = "FlowerLeaf"
		leaf.Parent = model
	elseif kind == "goldcrown" then
		local band = discPart(0.56 * k, 0.14 * k, CFrame.new(0, top + 0.02 * k, headZ), gold, Enum.Material.Neon, 0.1)
		band.Name = "CrownBand"
		band.Parent = model
		local rim = discPart(0.5 * k, 0.03 * k, CFrame.new(0, top + 0.1 * k, headZ), goldDark)
		rim.Name = "CrownRim"
		rim.Parent = model
		for i = 1, 6 do
			local a = (i / 6) * math.pi * 2
			local spike = conePart(0.16 * k, 0.32 * k, CFrame.new(math.cos(a) * 0.24 * k, top + 0.26 * k, headZ + math.sin(a) * 0.2 * k), gold, Enum.Material.Neon)
			spike.Name = "CrownSpike"
			spike.Parent = model
		end
		local gem = ballPart(0.15 * k, CFrame.new(0, top + 0.08 * k, headZ + 0.3 * k), Color3.fromRGB(255, 77, 109), Enum.Material.Neon)
		gem.Name = "CrownGem"
		gem.Parent = model
	elseif kind == "lotus" then
		for i = 1, 8 do
			local a = (i / 8) * math.pi * 2
			local petal = newPart({
				Name = "LotusPetal",
				Size = Vector3.new(0.2 * k, 0.08 * k, 0.52 * k),
				CFrame = CFrame.new(math.cos(a) * 0.26 * k, top + 0.06 * k, headZ + math.sin(a) * 0.26 * k)
					* CFrame.Angles(0, -a + math.pi / 2, 0)
					* CFrame.Angles(math.rad(-28), 0, 0),
				Color = i % 2 == 0 and Color3.fromRGB(255, 143, 199) or Color3.fromRGB(255, 179, 224),
			})
			petal.Parent = model
		end
		local core = ballPart(0.24 * k, CFrame.new(0, top + 0.14 * k, headZ), Color3.fromRGB(255, 224, 102), Enum.Material.Neon)
		core.Name = "LotusCore"
		core.Parent = model
		local leaf = discPart(0.8 * k, 0.06 * k, CFrame.new(0, top - 0.04 * k, headZ), Color3.fromRGB(79, 191, 88))
		leaf.Name = "LotusLeaf"
		leaf.Parent = model
	elseif kind == "royalcrown" then
		local band = discPart(0.58 * k, 0.2 * k, CFrame.new(0, top, headZ), gold, Enum.Material.SmoothPlastic)
		band.Name = "RoyalBand"
		band.Parent = model
		for i = 1, 5 do
			local a = (i / 5) * math.pi * 2
			local x, z = math.cos(a) * 0.25 * k, headZ + math.sin(a) * 0.2 * k
			local spike = conePart(0.16 * k, 0.46 * k, CFrame.new(x, top + 0.32 * k, z), gold, Enum.Material.Neon)
			spike.Name = "RoyalSpike"
			spike.Parent = model
			local tip = ballPart(0.12 * k, CFrame.new(x, top + 0.58 * k, z), accent, Enum.Material.Neon)
			tip.Name = "RoyalTip"
			tip.Parent = model
		end
		local gem = ballPart(0.16 * k, CFrame.new(0, top + 0.06 * k, headZ + 0.32 * k), accent, Enum.Material.Neon)
		gem.Name = "RoyalGem"
		gem.Parent = model
		local cape = newPart({
			Name = "RoyalCape",
			Size = Vector3.new(0.5 * k, 0.12 * k, 0.7 * k),
			CFrame = CFrame.new(-0.34 * k, h * 0.5 + 0.1 * k, -0.1 * k) * CFrame.Angles(0, 0, math.rad(18)),
			Color = Color3.fromRGB(122, 75, 255),
		})
		cape.Parent = model
	elseif kind == "halo" then
		for i = 1, 12 do
			local a = (i / 12) * math.pi * 2
			local seg = newPart({
				Name = "HaloSeg",
				Size = Vector3.new(0.18 * k, 0.07 * k, 0.12 * k),
				CFrame = CFrame.new(math.cos(a) * 0.42 * k, top + 0.5 * k, headZ + math.sin(a) * 0.42 * k)
					* CFrame.Angles(0, -a, 0),
				Color = Color3.fromRGB(143, 232, 255),
				Material = Enum.Material.Neon,
			})
			seg.Parent = model
		end
		local wingColor = Color3.fromRGB(255, 255, 255)
		for _, sx in ipairs({ -1, 1 }) do
			local orb = ballPart(0.26 * k, CFrame.new(sx * 0.5 * k, h * 0.5 + 0.56 * k, headZ * 0.5), wingColor, Enum.Material.Neon, 0.05)
			orb.Name = "MythicOrb"
			orb.Parent = model
		end
		for i = 1, 4 do
			local a = (i / 4) * math.pi * 2 + 0.4
			local spark = conePart(0.11 * k, 0.24 * k, CFrame.new(math.cos(a) * 0.3 * k, top + 0.14 * k, headZ + math.sin(a) * 0.3 * k), Color3.fromRGB(255, 240, 168), Enum.Material.Neon)
			spark.Name = "MythicSpark"
			spark.Parent = model
		end
	end

	-- Tiers 5+ get a glowing aura ring at the capybara's feet.
	if def.tier >= 5 then
		local aura = discPart(2.0 * k, 0.05, CFrame.new(0, 0.08, 0), accent, Enum.Material.Neon, 0.6)
		aura.Name = "Aura"
		aura.Parent = model
	end
end

local function makeFallbackBody(model: Model, def, k: number)
	local body = newPart({
		Name = "Body",
		Size = Vector3.new(1.34 * k, 0.94 * k, 1.8 * k),
		CFrame = CFrame.new(0, 0.66 * k, 0),
		Color = def.color,
		Shape = Enum.PartType.Ball,
	})
	body.Parent = model
	local head = newPart({
		Name = "Head",
		Size = Vector3.new(0.7 * k, 0.62 * k, 0.62 * k),
		CFrame = CFrame.new(0, 1.0 * k, 0.75 * k),
		Color = def.color,
		Shape = Enum.PartType.Ball,
	})
	head.Parent = model
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local leg = newPart({
				Name = "Leg",
				Size = Vector3.new(0.3 * k, 0.5 * k, 0.34 * k),
				CFrame = CFrame.new(sx * 0.36 * k, 0.25 * k, sz * 0.55 * k),
				Color = def.color,
			})
			leg.Parent = model
		end
	end
	return body
end

local function buildCapybaraTemplate(tier: number): Model
	local def = Config.tierDef(tier)
	local model = Instance.new("Model")
	model.Name = "Capybara" .. tier

	local root = newPart({
		Name = "Root",
		Size = Vector3.new(0.5, 0.5, 0.5),
		CFrame = CFrame.new(0, 0, 0),
		Transparency = 1,
	})
	root.Parent = model
	model.PrimaryPart = root

	local rel = (0.78 + (tier - 1) * 0.034) / 0.78
	local k = (TARGET_LEN * rel) / RAW_LEN
	local raw = rawMeshes["capybara"]
	local h: number

	if raw then
		local body = raw:Clone()
		body.Name = "Body"
		body.Anchored = true
		body.CanCollide = false
		body.CanQuery = false
		body.CanTouch = false
		body.Massless = true
		body.Color = def.color
		body.Material = Enum.Material.SmoothPlastic
		body.Size = raw.Size * k
		h = body.Size.Y
		body.CFrame = CFrame.new(0, h * 0.5, 0)
		body.Parent = model
		-- world pivot check: the Cube 3D mesh faces +Z already
	else
		local body = makeFallbackBody(model, def, (TARGET_LEN * rel) / 1.8)
		h = 2.3 * ((TARGET_LEN * rel) / 1.8)
		body.Anchored = true
		body.CanCollide = false
		body.CanQuery = false
		body.CanTouch = false
		body.Massless = true
	end

	-- face : eyes, nostrils, blush
	addEyes(model, k, h)
	addAccessory(model, def.accessory, def, k, h, h)

	-- seat for riding (hidden)
	local seat = Instance.new("Seat")
	seat.Name = "Seat"
	seat.Size = Vector3.new(1.5, 0.4, 1.5)
	seat.Transparency = 1
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanQuery = false
	seat.CanTouch = false
	seat.Massless = true
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.BottomSurface = Enum.SurfaceType.Smooth
	seat.CFrame = CFrame.new(0, h * 0.74, -0.12 * k)
	seat.Parent = model

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

function TemplateStore.capybara(tier: number): Model
	tier = math.clamp(tier, 1, #Config.TIERS)
	local tpl = capyTemplates[tier]
	if not tpl then
		tpl = buildCapybaraTemplate(tier)
		tpl.Parent = Templates
		capyTemplates[tier] = tpl
	end
	return tpl
end

-- ---------------------------------------------------------------------------
-- Food items
-- ---------------------------------------------------------------------------
local FOOD_SIZE = 1.15 -- studs across the food item's longest side

local function buildFoodTemplate(tier: number): Model
	local def = Config.tierDef(tier)
	local model = Instance.new("Model")
	model.Name = "Food" .. tier

	local root = newPart({
		Name = "Root",
		Size = Vector3.new(0.3, 0.3, 0.3),
		CFrame = CFrame.new(0, 0, 0),
		Transparency = 1,
	})
	root.Parent = model
	model.PrimaryPart = root

	local raw = rawMeshes[def.foodMesh]
	if raw then
		local body = raw:Clone()
		body.Name = "Body"
		body.Anchored = true
		body.CanCollide = false
		body.CanQuery = false
		body.CanTouch = false
		body.Massless = true
		body.Color = def.foodTint
		body.Material = Enum.Material.SmoothPlastic
		local longest = math.max(raw.Size.X, raw.Size.Y, raw.Size.Z)
		local k = FOOD_SIZE / longest
		body.Size = raw.Size * k
		body.CFrame = CFrame.new(0, body.Size.Y * 0.5, 0)
		body.Parent = model
	else
		-- fallback: a little cluster of leaves / buds
		local body = ballPart(0.9, CFrame.new(0, 0.45, 0), def.foodTint)
		body.Name = "Body"
		body.Shape = Enum.PartType.Ball
		body.Size = Vector3.new(0.9, 0.5, 0.9)
		body.Parent = model
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

function TemplateStore.food(tier: number): Model
	tier = math.clamp(tier, 1, #Config.TIERS)
	local tpl = foodTemplates[tier]
	if not tpl then
		tpl = buildFoodTemplate(tier)
		tpl.Parent = Templates
		foodTemplates[tier] = tpl
	end
	return tpl
end

-- ---------------------------------------------------------------------------
-- World props (barn, tree, windmill, pond reeds) — returns a MeshPart clone
-- scaled to the requested height, pivoting on its own centre.
-- ---------------------------------------------------------------------------
local PROP_COLORS: { [string]: Color3 } = {
	barn = Color3.fromRGB(198, 96, 68),
	tree = Color3.fromRGB(84, 170, 82),
	windmill = Color3.fromRGB(246, 233, 210),
	grass = Color3.fromRGB(110, 196, 86),
	reeds = Color3.fromRGB(104, 168, 86),
}

function TemplateStore.prop(name: string, heightStuds: number): MeshPart?
	local raw = rawMeshes[name]
	if not raw then
		return nil
	end
	local part = raw:Clone()
	part.Name = name
	part.Anchored = true
	part.CanCollide = true
	part.Massless = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = PROP_COLORS[name] or Color3.fromRGB(255, 255, 255)
	part.Size = raw.Size * (heightStuds / raw.Size.Y)
	return part
end

return TemplateStore
