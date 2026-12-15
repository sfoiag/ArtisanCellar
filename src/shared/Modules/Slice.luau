--!strict
-- Pozitia acului din mini-jocul de taiere (aceeasi formula pe server si client).
local SliceConfig = require(script.Parent.Parent.Config.SliceConfig)

local Slice = {}

-- t = secunde de la pornirea acului; rezultat 0..1 (dus-intors)
function Slice.position(t: number): number
	local x = math.clamp(t / SliceConfig.Duration, 0, 1) * SliceConfig.Sweeps
	local k = x % 2
	return if k <= 1 then k else 2 - k
end

function Slice.inZone(pos: number, start: number, size: number): boolean
	return pos >= start and pos <= start + size
end

function Slice.missDistance(pos: number, start: number, size: number): number
	return math.max(start - pos, pos - (start + size), 0)
end

return Slice
