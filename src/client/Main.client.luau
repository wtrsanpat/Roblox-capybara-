--!strict
-- Client entry: builds the HUD, keeps it in sync with the server's state,
-- handles the ride input, sounds, toasts and floating popups.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer

local Config = require(ReplicatedStorage.CapybaraFarm.Shared.Config)
local Format = require(ReplicatedStorage.CapybaraFarm.Shared.Format)
local Hud = require(script.Parent.Hud)

local farm = ReplicatedStorage:WaitForChild("CapybaraFarm")
local stateFolder = farm:WaitForChild("State")
local remotes = farm:WaitForChild("Remotes")
local fxRemote = remotes:WaitForChild("Fx") :: RemoteEvent
local actionRemote = remotes:WaitForChild("Action") :: RemoteEvent
local rideRemote = remotes:WaitForChild("Ride") :: RemoteEvent

local function fire(action: string, arg: any?)
	actionRemote:FireServer(action, arg)
end

local soundOn = true
local ui: any = Hud.build({
	fire = fire,
	toggleSound = function()
		soundOn = not soundOn
		return soundOn
	end,
})

ui.state = stateFolder

-- ---------------------------------------------------------------------------
-- Sounds (built-in Roblox sounds, no uploads needed)
-- ---------------------------------------------------------------------------
local SOUNDS: { [string]: { id: string, volume: number } } = {
	buy = { id = "rbxasset://sounds/volume_slider.ogg", volume = 0.6 },
	coin = { id = "rbxasset://sounds/action_jump_land.mp3", volume = 0.45 },
	collect = { id = "rbxasset://sounds/action_get_up.mp3", volume = 0.45 },
	deposit = { id = "rbxasset://sounds/volume_slider.ogg", volume = 0.5 },
	merge = { id = "rbxasset://sounds/impact_explosion_03.mp3", volume = 0.35 },
	error = { id = "rbxasset://sounds/oof.ogg", volume = 0.25 },
	mount = { id = "rbxasset://sounds/action_jump.mp3", volume = 0.5 },
	unlock = { id = "rbxasset://sounds/impact_water.mp3", volume = 0.4 },
}

local function playSfx(name: string)
	if not soundOn then
		return
	end
	local def = SOUNDS[name]
	if not def then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "Sfx_" .. name
	s.SoundId = def.id
	s.Volume = def.volume
	s.Parent = SoundService
	SoundService:PlayLocalSound(s)
	task.delay(4, function()
		s:Destroy()
	end)
end

-- ---------------------------------------------------------------------------
-- Server -> client events
-- ---------------------------------------------------------------------------
fxRemote.OnClientEvent:Connect(function(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local kind = payload.kind
	if kind == "toast" then
		Hud.toast(ui, tostring(payload.text or ""), payload.tone)
	elseif kind == "popup" then
		if typeof(payload.pos) == "Vector3" then
			Hud.addPopup(ui, payload.pos, tostring(payload.text or ""), payload.tone)
		end
	elseif kind == "sfx" then
		playSfx(tostring(payload.name or ""))
	elseif kind == "openPremium" then
		if ui.modal ~= "premium" or ui.premiumKey ~= payload.key then
			Hud.openPremium(ui, payload.key)
		end
	end
end)

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
local function attr(name: string, default: any): any
	local v = stateFolder:GetAttribute(name)
	if v == nil then
		return default
	end
	return v
end

local cache: { [string]: any } = {}
local function setText(key: string, labelObj: any, text: string)
	if cache[key] ~= text then
		cache[key] = text
		labelObj.Text = text
	end
end

local function readMove(): Vector2
	local x, y = 0, 0
	local function down(code: Enum.KeyCode): boolean
		return UserInputService:IsKeyDown(code)
	end
	if down(Enum.KeyCode.W) or down(Enum.KeyCode.Up) then
		y += 1
	end
	if down(Enum.KeyCode.S) or down(Enum.KeyCode.Down) then
		y -= 1
	end
	if down(Enum.KeyCode.D) or down(Enum.KeyCode.Right) then
		x += 1
	end
	if down(Enum.KeyCode.A) or down(Enum.KeyCode.Left) then
		x -= 1
	end
	local ok, states = pcall(function()
		return UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1)
	end)
	if ok and type(states) == "table" then
		for _, st in ipairs(states) do
			if st.KeyCode == Enum.KeyCode.Thumbstick1 then
				x += st.Position.X
				y += st.Position.Y
			end
		end
	end
	return Vector2.new(x, y)
end

-- Space (or gamepad A) hops off a capybara while riding
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if player:GetAttribute("Riding") == true then
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			fire("Dismount")
		end
	end
