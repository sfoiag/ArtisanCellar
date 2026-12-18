--!strict
-- Asezarea libera a decorului: e bun locul ales? Comun client (fantoma verde/rosie) si server (decide).
-- at = { x, y, z, rotatie } in spatiul local al pivnitei; y se lipeste de podeaua nivelului.
-- Volumul fiecarui obiect vine din ReplicatedStorage.DecorModels (copiile facute de DecorService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local DecorConfig = require(script.Parent.Parent.Config.DecorConfig)
local CellarSpace = require(script.Parent.CellarSpace)

local Spot = {}

export type Result = { cf: CFrame, rot: number, top: number }

local LEVELS = {
	{ y = 0, camp = "main" },
	{ y = DecorConfig.Y_UP, camp = "upperGallery" },
	{ y = DecorConfig.Y_DOWN, camp = "basement" },
}
local PREVIEW_TOP = 10 -- tavanul copiilor din DecorModels

-- Nivelul (camp) dupa inaltimea locala a podelei
function Spot.level(y: number): string?
	for _, l in LEVELS do
		if math.abs(y - l.y) < 0.6 then
			return l.camp
		end
	end
	return nil
end

local boxes: { [string]: { cf: CFrame, size: Vector3 } } = {}
local function footprint(id: string): (CFrame?, Vector3?)
	local b = boxes[id]
	if not b then
		local folder = ReplicatedStorage:FindFirstChild("DecorModels")
		local m = folder and folder:FindFirstChild(id)
		if not m or not m:IsA("Model") then
			return nil, nil
		end
		local cf, size = m:GetBoundingBox()
		b = { cf = cf, size = size }
		boxes[id] = b
	end
	return b.cf, b.size
end

-- Cutia obiectului fata de punctul lui de la podea: pentru verificare (strict = putin micsorata)
-- si pentru "DecorHitbox" (pe ea dai clic ca s-o muti)
function Spot.box(id: string, top: number, strict: boolean): (CFrame?, Vector3?)
	local def = DecorConfig.ById[id]
	local fcf, fsize = footprint(id)
	if not def or not fcf or not fsize then
		return nil, nil
	end
	local inset = if strict then 0.3 else 0.1
	local w, d = math.max(0.3, fsize.X - inset), math.max(0.3, fsize.Z - inset)
	if def.fel == "rug" then
		return CFrame.new(fcf.X, 0.08, fcf.Z), Vector3.new(w, if strict then 0.1 else 0.14, d)
	elseif def.fel == "ceiling" then
		local h = math.max(0.4, fsize.Y - (if strict then 0.8 else 0.2))
		local topY = fcf.Y + fsize.Y / 2 + (top - PREVIEW_TOP)
		return CFrame.new(fcf.X, topY - (if strict then 0.6 else 0.1) - h / 2, fcf.Z), Vector3.new(w, h, d)
	end
	local bottom = if strict then 0.35 else 0.05
	local h = math.max(0.2, fsize.Y - bottom - (if strict then 0.3 else 0))
	return CFrame.new(fcf.X, fcf.Y - fsize.Y / 2 + bottom + h / 2, fcf.Z), Vector3.new(w, h, d)
end

local function num(v: any): boolean
	return type(v) == "number" and v == v and math.abs(v) < 400
end

-- ignore = modelul bucatii mutate (nu se ciocneste cu ea insasi)
function Spot.check(cellar: Model, origin: CFrame, id: string, at: any, ignore: Instance?): (Result?, string?)
	local def = DecorConfig.ById[id]
	if not def or type(at) ~= "table" or not (num(at[1]) and num(at[2]) and num(at[3]) and num(at[4])) then
		return nil, "n_decor_bad_spot"
	end
	local x, z = at[1] :: number, at[3] :: number
	local rot = (math.round((at[4] :: number) / 15) * 15) % 360
	local camp = Spot.level(at[2] :: number)
	local y = 0
	for _, l in LEVELS do
		if l.camp == camp then
			y = l.y
		end
	end
	local pos = Vector3.new(x, y, z)
	if not camp or CellarSpace.floorAt(pos + Vector3.new(0, 1, 0), tostring(cellar:GetAttribute("Floors") or "")) ~= camp then
		return nil, "n_decor_bad_spot"
	end
	for _, k in DecorConfig.KeepOut do
		if k.camp == camp and x > k.x0 and x < k.x1 and z > k.z0 and z < k.z1 then
			return nil, "n_decor_path"
		end
	end
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(rot), 0)
	local world = origin * cf
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { cellar }
	local up = world.UpVector
	-- podea sub obiect (nu deasupra golului scarii)
	if not Workspace:Raycast(world.Position + up * 0.5, -up * 1.2, params) then
		return nil, "n_decor_bad_spot"
	end
	local top = PREVIEW_TOP
	if def.fel == "ceiling" then
		local hit = Workspace:Raycast(world.Position + up * 0.5, up * 25, params)
		top = if hit then origin:PointToObjectSpace(hit.Position).Y - y else 0
		if not hit or hit.Instance.Name == "DecorHitbox" or top < 6 or top > 20 then
			return nil, "n_decor_ceiling"
		end
	elseif def.fel == "wall" then
		local front = world.LookVector
		local probe = world.Position + up * 3 + front * 0.5
		local hit = Workspace:Raycast(probe, -front * 1.4, params)
		if not hit or hit.Instance.Name == "DecorHitbox" then
			return nil, "n_decor_wall"
		end
	end
	local bcf, bsize = Spot.box(id, top, true)
	if bcf and bsize then
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Include
		op.FilterDescendantsInstances = { cellar }
		for _, part in Workspace:GetPartBoundsInBox(world * bcf, bsize, op) do
			local hitbox = part.Name == "DecorHitbox"
			if (ignore and part:IsDescendantOf(ignore)) or (part.Transparency >= 1 and not hitbox) or part.Name == "ThemeAir" then
				continue
			end
			if def.fel == "rug" then
				-- sub mobila e voie; peste alt covor sau alt lucru intins pe jos, nu (s-ar suprapune)
				if part.Size.Y < 0.45 then
					return nil, "n_decor_taken"
				end
			elseif def.fel == "ceiling" then
				if hitbox then
					return nil, "n_decor_taken"
				end
			else
				return nil, "n_decor_taken"
			end
		end
	end
	return { cf = cf, rot = rot, top = top }, nil
end

return Spot
