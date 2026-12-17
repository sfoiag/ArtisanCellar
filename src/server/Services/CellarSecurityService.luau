--!strict
-- Usa descuiata: +35% viteza, dar vizitatorii pot ciupi mostre din produsele aproape gata.
-- Proprietarul ii poate da afara cu matura de nuiele. Totul e validat pe server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local SecurityConfig = require(Shared.Config.SecurityConfig)
local MusicConfig = require(Shared.Config.MusicConfig)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local ToolsConfig = require(Shared.Config.ToolsConfig)
local UpgradesPlusConfig = require(Shared.Config.UpgradesPlusConfig)
local Remotes = require(Shared.Remotes)
local Valuation = require(Shared.Modules.Valuation)

local Services = script.Parent
local DataService = require(Services.DataService)
local CellarService = require(Services.CellarService)
local AgingService = require(Services.AgingService)
local CellarBuilder = require(script.Parent.Parent.Cellar.CellarBuilder)
local PropsBuilder = require(script.Parent.Parent.Cellar.PropsBuilder)

type PlayerData = Types.PlayerData
type PlacedItem = Types.PlacedItem

local CellarSecurityService = {}

local openedAt: { [Player]: number } = {}
local lastSwing: { [Player]: number } = {}
local bans: { [Player]: { [Player]: number } } = {} -- proprietar -> intrus -> pana cand
local restUntil: { [Player]: { [string]: number } } = {} -- proprietar -> capcana -> pana cand se odihneste

local function notify(p: Player, key: string, args: { [string]: any }?, kind: string)
	Remotes.event("Notify"):FireClient(p, key, args, kind)
end

local function heistMusic(a: Player, b: Player, seconds: number)
	Remotes.event("HeistMusic"):FireClient(a, seconds)
	Remotes.event("HeistMusic"):FireClient(b, seconds)
end

local function rootOf(p: Player): BasePart?
	local char = p.Character
	return if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function banLeft(owner: Player, p: Player): number
	local b = bans[owner]
	local untilT = b and b[p]
	return if untilT then math.max(0, math.ceil(untilT - os.clock())) else 0
end

------------------------------------------------------------------
-- Usa
------------------------------------------------------------------
function CellarSecurityService.isOpen(owner: Player): boolean
	local c = CellarService.get(owner)
	return c ~= nil and c.model:GetAttribute("DoorOpen") == true
end

local function setDoor(owner: Player, open: boolean)
	local c = CellarService.get(owner)
	if not c then
		return
	end
	if open then
		openedAt[owner] = os.clock()
	end
	CellarBuilder.setDoorState(c.model, open)
	CellarService.refreshUpgrades(owner)
	notify(owner, if open then "n_door_open" else "n_door_locked", nil, if open then "event" else "success")
end

function CellarSecurityService.toggleDoor(owner: Player)
	local open = CellarSecurityService.isOpen(owner)
	if open then
		local left = SecurityConfig.RelockDelay - (os.clock() - (openedAt[owner] or 0))
		if left > 0 then
			notify(owner, "n_door_wait", { n = math.ceil(left) }, "info")
			return
		end
	end
	setDoor(owner, not open)
end

------------------------------------------------------------------
-- Furtisag de mostre
------------------------------------------------------------------
local function canSample(p: PlacedItem): boolean
	local def = ItemsConfig.ById[p.itemId]
	return def ~= nil
		and not p.blocat
		and def.pretCumparare > 0
		and p.progres / def.timpMaturare >= SecurityConfig.MinProgress
		and not p.hasBeenSampled
end