end)

-- Escape closes an open modal
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape and ui.modal then
		Hud.closeModal(ui)
	end
end)

-- ---------------------------------------------------------------------------
-- Per-frame HUD + ride input
-- ---------------------------------------------------------------------------
local rideSendT = 0
local cam = workspace.CurrentCamera

RunService.RenderStepped:Connect(function(dt: number)
	-- money / multiplier
	setText("money", ui.cashLabel, Format.money(attr("Money", 10)))
	local doubleMoney = attr("PremDoubleMoney", false) == true
	setText("mult", ui.multLabel, doubleMoney and "2x Cash" or "1x Cash")
	if ui.prem2x.sub then
		setText("prem2xsub", ui.prem2x.sub, doubleMoney and "Owned!" or "Only $2.99")
	end
	local anyPrem = doubleMoney or attr("PremAutoCollect", false) == true or attr("PremAutoLoot", false) == true
	setText("chipPrem", ui.premChipLbl, anyPrem and "Active" or "Inactive")
	local boostPct = math.floor(attr("FriendBoost", 100) - 100 + 0.5)
	setText("chipFriend", ui.friendChipLbl, tostring(boostPct) .. "%")

	-- bag / food pill
	local bag = tonumber(player:GetAttribute("BagCount")) or 0
	setText("bag", ui.foodCount, tostring(bag))
	local bagColor = bag > 0 and Color3.fromRGB(88, 148, 58) or Color3.fromRGB(74, 52, 32)
	if cache.bagColor ~= bagColor then
		cache.bagColor = bagColor
		ui.foodPill.BackgroundColor3 = bagColor
	end
	setText("total", ui.totalLabel, "Total Capybaras: " .. tostring(attr("OwnedCount", 0)))

	-- tutorial banner
	local tutTitle = tostring(attr("TutorialTitle", ""))
	if tutTitle ~= "" then
		ui.tutPanel.Visible = true
		setText("tutTitle", ui.tutTitle, "Tutorial · " .. tutTitle .. tostring(attr("TutorialProgress", "")))
		setText("tutText", ui.tutText, tostring(attr("TutorialText", "")))
	elseif ui.tutPanel.Visible then
		ui.tutPanel.Visible = false
	end

	-- riding buttons and hint line
	local riding = player:GetAttribute("Riding") == true
	ui.offBtn.btn.Visible = riding
	ui.stowBtn.btn.Visible = riding
	local stowed = tonumber(attr("StowedCount", 0)) or 0
	ui.unstowBtn.btn.Visible = (not riding) and stowed > 0
	setText("unstow", ui.unstowBtn.main, "Bring Back Capybara (" .. tostring(stowed) .. ")")
	setText(
		"hint",
		ui.hintLabel,
		riding and "W A S D to steer · Space to hop off"
			or "Step onto pads to buy, sell & collect · Walk into a capybara to ride"
	)

	-- ride input (camera relative) while seated: send the steer direction
	-- (zero when the keys are released) so the capybara keeps moving smoothly
	if riding then
		rideSendT += dt
		if rideSendT >= 0.05 then
			rideSendT = 0
			local mv = readMove()
			local outDir = Vector2.zero
			if mv.Magnitude > 0.1 then
				cam = workspace.CurrentCamera
				if cam then
					local look = cam.CFrame.LookVector
					local right = cam.CFrame.RightVector
					local f = Vector3.new(look.X, 0, look.Z)
					local r = Vector3.new(right.X, 0, right.Z)
					if f.Magnitude > 0.01 and r.Magnitude > 0.01 then
						f = f.Unit
						r = r.Unit
					else
						f = Vector3.new(0, 0, -1)
						r = Vector3.new(1, 0, 0)
					end
					local dir = f * mv.Y + r * mv.X
					dir = Vector3.new(dir.X, 0, dir.Z)
					if dir.Magnitude > 0.05 then
						dir = dir.Unit
						outDir = Vector2.new(dir.X, dir.Z)
					end
				end
			end
			rideRemote:FireServer(outDir)
		end
	else
		rideSendT = 0
	end

	-- floating world labels, toasts/popups and live modal refresh
	Hud.updateWorldLabels(ui)
	Hud.updatePopups(ui, dt)
	if ui.modal then
		ui.modalTimer = (ui.modalTimer or 0) + dt
		if ui.modalTimer > 0.4 then
			ui.modalTimer = 0
			Hud.refreshModal(ui)
		end
	end
end)

-- make sure the Config import is kept for future tweaks (walk speed hints etc.)
local _ = Config
