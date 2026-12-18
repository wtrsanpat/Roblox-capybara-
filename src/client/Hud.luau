--!strict
-- The whole chunky storybook HUD: buttons, pills, tutorial banner, toasts,
-- floating popups and the Shop / Index / Friends / Settings / Premium modals.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.CapybaraFarm.Shared.Config)
local Format = require(ReplicatedStorage.CapybaraFarm.Shared.Format)

local Hud = {}

local COL = {
	cream = Color3.fromRGB(255, 248, 232),
	paper = Color3.fromRGB(244, 227, 193),
	ink = Color3.fromRGB(52, 33, 16),
	pink = Color3.fromRGB(255, 122, 196),
	pinkDark = Color3.fromRGB(158, 46, 112),
	green = Color3.fromRGB(96, 208, 96),
	greenDark = Color3.fromRGB(34, 108, 48),
	yellow = Color3.fromRGB(255, 205, 66),
	yellowDark = Color3.fromRGB(146, 92, 4),
	blue = Color3.fromRGB(84, 168, 255),
	blueDark = Color3.fromRGB(28, 80, 152),
	purple = Color3.fromRGB(186, 148, 255),
	purpleDark = Color3.fromRGB(74, 42, 132),
	red = Color3.fromRGB(235, 80, 80),
	redDark = Color3.fromRGB(132, 26, 26),
	white = Color3.fromRGB(255, 255, 255),
	panel = Color3.fromRGB(255, 247, 230),
	row = Color3.fromRGB(250, 236, 208),
	rowAlt = Color3.fromRGB(243, 226, 192),
	muted = Color3.fromRGB(120, 96, 70),
}