-- Conditiile comune pentru inceput si final; nil = permis, altfel cheia mesajului
local function stealBlocked(thief: Player, owner: Player, uid: string): boolean
	local data = DataService.get(owner)
	local c = CellarService.get(owner)
	local hrp = rootOf(thief)
	if thief == owner or not data or not c or not hrp or not DataService.get(thief) then
		return true
	end
	if not CellarSecurityService.isOpen(owner) or thief:GetAttribute("Whacked") or thief:GetAttribute("Slipping") or banLeft(owner, thief) > 0 then
		return true
	end
	local p = AgingService.findPlaced(data, uid)
	if not p or not canSample(p) then
		return true
	end
	local pos = CellarService.slotCFrame(c, p.raftIndex, p.slotIndex).Position
	return (hrp.Position - pos).Magnitude > SecurityConfig.StealDistance + 3
end

function CellarSecurityService.steal(thief: Player, owner: Player, uid: string): boolean
	if stealBlocked(thief, owner, uid) then
		return false
	end

	local gain = 0
	local itemId = ""
	DataService.mutate(owner, function(d)
		local p = AgingService.findPlaced(d, uid)
		if p then
			p.hasBeenSampled = true
			local mul = p.valoareMul or 1
			gain = math.max(1, math.floor(Valuation.value(p.itemId, p.mutatii, p.marimeMultiplicator) * mul * SecurityConfig.StealFraction))
			p.valoareMul = mul * (1 - SecurityConfig.ValueLoss)

			itemId = p.itemId
		end
	end)
	DataService.mutate(thief, function(d)
		DataService.earn(d, gain)
	end)
	heistMusic(thief, owner, MusicConfig.StealTail)
	notify(thief, "n_stole", { n = gain }, "success")
	notify(owner, "n_thief_done", { name = thief.DisplayName, item = itemId }, "error")
	return true
end

local function addPrompt(owner: Player, model: Model, uid: string)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StealPrompt"
	prompt.HoldDuration = SecurityConfig.HoldSeconds
	prompt.MaxActivationDistance = SecurityConfig.StealDistance
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("OwnerId", owner.UserId)
	CellarBuilder.localize(prompt, "ActionText", "prompt_steal")
	local began: { [Player]: number } = {}
	prompt.PromptButtonHoldBegan:Connect(function(thief: Player)
		if not stealBlocked(thief, owner, uid) then
			began[thief] = os.clock()
			heistMusic(thief, owner, SecurityConfig.HoldSeconds + MusicConfig.HoldTail)
			notify(owner, "n_thief", { name = thief.DisplayName }, "alert")
			CellarSecurityService.springTraps(owner, thief)
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(thief: Player)
		task.delay(0.5, function()
			began[thief] = nil
		end)
	end)
	prompt.Triggered:Connect(function(thief: Player)
		-- durata apasarii e masurata pe server
		local t = began[thief]
		if t and os.clock() - t >= SecurityConfig.HoldSeconds * 0.9 then
			began[thief] = nil
			CellarSecurityService.steal(thief, owner, uid)
		end
	end)
	prompt:AddTag("StealPrompt")
	prompt.Parent = root
end

local function refreshPrompts(owner: Player, data: PlayerData)
	local open = CellarSecurityService.isOpen(owner)
	for _, p in data.plasate do
		local model = AgingService.getModel(owner, p.uid)
		local root = model and model.PrimaryPart
		if model and root then
			local prompt = root:FindFirstChild("StealPrompt")
			local want = open and canSample(p)
			if want and not prompt then
				addPrompt(owner, model, p.uid)
			elseif prompt and not want then
				prompt:Destroy()
			end
		end
	end
end

------------------------------------------------------------------
-- Matura de nuiele
------------------------------------------------------------------
local function outside(owner: Player): CFrame?
	local c = CellarService.get(owner)
	return if c then c.origin * CFrame.new(0, 3.5, CellarBuilder.HALF_L + 20) * CFrame.Angles(0, math.pi, 0) else nil
end

