--!strict
-- Unde incepe si unde se termina o pivnita, in spatiul ei local (origine = centrul podelei, usa la +Z).
-- Folosit si de server (cine e inauntru), si de client (usi, lumina, spiridusi).
local Space = {}

-- Galeria sta pe culmea dealului, Crama sub pivnita; scarile urca si coboara prin anexa din spate
Space.Gallery = { y = 22.4, half = 14, back = -42, front = 14 }
Space.Basement = { y = -19, x = 10, half = 13, back = -41, front = -7 }
-- usile scarilor, in colturile din spate
Space.STAIR_DOOR = { upperGallery = 13.95, basement = -13.95 } :: { [string]: number }

type Box = { min: Vector3, max: Vector3 }
local function box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): Box
	return { min = Vector3.new(x0, y0, z0), max = Vector3.new(x1, y1, z1) }
end

local MAIN = box(-18, -5, -41, 18, 19, 41)
local FLOORS: { [string]: { room: Box, stairs: Box } } = {
	upperGallery = { room = box(-15, 21, -43, 15, 41, 15), stairs = box(-15, -1, -47, 18, 35, -41) },
	basement = { room = box(-4, -20, -42, 24, -4.5, -6), stairs = box(-18, -20, -47, 13, 10, -41) },
}

local function within(b: Box, p: Vector3): boolean
	return p.X >= b.min.X and p.X <= b.max.X and p.Y >= b.min.Y and p.Y <= b.max.Y and p.Z >= b.min.Z and p.Z <= b.max.Z
end

-- Nivelul pe care se afla un punct local; `unlocked` = atributul "Floors" al pivnitei
function Space.floorAt(p: Vector3, unlocked: string): string?
	if within(MAIN, p) then
		return "main"
	end
	for id, f in FLOORS do
		if string.find(unlocked, id, 1, true) and (within(f.room, p) or within(f.stairs, p)) then
			return id
		end
	end
	return nil
end

return Space
