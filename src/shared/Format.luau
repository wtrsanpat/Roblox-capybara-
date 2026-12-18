--!strict
-- Money / number formatting shared by the server (sign boards) and client (HUD).

local Format = {}

function Format.money(n: number): string
	local v = math.max(0, math.floor(n))
	if v >= 1e12 then
		return string.format("$%.2fT", v / 1e12)
	elseif v >= 1e9 then
		return string.format("$%.2fB", v / 1e9)
	elseif v >= 1e6 then
		return string.format("$%.2fM", v / 1e6)
	elseif v >= 100000 then
		return string.format("$%.1fK", v / 1000)
	elseif v >= 1000 then
		return string.format("$%.2fK", v / 1000)
	end
	return "$" .. tostring(v)
end

function Format.int(n: number): string
	local v = math.max(0, math.floor(n))
	if v >= 1e9 then
		return string.format("%.2fB", v / 1e9)
	elseif v >= 1e6 then
		return string.format("%.2fM", v / 1e6)
	elseif v >= 1000 then
		return string.format("%.2fK", v / 1000)
	end
	return tostring(v)
end

return Format