-- Ragdoll comic: articulatiile devin balamale libere, gatul ramane prins
local function ragdoll(char: Model): () -> ()
	local undo: { () -> () } = {}
	for _, m in char:GetDescendants() do
		if m:IsA("Motor6D") and m.Part0 and m.Part1 and m.Name ~= "Neck" and m.Name ~= "Root" and m.Name ~= "RootJoint" then
			local a0 = Instance.new("Attachment")
			a0.CFrame = m.C0
			a0.Parent = m.Part0
			local a1 = Instance.new("Attachment")
			a1.CFrame = m.C1
			a1.Parent = m.Part1
			local socket = Instance.new("BallSocketConstraint")
			socket.Attachment0 = a0
			socket.Attachment1 = a1
			socket.LimitsEnabled = true
			socket.UpperAngle = 70
			socket.Parent = m.Part1
			m.Enabled = false
			table.insert(undo, function()
				m.Enabled = true
				socket:Destroy()
				a0:Destroy()
				a1:Destroy()
			end)
		end
	end
	return function()
		for _, f in undo do
			f()
		end
	end
end

local function eject(owner: Player, victim: Player)
	local cf = outside(owner)
	local char = victim.Character
	local hrp = rootOf(victim)
	if not cf or not char or not hrp then
		return
	end
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	char:PivotTo(cf)
	victim:SetAttribute("VisitingUserId", nil)
	Remotes.event("CameraFace"):FireClient(victim)
end

-- Intrusul e trantit in directia `dir`, dat afara si nu poate reveni o vreme
local function knockOut(owner: Player, victim: Player, dir: Vector3, victimKey: string, ownerKey: string)
	local char = victim.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or not rootOf(victim) or victim:GetAttribute("Whacked") then
		return
	end
	victim:SetAttribute("Whacked", true)
	bans[owner] = bans[owner] or {}
	bans[owner][victim] = os.clock() + SecurityConfig.BanSeconds
	local restore = ragdoll(char)
	hum.PlatformStand = true
	Remotes.event("Knocked"):FireClient(victim, (dir + Vector3.new(0, 0.7, 0)) * SecurityConfig.Knockback)
	heistMusic(victim, owner, MusicConfig.WhackTail)
	notify(victim, victimKey, { name = owner.DisplayName }, "error")
	notify(owner, ownerKey, { name = victim.DisplayName }, "success")
	task.delay(SecurityConfig.RagdollTime, function()
		if char.Parent then
			restore()
			hum.PlatformStand = false
			eject(owner, victim)
		end
		Remotes.event("Knocked"):FireClient(victim, nil)
		victim:SetAttribute("Whacked", nil)
	end)
end

local function away(victim: Player, from: Vector3, fallback: Vector3): Vector3
	local vr = rootOf(victim)
	local flat = if vr then (vr.Position - from) * Vector3.new(1, 0, 1) else Vector3.zero
	return if flat.Magnitude > 0.1 then flat.Unit else fallback
end

function CellarSecurityService.whack(owner: Player, victim: Player)
	local hr = rootOf(owner)
	if hr then
		knockOut(owner, victim, away(victim, hr.Position, hr.CFrame.LookVector), "n_whacked", "n_whack_ok")
	end
end

------------------------------------------------------------------
-- Capcane si gnomul de paza (doar cand usa e descuiata). Dupa ce se declanseaza, fiecare se
-- odihneste: usa deschisa ramane un risc, capcanele doar il micsoreaza.
------------------------------------------------------------------
-- true daca proprietarul are capcana si e gata; o consuma. `who` = pauza separata per hot
local function ready(owner: Player, owned: { string }, def: Types.UpgradeDef, who: string): boolean
	if not table.find(owned, def.id) then
		return false
	end
	local rests: { [string]: number } = restUntil[owner] or {}
	restUntil[owner] = rests
	local key = def.id .. who
	if os.clock() < (rests[key] or 0) then
		return false
	end
	rests[key] = os.clock() + (def.reincarcare or 0)
	return true
end

local function stillInside(owner: Player, victim: Player): boolean
	local c, r = CellarService.get(owner), rootOf(victim)
	return c ~= nil and r ~= nil and CellarService.isInside(c, r.Position)
end

