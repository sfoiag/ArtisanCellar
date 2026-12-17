--!strict
-- Efecte de impact (client): straturi de particule cu texturi din motor, pornite decalat.
-- Intensitatea scade mereu: anticipare -> fulger -> inel + dare de lumina -> scantei -> fum.
-- Paleta calda: auriu saturat pentru energie, gri-cald pentru fum, alb doar in forme subtiri.
local Debris = game:GetService("Debris")

local VFX = {}

local TEX = "rbxasset://textures/particles/"
VFX.GLOW = TEX .. "explosion01_implosion_main.dds"
VFX.RING = TEX .. "explosion01_shockwave_main.dds"
VFX.SMOKE = TEX .. "smoke_main.dds"
VFX.SPARK = TEX .. "sparkles_main.dds"
VFX.VORTEX = TEX .. "forcefield_vortex_main.dds"

local h = Color3.fromHex
VFX.Gold = { core = h("FFF3CF"), main = h("FFC531"), deep = h("E07B1E"), smoke = h("8C7A68") }
VFX.Butter = { core = h("FFF9DC"), main = h("FFE27A"), deep = h("E8B23C"), smoke = h("D9CDA8") }
VFX.Ember = { core = h("FFF0C4"), main = h("FF9A3C"), deep = h("D8431E"), smoke = h("6E5F56") }
export type Palette = { core: Color3, main: Color3, deep: Color3, smoke: Color3 }