local function corner(inst: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
	return c
end

local function stroke(inst: Instance, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function gradient(inst: Instance, top: Color3, bottom: Color3)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = 90
	g.Parent = inst
	return g
end

local function padding(inst: Instance, px: number, py: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.PaddingTop = UDim.new(0, py)
	p.PaddingBottom = UDim.new(0, py)
	p.Parent = inst
	return p
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = COL.white
	l.Text = ""
	l.TextScaled = true
	l.TextStrokeTransparency = 0.4
	l.TextStrokeColor3 = COL.ink
	l.TextWrapped = false
	l.RichText = false
	for k, v in pairs(props) do
		l[k] = v
	end
	l.Parent = parent
	return l
end

type Button = { btn: TextButton, main: TextLabel, sub: TextLabel? }

local function makeButton(parent: Instance, opts: { [string]: any }): Button
	local base: Color3 = opts.color or COL.pink
	local btn = Instance.new("TextButton")
	btn.Name = opts.name or "Button"
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.BackgroundColor3 = base
	btn.BorderSizePixel = 0
	btn.AnchorPoint = opts.anchor or Vector2.new(0, 0)
	btn.Position = opts.pos or UDim2.fromOffset(0, 0)
	btn.Size = opts.size or UDim2.fromOffset(130, 46)
	btn.ZIndex = opts.zindex or 3
	btn.ClipsDescendants = false
	btn.Parent = parent
	corner(btn, opts.radius or 14)
	stroke(btn, opts.strokeColor or COL.ink, opts.strokeThickness or 3)
	gradient(btn, base, base:Lerp(Color3.new(0, 0, 0), 0.2))
	padding(btn, 8, 4)
	if opts.disabled then
		btn.BackgroundColor3 = Color3.fromRGB(178, 170, 160)
		btn.Active = false
		local g = btn:FindFirstChildOfClass("UIGradient")
		if g then
			g.Color = ColorSequence.new(Color3.fromRGB(178, 170, 160), Color3.fromRGB(140, 132, 122))
		end
	end

	local hasSub = opts.sub ~= nil
	local mainLabel = label(btn, {
		Name = "Main",
		Text = opts.text or "",
		TextScaled = true,
		TextStrokeTransparency = 0.55,
		Size = hasSub and UDim2.new(1, -8, 0.56, 0) or UDim2.new(1, -8, 1, -6),
		Position = UDim2.fromOffset(4, 2),
		TextColor3 = opts.textColor or COL.white,
		ZIndex = btn.ZIndex + 1,
	})
	local subLabel: TextLabel? = nil
	if hasSub then
		mainLabel.Position = UDim2.new(0, 4, 0, 2)
		mainLabel.Size = UDim2.new(1, -8, 0.55, 0)
		subLabel = label(btn, {
			Name = "Sub",
			Text = opts.sub,
			TextScaled = true,
			TextColor3 = opts.subColor or Color3.fromRGB(255, 250, 210),
			TextStrokeTransparency = 0.7,
			Position = UDim2.new(0, 4, 0.55, 0),
			Size = UDim2.new(1, -8, 0.42, 0),
			ZIndex = btn.ZIndex + 1,
		})
	end
	if opts.onClick then
		btn.Activated:Connect(opts.onClick)
	end
	return { btn = btn, main = mainLabel, sub = subLabel }
end

-- ---------------------------------------------------------------------------
-- Build the HUD
-- ---------------------------------------------------------------------------
export type HudOptions = {
	fire: (action: string, arg: any?) -> (),
	toggleSound: () -> boolean,
	onOpenShop: (() -> ())?,
}

function Hud.build(options: HudOptions)
	local player = game:GetService("Players").LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "CapybaraFarmHUD"
	gui.ResetOnSpawn = false
	-- normal inset layout: the HUD sits below the Roblox top bar
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	local ui: any = { gui = gui, options = options, modal = nil, premiumKey = nil, popups = {}, cache = {} }

	-- ---- top left: shop + farmer name
	local shopBtn = makeButton(gui, {
		name = "ShopButton",
		text = "🐾",
		pos = UDim2.fromOffset(18, 18),
		size = UDim2.fromOffset(58, 58),
		color = COL.pink,
		radius = 29,
		onClick = function()
			Hud.openModal(ui, "shop")
		end,
	})
	local nameLabel = label(gui, {
		Name = "FarmerName",
		Position = UDim2.fromOffset(18, 80),
		Size = UDim2.fromOffset(180, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = player.DisplayName,
		TextColor3 = COL.white,
		TextScaled = true,
		TextStrokeTransparency = 0,
		ZIndex = 3,
	})
	ui.shopBtn = shopBtn.btn

	-- ---- top center: Index
	local indexBtn = makeButton(gui, {
		name = "IndexButton",
		text = "📖 Index",
		anchor = Vector2.new(0.5, 0),
		pos = UDim2.new(0.5, 0, 0, 16),
		size = UDim2.fromOffset(132, 46),
		color = COL.pink,
		onClick = function()
			Hud.openModal(ui, "index")
		end,
	})

	-- ---- top right: Friends + Settings
	makeButton(gui, {
		name = "FriendsButton",
		text = "👥",
		anchor = Vector2.new(1, 0),
		pos = UDim2.new(1, -84, 0, 18),
		size = UDim2.fromOffset(54, 54),
		color = COL.blue,
		radius = 27,
		onClick = function()
			Hud.openModal(ui, "friends")
		end,
	})
	makeButton(gui, {
		name = "SettingsButton",
		text = "⚙️",
		anchor = Vector2.new(1, 0),
		pos = UDim2.new(1, -18, 0, 18),
		size = UDim2.fromOffset(54, 54),
		color = COL.purple,
		radius = 27,
		onClick = function()
			Hud.openModal(ui, "settings")
		end,
	})

	-- ---- left column: 2X Money, cash packs, chips, cash pill
	local leftY = 112
	label(gui, {
		Name = "PermanentNote",
		Position = UDim2.fromOffset(20, leftY - 2),
		Size = UDim2.fromOffset(150, 18),
		Text = "PERMANENT!",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(255, 244, 180),
		TextScaled = true,
		TextStrokeTransparency = 0,
		ZIndex = 3,
	})
	local prem2x = makeButton(gui, {
		name = "Premium2XButton",
		text = "2X Money",
		sub = "Only $2.99",
		pos = UDim2.fromOffset(16, leftY + 18),
		size = UDim2.fromOffset(172, 52),
		color = COL.green,
		onClick = function()
			Hud.openPremium(ui, "doubleMoney")
		end,
	})
	ui.prem2x = prem2x

	local packButtons = {}
	for i, pack in ipairs(Config.CASH_PACKS) do
		local b = makeButton(gui, {
			name = "Pack_" .. pack.id,
			text = pack.label,
			pos = UDim2.fromOffset(16, leftY + 78 + (i - 1) * 40),
			size = UDim2.fromOffset(172, 34),
			color = COL.yellow,
			textColor = Color3.fromRGB(96, 58, 0),
			radius = 12,
			onClick = function()
				Hud.openPremium(ui, "pack:" .. pack.id)
			end,
		})
		b.main.TextColor3 = Color3.fromRGB(96, 58, 0)
		b.main.TextStrokeTransparency = 1
		table.insert(packButtons, b)
	end
	ui.packButtons = packButtons

	-- status chips
	local function makeChip(name: string, x: number, y: number, glyph: string)
		local chip = Instance.new("Frame")
		chip.Name = name
		chip.BackgroundColor3 = Color3.fromRGB(46, 34, 24)
		chip.BackgroundTransparency = 0.18
		chip.BorderSizePixel = 0
		chip.Position = UDim2.fromOffset(x, y)
		chip.Size = UDim2.fromOffset(84, 34)
		chip.ZIndex = 3
		chip.Parent = gui
		corner(chip, 17)
		stroke(chip, COL.ink, 2)
		label(chip, {
			Name = "Glyph",
			Text = glyph,
			Position = UDim2.fromOffset(8, 0),
			Size = UDim2.fromOffset(22, 34),
			TextScaled = true,
			TextStrokeTransparency = 1,
			ZIndex = 4,
		})
		local lbl = label(chip, {
			Name = "Label",
			Text = "",
			Position = UDim2.fromOffset(32, 0),
			Size = UDim2.fromOffset(48, 34),
			TextScaled = true,
			TextStrokeTransparency = 1,
			TextColor3 = Color3.fromRGB(255, 240, 200),
			ZIndex = 4,
		})
		return chip, lbl
	end
	local premChip, premChipLbl = makeChip("PremiumChip", 16, leftY + 204, "🔒")
	local friendChip, friendChipLbl = makeChip("FriendChip", 104, leftY + 204, "👥")
	local premChipBtn = Instance.new("TextButton")
	premChipBtn.Name = "PremiumChipButton"
	premChipBtn.BackgroundTransparency = 1
	premChipBtn.Text = ""
	premChipBtn.Size = UDim2.fromScale(1, 1)
	premChipBtn.Parent = premChip
	premChipBtn.Activated:Connect(function()
		Hud.openPremium(ui, nil)
	end)
	local friendChipBtn = Instance.new("TextButton")
	friendChipBtn.Name = "FriendChipButton"
	friendChipBtn.BackgroundTransparency = 1
	friendChipBtn.Text = ""
	friendChipBtn.Size = UDim2.fromScale(1, 1)
	friendChipBtn.Parent = friendChip
	friendChipBtn.Activated:Connect(function()
		Hud.openModal(ui, "friends")
	end)
	ui.premChipLbl = premChipLbl
	ui.friendChipLbl = friendChipLbl

	-- cash pill
	local cashPill = Instance.new("Frame")
	cashPill.Name = "CashPill"
	cashPill.BackgroundColor3 = COL.yellow
	cashPill.BorderSizePixel = 0
	cashPill.Position = UDim2.fromOffset(16, leftY + 244)
	cashPill.Size = UDim2.fromOffset(172, 58)
	cashPill.ZIndex = 3
	cashPill.Parent = gui
	corner(cashPill, 18)
	stroke(cashPill, COL.ink, 3)
	gradient(cashPill, COL.yellow, Color3.fromRGB(236, 168, 36))
	ui.cashLabel = label(cashPill, {
		Name = "Amount",
		Text = "$10",
		Position = UDim2.fromOffset(6, 2),
		Size = UDim2.new(1, -12, 0.62, 0),
		TextColor3 = Color3.fromRGB(92, 52, 0),
		TextStrokeTransparency = 1,
		TextScaled = true,
		ZIndex = 4,
	})
	ui.multLabel = label(cashPill, {
		Name = "Multiplier",
		Text = "1x Cash",
		Position = UDim2.fromScale(0, 0.62),
		Size = UDim2.new(1, -12, 0.36, 0),
		TextColor3 = Color3.fromRGB(140, 92, 20),
		TextStrokeTransparency = 1,
		TextScaled = true,
		ZIndex = 4,
	})

	-- ---- tutorial banner
	local tutPanel = Instance.new("Frame")
	tutPanel.Name = "TutorialBanner"
	tutPanel.BackgroundColor3 = COL.pink
	tutPanel.BorderSizePixel = 0
	tutPanel.AnchorPoint = Vector2.new(0.5, 0)
	tutPanel.Position = UDim2.new(0.5, 0, 0, 72)
	tutPanel.Size = UDim2.fromOffset(420, 58)
	tutPanel.ZIndex = 3
	tutPanel.Visible = false
	tutPanel.Parent = gui
	corner(tutPanel, 16)
	stroke(tutPanel, COL.ink, 3)
	gradient(tutPanel, Color3.fromRGB(255, 145, 210), Color3.fromRGB(224, 84, 160))
	ui.tutTitle = label(tutPanel, {
		Name = "Title",
		Text = "Tutorial",
		Position = UDim2.fromOffset(10, 2),
		Size = UDim2.new(1, -20, 0, 26),
		TextColor3 = COL.white,
		TextScaled = true,
		TextStrokeTransparency = 0.35,
		ZIndex = 4,
	})
	ui.tutText = label(tutPanel, {
		Name = "Text",
		Text = "",
		Position = UDim2.new(0, 10, 0, 28),
		Size = UDim2.new(1, -20, 0, 26),
		TextColor3 = Color3.fromRGB(255, 244, 250),
		TextScaled = true,
		TextStrokeTransparency = 0.55,
		ZIndex = 4,
	})
	ui.tutPanel = tutPanel

	-- ---- bottom center: hint, ride buttons, food pill
	ui.hintLabel = label(gui, {
		Name = "Hint",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(640, 22),
		Text = "Step onto pads to buy, sell & collect · Walk into a capybara to ride",
		TextColor3 = Color3.fromRGB(255, 250, 235),
		TextScaled = true,
		TextStrokeTransparency = 0.15,
		ZIndex = 3,
	})

	local foodPill = Instance.new("Frame")
	foodPill.Name = "FoodPill"
	foodPill.BackgroundColor3 = Color3.fromRGB(74, 52, 32)
	foodPill.BackgroundTransparency = 0.1
	foodPill.BorderSizePixel = 0
	foodPill.AnchorPoint = Vector2.new(0.5, 1)
	foodPill.Position = UDim2.new(0.5, 0, 1, -40)
	foodPill.Size = UDim2.fromOffset(150, 40)
	foodPill.ZIndex = 3
	foodPill.Parent = gui
	corner(foodPill, 20)
	stroke(foodPill, COL.ink, 3)
	ui.foodIcon = label(foodPill, {
		Name = "Icon",
		Text = "🌿",
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.fromOffset(30, 40),
		TextScaled = true,
		TextStrokeTransparency = 1,
		ZIndex = 4,
	})
	ui.foodCount = label(foodPill, {
		Name = "Count",
		Text = "0",
		Position = UDim2.fromOffset(44, 0),
		Size = UDim2.new(1, -52, 1, 0),
		TextColor3 = COL.white,
		TextScaled = true,
		TextStrokeTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 4,
	})
	ui.foodPill = foodPill

	ui.offBtn = makeButton(gui, {
		name = "HopOffButton",
		text = "Hop Off",
		anchor = Vector2.new(0.5, 1),
		pos = UDim2.new(0.5, -80, 1, -90),
		size = UDim2.fromOffset(150, 40),
		color = COL.blue,
		radius = 16,
		onClick = function()
			options.fire("Dismount")
		end,
	})
	ui.stowBtn = makeButton(gui, {
		name = "StowButton",
		text = "Stow Away Capybara",
		anchor = Vector2.new(0.5, 1),
		pos = UDim2.new(0.5, 80, 1, -90),
		size = UDim2.fromOffset(170, 40),
		color = COL.green,
		radius = 16,
		onClick = function()
			options.fire("Stow")
		end,
	})
	ui.unstowBtn = makeButton(gui, {
		name = "UnstowButton",
		text = "Bring Back Capybara",
		anchor = Vector2.new(0.5, 1),
		pos = UDim2.new(0.5, 0, 1, -90),
		size = UDim2.fromOffset(200, 40),
		color = COL.blue,
		radius = 16,
		onClick = function()
			options.fire("Unstow")
		end,
	})
	ui.offBtn.btn.Visible = false
	ui.stowBtn.btn.Visible = false
	ui.unstowBtn.btn.Visible = false

	-- ---- bottom right: total
	local totalPill = Instance.new("Frame")
	totalPill.Name = "TotalPill"
	totalPill.BackgroundColor3 = Color3.fromRGB(74, 52, 32)
	totalPill.BackgroundTransparency = 0.1
	totalPill.BorderSizePixel = 0
	totalPill.AnchorPoint = Vector2.new(1, 1)
	totalPill.Position = UDim2.new(1, -16, 1, -16)
	totalPill.Size = UDim2.fromOffset(250, 40)
	totalPill.ZIndex = 3
	totalPill.Parent = gui
	corner(totalPill, 20)
	stroke(totalPill, COL.ink, 3)
	label(totalPill, {
		Name = "Icon",
		Text = "🐾",
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.fromOffset(30, 40),
		TextScaled = true,
		TextStrokeTransparency = 1,
		ZIndex = 4,
	})
	ui.totalLabel = label(totalPill, {
		Name = "Count",
		Text = "Total Capybaras: 0",
		Position = UDim2.fromOffset(42, 0),
		Size = UDim2.new(1, -50, 1, 0),
		TextColor3 = COL.white,
		TextScaled = true,
		TextStrokeTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 4,
	})

	-- ---- toasts (top centre, under the tutorial)
	local toastRoot = Instance.new("Frame")
	toastRoot.Name = "Toasts"
	toastRoot.BackgroundTransparency = 1
	toastRoot.AnchorPoint = Vector2.new(0.5, 0)
	toastRoot.Position = UDim2.new(0.5, 0, 0, 138)
	toastRoot.Size = UDim2.fromOffset(520, 240)
	toastRoot.ZIndex = 6
	toastRoot.Parent = gui
	local toastLayout = Instance.new("UIListLayout")
	toastLayout.FillDirection = Enum.FillDirection.Vertical
	toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
	toastLayout.Padding = UDim.new(0, 6)
	toastLayout.Parent = toastRoot
	ui.toastRoot = toastRoot

	-- ---- popups (floating world texts)
	local popupRoot = Instance.new("Frame")
	popupRoot.Name = "Popups"
	popupRoot.BackgroundTransparency = 1
	popupRoot.Size = UDim2.fromScale(1, 1)
	popupRoot.ZIndex = 8
	popupRoot.Parent = gui
	ui.popupRoot = popupRoot

	-- ---- floating world labels (positioned every frame from Camera:WorldToViewportPoint)
	local labelsGui = Instance.new("ScreenGui")
	labelsGui.Name = "CapybaraFarmLabels"
	labelsGui.ResetOnSpawn = false
	labelsGui.IgnoreGuiInset = true
	labelsGui.DisplayOrder = 4
	labelsGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	labelsGui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	ui.worldLabels = {}
	for _, def in ipairs(Config.LABELS) do
		local tall = def.id == "board" or def.id == "upgradeTier"
		local frame = Instance.new("Frame")
		frame.Name = "WL_" .. def.id
		frame.BackgroundTransparency = 1
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Size = UDim2.fromOffset(def.w, def.h)
		frame.Visible = false
		frame.ClipsDescendants = true
		frame.Parent = labelsGui
		local function line(name: string, y0: number, y1: number, color: Color3, scaled: boolean?)
			return label(frame, {
				Name = name,
				Position = UDim2.fromScale(0, y0),
				Size = UDim2.fromScale(1, y1 - y0),
				Text = "",
				TextColor3 = color,
				TextScaled = scaled ~= false,
				TextSize = 14,
				TextStrokeTransparency = 0,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
			})
		end
		local titleL, priceL, subL
		if tall then
			titleL = line("Title", 0, 0.16, COL.white)
			priceL = line("Price", 0.16, 0.4, COL.yellow)
			-- multi-line sub text: fixed size so the lines never overlap
			subL = line("Sub", 0.4, 1, Color3.fromRGB(245, 238, 225), false)
		else
			titleL = line("Title", 0, 0.44, COL.white)
			priceL = line("Price", 0.42, 0.74, COL.yellow)
			subL = line("Sub", 0.72, 1, Color3.fromRGB(245, 245, 245))
		end
		ui.worldLabels[def.id] = { def = def, frame = frame, title = titleL, price = priceL, sub = subL, t = nil, p = nil, s = nil, c = nil }
	end

	-- ---- modal layer
	local layer = Instance.new("Frame")
	layer.Name = "ModalLayer"
	layer.BackgroundColor3 = Color3.new(0, 0, 0)
	layer.BackgroundTransparency = 0.45
	layer.BorderSizePixel = 0
	layer.Size = UDim2.fromScale(1, 1)
	layer.Visible = false
	layer.ZIndex = 20
	layer.Parent = gui
	ui.layer = layer
	local layerBtn = Instance.new("TextButton")
	layerBtn.Name = "Backdrop"
	layerBtn.BackgroundTransparency = 1
	layerBtn.Text = ""
	layerBtn.Size = UDim2.fromScale(1, 1)
	layerBtn.ZIndex = 20
	layerBtn.Parent = layer
	layerBtn.Activated:Connect(function()
		Hud.closeModal(ui)
	end)

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(640, 500)
	panel.BackgroundColor3 = COL.panel
	panel.BorderSizePixel = 0
	panel.ZIndex = 22
	panel.Parent = layer
	corner(panel, 22)
	stroke(panel, COL.ink, 4)
	ui.panel = panel

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundColor3 = COL.pink
	header.BorderSizePixel = 0
	header.Size = UDim2.new(1, 0, 0, 58)
	header.ZIndex = 23
	header.Parent = panel
	corner(header, 22)
	gradient(header, COL.pink, COL.pink:Lerp(Color3.new(0, 0, 0), 0.25))
	ui.header = header
	ui.headerTitle = label(header, {
		Name = "Title",
		Text = "",
		Position = UDim2.fromOffset(22, 0),
		Size = UDim2.new(1, -90, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COL.white,
		TextScaled = true,
		TextStrokeTransparency = 0.3,
		ZIndex = 24,
	})
	local closeBtn = makeButton(header, {
		name = "Close",
		text = "X",
		anchor = Vector2.new(1, 0.5),
		pos = UDim2.new(1, -14, 0.5, 0),
		size = UDim2.fromOffset(38, 38),
		color = COL.red,
		radius = 19,
		zindex = 24,
		onClick = function()
			Hud.closeModal(ui)
		end,
	})
	ui.closeBtn = closeBtn.btn

	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(0, 58)
	body.Size = UDim2.new(1, 0, 1, -58)
	body.ScrollBarThickness = 8
	body.ScrollBarImageColor3 = COL.pinkDark
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new(0, 0, 0, 0)
	body.ZIndex = 23
	body.Parent = panel
	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.FillDirection = Enum.FillDirection.Vertical
	bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyLayout.Padding = UDim.new(0, 8)
	bodyLayout.Parent = body
	local bodyPad = Instance.new("UIPadding")
	bodyPad.PaddingLeft = UDim.new(0, 16)
	bodyPad.PaddingRight = UDim.new(0, 16)
	bodyPad.PaddingTop = UDim.new(0, 12)
	bodyPad.PaddingBottom = UDim.new(0, 16)
	bodyPad.Parent = body
	ui.body = body

	return ui
end

-- ---------------------------------------------------------------------------
-- Toasts and popups
-- ---------------------------------------------------------------------------
local TOAST_COLORS = {
	good = Color3.fromRGB(52, 128, 62),
	bad = Color3.fromRGB(168, 52, 48),
	[""] = Color3.fromRGB(64, 48, 34),
}

function Hud.toast(ui: any, text: string, tone: string?)
	tone = tone or ""
	local t = Instance.new("TextLabel")
	t.Name = "Toast"
	t.BackgroundColor3 = TOAST_COLORS[tone] or TOAST_COLORS[""]
	t.BackgroundTransparency = 0.08
	t.BorderSizePixel = 0
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = COL.white
	t.TextStrokeTransparency = 0.6
	t.TextStrokeColor3 = COL.ink
	t.TextSize = 18
	t.Text = text
	t.AutomaticSize = Enum.AutomaticSize.X
	t.Size = UDim2.fromOffset(0, 34)
	t.ZIndex = 7
	t.Parent = ui.toastRoot
	corner(t, 14)
	stroke(t, COL.ink, 2)
	padding(t, 14, 4)
	local root = ui.toastRoot
	-- keep only the newest 5
	local toasts = {}
	for _, c in ipairs(root:GetChildren()) do
		if c:IsA("TextLabel") then
			table.insert(toasts, c)
		end
	end
	if #toasts > 5 then
		toasts[1]:Destroy()
	end
	task.delay(2.6, function()
		if t.Parent then
			TweenService:Create(t, TweenInfo.new(0.35), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
			task.delay(0.4, function()
				t:Destroy()
			end)
		end
	end)
end

local POPUP_COLORS = {
	gain = Color3.fromRGB(150, 255, 140),
	spend = Color3.fromRGB(255, 150, 150),
	collect = Color3.fromRGB(255, 236, 150),
	[""] = COL.white,
}

function Hud.addPopup(ui: any, pos: Vector3, text: string, tone: string?)
	local l = label(ui.popupRoot, {
		Name = "Popup",
		Text = text,
		Font = Enum.Font.FredokaOne,
		TextColor3 = POPUP_COLORS[tone or ""] or COL.white,
		TextScaled = false,
		TextSize = 24,
		TextStrokeTransparency = 0,
		TextStrokeColor3 = COL.ink,
		Size = UDim2.fromOffset(260, 32),
		AnchorPoint = Vector2.new(0.5, 1),
		ZIndex = 9,
	})
	table.insert(ui.popups, { label = l, pos = pos, t = 0, dur = 1.15 })
end

-- Draws every floating world label at its 3D position (title / price / sub text
-- comes from State attributes set by the server), scaled by distance.
function Hud.updateWorldLabels(ui: any)
	local cam = Workspace.CurrentCamera
	local state = ui.state
	if not cam or not state then
		return
	end
	local vp = cam.ViewportSize
	local camPos = cam.CFrame.Position
	-- the world-label ScreenGui ignores the GUI inset, the HUD does not
	local inset = math.max(0, vp.Y - ui.gui.AbsoluteSize.Y)
	for id, w in pairs(ui.worldLabels) do
		local def = w.def
		local title = state:GetAttribute(id .. "_t")
		if type(title) ~= "string" or title == "" then
			if w.frame.Visible then
				w.frame.Visible = false
			end
		else
			if w.t ~= title then
				w.t = title
				w.title.Text = title
			end
			local p = state:GetAttribute(id .. "_p")
			p = type(p) == "string" and p or ""
			if w.p ~= p then
				w.p = p
				w.price.Text = p
			end
			local sub = state:GetAttribute(id .. "_s")
			sub = type(sub) == "string" and sub or ""
			if w.s ~= sub then
				w.s = sub
				w.sub.Text = sub
			end
			local c = state:GetAttribute(id .. "_c")
			if typeof(c) == "Color3" and w.c ~= c then
				w.c = c
				w.price.TextColor3 = c
			end
			local dist = (def.pos - camPos).Magnitude
			local screen, onScreen = cam:WorldToViewportPoint(def.pos)
			local sx, sy = screen.X, screen.Y
			-- the label's on-screen size (labels shrink with distance; board/island are fixed)
			local k = def.fixed and 1 or math.clamp(1.18 - (dist / def.maxDist) * 0.62, 0.52, 1.0)
			local halfW, halfH = def.w * k * 0.5, def.h * k * 0.5
			-- hide labels that would be cut off by the screen edge
			local clipped = (sx - halfW < 6) or (sx + halfW > vp.X - 6) or (sy - halfH < 6) or (sy + halfH > vp.Y - 6)
			-- keep the label clear of the HUD panels (left column, top buttons, bottom pills)
			local overHud = (sx < 228 and sy < 425 + inset)
				or (sy < 142 + inset and math.abs(sx - vp.X * 0.5) < 312)
				or (sy < 95 + inset and sx > vp.X - 112)
				or (sy > vp.Y - 110)
			local show = onScreen and screen.Z > 0 and dist <= def.maxDist and not clipped and not overHud
			if w.frame.Visible ~= show then
				w.frame.Visible = show
			end
			if show then
				w.frame.Size = UDim2.fromOffset(def.w * k, def.h * k)
				w.frame.Position = UDim2.fromOffset(sx, sy)
			end
		end
	end
end

function Hud.updatePopups(ui: any, dt: number)
	local cam = Workspace.CurrentCamera
	for i = #ui.popups, 1, -1 do
		local p = ui.popups[i]
		p.t += dt
		if p.t >= p.dur or not cam then
			p.label:Destroy()
			table.remove(ui.popups, i)
		else
			local k = p.t / p.dur
			local worldPos = p.pos + Vector3.new(0, k * 3.2, 0)
			local screen, onScreen = cam:WorldToViewportPoint(worldPos)
			if onScreen and screen.Z > 0 then
				local size = cam.ViewportSize
				local inset = math.max(0, size.Y - ui.gui.AbsoluteSize.Y)
				p.label.Position = UDim2.fromOffset(screen.X, screen.Y + inset)
				p.label.Visible = true
				local fade = k > 0.7 and 1 - (k - 0.7) / 0.3 or 1
				p.label.TextTransparency = 1 - fade
				p.label.TextStrokeTransparency = 1 - fade
				local _ = size
			else
				p.label.Visible = false
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Modals
-- ---------------------------------------------------------------------------
local HEADER_COLORS = {
	shop = COL.pink,
	index = COL.pink,
	friends = COL.blue,
	settings = COL.purple,
	premium = COL.purple,
}

function Hud.openModal(ui: any, name: string, key: string?)
	ui.modal = name
	ui.premiumKey = key
	ui.modalTimer = 0
	ui.modalSig = nil
	ui.layer.Visible = true
	Hud.refreshModal(ui, true)
end

function Hud.openPremium(ui: any, key: string?)
	ui.modal = "premium"
	ui.premiumKey = key
	ui.modalTimer = 0
	ui.modalSig = nil
	ui.layer.Visible = true
	Hud.refreshModal(ui, true)
end

function Hud.closeModal(ui: any)
	ui.modal = nil
	ui.modalSig = nil
	ui.modalDynamic = nil
	ui.premiumKey = nil
	ui.layer.Visible = false
	for _, c in ipairs(ui.body:GetChildren()) do
		if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end

local function row(parent: Instance, height: number, order: number, bg: Color3?, transparency: number?)
	local f = Instance.new("Frame")
	f.Name = "Row"
	f.BackgroundColor3 = bg or COL.row
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Size = UDim2.new(1, -16, 0, height)
	f.LayoutOrder = order
	f.ZIndex = 23
	f.Parent = parent
	corner(f, 12)
	stroke(f, COL.ink, 2, 0.35)
	return f
end

local function sectionTitle(parent: Instance, text: string, order: number)
	local l = label(parent, {
		Name = "Section",
		Text = text,
		LayoutOrder = order,
		Size = UDim2.new(1, -16, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COL.ink,
		TextScaled = true,
		TextStrokeTransparency = 1,
		ZIndex = 23,
	})
	return l
end

local function infoLine(parent: Instance, text: string, order: number, height: number?): TextLabel
	return label(parent, {
		Name = "Info",
		Text = text,
		LayoutOrder = order,
		Size = UDim2.new(1, -16, 0, height or 22),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COL.muted,
		TextScaled = true,
		TextStrokeTransparency = 1,
		TextWrapped = true,
		ZIndex = 23,
	})
end

local function statOf(name: string, fallback: any): any
	local sf = ReplicatedStorage.CapybaraFarm:FindFirstChild("State")
	if sf then
		local v = sf:GetAttribute(name)
		if v ~= nil then
			return v
		end
	end
	return fallback
end

-- Only the structure of a modal decides a rebuild (so buttons keep their
-- identity and clicks never land on a button that was just replaced); values
-- that change every second are refreshed in place instead.
local function modalSignature(ui: any, modal: string): string
	if modal == "shop" then
		local parts = { tostring(statOf("BuyTier", 1)), tostring(statOf("StatsBought", 0)), tostring(statOf("OwnedCount", 0)) }
		for i = 1, #Config.TIERS do
			parts[#parts + 1] = tostring(statOf("Owned" .. i, 0) + statOf("Stowed" .. i, 0))
		end
		return table.concat(parts, "|")
	elseif modal == "index" then
		local parts = { tostring(statOf("OwnedCount", 0)), tostring(statOf("StatsSoldFood", 0)), tostring(statOf("StatsMerged", 0)) }
		for i = 1, #Config.TIERS do
			parts[#parts + 1] = tostring(statOf("Owned" .. i, 0) + statOf("Stowed" .. i, 0))
		end
		return table.concat(parts, "|")
	elseif modal == "friends" then
		local names = {}
		for _, plr in ipairs(game:GetService("Players"):GetPlayers()) do
			names[#names + 1] = plr.Name
		end
		return table.concat(names, "|")
	elseif modal == "settings" then
		return tostring(statOf("SellLevel", 0)) .. "|" .. tostring(ui.soundOn ~= false)
	end
	return modal
end

function Hud.refreshModal(ui: any, force: boolean?)
	local modal = ui.modal
	if not modal then
		return
	end
	if not force and ui.modalSig == modalSignature(ui, modal) then
		for _, update in ipairs(ui.modalDynamic or {}) do
			update()
		end
		return
	end
	ui.modalSig = modalSignature(ui, modal)
	ui.modalDynamic = {}
	local body = ui.body
	for _, c in ipairs(body:GetChildren()) do
		if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
	local accent = HEADER_COLORS[modal] or COL.pink
	ui.header.BackgroundColor3 = accent
	local g = ui.header:FindFirstChildOfClass("UIGradient")
	if g then
		g.Color = ColorSequence.new(accent, accent:Lerp(Color3.new(0, 0, 0), 0.25))
	end
	local panelHeight = 540
	if modal == "settings" or modal == "premium" or modal == "friends" then
		panelHeight = 480
	end
	ui.panel.Size = UDim2.fromOffset(640, panelHeight)

	local fire = ui.options.fire
	local money = statOf("Money", 10)
	local buyTier = statOf("BuyTier", 1)
	local ownedCount = statOf("OwnedCount", 0)
	local sellLevel = statOf("SellLevel", 0)
	local bought = statOf("StatsBought", 0)
	local order = 0
	local function nextOrder()
		order += 1
		return order
	end

	if modal == "shop" then
		ui.headerTitle.Text = "Capybara Shop"
		local tier = Config.tierDef(buyTier)
		local nowLine = row(body, 78, nextOrder(), COL.row)
		label(nowLine, {
			Name = "Now",
			Text = string.format("Now buying:  Tier %d · %s", buyTier, tier.name),
			Position = UDim2.fromOffset(12, 4),
			Size = UDim2.new(1, -24, 0, 24),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = COL.ink,
			TextScaled = true,
			TextStrokeTransparency = 1,
			ZIndex = 24,
		})
		label(nowLine, {
			Name = "Desc",
			Text = string.format("Produces %s worth $%d · one every %.1fs", tier.food, tier.value, tier.interval),
			Position = UDim2.fromOffset(12, 28),
			Size = UDim2.new(1, -24, 0, 20),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = COL.muted,
			TextScaled = true,
			TextStrokeTransparency = 1,
			ZIndex = 24,
		})
		local moneyLbl = label(nowLine, {
			Name = "Money",
			Text = "Your money: " .. Format.money(money),
			Position = UDim2.fromOffset(12, 50),
			Size = UDim2.new(1, -24, 0, 22),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = COL.pinkDark,
			TextScaled = true,
			TextStrokeTransparency = 1,
			ZIndex = 24,
		})
		table.insert(ui.modalDynamic, function()
			moneyLbl.Text = "Your money: " .. Format.money(statOf("Money", 10))
		end)

		-- buy buttons row
		local rowFrame = Instance.new("Frame")
		rowFrame.Name = "BuyRow"
		rowFrame.BackgroundTransparency = 1
		rowFrame.Size = UDim2.new(1, -16, 0, 54)
		rowFrame.LayoutOrder = nextOrder()
		rowFrame.ZIndex = 23
		rowFrame.Parent = body
		local rl = Instance.new("UIListLayout")
		rl.FillDirection = Enum.FillDirection.Horizontal
		rl.SortOrder = Enum.SortOrder.LayoutOrder
		rl.Padding = UDim.new(0, 8)
		rl.Parent = rowFrame
		for i, count in ipairs({ 1, 5, 10, 25 }) do
			local price = tier.price * count
			local full = ownedCount + count > Config.MAX_CAPYS
			local b = makeButton(rowFrame, {
				name = "Buy" .. count,
				text = "Buy " .. count,
				sub = Format.money(price),
				size = UDim2.fromOffset(138, 52),
				color = COL.yellow,
				textColor = Color3.fromRGB(92, 52, 0),
				subColor = Color3.fromRGB(120, 70, 0),
				radius = 14,
				disabled = full,
				zindex = 24,
				onClick = function()
					if not full then
						fire("Buy", count)
					end
				end,
			})
			b.btn.LayoutOrder = i
			b.main.TextStrokeTransparency = 1
			if b.sub then
				b.sub.TextStrokeTransparency = 1
			end
		end

		-- upgrade tier button
		local upgradeTxt
		if buyTier < #Config.TIERS then
			local nextT = buyTier + 1
			upgradeTxt = string.format("Upgrade Buy Tier → %s  (%d / %d bought)", Config.tierDef(nextT).name, math.min(bought, Config.TIER_UNLOCK[nextT]), Config.TIER_UNLOCK[nextT])
		else
			upgradeTxt = "Buy Tier: MAX"
		end
		local upBtn = makeButton(body, {
			name = "UpgradeTier",
			text = upgradeTxt,
			size = UDim2.new(1, -16, 0, 44),
			color = COL.blue,
			radius = 14,
			zindex = 24,
			onClick = function()
				fire("UpgradeTier")
			end,
		})
		upBtn.btn.ZIndex = 24
		upBtn.btn.LayoutOrder = nextOrder()

		-- tier list
		for _, t in ipairs(Config.TIERS) do
			local ownedT = statOf("Owned" .. t.tier, 0) + statOf("Stowed" .. t.tier, 0)
			local unlocked = t.tier <= buyTier
			local canUnlock = bought >= Config.TIER_UNLOCK[t.tier]
			local r = row(body, 52, nextOrder(), COL.row)
			local swatch = Instance.new("Frame")
			swatch.Name = "Swatch"
			swatch.BackgroundColor3 = t.color
			swatch.BorderSizePixel = 0
			swatch.Position = UDim2.fromOffset(10, 8)
			swatch.Size = UDim2.fromOffset(36, 36)
			swatch.ZIndex = 24
			swatch.Parent = r
			corner(swatch, 18)
			stroke(swatch, COL.ink, 2, 0.3)
			label(swatch, { Name = "Dot", Text = "🐾", Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(28, 28), TextScaled = true, TextStrokeTransparency = 1, ZIndex = 25 })
			label(r, {
				Name = "Name",
				Text = string.format("Tier %d · %s", t.tier, t.name),
				Position = UDim2.fromOffset(56, 4),
				Size = UDim2.new(0.5, -60, 0, 22),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = COL.ink,
				TextScaled = true,
				TextStrokeTransparency = 1,
				ZIndex = 24,
			})
			label(r, {
				Name = "Sub",
				Text = string.format("%s · $%d each · 1 every %.1fs", t.food, t.value, t.interval),
				Position = UDim2.fromOffset(56, 26),
				Size = UDim2.new(0.62, -60, 0, 20),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = COL.muted,
				TextScaled = true,
				TextStrokeTransparency = 1,
				ZIndex = 24,
			})
			label(r, {
				Name = "Owned",
				Text = string.format("%d owned", ownedT),
				Position = UDim2.new(0.68, 0, 0, 6),
				Size = UDim2.new(0.32, -12, 0, 20),
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = COL.ink,
				TextScaled = true,
				TextStrokeTransparency = 1,
				ZIndex = 24,
			})
			local priceText
			if unlocked then
				priceText = Format.money(t.price) .. " to buy"
			elseif canUnlock then
				priceText = "Ready to unlock at the Upgrade pad"
			else
				priceText = string.format("Buy %d in total to unlock", Config.TIER_UNLOCK[t.tier])
			end
			label(r, {
				Name = "Price",
				Text = priceText,
				Position = UDim2.new(0.45, 0, 0, 28),
				Size = UDim2.new(0.55, -12, 0, 18),
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = unlocked and COL.greenDark or COL.muted,
				TextScaled = true,
				TextStrokeTransparency = 1,
				ZIndex = 24,
			})
		end
		infoLine(body, string.format("Tier 1 starts at $7. The farm holds %d Capybaras (%d rows of %d). Merging two Capybaras of the same tier makes the next tier for free — step on the Merge pad. Sales are paid through the barn's sell queue, so selling takes time — upgrade the sell rate at the Selling board.", Config.MAX_CAPYS, 3, Config.SLOTS_PER_ROW), nextOrder(), 52)
	elseif modal == "index" then
		ui.headerTitle.Text = "Capybara Index"
		-- stats row
		local statsRow = Instance.new("Frame")
		statsRow.Name = "Stats"
		statsRow.BackgroundTransparency = 1
		statsRow.Size = UDim2.new(1, -16, 0, 62)
		statsRow.LayoutOrder = nextOrder()
		statsRow.ZIndex = 23
		statsRow.Parent = body
		local sl = Instance.new("UIListLayout")
		sl.FillDirection = Enum.FillDirection.Horizontal
		sl.Padding = UDim.new(0, 8)
		sl.Parent = statsRow
		sl.SortOrder = Enum.SortOrder.LayoutOrder
		local stats = {
			{ tostring(ownedCount), "Capybaras" },
			{ Format.int(statOf("StatsSoldFood", 0)), "Food sold" },
			{ Format.money(statOf("StatsEarned", 0)), "Total earned" },
			{ tostring(statOf("StatsMerged", 0)), "Merges" },
		}
		for i, st in ipairs(stats) do
			local box = Instance.new("Frame")
			box.Name = "Stat" .. i
			box.BackgroundColor3 = COL.row
			box.BorderSizePixel = 0
			box.Size = UDim2.fromOffset(138, 60)
			box.LayoutOrder = i
			box.ZIndex = 23
			box.Parent = statsRow
			corner(box, 12)
			stroke(box, COL.ink, 2, 0.4)
			local valueLbl = label(box, { Text = st[1], Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 0, 30), TextColor3 = COL.ink, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
			label(box, { Text = st[2], Position = UDim2.new(0, 4, 0, 34), Size = UDim2.new(1, -8, 0, 20), TextColor3 = COL.muted, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
			if i == 3 then
				table.insert(ui.modalDynamic, function()
					valueLbl.Text = Format.money(statOf("StatsEarned", 0))
				end)
			end
		end
		-- tier grid (4 x 2)
		local grid = Instance.new("Frame")
		grid.Name = "Grid"
		grid.BackgroundTransparency = 1
		grid.Size = UDim2.new(1, -16, 0, 196)
		grid.LayoutOrder = nextOrder()
		grid.ZIndex = 23
		grid.Parent = body
		for i, t in ipairs(Config.TIERS) do
			local n = statOf("Owned" .. t.tier, 0) + statOf("Stowed" .. t.tier, 0)
			local discovered = n > 0
			local col = (i - 1) % 4
			local rowI = math.floor((i - 1) / 4)
			local card = Instance.new("Frame")
			card.Name = "Card" .. i
			card.BackgroundColor3 = COL.row
			card.BorderSizePixel = 0
			card.Position = UDim2.fromOffset(col * 149, rowI * 100)
			card.Size = UDim2.fromOffset(141, 94)
			card.ZIndex = 23
			card.Parent = grid
			corner(card, 12)
			stroke(card, COL.ink, 2, 0.4)
			local badge = Instance.new("Frame")
			badge.Name = "Badge"
			badge.BackgroundColor3 = discovered and t.color or Color3.fromRGB(150, 140, 128)
			badge.BorderSizePixel = 0
			badge.Position = UDim2.new(0.5, -19, 0, 6)
			badge.Size = UDim2.fromOffset(38, 38)
			badge.ZIndex = 24
			badge.Parent = card
			corner(badge, 19)
			stroke(badge, COL.ink, 2, 0.3)
			label(badge, { Text = discovered and "🐾" or "?", Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(30, 30), TextScaled = true, TextStrokeTransparency = 1, ZIndex = 25 })
			label(card, { Text = "Tier " .. t.tier, Position = UDim2.fromOffset(4, 46), Size = UDim2.new(1, -8, 0, 16), TextColor3 = COL.ink, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
			label(card, { Text = discovered and t.food or "???", Position = UDim2.new(0, 4, 0, 62), Size = UDim2.new(1, -8, 0, 14), TextColor3 = COL.muted, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
			label(card, { Text = discovered and string.format("%d× · $%d", n, t.value) or "Not discovered", Position = UDim2.new(0, 4, 0, 76), Size = UDim2.new(1, -8, 0, 14), TextColor3 = discovered and COL.greenDark or COL.muted, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
		end
		sectionTitle(body, "Farmers on this farm", nextOrder())
		for _, plr in ipairs(game:GetService("Players"):GetPlayers()) do
			local r = row(body, 36, nextOrder(), COL.row)
			label(r, { Text = plr.DisplayName, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0.5, -12, 0, 36), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.ink, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
			local bagLbl = label(r, { Text = string.format("🌿 %d in bag", plr:GetAttribute("BagCount") or 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(0.5, -12, 0, 36), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COL.muted, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
			table.insert(ui.modalDynamic, function()
				bagLbl.Text = string.format("🌿 %d in bag", plr:GetAttribute("BagCount") or 0)
			end)
		end
		local footRow = Instance.new("Frame")
		footRow.Name = "FootRow"
		footRow.BackgroundTransparency = 1
		footRow.Size = UDim2.new(1, -16, 0, 46)
		footRow.LayoutOrder = nextOrder()
		footRow.ZIndex = 23
		footRow.Parent = body
		local fl = Instance.new("UIListLayout")
		fl.FillDirection = Enum.FillDirection.Horizontal
		fl.Padding = UDim.new(0, 10)
		fl.Parent = footRow
		fl.SortOrder = Enum.SortOrder.LayoutOrder
		makeButton(footRow, { name = "OpenShopButton", text = "Open Capybara Shop", size = UDim2.fromOffset(220, 44), color = COL.pink, zindex = 24, onClick = function() Hud.openModal(ui, "shop") end })
		makeButton(footRow, { name = "OpenFriendsButton", text = "Friends", size = UDim2.fromOffset(130, 44), color = COL.blue, zindex = 24, onClick = function() Hud.openModal(ui, "friends") end })
	elseif modal == "friends" then
		ui.headerTitle.Text = "Friends"
		local me = row(body, 46, nextOrder(), COL.row)
		label(me, { Text = "Your farmer", Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.4, 0, 0, 46), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.muted, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
		label(me, { Text = game:GetService("Players").LocalPlayer.DisplayName, Position = UDim2.new(0.4, 0, 0, 0), Size = UDim2.new(0.6, -14, 0, 46), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COL.ink, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
		infoLine(body, string.format("Friend Boost: every extra farmer on the farm adds +%d%% cash (up to +%d%%). It multiplies every deposit into the sell queue and Auto Loot sales.", math.floor(Config.FRIEND_BOOST * 100 + 0.5), math.floor(Config.FRIEND_BOOST_MAX * 100 + 0.5)), nextOrder(), 44)
		local players = game:GetService("Players"):GetPlayers()
		sectionTitle(body, string.format("On this farm (%d)", #players), nextOrder())
		for _, plr in ipairs(players) do
			local r = row(body, 46, nextOrder(), COL.row)
			local swatch = Instance.new("Frame")
			swatch.BackgroundColor3 = plr == game:GetService("Players").LocalPlayer and COL.green or COL.blue
			swatch.BorderSizePixel = 0
			swatch.Position = UDim2.fromOffset(10, 9)
			swatch.Size = UDim2.fromOffset(28, 28)
			swatch.ZIndex = 24
			swatch.Parent = r
			corner(swatch, 14)
			label(r, { Text = plr.DisplayName, Position = UDim2.fromOffset(48, 2), Size = UDim2.new(0.5, -48, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.ink, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
			local statusLbl = label(r, { Text = "", Position = UDim2.fromOffset(48, 22), Size = UDim2.new(0.6, -48, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.muted, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
			local bagLbl = label(r, { Text = "", Position = UDim2.new(0.7, 0, 0, 0), Size = UDim2.new(0.3, -12, 0, 46), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COL.ink, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
			local isMe = plr == game:GetService("Players").LocalPlayer
			table.insert(ui.modalDynamic, function()
				statusLbl.Text = plr:GetAttribute("Riding") and "Riding a capybara" or (isMe and "You — on the farm" or "On the farm — +25% boost")
				bagLbl.Text = string.format("🌿 %d", plr:GetAttribute("BagCount") or 0)
			end)
		end
	elseif modal == "settings" then
		ui.headerTitle.Text = "Settings"
		local soundOn = ui.soundOn ~= false
		local soundBtn = makeButton(body, {
			name = "SoundToggle",
			text = soundOn and "Sound: ON" or "Sound: OFF",
			size = UDim2.new(1, -16, 0, 44),
			color = soundOn and COL.green or COL.blue,
			zindex = 24,
			onClick = function()
				ui.soundOn = ui.options.toggleSound()
				Hud.refreshModal(ui, true)
			end,
		})
		soundBtn.btn.LayoutOrder = nextOrder()
		local sellRate = Config.SELL_UPGRADES[math.clamp(sellLevel + 1, 1, #Config.SELL_UPGRADES)].rate
		local setRows = {
			{ "Sell rate", string.format("$%d per second", sellRate) },
			{ "Riding income", string.format("$%d per second per rider", Config.RIDE_INCOME) },
			{ "Friend boost", string.format("+%d%% per extra farmer (max +%d%%)", math.floor(Config.FRIEND_BOOST * 100 + 0.5), math.floor(Config.FRIEND_BOOST_MAX * 100 + 0.5)) },
			{ "Farm size", string.format("%d capybara spots (3 rows of %d)", Config.MAX_CAPYS, Config.SLOTS_PER_ROW) },
		}
		for _, sr in ipairs(setRows) do
			local r = row(body, 36, nextOrder(), COL.row)
			label(r, { Text = sr[1], Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0.5, -12, 0, 36), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.muted, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
			label(r, { Text = sr[2], Position = UDim2.new(0.45, 0, 0, 0), Size = UDim2.new(0.55, -12, 0, 36), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COL.ink, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
		end
		sectionTitle(body, "Controls", nextOrder())
		infoLine(body, "W A S D — walk (camera relative) · Space — jump / hop off a capybara", nextOrder(), 22)
		infoLine(body, "Step onto a pad to buy, sell, collect, merge or upgrade straight away — no key press", nextOrder(), 22)
		infoLine(body, "Walk into a capybara to ride it: riding adds +$2 per second to the sell rate", nextOrder(), 22)
		local resetBtn = makeButton(body, {
			name = "ResetProgress",
			text = "Reset progress",
			size = UDim2.new(1, -16, 0, 44),
			color = COL.red,
			zindex = 24,
			onClick = function()
				fire("Reset")
			end,
		})
		resetBtn.btn.LayoutOrder = nextOrder()
		infoLine(body, "The farm is shared co-op and saves automatically every few seconds.", nextOrder(), 22)
	elseif modal == "premium" then
		ui.headerTitle.Text = "Premium"
		infoLine(body, "Real payments are not connected yet. Every premium button below has a clearly marked Dev unlock so you can test it — hook this up to a payment provider to go live.", nextOrder(), 44)
		local keys = { "doubleMoney", "autoCollect", "autoLoot" }
		for _, key in ipairs(keys) do
			local def = Config.PREMIUM[key]
			local owned = statOf("Prem" .. key:sub(1, 1):upper() .. key:sub(2), false) == true
			local r = row(body, 62, nextOrder(), COL.row)
			label(r, { Text = owned and "🐾" or "🔒", Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(36, 36), TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
			label(r, { Text = def.label .. "   " .. def.price, Position = UDim2.fromOffset(58, 4), Size = UDim2.new(0.6, -58, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.ink, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
			label(r, { Text = def.desc, Position = UDim2.fromOffset(58, 26), Size = UDim2.new(0.72, -58, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.muted, TextScaled = true, TextStrokeTransparency = 1, TextWrapped = true, ZIndex = 24 })
			if owned then
				label(r, { Text = "OWNED", Position = UDim2.new(0.72, 0, 0, 12), Size = UDim2.new(0.28, -10, 0, 36), TextColor3 = COL.greenDark, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 24 })
			else
				local btn = makeButton(r, {
					name = "Unlock" .. key,
					text = "Dev unlock (free)",
					anchor = Vector2.new(1, 0.5),
					pos = UDim2.new(1, -8, 0.5, 0),
					size = UDim2.fromOffset(126, 36),
					color = COL.green,
					radius = 12,
					zindex = 25,
					onClick = function()
						fire("UnlockPremium", key)
					end,
				})
				btn.btn.ZIndex = 25
			end
		end
		sectionTitle(body, "Cash packs (dev claim)", nextOrder())
		local packRow = Instance.new("Frame")
		packRow.Name = "PackRow"
		packRow.BackgroundTransparency = 1
		packRow.Size = UDim2.new(1, -16, 0, 46)
		packRow.LayoutOrder = nextOrder()
		packRow.ZIndex = 23
		packRow.Parent = body
		local pl = Instance.new("UIListLayout")
		pl.FillDirection = Enum.FillDirection.Horizontal
		pl.Padding = UDim.new(0, 8)
		pl.Parent = packRow
		pl.SortOrder = Enum.SortOrder.LayoutOrder
		for i, pack in ipairs(Config.CASH_PACKS) do
			local b = makeButton(packRow, {
				name = pack.id,
				text = pack.label,
				sub = pack.price,
				size = UDim2.fromOffset(186, 44),
				color = COL.yellow,
				textColor = Color3.fromRGB(92, 52, 0),
				subColor = Color3.fromRGB(120, 70, 0),
				radius = 12,
				zindex = 24,
				onClick = function()
					fire("Pack", pack.id)
				end,
			})
			b.btn.LayoutOrder = i
			b.btn.ZIndex = 24
			b.main.TextStrokeTransparency = 1
			if b.sub then
				b.sub.TextStrokeTransparency = 1
			end
		end
		infoLine(body, "Auto Collect fills your bag from the conveyor pile. Auto Loot sells straight from the pile. 2X Money doubles selling, the barn and riding income.", nextOrder(), 44)
	end
end

return Hud