local function slip(owner: Player, victim: Player, data: PlayerData)
	local def = UpgradesPlusConfig.TrapsById.ButterFloor
	local char = victim.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local vr = rootOf(victim)
	if not char or not hum or not vr or victim:GetAttribute("Whacked") or victim:GetAttribute("Slipping") then
		return
	end
	if not ready(owner, data.activeTraps, def, tostring(victim.UserId)) then
		return
	end
	local seconds = def.durata or 2
	victim:SetAttribute("Slipping", true)
	local restore = ragdoll(char)
	hum.PlatformStand = true
	local look = vr.CFrame.LookVector * Vector3.new(1, 0, 1)
	Remotes.event("Knocked"):FireClient(victim, look * 20 + Vector3.new(0, 14, 0))
	Remotes.event("TrapFX"):FireAllClients(def.id, owner.UserId, char, seconds)
	notify(victim, "n_butter", nil, "error")
	notify(owner, "n_butter_ok", { name = victim.DisplayName }, "success")
	task.delay(seconds, function()
		restore()
		victim:SetAttribute("Slipping", nil)
		-- daca intre timp a fost lovit cu matura, il ridica aceea
		if not victim:GetAttribute("Whacked") then
			hum.PlatformStand = false
			Remotes.event("Knocked"):FireClient(victim, nil)
		end
	end)
end

local function releaseBees(owner: Player, victim: Player, data: PlayerData): boolean
	local def = UpgradesPlusConfig.TrapsById.BeeHive
	if not ready(owner, data.activeTraps, def, "") then
		return false
	end
	local seconds = def.durata or 3
	Remotes.event("TrapFX"):FireAllClients(def.id, owner.UserId, victim.Character, seconds)
	notify(victim, "n_bees", nil, "error")
	notify(owner, "n_bees_ok", { name = victim.DisplayName }, "event")
	task.delay(seconds, function()
		-- cine a fugit la timp scapa
		local c = CellarService.get(owner)
		if c and stillInside(owner, victim) then
			knockOut(owner, victim, -c.origin.LookVector, "n_bees_out", "n_bees_out_ok")
		end
	end)
	return true
end

local function callGuard(owner: Player, victim: Player, data: PlayerData)
	local def = UpgradesPlusConfig.SpiritsById.LanternGuard
	local c = CellarService.get(owner)
	if not c or not ready(owner, data.spiritsHired, def, "") then
		return
	end
	task.delay(0.8, function()
		if not stillInside(owner, victim) then
			return
		end
		Remotes.event("TrapFX"):FireAllClients(def.id, owner.UserId, victim.Character, 0.35)
		task.wait(0.35) -- gnomul sare pana la hot
		if stillInside(owner, victim) then
			local from = (c.origin * PropsBuilder.Spots.LanternGuard).Position
			knockOut(owner, victim, away(victim, from, Vector3.xAxis), "n_guard", "n_guard_ok")
		end
	end)
end

-- Cineva a pus mana pe un produs: untul il incetineste, apoi albinele sau, daca se odihnesc, gnomul
function CellarSecurityService.springTraps(owner: Player, thief: Player)
	local data = DataService.get(owner)
	if not data or thief == owner or not CellarSecurityService.isOpen(owner) then
		return
	end
	slip(owner, thief, data)
	if not releaseBees(owner, thief, data) then
		callGuard(owner, thief, data)
	end
end

-- Balta de unt de langa usa
local function checkButter(owner: Player, data: PlayerData)
	local c = CellarService.get(owner)
	if not c or not table.find(data.activeTraps, "ButterFloor") or not CellarSecurityService.isOpen(owner) then
		return
	end
	local center = c.origin * PropsBuilder.Spots.ButterFloor
	for _, p in Players:GetPlayers() do
		local r = if p ~= owner then rootOf(p) else nil
		if r then
			local lp = center:PointToObjectSpace(r.Position)
			if lp.Y > 0 and lp.Y < 4.5 and (lp * Vector3.new(1, 0, 1)).Magnitude < PropsBuilder.BUTTER_RADIUS then
				slip(owner, p, data)
			end
		end
	end
end

