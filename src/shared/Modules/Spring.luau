--!strict
-- Hooke's Law Damped Spring (solutie analitica, stabila la orice dt)
-- Suporta: number, Vector2, Vector3, UDim2, UDim, Color3
--
-- local s = Spring.new(0, 0.5, 4)   -- (valoare initiala, damping ratio, frecventa Hz)
-- s:SetTarget(1); s:Impulse(5); s:Step(dt); s.Position
--
-- Spring.animate(instance, "Size", target, damping, freq) -- tween elastic pe proprietate

local RunService = game:GetService("RunService")

local Spring = {}

type Packer = { pack: (any) -> { number }, unpack: ({ number }) -> any }

local PACKERS: { [string]: Packer } = {
	number = {
		pack = function(v: any) return { v } end,
		unpack = function(t) return t[1] end,
	},
	Vector2 = {
		pack = function(v: any) return { v.X, v.Y } end,
		unpack = function(t) return Vector2.new(t[1], t[2]) end,
	},
	Vector3 = {
		pack = function(v: any) return { v.X, v.Y, v.Z } end,
		unpack = function(t) return Vector3.new(t[1], t[2], t[3]) end,
	},
	UDim = {
		pack = function(v: any) return { v.Scale, v.Offset } end,
		unpack = function(t) return UDim.new(t[1], t[2]) end,
	},
	UDim2 = {
		pack = function(v: any) return { v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset } end,
		unpack = function(t) return UDim2.new(t[1], t[2], t[3], t[4]) end,
	},
	Color3 = {
		pack = function(v: any) return { v.R, v.G, v.B } end,
		unpack = function(t)
			return Color3.new(math.clamp(t[1], 0, 1), math.clamp(t[2], 0, 1), math.clamp(t[3], 0, 1))
		end,
	},
}

export type Spring = {
	Damping: number,
	Frequency: number,
	Position: any,
	Velocity: any,
	Target: any,
	SetTarget: (self: Spring, target: any) -> (),
	SetPosition: (self: Spring, pos: any) -> (),
	Impulse: (self: Spring, vel: any) -> (),
	Step: (self: Spring, dt: number) -> any,
	IsResting: (self: Spring, eps: number?) -> boolean,
}

type SpringInternal = Spring & {
	_packer: Packer,
	_x: { number },
	_v: { number },
	_t: { number },
}

-- Rezolva un singur component: offset x0 (pozitie - tinta), viteza v0
local function solve(x0: number, v0: number, d: number, w: number, dt: number): (number, number)
	if w <= 0 then
		return x0, v0
	end
	if d == 1 then
		local e = math.exp(-w * dt)
		local k = v0 + w * x0
		return (x0 + k * dt) * e, (v0 - w * dt * k) * e
	elseif d < 1 then
		local c = math.sqrt(1 - d * d)
		local wd = w * c
		local e = math.exp(-d * w * dt)
		local co, si = math.cos(wd * dt), math.sin(wd * dt)
		local x = e * (x0 * co + (v0 + d * w * x0) / wd * si)
		local v = e * (v0 * co - (d * w * v0 + w * w * x0) / wd * si)
		return x, v
	else
		local s = math.sqrt(d * d - 1)
		local r1, r2 = -w * (d - s), -w * (d + s)
		local c2 = (v0 - r1 * x0) / (r2 - r1)
		local c1 = x0 - c2
		local e1, e2 = math.exp(r1 * dt), math.exp(r2 * dt)
		return c1 * e1 + c2 * e2, c1 * r1 * e1 + c2 * r2 * e2
	end
end

