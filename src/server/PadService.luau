--!strict
-- Auto-triggering pads: stepping onto a pad buys, sells, collects, merges or
-- upgrades straight away (no key press). Also highlights the pad you stand on
-- and hops you onto a capybara when you walk into it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.CapybaraFarm.Shared.Config)
local FarmService = require(script.Parent.FarmService)

local PadService = {}

local world: any = nil

type PlayerState = {
	cool: { [string]: number },
	mergeFailShown: boolean,
	onPads: { [string]: boolean },
}

local states: { [Player]: PlayerState } = {}

local function stateOf(player: Player): PlayerState
	local s = states[player]
	if not s then
		s = { cool = {}, mergeFailShown = false, onPads = {} }
		states[player] = s
	end
	return s
end

function PadService.init(w: any)
	world = w
	states = {}
end

function PadService.releasePlayer(player: Player)
	states[player] = nil
end

local function dist(px: number, pz: number, pad: any): number
	return math.sqrt((px - pad.x) ^ 2 + (pz - pad.z) ^ 2)
end

local function setRing(pad: any, active: boolean)
	if pad.active == active then
		return
	end
	pad.active = active
	local color = active and Color3.fromRGB(255, 251, 224) or Color3.fromRGB(255, 227, 106)
	local transparency = active and 0.05 or 0.82
	for _, bar in ipairs(pad.ring) do
		bar.Color = color
		bar.Transparency = transparency
	end
end

-- ---------------------------------------------------------------------------
-- Per-frame tick
-- ---------------------------------------------------------------------------
function PadService.tick(t: number)
	if not world then
		return
	end
	local S = FarmService.getState()

	-- reset ring highlights, then light the pads players are standing on
	local hot: { [string]: boolean } = {}

	for _, player in ipairs(Players:GetPlayers()) do
		local ps = stateOf(player)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not (hum and hrp and hrp:IsA("BasePart")) or hum.Health <= 0 then
			continue
		end
		if FarmService.isRiding(player) or hum.Sit then
			continue
		end
		local px, pz = hrp.Position.X, hrp.Position.Z

		local function ready(id: string)
			return (ps.cool[id] or 0) <= t
		end
		local function cooldown(id: string, seconds: number)
			ps.cool[id] = t + seconds
		end

		-- buy pads (and the Auto Loot premium pad)
		for _, pad in ipairs(Config.POS.buyPads) do
			if dist(px, pz, pad) <= pad.r then
				hot[pad.id] = true
				if pad.premium then
					if ready(pad.id) then
						if S.prem[pad.premium] then
							cooldown(pad.id, 8)
							PadService.activeToast(player, "Auto Loot is active — it sells food straight from the pile.", "good")
						else
							-- Premium pads unlock straight away when you step on them (dev unlock)
							cooldown(pad.id, 1.2)
							FarmService.unlockPremium(player, pad.premium)
						end
					end
				elseif ready(pad.id) then
					cooldown(pad.id, 0.55)
					FarmService.buy(player, pad.count)
				end
			end
		end

		-- merge pad: keep merging while you stand on it
		do
			local pad = Config.POS.merge
			local on = dist(px, pz, pad) <= pad.r
			if on then
				hot["merge"] = true
				if not ps.onPads["merge"] then
					ps.onPads["merge"] = true
					ps.mergeFailShown = false
					ps.cool["merge"] = math.max(ps.cool["merge"] or 0, t + 0.35)
				end
				if (ps.cool["merge"] or 0) <= t then
					if FarmService.canMerge() then
						if FarmService.mergeHighest(player) then
							ps.cool["merge"] = t + 0.95
						else
							ps.cool["merge"] = t + 0.7
						end
						ps.mergeFailShown = true
					elseif not ps.mergeFailShown then
						-- one "nothing to merge" message per pad visit
						ps.mergeFailShown = true
						FarmService.mergeHighest(player)
						ps.cool["merge"] = t + 0.7
					else
						ps.cool["merge"] = t + 0.5
					end
				end
			elseif ps.onPads["merge"] then
				ps.onPads["merge"] = false
			end
		end

		-- upgrade buy tier pad
		do
			local pad = Config.POS.upgradeTier
			if dist(px, pz, pad) <= pad.r then
				hot["upgradeTier"] = true
				if ready("upgradeTier") then
					local ok = FarmService.upgradeBuyTier(player)
					cooldown("upgradeTier", ok and 1.2 or 3.2)
				end
			end
		end

		-- collection pile: empty it into your bag
		do
			local pad = Config.POS.pile
			if dist(px, pz, pad) <= pad.r then
				hot["pile"] = true
				if #S.pile > 0 and ready("pile") then
					cooldown("pile", 0.45)
					FarmService.collectPile(player)
				end
			end
		end

		-- barn: deposit your bag into the sell queue, or collect the cash
		do
			local pad = Config.POS.barn
			if dist(px, pz, pad) <= pad.r then
				hot["barn"] = true
				if ready("barn") then
					if #FarmService.bag(player).tiers > 0 then
						cooldown("barn", 0.55)
						FarmService.sellCarried(player)
					elseif S.barnCash >= 1 then
						cooldown("barn", 0.55)
						FarmService.collectBarn(player)
					end
				end
			end
		end

		-- sell-rate board
		do
			local pad = Config.POS.board
			if dist(px, pz, pad) <= pad.r then
				hot["board"] = true
				if ready("board") then
					local ok = FarmService.upgradeSell(player)
					cooldown("board", ok and 0.9 or 3.0)
				end
			end
		end

		-- Auto Collect premium pad
		do
			local pad = Config.POS.autoCollect
			if dist(px, pz, pad) <= pad.r then
				hot["autoCollect"] = true
				if ready("autoCollect") then
					if S.prem.autoCollect then
						cooldown("autoCollect", 8)
						PadService.activeToast(player, "Auto Collect is active — it fills your bag from the pile.", "good")
					else
						cooldown("autoCollect", 1.2)
						FarmService.unlockPremium(player, "autoCollect")
					end
				end
			end
		end

		-- walk into a capybara to hop on
		FarmService.tryMountNear(player, hrp.Position)
	end

	for id, pad in pairs(world.pads) do
		setRing(pad, hot[id] == true)
	end
end

-- Callbacks set by Main (kept tiny so PadService has no remote dependency).
function PadService.openPremium(_player: Player, _key: string?) end
function PadService.activeToast(_player: Player, _text: string, _tone: string?) end

return PadService