local function showBroom(char: Model, gold: boolean)
	local hand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hand or not hum then
		return
	end
	local broom = CellarBuilder.buildBroom(hand.CFrame * CFrame.new(0, -0.2, 0) * CFrame.Angles(math.rad(-90), 0, 0), ToolsConfig.Broom.culoare, gold)
	for _, d in broom:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0 = hand
			w.Part1 = d
			w.Parent = d
		end
	end
	broom.Parent = char
	local animator = hum:FindFirstChildOfClass("Animator")
	if animator then
		local anim = Instance.new("Animation")
		anim.AnimationId = if hum.RigType == Enum.HumanoidRigType.R15 then "rbxassetid://522635514" else "rbxassetid://129967390"
		local ok, track = pcall(function()
			return animator:LoadAnimation(anim)
		end)
		if ok and track then
			track.Priority = Enum.AnimationPriority.Action
			track:Play(0.05)
		end
	end
	task.delay(0.7, function()
		broom:Destroy()
	end)
end

local function onSwing(owner: Player)
	local now = os.clock()
	if lastSwing[owner] and now - lastSwing[owner] < SecurityConfig.BroomCooldown then
		return
	end
	local c = CellarService.get(owner)
	local hr = rootOf(owner)
	if not c or not hr or not owner.Character or owner:GetAttribute("Whacked") or not CellarService.isInside(c, hr.Position) then
		return
	end
	lastSwing[owner] = now
	showBroom(owner.Character, owner:GetAttribute("Pass_VIP_Patron") == true)
	local target: Player? = nil
	local best = SecurityConfig.BroomRange
	for _, p in Players:GetPlayers() do
		local r = if p ~= owner then rootOf(p) else nil
		if r and CellarService.isInside(c, r.Position) then
			local d = (r.Position - hr.Position).Magnitude
			if d <= best then
				best = d
				target = p
			end
		end
	end
	if target then
		CellarSecurityService.whack(owner, target)
	end
end

------------------------------------------------------------------
function CellarSecurityService.Init()
	AgingService.addSpeedBonus(function(p: Player)
		return if CellarSecurityService.isOpen(p) then SecurityConfig.OpenSpeedBonus else 0
	end)
	CellarService.setVisitGuard(function(visitor: Player, owner: any): boolean
		local left = banLeft(owner, visitor)
		if left > 0 then
			notify(visitor, "n_banned", { n = left }, "error")
			return false
		end
		return true
	end)
end

function CellarSecurityService.Start()
	DataService.onLoaded(function(player: Player)
		while player.Parent and not CellarService.get(player) do
			task.wait(0.1)
		end
		local c = CellarService.get(player)
		local prompt = c and c.model:FindFirstChild("DoorPrompt", true) :: ProximityPrompt?
		if prompt then
			prompt.Triggered:Connect(function(p: Player)
				if p == player then
					CellarSecurityService.toggleDoor(player)
				end
			end)
		end
	end)
	Remotes.event("BroomSwing").OnServerEvent:Connect(onSwing)
	Players.PlayerRemoving:Connect(function(p: Player)
		openedAt[p] = nil
		lastSwing[p] = nil
		bans[p] = nil
		restUntil[p] = nil
		for _, b in bans do
			b[p] = nil
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.15)
			for owner, data in DataService.getAll() do
				checkButter(owner, data)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			for owner, data in DataService.getAll() do
				refreshPrompts(owner, data)
				-- cei dati afara nu se pot intoarce pana la expirare
				local banned: { [Player]: number } = bans[owner] or {}
				for p, untilT in banned do
					local r = rootOf(p)
					local c = CellarService.get(owner)
					if untilT <= os.clock() then
						banned[p] = nil
					elseif r and c and not p:GetAttribute("Whacked") and CellarService.isInside(c, r.Position) then
						notify(p, "n_banned", { n = banLeft(owner, p) }, "error")
						eject(owner, p)
					end
				end
			end
		end
	end)
end

return CellarSecurityService