function Spring.new(initial: any, damping: number?, frequency: number?): Spring
	local packer = PACKERS[typeof(initial)]
	assert(packer, "Spring: tip nesuportat " .. typeof(initial))
	local x = packer.pack(initial)
	local zero = table.create(#x, 0)
	local self = setmetatable({
		Damping = damping or 0.5,
		Frequency = frequency or 4,
		_packer = packer,
		_x = x,
		_v = zero,
		_t = table.clone(x),
	}, Spring) :: any
	return self :: Spring
end

-- Proprietati calculate
function Spring.__index(self: any, key: string): any
	if key == "Position" then
		return self._packer.unpack(self._x)
	elseif key == "Velocity" then
		return self._packer.unpack(self._v)
	elseif key == "Target" then
		return self._packer.unpack(self._t)
	end
	return (Spring :: any)[key]
end

function Spring.SetTarget(self: SpringInternal, target: any)
	self._t = self._packer.pack(target)
end

function Spring.SetPosition(self: SpringInternal, pos: any)
	self._x = self._packer.pack(pos)
	self._v = table.create(#self._x, 0)
end

function Spring.Impulse(self: SpringInternal, vel: any)
	local add = self._packer.pack(vel)
	for i = 1, #self._v do
		self._v[i] += add[i]
	end
end

function Spring.Step(self: SpringInternal, dt: number): any
	local w = self.Frequency * 2 * math.pi
	for i = 1, #self._x do
		local x, v = solve(self._x[i] - self._t[i], self._v[i], self.Damping, w, dt)
		self._x[i] = x + self._t[i]
		self._v[i] = v
	end
	return self._packer.unpack(self._x)
end

function Spring.IsResting(self: SpringInternal, eps: number?): boolean
	local e = eps or 1e-3
	for i = 1, #self._x do
		if math.abs(self._x[i] - self._t[i]) > e or math.abs(self._v[i]) > e then
			return false
		end
	end
	return true
end

------------------------------------------------------------------
-- Animator global: leaga springuri de proprietati de instante
------------------------------------------------------------------
type Binding = { spring: Spring, instance: Instance, prop: string, onDone: (() -> ())? }
local bindings: { [Instance]: { [string]: Binding } } = {}
local connection: RBXScriptConnection? = nil

local function stepAll(dt: number)
	local any = false
	for inst, props in bindings do
		if inst.Parent == nil then
			bindings[inst] = nil
			continue
		end
		for prop, b in props do
			any = true
			local value = b.spring:Step(dt);
			(inst :: any)[prop] = value
			if b.spring:IsResting() then
				(inst :: any)[prop] = b.spring.Target
				props[prop] = nil
				if b.onDone then
					task.spawn(b.onDone)
				end
			end
		end
		if next(props) == nil then
			bindings[inst] = nil
		end
	end
	if not any and connection then
		connection:Disconnect()
		connection = nil
	end
end

local function ensureRunning()
	if connection then
		return
	end
	if RunService:IsClient() then
		connection = RunService.RenderStepped:Connect(stepAll)
	else
		connection = RunService.Heartbeat:Connect(stepAll)
	end
end

-- Animeaza elastic o proprietate. Returneaza spring-ul (poti da Impulse).
function Spring.animate(
	instance: Instance,
	prop: string,
	target: any,
	damping: number?,
	frequency: number?,
	onDone: (() -> ())?
): Spring
	local props = bindings[instance]
	if not props then
		props = {}
		bindings[instance] = props
	end
	local existing = props[prop]
	local s: Spring
	if existing then
		s = existing.spring
		s.Damping = damping or s.Damping
		s.Frequency = frequency or s.Frequency
		existing.onDone = onDone
	else
		s = Spring.new((instance :: any)[prop], damping, frequency)
		props[prop] = { spring = s, instance = instance, prop = prop, onDone = onDone }
	end
	s:SetTarget(target)
	ensureRunning()
	return s
end

-- Opreste animatia unei proprietati
function Spring.stop(instance: Instance, prop: string?)
	local props = bindings[instance]
	if not props then
		return
	end
	if prop then
		props[prop] = nil
	else
		bindings[instance] = nil
	end
end

return Spring