-- Secventa din { timp, valoare, variatie? }
function VFX.seq(...: { number }): NumberSequence
	local k = {}
	for _, p in { ... } do
		table.insert(k, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
	end
	return NumberSequence.new(k)
end
local seq = VFX.seq

function VFX.emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.LightInfluence = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- Punct in lume care dispare singur dupa `life` secunde
function VFX.anchor(pos: Vector3, life: number): Attachment
	local a = Instance.new("Attachment")
	a.Parent = workspace.Terrain
	a.WorldPosition = pos
	Debris:AddItem(a, life)
	return a
end

-- Paleta construita dintr-o singura culoare (raritate, mutatie)
function VFX.palette(c: Color3): Palette
	return { core = c:Lerp(Color3.new(1, 1, 1), 0.65), main = c, deep = c:Lerp(Color3.new(0, 0, 0), 0.35), smoke = h("8C7A68"):Lerp(c, 0.25) }
end

-- O lumina care se strange spre punct, chiar inainte de impact
function VFX.gather(pos: Vector3, r: number, seconds: number, pal: Palette)
	local a = VFX.anchor(pos, seconds + 1)
	VFX.emitter(a, {
		Texture = VFX.GLOW,
		Color = ColorSequence.new(pal.main),
		LightEmission = 1,
		Brightness = 2,
		Size = seq({ 0, r * 1.6 }, { 1, 0 }),
		Transparency = seq({ 0, 0.6 }, { 0.4, 0.1 }, { 1, 0 }),
		Lifetime = NumberRange.new(seconds),
		Speed = NumberRange.new(0.001),
		ZOffset = 1,
	}):Emit(1)
end

-- Impact complet; r = raza in studuri, amount = cat de multe scantei (1 = normal)
function VFX.burst(pos: Vector3, r: number, pal: Palette, amount: number?)
	local k = amount or 1
	local a = VFX.anchor(pos, 4)
	VFX.emitter(a, {
		Name = "Flash",
		Texture = VFX.SPARK,
		Color = ColorSequence.new(pal.core),
		LightEmission = 1,
		Brightness = 5,
		Size = seq({ 0, r * 0.8 }, { 0.35, r * 2.6 }, { 1, r * 2.8 }),
		Transparency = seq({ 0, 0 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.13),
		Rotation = NumberRange.new(0, 90),
		Speed = NumberRange.new(0.001),
		ZOffset = 3,
	}):Emit(1)
	VFX.emitter(a, {
		Name = "Halo",
		Texture = VFX.GLOW,
		Color = ColorSequence.new(pal.main, pal.deep),
		LightEmission = 0.8,
		Brightness = 1.5,
		Size = seq({ 0, r }, { 0.3, r * 2.4 }, { 1, r * 2.8 }),
		Transparency = seq({ 0, 0.25 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.45),
		Speed = NumberRange.new(0.001),
		ZOffset = 0.5,
	}):Emit(1)
	task.delay(0.04, function()
		VFX.emitter(a, {
			Name = "Ring",
			Texture = VFX.RING,
			Color = ColorSequence.new(pal.core, pal.main),
			LightEmission = 0.6,
			Brightness = 2,
			Size = seq({ 0, r * 0.4 }, { 0.4, r * 2.4 }, { 1, r * 3 }),
			Transparency = seq({ 0, 0.1 }, { 1, 1 }),
			Lifetime = NumberRange.new(0.5),
			Speed = NumberRange.new(0.001),
			EmissionDirection = Enum.NormalId.Top,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			ZOffset = 0.5,
		}):Emit(1)
		VFX.emitter(a, {
			Name = "Streaks",
			Texture = VFX.GLOW,
			Color = ColorSequence.new(pal.core, pal.deep),
			LightEmission = 0.8,
			Brightness = 4,
			Size = seq({ 0, r * 0.2 }, { 1, 0 }),
			Squash = seq({ 0, 2.6 }, { 1, 1 }),
			Lifetime = NumberRange.new(0.25, 0.45),
			Speed = NumberRange.new(r * 9, r * 18),
			SpreadAngle = Vector2.new(180, 180),
			Drag = 8,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Rotation = NumberRange.new(-90),
			ZOffset = 1.5,
		}):Emit(math.ceil(14 * k))
	end)
	task.delay(0.07, function()
		VFX.emitter(a, {
			Name = "Sparks",
			Texture = VFX.SPARK,
			Color = ColorSequence.new(pal.core, pal.main),
			LightEmission = 1,
			Brightness = 2,
			Size = seq({ 0, r * 0.17, r * 0.06 }, { 0.7, r * 0.1 }, { 1, 0 }),
			Lifetime = NumberRange.new(0.8, 1.7),
			Speed = NumberRange.new(r * 2, r * 7),
			SpreadAngle = Vector2.new(180, 180),
			Drag = 3,
			Acceleration = Vector3.new(0, -5, 0),
			RotSpeed = NumberRange.new(-120, 120),
			ZOffset = 1,
		}):Emit(math.ceil(26 * k))
		VFX.emitter(a, {
			Name = "Smoke",
			Texture = VFX.SMOKE,
			Color = ColorSequence.new(pal.main:Lerp(pal.smoke, 0.5), pal.smoke),
			LightInfluence = 0.7,
			Size = seq({ 0, r * 0.6 }, { 1, r * 1.8 }),
			Transparency = seq({ 0, 0.72 }, { 1, 1 }),
			Lifetime = NumberRange.new(0.9, 1.5),
			Speed = NumberRange.new(r * 1.5, r * 3),
			SpreadAngle = Vector2.new(180, 180),
			Drag = 5,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-25, 25),
		}):Emit(math.ceil(5 * k))
	end)
end

-- Stropi grei care cad (unt)
function VFX.splash(pos: Vector3, pal: Palette)
	local a = VFX.anchor(pos, 3)
	VFX.emitter(a, {
		Texture = VFX.GLOW,
		Color = ColorSequence.new(pal.main, pal.deep),
		LightInfluence = 0.6,
		Size = seq({ 0, 0.3, 0.12 }, { 1, 0.1 }),
		Squash = seq({ 0, 1 }, { 1, 0 }),
		Transparency = seq({ 0, 0 }, { 0.8, 0.1 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(7, 14),
		SpreadAngle = Vector2.new(55, 55),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, -32, 0),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Rotation = NumberRange.new(-90),
	}):Emit(26)
	VFX.emitter(a, {
		Texture = VFX.RING,
		Color = ColorSequence.new(pal.core, pal.main),
		LightEmission = 0.3,
		Size = seq({ 0, 1 }, { 1, 7 }),
		Transparency = seq({ 0, 0.2 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.45),
		Speed = NumberRange.new(0.001),
		EmissionDirection = Enum.NormalId.Top,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
	}):Emit(1)
	VFX.emitter(a, {
		Texture = VFX.SPARK,
		Color = ColorSequence.new(pal.core),
		LightEmission = 1,
		Brightness = 2,
		Size = seq({ 0, 0 }, { 0.4, 0.7, 0.2 }, { 1, 0 }),
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(2, 6),
		SpreadAngle = Vector2.new(80, 80),
		EmissionDirection = Enum.NormalId.Top,
	}):Emit(12)
end

-- Sosirea Caravanei: praf la roti, apoi o fantana aurie deasupra covilturului
function VFX.arrival(cf: CFrame)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local a = VFX.anchor((cf * CFrame.new(sx * 3.6, 0.4, sz * 3)).Position, 5)
			VFX.emitter(a, {
				Texture = VFX.SMOKE,
				Color = ColorSequence.new(h("C9B492"), h("9C8B74")),
				LightInfluence = 0.9,
				Size = seq({ 0, 1 }, { 1, 5 }),
				Transparency = seq({ 0, 0.5 }, { 1, 1 }),
				Lifetime = NumberRange.new(1.4, 2.2),
				Speed = NumberRange.new(4, 9),
				SpreadAngle = Vector2.new(75, 75),
				EmissionDirection = Enum.NormalId.Top,
				Drag = 3,
				Rotation = NumberRange.new(0, 360),
				RotSpeed = NumberRange.new(-20, 20),
			}):Emit(7)
		end
	end
	task.delay(0.25, function()
		local top = (cf * CFrame.new(0, 10.5, 0)).Position
		VFX.burst(top, 3.2, VFX.Gold, 1.4)
		local a = VFX.anchor(top, 5)
		VFX.emitter(a, {
			Texture = VFX.SPARK,
			Color = ColorSequence.new(h("FFF3CF"), h("E07B1E")),
			LightEmission = 1,
			Brightness = 2,
			Size = seq({ 0, 0.9, 0.3 }, { 0.8, 0.5 }, { 1, 0 }),
			Lifetime = NumberRange.new(1.6, 2.8),
			Speed = NumberRange.new(16, 28),
			SpreadAngle = Vector2.new(38, 38),
			EmissionDirection = Enum.NormalId.Top,
			Acceleration = Vector3.new(0, -16, 0),
			Drag = 0.6,
			RotSpeed = NumberRange.new(-160, 160),
		}):Emit(46)
	end)
end

return VFX
