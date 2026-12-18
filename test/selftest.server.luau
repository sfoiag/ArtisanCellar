--!nocheck
-- Auto-test (doar in test.project.json): ruleaza jocul cap-coada in Play si scrie [TEST] in Output.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local cmd = Instance.new("RemoteEvent")
cmd.Name = "TestCmd"
cmd.Parent = RS
local Shared = RS:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Server = script.Parent:WaitForChild("Server")
local S = Server.Services
local Data, Cellar, Aging, Sec, Env = require(S.DataService), require(S.CellarService), require(S.AgingService), require(S.CellarSecurityService), require(S.EnvironmentService)
local Sc = require(Shared.Config.SecurityConfig)
local Items = require(Shared.Config.ItemsConfig)

local pass, fail = 0, 0
local function check(name, ok, extra)
	if ok then pass += 1 else fail += 1 end
	print("[TEST]", if ok then "PASS" else "FAIL", name, extra or "")
end
local function waitFor(fn, t)
	local e = os.clock() + t
	while os.clock() < e do
		local v = fn()
		if v then return v end
		task.wait(0.1)
	end
	return nil
end
local function shot(name)
	print("[TEST] SHOT " .. name)
	task.wait(3)
end

-- jucatori falsi: RemoteEvent-urile catre ei sunt ignorate
local realEvent, realSync = Remotes.event, Data.sync
Remotes.event = function(n)
	local r = realEvent(n)
	return setmetatable({ FireClient = function(_, p, ...)
		if typeof(p) == "Instance" then r:FireClient(p, ...) end
	end, FireAllClients = function(_, ...) r:FireAllClients(...) end }, { __index = function(_, k) return r[k] end })
end
Data.sync = function(p)
	if typeof(p) == "Instance" then realSync(p) end
end
local function fakePlayer(id, name, char, data)
	local attrs = {}
	local f = { UserId = id, DisplayName = name, Name = name, Parent = Players, Character = char }
	function f:GetAttribute(k) return attrs[k] end
	function f:SetAttribute(k, v) attrs[k] = v end
	Data.getAll()[f] = data
	return f
end
local function clone(t)
	local o = {}
	for k, v in t do o[k] = if type(v) == "table" then clone(v) else v end
	return o
end

local light, announced = nil, {}
local started, hasScroll = false, false
local musicStep = 0
cmd.OnServerEvent:Connect(function(player, what, arg)
	if what == "light" then light = arg return end
	if what == "music" then
		local calmOn, danger, loaded = arg[1], arg[2], arg[3]
		musicStep += 1
		check("music step " .. musicStep, loaded == 6 and (if musicStep == 2 then danger and not calmOn else calmOn and not danger), string.format("loaded=%d calm=%s danger=%s", loaded, tostring(calmOn), tostring(danger)))
		return
	end
	if what == "sliceStart" then print("[TEST] slice started, aimed:", arg) return end
	if what == "scroll" then hasScroll = arg return end
	if what == "announce" then announced[arg] = true return end
	if what ~= "ready" or started then return end
	started = true
	local ok, err = xpcall(function()
		local data = waitFor(function() return Data.get(player) end, 20)
		local c = waitFor(function() return Cellar.get(player) end, 10)
		local char = waitFor(function() return player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player.Character end, 15)
		data.hookFacut = false
		print("[TEST] memoryMode", Data.isMemoryMode())
		local hrp = char.HumanoidRootPart

		-- 1. primul minut
		local heir = waitFor(function()
			for _, p in data.plasate do if p.itemId == "MasterWheel" then return p end end
		end, 8)
		check("heirloom at 95% and waiting", heir and heir.blocat and math.abs(heir.progres / 60 - 0.95) < 0.001)
		task.wait(2)
		check("heirloom holds until player arrives", heir.progres < 60)
		check("player spawned inside own cellar", Cellar.isInside(c, hrp.Position))
		cmd:FireClient(player, "light") task.wait(0.5)
		check("interior lighting", light == 0, light)
		waitFor(function() return not player.PlayerGui:FindFirstChild("LoadingScreen") end, 1)
		task.wait(4.5)
		shot("spawn")
		local slot = Cellar.slotCFrame(c, 1, 2)
		local t0 = os.clock()
		cmd:FireClient(player, "walk", (slot * CFrame.new(0, 0, -5)).Position)
		check("walking there finishes it", waitFor(function() return heir.progres >= 60 end, 12), string.format("%.1fs", os.clock() - t0))
		task.wait(1.5)
		shot("ready")
		local money = data.bani
		Remotes.event("BuyItem") -- magazinul e blocat pana la prima taiere
		cmd:FireClient(player, "fire", "BuyItem", "StrawberryJam") task.wait(0.5)
		check("shop locked before first slice", data.bani == money)
		cmd:FireClient(player, "aim", true)
		cmd:FireClient(player, "fire", "Harvest", heir.uid)
		print("[TEST] SHOT slice")
		local prod = waitFor(function() return data.inventarProduseFinite[1] end, 5)
		check("heirloom harvested with blue mold", prod and table.find(prod.mutatii, "MucegaiAzuriu"), prod and prod.valoare)
		check("master slice bonus 1.5x", prod and prod.valoare == 300, prod and prod.valoare)
		check("gift: +250 coins, recipe, hook done", data.bani == money + 250 and data.reteteDeblocate.Honey and data.hookFacut)
		task.wait(2.6) shot("card")
		check("lost recipe announced", announced.ann_recipe)
		do
			local SC, SL = require(Shared.Config.SliceConfig), require(Shared.Modules.Slice)
			local near = function(a: number, b: number) return math.abs(a - b) < 0.01 end
			check("needle keeps sweeping until auto-cut", SC.Duration == 10
				and near(SL.position(SC.SweepTime * 0.5), 0.5) and near(SL.position(SC.SweepTime), 1)
				and near(SL.position(SC.SweepTime * 2), 0) and near(SL.position(SC.SweepTime * 14.5), 0.5))
		end

		-- 2. caravana
		waitFor(function() return 300 - workspace:GetServerTimeNow() % 300 > 12 end, 20)
		local before = data.inventarBaze.StrawberryJam or 0
		money = data.bani
		cmd:FireClient(player, "fire", "BuyItem", "StrawberryJam") task.wait(0.6)
		check("buy from caravan", data.inventarBaze.StrawberryJam == before + 1 and data.bani == money - 10)
		check("purchase tracked for this cycle", data.caravana.ciclu == math.floor(workspace:GetServerTimeNow() / 300) and data.caravana.cumparat.StrawberryJam == 1)
		cmd:FireClient(player, "open", "Magazin") task.wait(0.3) shot("shop")
		cmd:FireClient(player, "open", "Magazin")

		-- 3. plasare + usa descuiata
		cmd:FireClient(player, "fire", "PlaceItem", "StrawberryJam", { 1, 2 })
		local jam = waitFor(function() for _, p in data.plasate do if p.itemId == "StrawberryJam" then return p end end end, 4)
		check("place on shelf", jam)
		jam.marimeMultiplicator = 1
		check("door starts locked", not Sec.isOpen(player) and Aging.getSpeed(player) == 1)
		Sec.toggleDoor(player)
		check("door unlocked gives +35%", Sec.isOpen(player) and math.abs(Aging.getSpeed(player) - 1.35) < 0.001)
		-- toate bonusurile se aduna; id-urile duplicate nu se cumuleaza
		check("new fields have defaults", data.cellarTheme == "DefaultStone" and data.unlockedThemes[1] == "DefaultStone" and data.shopRerollCount == 0 and #data.activeTraps == 0)
		check("lifetimeEarned follows earnings", data.lifetimeEarned == data.statistici.baniTotal and data.lifetimeEarned >= 250, data.lifetimeEarned)
		data.microclimateItems = { "Hearth", "Hearth", "Nope" } data.spiritsHired = { "SootDuster" }
		check("door + hearth + sprite add up", math.abs(Aging.getSpeed(player) - 1.7) < 0.001, Aging.getSpeed(player))
		Env.trigger("Briza")
		check("all four bonuses: 1.95", waitFor(function() return math.abs(Aging.getSpeed(player) - 1.95) < 0.001 end, 8), Aging.getSpeed(player))
		data.microclimateItems = {} data.spiritsHired = {}
		Sec.toggleDoor(player)
		check("cannot relock immediately", Sec.isOpen(player))
		local model = Aging.getModel(player, jam.uid)
		check("no samples under 80%", not model.PrimaryPart:FindFirstChild("StealPrompt"))
		jam.progres = 25
		check("steal prompt appears", waitFor(function() return model.PrimaryPart:FindFirstChild("StealPrompt") end, 3))

		-- 4. furtisag (hot fals cu o clona de personaj)
		char.Archivable = true
		local npc = char:Clone()
		npc.Name = "Thief"
		for _, d in npc:GetDescendants() do if d:IsA("LuaSourceContainer") then d:Destroy() end end
		npc.Parent = workspace
		npc:PivotTo(slot * CFrame.new(0, 1, -5))
		local thief = fakePlayer(-77, "Thief", npc, clone(data))
		local tm = Data.get(thief).bani
		check("steal works", Sec.steal(thief, player, jam.uid))
		check("thief gets 25%", Data.get(thief).bani - tm == 4, Data.get(thief).bani - tm)
		check("product loses 15%", math.abs(jam.valoareMul - 0.85) < 0.001 and jam.hasBeenSampled == true)
		local paid = Data.get(thief).bani
		check("one sample per product, same thief", not Sec.steal(thief, player, jam.uid))
		check("one sample per product, other thief", not Sec.steal(fakePlayer(-79, "Second", npc, clone(data)), player, jam.uid) and Data.get(thief).bani == paid and math.abs(jam.valoareMul - 0.85) < 0.001)
		npc:PivotTo(c.origin * CFrame.new(0, 3, 0))
		check("no stealing from afar", not Sec.steal(fakePlayer(-78, "Far", npc, clone(data)), player, jam.uid))

		-- 5. matura
		npc:PivotTo(CFrame.new(hrp.Position) * CFrame.new(0, 0, 4))
		Sec.whack(player, thief)
		task.wait(0.4) print("[TEST] SHOT whack")
		task.wait(Sc.RagdollTime + 0.4)
		check("intruder thrown out", not Cellar.isInside(c, npc.HumanoidRootPart.Position), npc.HumanoidRootPart.Position)
		npc:PivotTo(c.origin * CFrame.new(6, 3, 10)) task.wait(1.2)
		check("banned intruder cannot return", not Cellar.isInside(c, npc.HumanoidRootPart.Position))
		npc:Destroy()
		for p in Data.getAll() do if type(p) == "table" then Data.getAll()[p] = nil end end
		cmd:FireClient(player, "fire", "BroomSwing") task.wait(0.25)
		check("broom shows in hand", player.Character:FindFirstChild("Broom")) print("[TEST] SHOT broom") task.wait(2.5)

		-- 6. jucatorul real e lovit in pivnita altcuiva
		local ownerChar = Instance.new("Model")
		local r = Instance.new("Part") r.Name = "HumanoidRootPart" r.Anchored = true r.Transparency = 1 r.CanCollide = false r.Parent = ownerChar ownerChar.Parent = workspace
		local other = fakePlayer(-79, "Neighbor", ownerChar, clone(data))
		Data.get(other).plasate = {}
		local oc = Cellar.create(other, Data.get(other))
		check("second cellar placed apart", (oc.origin.Position - c.origin.Position).Magnitude > 60)
		cmd:FireClient(player, "fire", "VisitCellar", -79) task.wait(1.2)
		check("visit neighbor", Cellar.isInside(oc, hrp.Position))
		-- jucatorul real calca pe unt
		Data.get(other).activeTraps = { "ButterFloor" }
		oc.model:SetAttribute("DoorOpen", true) Cellar.refreshUpgrades(other)
		player.Character:PivotTo(oc.origin * CFrame.new(0, 3, 32.6))
		check("butter puddle trips a real player", waitFor(function() return player:GetAttribute("Slipping") end, 2))
		task.wait(0.35) print("[TEST] SHOT slip") task.wait(0.5)
		check("player is down", hrp.CFrame.UpVector.Y < 0.8, hrp.CFrame.UpVector.Y)
		check("player gets up again", waitFor(function() return not player:GetAttribute("Slipping") and hrp.CFrame.UpVector.Y > 0.9 end, 4))
		oc.model:SetAttribute("DoorOpen", false) Cellar.refreshUpgrades(other)
		r.CFrame = hrp.CFrame * CFrame.new(0, 0, -3)
		Sec.whack(other, player) task.wait(Sc.RagdollTime + 1)
		check("real player swept out alive", not Cellar.isInside(oc, hrp.Position) and char.Humanoid.Health > 0 and not char.Humanoid.PlatformStand, hrp.Position)
		task.wait(1.5)
		check("real player stands up", hrp.CFrame.UpVector.Y > 0.9 and math.abs(hrp.Position.Y - 3) < 2, hrp.Position)
		cmd:FireClient(player, "light") task.wait(0.5)
		check("exterior lighting", light and light > 2, light)
		shot("outside")
		cmd:FireClient(player, "fire", "VisitCellar", -79) task.wait(1)
		check("visit refused after broom", not Cellar.isInside(oc, hrp.Position))
		-- cadre din sat
		cmd:FireClient(player, "look", CFrame.lookAt(Vector3.new(30, 14, 34), Vector3.new(0, 5, 0))) task.wait(1) shot("plaza")
		cmd:FireClient(player, "look", c.origin * CFrame.lookAt(Vector3.new(9, 8, 76), Vector3.new(0, 8, 42))) task.wait(1) shot("hill")
		cmd:FireClient(player, "look", CFrame.lookAt(Vector3.new(0, 150, 190), Vector3.new(0, 0, 0))) task.wait(1) shot("aerial")
		cmd:FireClient(player, "look", nil)
		-- intrarea pe usa proprie, mergand
		player.Character:PivotTo(c.origin * CFrame.new(0, 3, 52)) task.wait(0.5)
		cmd:FireClient(player, "walk", (c.origin * CFrame.new(0, 3, 30)).Position)
		check("walk in through own door", waitFor(function() return c.origin:PointToObjectSpace(hrp.Position).Z < 36 end, 6))
		Cellar.destroy(other) Data.getAll()[other] = nil

		-- 7. ratare + mutatie mare anuntata
		player.Character:PivotTo(CFrame.new((slot * CFrame.new(0, 1, -5)).Position)) task.wait(0.5)
		table.insert(jam.mutatii, "Cosmic") jam.progres = 30 Aging.refreshModel(player, jam) task.wait(1.5) shot("cosmic")
		cmd:FireClient(player, "aim", false)
		cmd:FireClient(player, "fire", "Harvest", jam.uid)
		local p2 = waitFor(function() return data.inventarProduseFinite[2] end, 6)
		check("timeout harvest, damaged value", p2 and p2.valoare == math.floor(18 * 50 * 0.85 + 0.5), p2 and p2.valoare)
		task.wait(1.2)
		check("big mutation announced", announced.ann_mutation) shot("announce")

		-- 7b. platouri
		check("3 orders ready", #data.comenzi == 3, table.concat(data.comenzi, ","))
		local Boards, BM = require(Shared.Config.BoardsConfig), require(Shared.Modules.BoardMath)
		local known = true
		for _, b in data.comenzi do
			for _, ing in Boards.ById[b].ingrediente do known = known and data.reteteDeblocate[ing.item] == true end
		end
		check("orders only use known recipes", known)
		for _, b in Boards.List do
			local n = 0
			for _, ing in b.ingrediente do n += ing.n end
			check("board pays above selling: " .. b.id, BM.multiplier(b) > 1.35 and n >= 3 and n <= 5, BM.multiplier(b))
		end
		check("luck: no bonus after mutated harvests", data.norocMutatie == 0, data.norocMutatie)
		data.inventarProduseFinite = {}
		data.comenzi = { "Snack", "Golden", "Royal" }
		cmd:FireClient(player, "fire", "CraftBoard", 1) task.wait(0.5)
		check("cannot craft without products", data.comenzi[1] == "Snack" and data.ultimulPlatou == "")
		local function give(id, v)
			table.insert(data.inventarProduseFinite, { uid = id .. v, itemId = id, mutatii = {}, marimeMultiplicator = 1, valoare = v, timestamp = 0 })
		end
		for _, id in { "StrawberryJam", "Pickles", "Cheddar", "Honey", "TruffleWheel", "Parmesan", "Balsamic", "Honey" } do give(id, 100) end
		give("StrawberryJam", 500)
		Data.sync(player)
		cmd:FireClient(player, "open", "Platouri") task.wait(0.5) shot("boards")
		cmd:FireClient(player, "open", "Platouri")
		money = data.bani
		cmd:FireClient(player, "fire", "CraftBoard", 1) task.wait(0.6)
		check("craft pays sum x bonus, best products", data.bani - money == math.floor(700 * 1.5 + 0.5), data.bani - money)
		check("products used up, new order drawn", #data.inventarProduseFinite == 6 and #data.comenzi == 3 and data.comenzi[1] ~= "Snack", data.comenzi[1])
		task.wait(1.2) shot("reveal")
		data.comenzi = { "Royal", "Golden", "Picnic" }
		money = data.bani
		cmd:FireClient(player, "fire", "CraftBoard", 1) task.wait(1.6)
		check("royal board", data.bani - money == math.floor(400 * BM.multiplier(Boards.ById.Royal) + 0.5), data.bani - money)
		check("royal announced", announced.ann_board) shot("royal")
		local was = data.comenzi[2]
		cmd:FireClient(player, "fire", "RerollBoard", 2) task.wait(0.4)
		check("swap order", data.comenzi[2] ~= was)
		was = data.comenzi[2]
		cmd:FireClient(player, "fire", "RerollBoard", 2) task.wait(0.4)
		check("swap has cooldown", data.comenzi[2] == was)
		task.wait(3)
		cmd:FireClient(player, "look", c.origin * CFrame.lookAt(Vector3.new(-3.2, 6.2, -2.1), Vector3.new(0, 3.5, -2.1))) task.wait(1) shot("tableboard")
		cmd:FireClient(player, "look", nil)

		-- 7c. noroc + muzica
		local Mut = require(Shared.Config.MutationsConfig)
		cmd:FireClient(player, "fire", "PlaceItem", "StrawberryJam", { 1, 3 }) task.wait(0.6)
		local jam2 = data.plasate[1]
		check("second jam placed", jam2)
		local ev = require(Shared.Config.EnvironmentConfig).ById.Umiditate
		local oldChance = Mut.ById.MucegaiAzuriu.sansaPeTick
		Mut.ById.MucegaiAzuriu.sansaPeTick = 0
		for i = 1, 20 do
			Env.mutationTick(ev) Env.settleLuck()
			if i == 1 then check("luck grows after unlucky event", math.abs(data.norocMutatie - Mut.Luck.PerEvent) < 1e-6, data.norocMutatie) end
		end
		check("luck capped", data.norocMutatie == Mut.Luck.Max, data.norocMutatie)
		cmd:FireClient(player, "open", "Retete", "tab_mutations") task.wait(0.4) shot("luck")
		cmd:FireClient(player, "open", "Retete")
		for _, id in { "Bioluminiscent", "Cosmic" } do
			check("luck never boosts " .. id, Env.chanceFor(id, Mut.Luck.Max) == Mut.ById[id].sansaPeTick)
		end
		-- cu noroc plin sansa trece de 100%: trebuie sa iasa sigur
		Mut.ById.MucegaiAzuriu.sansaPeTick = 1.01 / (1 + Mut.Luck.Max)
		Env.mutationTick(ev) Env.settleLuck()
		check("full luck multiplies chance, then resets", data.norocMutatie == 0 and #jam2.mutatii == 1)
		Mut.ById.MucegaiAzuriu.sansaPeTick = oldChance
		jam2.mutatii = {} jam2.progres = 30
		cmd:FireClient(player, "fire", "Harvest", jam2.uid)
		check("plain harvest adds luck", waitFor(function() return math.abs(data.norocMutatie - Mut.Luck.PerHarvest) < 1e-6 end, 6), data.norocMutatie)
		task.wait(2)
		data.inventarBaze.StrawberryJam = 5
		cmd:FireClient(player, "fire", "PlaceItem", "StrawberryJam", { 0 / 0, 1 }) task.wait(0.5)
		check("NaN shelf rejected", data.inventarBaze.StrawberryJam == 5 and #data.plasate == 0)
		cmd:FireClient(player, "music") task.wait(0.6)
		Remotes.event("HeistMusic"):FireClient(player, 4) task.wait(2.5)
		cmd:FireClient(player, "music") task.wait(6)
		cmd:FireClient(player, "music") task.wait(0.6)
		check("music checks ran", musicStep == 3)

		-- 7d. microclimat, teme, piedestal, spiridusi, capcane
		local Show = require(S.ShowcaseService)
		local Props = require(Server.Cellar.PropsBuilder)
		local ups = c.model:FindFirstChild("Upgrades")
		check("no upgrades built before buying", ups and #ups:GetChildren() == 0)
		local function view(name, from, to, t)
			cmd:FireClient(player, "look", c.origin * CFrame.lookAt(from, to)) task.wait(t or 2.5) shot(name)
		end
		data.microclimateItems = { "Hearth", "MossFountain", "CopperChimes" }
		data.spiritsHired = { "SootDuster", "LanternGuard" }
		data.activeTraps = { "ButterFloor", "BeeHive" }
		if not Sec.isOpen(player) then Sec.toggleDoor(player) end
		Cellar.refreshUpgrades(player) Cellar.refreshUpgrades(player)
		check("props built once", #ups:GetChildren() == 6, #ups:GetChildren())
		check("butter appears with open door", ups:FindFirstChild("ButterFloor"))
		check("fountain doubles blue mold only in fog", Env.microclimateBoost(data, "Umiditate") == 2 and Env.microclimateBoost(data, "CurentRece") == 2 and Env.microclimateBoost(data, "Spori") == 1 and Env.microclimateBoost(data, "Eclipsa") == 1)
		view("hearth", Vector3.new(4.5, 5.5, -24.5), Vector3.new(8, 2.6, -31.5))
		view("fountain", Vector3.new(-4.5, 5.5, -24.5), Vector3.new(-8, 2.4, -31.5))
		view("chimes", Vector3.new(7.5, 5, 28), Vector3.new(11.5, 3.2, 35))
		view("gnome", Vector3.new(4.2, 2.8, 30.6), Vector3.new(8.3, 1.9, 33.6))
		view("hive", Vector3.new(-5.2, 4.2, 29.4), Vector3.new(-9.6, 3.2, 34.6))
		view("butter", Vector3.new(0, 6, 24), Vector3.new(0, 0, 33))
		Env.trigger("CurentRece") task.wait(1.6)
		view("chimesawake", Vector3.new(7.5, 5, 28), Vector3.new(11.5, 3.2, 35), 0.3)

		local count = #data.inventarProduseFinite
		give("Parmesan", 987654) data.inventarProduseFinite[count + 1].mutatii = { "Cosmic" }
		check("showcase takes the best product", Show.place(player) and data.showcaseItem.valoare == 987654 and #data.inventarProduseFinite == count)
		check("only one product at a time", not Show.place(player) and #data.inventarProduseFinite == count)
		check("display built", c.model.Showcase:FindFirstChild("Display"))
		view("showcase", Vector3.new(4.5, 5.6, 18.5), Vector3.new(0, 4.4, 12))
		player:SetAttribute("InTrade", true)
		check("locked while trading", not Show.take(player) and data.showcaseItem ~= nil)
		player:SetAttribute("InTrade", nil)
		check("take it back, nothing lost or copied", Show.take(player) and data.showcaseItem == nil and #data.inventarProduseFinite == count + 1 and not c.model.Showcase:FindFirstChild("Display"))
		Show.place(player)

		-- spiridusul: pozitia se vede din camera aflata la mijlocul randului
		cmd:FireClient(player, "duster", Vector3.new(0.8, 0.7, -3)) task.wait(1) shot("duster1")
		task.wait(1) cmd:FireClient(player, "duster", Vector3.new(4, 1.2, 1)) task.wait(1) shot("duster2") task.wait(1)

		for _, id in { "EnchantedForest", "WhiteMarble", "VolcanicObsidian" } do
			data.cellarTheme = id Cellar.refreshUpgrades(player)
			view(id, Vector3.new(6, 6.5, 37), Vector3.new(-2, 4, 0))
			view(id .. "2", Vector3.new(-6, 4, 0), Vector3.new(-17, 3, -7.6), 0.6)
		end
		check("theme applied", c.model.Shell.Floor.Material == Enum.Material.Slate)
		data.cellarTheme = "DefaultStone" Cellar.refreshUpgrades(player)
		check("classic look restored", c.model.Shell.Floor.Material == Enum.Material.WoodPlanks and c.model.Shell.BrickWall.Material == Enum.Material.Brick and c.model.Shell.Vault.Color == Color3.fromHex("74594D"))

		player.Character.Archivable = true
		local function intruder(id, z)
			local n = player.Character:Clone()
			n.Name = "Intruder"
			for _, d in n:GetDescendants() do if d:IsA("LuaSourceContainer") then d:Destroy() end end
			n.Parent = workspace
			n:PivotTo(c.origin * CFrame.new(-3, 3, z) * CFrame.Angles(0, math.pi / 2, 0))
			local f = fakePlayer(id, "Intruder", n, clone(data))
			Data.get(f).plasate = {}
			return f, n
		end
		cmd:FireClient(player, "fire", "VisitCellar", player.UserId) task.wait(1)
		local a, an = intruder(-90, 22)
		cmd:FireClient(player, "look", c.origin * CFrame.lookAt(Vector3.new(3, 5.5, 31), Vector3.new(-3, 2, 22))) task.wait(0.5)
		Sec.springTraps(player, a)
		check("butter: thief slips", a:GetAttribute("Slipping") == true and an.Humanoid.PlatformStand)
		task.wait(1.4) print("[TEST] SHOT bees") task.wait(0.8)
		check("slip ends after 2s", not a:GetAttribute("Slipping"))
		task.wait(0.9)
		check("bees strike after 3s", a:GetAttribute("Whacked") == true)
		task.wait(Sc.RagdollTime + 0.3)
		check("bees chased the thief out", not Cellar.isInside(c, an.HumanoidRootPart.Position))
		an:Destroy() Data.getAll()[a] = nil
		local b, bn = intruder(-91, 22)
		Sec.springTraps(player, b) task.wait(0.6)
		check("bees rest, gnome still waiting", not b:GetAttribute("Whacked"))
		task.wait(0.7) print("[TEST] SHOT guard") task.wait(0.2)
		check("gnome strikes", b:GetAttribute("Whacked") == true)
		task.wait(Sc.RagdollTime + 0.5)
		check("gnome threw the thief out", not Cellar.isInside(c, bn.HumanoidRootPart.Position))
		bn:Destroy() Data.getAll()[b] = nil
		local d3, dn = intruder(-92, 22)
		Sec.springTraps(player, d3) task.wait(3.6)
		check("all resting: door still a risk", not d3:GetAttribute("Whacked") and Cellar.isInside(c, dn.HumanoidRootPart.Position))
		dn:Destroy() Data.getAll()[d3] = nil
		task.wait(12)
		Sec.toggleDoor(player) task.wait(0.2)
		check("butter gone when locked", not Sec.isOpen(player) and not ups:FindFirstChild("ButterFloor"))
		cmd:FireClient(player, "look", CFrame.lookAt(Vector3.new(16, 8, 26), Vector3.new(0, 7, 0))) task.wait(1)
		cmd:FireClient(player, "caravan") task.wait(0.35) print("[TEST] SHOT arrival") task.wait(0.8) print("[TEST] SHOT arrival2") task.wait(2)
		cmd:FireClient(player, "look", nil)

		-- 8. eclipsa
		Env.trigger("Eclipsa")
		check("eclipse event runs", waitFor(function() return workspace:GetAttribute("Environment") == "Eclipsa" end, 5))
		task.wait(2) shot("eclipse")
		check("save ok", Data.save(player))
		-- reimprospatare, pergament, imbunatatiri, ranguri
		local Cv = require(Shared.Config.CaravanConfig)
		local RM = require(Shared.Modules.RankMath)
		local Rank = require(S.RankService)
		local Up = require(Shared.Config.UpgradesPlusConfig)
		waitFor(function() return 300 - workspace:GetServerTimeNow() % 300 > 25 end, 30)
		local function fire(...) cmd:FireClient(player, "fire", ...) task.wait(0.6) end
		data.bani = 499
		local r0 = if data.caravana.ciclu == math.floor(workspace:GetServerTimeNow() / 300) then data.shopRerollCount else 0
		fire("RerollShop")
		check("reroll refused without money", data.bani == 499 and data.shopRerollCount == r0)
		data.bani = 10000
		fire("RerollShop")
		check("reroll 1 costs 500", data.bani == 9500 and data.shopRerollCount == 1, data.bani)
		fire("RerollShop")
		check("cooldown blocks a quick second reroll", data.bani == 9500 and data.shopRerollCount == 1, data.bani)
		local CvR = require(Shared.Config.CaravanConfig)
		local cooldown, cap = CvR.RerollCooldown, CvR.RerollMax
		CvR.RerollCooldown = 0
		fire("RerollShop") fire("RerollShop")
		check("rerolls 2+3 cost 750+1150", data.bani == 7600 and data.shopRerollCount == 3, data.bani)
		check("purchases reset with the new stock", next(data.caravana.cumparat) == nil)
		data.bani = 3000 fire("RerollShop")
		check("reroll refused above half of the coins", data.bani == 3000 and data.shopRerollCount == 3, data.bani)
		data.bani = 1e9 data.shopRerollCount = cap fire("RerollShop")
		check("reroll refused past the cycle cap", data.bani == 1e9 and data.shopRerollCount == cap)
		data.caravana.ciclu -= 1
		data.bani = 1000
		fire("RerollShop")
		check("price back to 500 in a new cycle", data.bani == 500 and data.shopRerollCount == 1, data.bani)
		CvR.RerollMax = 1e9 -- buclele de mai jos reimprospateaza de zeci de ori
		task.delay(900, function() CvR.RerollCooldown, CvR.RerollMax = cooldown, cap end)
		-- noroc la Caravana: creste fara baza mitica, revine la 0 cand apare (si e anuntata)
		data.norocCaravana = 0 announced.ann_caravan = nil
		local grew, reset = false, false
		for _ = 1, 60 do
			data.bani = 1e15 data.shopRerollCount = math.min(data.shopRerollCount, 40)
			local before = data.norocCaravana
			cmd:FireClient(player, "fire", "RerollShop") task.wait(0.4)
			if math.abs(data.norocCaravana - before - 0.02) < 1e-6 or (before > 0.199 and data.norocCaravana == before) then
				grew = true
			elseif data.norocCaravana == 0 and announced.ann_caravan then
				reset = true
				if grew then break end
				announced.ann_caravan = nil
			end
		end
		check("caravan luck grows a little without a mythic", grew)
		check("a mythic resets the luck and is announced", reset)
		data.norocCaravana = 0
		-- pergamentul: reimprospateaza pana apare
		for k in data.reteteDeblocate do if k ~= "StrawberryJam" and k ~= "Pickles" and k ~= "Cheddar" and k ~= "MasterWheel" then data.reteteDeblocate[k] = nil end end
		local known = RM.recipes(data)
		local got = false
		for _ = 1, 60 do
			data.bani = 1e15 data.shopRerollCount = math.min(data.shopRerollCount, 40)
			cmd:FireClient(player, "fire", "RerollShop") task.wait(0.12)
			local before = data.bani
			cmd:FireClient(player, "fire", "BuyItem", Cv.Scroll.id) task.wait(0.12)
			if RM.recipes(data) > known then got = before - data.bani break end
		end
		check("scroll unlocks exactly one recipe", got and RM.recipes(data) == known + 1, got)
		local n1 = RM.recipes(data)
		fire("BuyItem", Cv.Scroll.id)
		check("only one scroll per stock", RM.recipes(data) == n1)
		-- imbunatatiri prin remote
		data.microclimateItems, data.spiritsHired, data.activeTraps, data.unlockedThemes, data.cellarTheme = {}, {}, {}, { "DefaultStone" }, "DefaultStone"
		data.bani = 100
		fire("BuyUpgrade", "Hearth")
		check("upgrade refused without money", #data.microclimateItems == 0 and data.bani == 100)
		data.bani = 3000
		fire("BuyUpgrade", "Hearth")
		check("upgrade bought and built", data.microclimateItems[1] == "Hearth" and data.bani == 500 and c.model.Upgrades:FindFirstChild("Hearth"))
		data.bani = 3000
		fire("BuyUpgrade", "Hearth")
		check("no double purchase", #data.microclimateItems == 1 and data.bani == 3000)
		fire("SetTheme", "WhiteMarble")
		check("locked theme refused", data.cellarTheme == "DefaultStone")
		fire("BuyUpgrade", { "Hearth" }) fire("BuyUpgrade", "nope") fire("SetTheme", 5) fire("BuyItem", 0/0)
		check("bad input ignored", data.bani == 3000 and data.cellarTheme == "DefaultStone")
		data.bani = 4000000
		fire("BuyUpgrade", "WhiteMarble")
		check("theme bought and applied", data.cellarTheme == "WhiteMarble" and data.bani == 0)
		fire("SetTheme", "DefaultStone")
		check("owned theme switches free", data.cellarTheme == "DefaultStone" and data.bani == 0)
		-- ranguri
		data.lifetimeEarned = 0
		Data.mutate(player, function() end) task.wait(0.2)
		check("rank starts at apprentice", Rank.get(player) == 1)
		for _, it in Items.List do data.reteteDeblocate[it.id] = true end
		Data.mutate(player, function(d) Data.earn(d, 60000) end) task.wait(0.5)
		check("rank up by lifetime earnings", Rank.get(player) == 3, Rank.get(player))
		Data.mutate(player, function(d) Data.earn(d, 1e6) end) task.wait(0.8)
		check("master announced", Rank.get(player) == 4 and announced.ann_rank)
		local title = player.Character.Head:FindFirstChild("RankTitle")
		check("title over the name", title)
		for _, t in { "tab_climate", "tab_spirits", "tab_themes" } do
			cmd:FireClient(player, "open", "Pivnita", t) task.wait(0.8) shot("ui_" .. t)
			cmd:FireClient(player, "open", "Pivnita") task.wait(0.8)
		end
		for k in data.reteteDeblocate do if k == "TruffleWheel" then data.reteteDeblocate[k] = nil end end
		for _ = 1, 60 do
			data.shopRerollCount = math.min(data.shopRerollCount, 40) data.bani = 1e15
			cmd:FireClient(player, "fire", "RerollShop") task.wait(0.2)
			if hasScroll then break end
		end
		cmd:FireClient(player, "open", "Magazin") task.wait(0.8) shot("ui_shop")
		cmd:FireClient(player, "open", "Magazin") task.wait(5)
		local at = player.Character.HumanoidRootPart.CFrame
		cmd:FireClient(player, "look", CFrame.lookAt((at * CFrame.new(0, 2.5, -9)).Position, at.Position + Vector3.new(0, 2, 0))) task.wait(1) shot("rank")
		local cl = c.model:FindFirstChild("GrandfatherClock", true):GetBoundingBox().Position
		local cp = c.origin:PointToObjectSpace(cl)
		for nme, off in { clockfar = Vector3.new(12, 1, -8), clock = Vector3.new(6.5, 0.6, -0.6), clockside = Vector3.new(3, 1.2, -4) } do
			cmd:FireClient(player, "look", c.origin * CFrame.lookAt(cp + off, cp)) task.wait(1.2) shot(nme)
		end
		cmd:FireClient(player, "look", c.origin * CFrame.lookAt(Vector3.new(0, 8.2, -27), Vector3.new(0, 7.6, -40))) task.wait(1.2) shot("mantel")
		-- cumparaturi cu Robux
		do -- decorul pivnitei: asezare libera
			local Spot = require(Shared.Modules.DecorSpot)
			local function fire(...) cmd:FireClient(player, "fire", ...) task.wait(0.6) end
			local function entry(id) for _, p in data.placedDecor do if p.id == id then return p end end return nil end
			local function model(key) local f = c.model:FindFirstChild("PlacedDecor") return f and f:FindFirstChild(key) end
			local function count(id) local n = 0 for _, p in data.placedDecor do if p.id == id then n += 1 end end return n end
			-- primul loc bun pe perete, impins putin in fata (cum face si clientul)
			local function wallAt(x, y, z, r, ignore)
				local n = CFrame.Angles(0, math.rad(r), 0).LookVector
				for i = 0, 8 do
					local at = { x + n.X * i * 0.1, y, z + n.Z * i * 0.1, r }
					if Spot.check(c.model, c.origin, "RecipeBookshelf", at, ignore) then return at end
				end
				return { x, y, z, r }
			end
			data.ownedDecor, data.placedDecor = {}, {}
			data.unlockedFloors = { basement = false, upperGallery = false }
			Cellar.refreshFloors(player) Cellar.rebuildShelves(player) Cellar.refreshDecor(player)
			data.bani = 1000 Data.sync(player)
			fire("BuyDecor", "VintageGlobe")
			check("decor refused without money", data.bani == 1000 and #data.ownedDecor == 0)
			fire("BuyDecor", "NotAThing")
			data.bani = 5000000 Data.sync(player)
			fire("BuyDecor", "VintageGlobe")
			check("bought piece waits in storage (no auto placing)", data.bani == 4996000 and #data.ownedDecor == 1 and #data.placedDecor == 0, data.bani)
			fire("PlaceDecor", "VintageGlobe", { { 0, 0.3, -21, 30 } })
			local g = entry("VintageGlobe")
			check("globe placed where chosen, snapped to the floor", g and g.at and math.abs(g.at[3] + 21) < 0.01 and g.at[2] == 0 and g.at[4] == 30 and model(g.slot) and model(g.slot):FindFirstChild("DecorHitbox"), g and g.slot)
			fire("PlaceDecor", "VintageGlobe", { { 6, 0, -21, 0 } })
			check("no placing without a spare copy", #data.placedDecor == 1)
			fire("BuyDecor", "VintageGlobe")
			fire("PlaceDecor", "VintageGlobe", { { 0.4, 0, -21.2, 0 } })
			check("spot taken by the first globe refused", count("VintageGlobe") == 1)
			local shelf = c.origin:ToObjectSpace(require(Server.Cellar.CellarBuilder).shelfCFrame(c.origin, 1)).Position
			fire("PlaceDecor", "VintageGlobe", { { shelf.X, 0, shelf.Z, 0 } })
			fire("PlaceDecor", "VintageGlobe", { { 0, 0, 38.5, 0 } })
			fire("PlaceDecor", "VintageGlobe", { { 30, 0, 0, 0 } })
			fire("PlaceDecor", "VintageGlobe", { { -7.5, 22.4, -15.5, 0 } })
			check("inside a shelf, the doorway, outside or a locked floor refused", count("VintageGlobe") == 1, shelf)
			fire("PlaceDecor", "VintageGlobe", { { 5, 0, -21, 0 } })
			check("second globe placed next to it", count("VintageGlobe") == 2)
			fire("BuyDecor", "RecipeBookshelf")
			fire("PlaceDecor", "RecipeBookshelf", { { 0, 0, -10, 0 } })
			check("wall piece refused in the middle of the room", count("RecipeBookshelf") == 0)
			fire("PlaceDecor", "RecipeBookshelf", { wallAt(-16.55, 0, -34.6, -90) })
			local bk = entry("RecipeBookshelf")
			check("wall piece placed against the wall", bk ~= nil and model(bk.slot) ~= nil)
			fire("BuyDecor", "Chandelier")
			fire("PlaceDecor", "Chandelier", { { 0, 0, 25.5, 0 } })
			local ch = entry("Chandelier")
			check("chandelier hangs from the real ceiling height", ch and ch.at[5] > 6 and ch.at[5] < 20, ch and ch.at[5])
			fire("BuyDecor", "PersianRug")
			fire("PlaceDecor", "PersianRug", { { -6, 0, -21, 90 } })
			check("rug laid on the floor", entry("PersianRug") ~= nil)
			local oldKey = g.slot
			local _, why = Spot.check(c.model, c.origin, "VintageGlobe", { -6, 0, -10, 0 }, model(oldKey))
			if why then print("[TEST] INFO move spot", why) end
			fire("PlaceDecor", "VintageGlobe", { { -6, 0, -10, 0 }, oldKey })
			check("moved piece gets a new spot", not model(oldKey) and count("VintageGlobe") == 2 and (function() for _, p in data.placedDecor do if p.id == "VintageGlobe" and math.abs(p.at[3] + 10) < 0.01 then return true end end return false end)())
			local key2 = entry("VintageGlobe").slot
			fire("PlaceDecor", "VintageGlobe", { n = 2, nil, key2 })
			check("put back in storage", count("VintageGlobe") == 1 and not model(key2))
			-- vanzare: din cufar sau o bucata asezata, pe jumatate din pret, fara sa conteze la rang
			local money, life, owned = data.bani, data.lifetimeEarned, #data.ownedDecor
			fire("SellDecor", "Chandelier")
			check("nothing to sell from storage when all copies are placed", data.bani == money and #data.ownedDecor == owned)
			fire("BuyDecor", "Chandelier")
			money = data.bani
			fire("SellDecor", "Chandelier")
			check("spare copy sold for half the price", data.bani == money + 10000 and #data.ownedDecor == owned and entry("Chandelier") ~= nil and data.lifetimeEarned == life, data.bani - money)
			local rugKey = entry("PersianRug").slot
			money = data.bani
			fire("SellDecor", "PersianRug", { "F999" })
			fire("SellDecor", "VintageGlobe", { rugKey })
			check("wrong key or piece refused", data.bani == money and entry("PersianRug") ~= nil)
			fire("SellDecor", "PersianRug", { rugKey })
			check("placed piece sold and removed", data.bani == money + 750 and entry("PersianRug") == nil and not model(rugKey) and #data.ownedDecor == owned - 1)
			cmd:FireClient(player, "open", "Pivnita", "tab_decor") task.wait(1) shot("decor_sell_tab") cmd:FireClient(player, "open", "Pivnita")
			cmd:FireClient(player, "decorplace", "VintageGlobe", entry("VintageGlobe").slot, Vector2.new(480, 330)) task.wait(1) shot("decor_sell_bar")
			cmd:FireClient(player, "decorplace", nil) task.wait(0.3)
			fire("BuyDecor", "PersianRug")
			fire("PlaceDecor", "PersianRug", { { -6, 0, -21, 90 } })
			-- nimic nu intra in rafturi, piedestale sau imbunatatiri
			local function box(part)
				local cf = c.origin:ToObjectSpace(part.CFrame)
				local r = cf - cf.Position
				local hx, hy, hz = part.Size.X / 2, part.Size.Y / 2, part.Size.Z / 2
				local e = Vector3.new(
					math.abs(r.XVector.X) * hx + math.abs(r.YVector.X) * hy + math.abs(r.ZVector.X) * hz,
					math.abs(r.XVector.Y) * hx + math.abs(r.YVector.Y) * hy + math.abs(r.ZVector.Y) * hz,
					math.abs(r.XVector.Z) * hx + math.abs(r.YVector.Z) * hy + math.abs(r.ZVector.Z) * hz)
				return cf.Position - e, cf.Position + e
			end
			local others = {}
			for _, root in { c.shelves, c.model:FindFirstChild("Showcase"), c.model:FindFirstChild("Showcase2"), c.model:FindFirstChild("Upgrades") } do
				if root then for _, d in root:GetDescendants() do if d:IsA("BasePart") and d.Transparency < 1 then local a, b = box(d) table.insert(others, { a, b, d:GetFullName() }) end end end
			end
			local hits = {}
			for _, m in c.model.PlacedDecor:GetChildren() do
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") and d.Transparency < 1 then
						local a, b = box(d)
						for _, o in others do
							if a.X < o[2].X - 0.05 and b.X > o[1].X + 0.05 and a.Y < o[2].Y - 0.05 and b.Y > o[1].Y + 0.05 and a.Z < o[2].Z - 0.05 and b.Z > o[1].Z + 0.05 then
								table.insert(hits, m.Name .. ":" .. d.Name .. " x " .. o[3]) break
							end
						end
					end
				end
			end
			check("placed decor clear of shelves, pedestals and upgrades", #hits == 0, table.concat(hits, " | "))
			-- etajele
			data.unlockedFloors = { basement = true, upperGallery = true }
			Cellar.refreshFloors(player) Cellar.rebuildShelves(player)
			fire("PlaceDecor", "VintageGlobe", { { -7.5, 22.4, -15.5, 0 } })
			fire("BuyDecor", "TastingTable")
			fire("PlaceDecor", "TastingTable", { { 14, -19, -18, 0 } })
			check("free spots on the gallery and deep cellar", count("VintageGlobe") == 2 and entry("TastingTable") ~= nil and model(entry("TastingTable").slot) ~= nil)
			fire("BuyDecor", "Fireplace")
			fire("PlaceDecor", "Fireplace", { { -12, 22.4, -40, 0 } })
			check("gallery stair landing kept clear", entry("Fireplace") == nil)
			-- date stricate
			local saved = table.clone(data.placedDecor)
			table.insert(data.placedDecor, { id = "VintageGlobe", slot = "F99", at = { 0, 0, 0, 0, 10 } })
			table.insert(data.placedDecor, { id = "PersianRug", slot = "X1", at = { 0, 0, 0, 0, 10 } })
			table.insert(data.placedDecor, { id = "Chandelier", slot = "F98", at = { 0 / 0, 0, 0, 0, 10 } })
			require(S.DecorService).sanitize(data)
			local left = {} for _, p in data.placedDecor do table.insert(left, p.slot .. "=" .. p.id) end
			check("bad decor data cleaned", #data.placedDecor == #saved, #saved .. " -> " .. table.concat(left, ","))
			check("save with decor", Data.save(player))
			-- cadre
			cmd:FireClient(player, "open", "Pivnita", "tab_decor") task.wait(1) shot("decor_tab") cmd:FireClient(player, "open", "Pivnita")
			player.Character:PivotTo(c.origin * CFrame.new(0, 3, 4)) task.wait(0.8)
			view("decor_free", Vector3.new(9, 7, -6), Vector3.new(-2, 2, -22))
			cmd:FireClient(player, "decorplace", "Fireplace", nil, Vector2.new(480, 330)) task.wait(1) shot("decor_ghost")
			cmd:FireClient(player, "decorplace", nil) task.wait(0.3)
			view("decor_wall", Vector3.new(-8, 5.5, -27), Vector3.new(-16.5, 3.8, -34.6))
			view("decor_front", Vector3.new(6, 7, 14), Vector3.new(0, 6, 25.5))
			player.Character:PivotTo(c.origin * CFrame.new(8, 25.4, 6)) task.wait(1)
			view("decor_gallery", Vector3.new(0, 27.5, -4), Vector3.new(-7.5, 24.5, -15.5))
			player.Character:PivotTo(c.origin * CFrame.new(18, -16, -33)) task.wait(1)
			view("decor_deep", Vector3.new(8, -13, -28), Vector3.new(14, -18.5, -18))
			-- inapoi
			data.ownedDecor, data.placedDecor = {}, {}
			data.unlockedFloors = { basement = false, upperGallery = false }
			Cellar.refreshFloors(player) Cellar.rebuildShelves(player)
			check("decor cleared", #c.model.PlacedDecor:GetChildren() == 0)
			player.Character:PivotTo(c.origin * CFrame.new(0, 3, 24)) task.wait(1)
			cmd:FireClient(player, "look", nil)
		end
		do -- temele pe etaje si previzualizarea
			local UP = require(Shared.Config.UpgradesPlusConfig)
			local function fire(...) cmd:FireClient(player, "fire", ...) task.wait(0.6) end
			data.unlockedFloors = { basement = true, upperGallery = true }
			data.unlockedThemes = { "DefaultStone", "VolcanicObsidian" }
			data.cellarTheme = "DefaultStone"
			Cellar.refreshFloors(player) Cellar.rebuildShelves(player) Cellar.refreshUpgrades(player)
			local deepWall = c.model.Floors:FindFirstChild("DeepWall", true)
			local galleryWall = c.model.Floors:FindFirstChild("GalleryWall", true)
			local stone = deepWall.Color
			fire("SetTheme", "VolcanicObsidian")
			local lava = UP.ThemesById.VolcanicObsidian.aspect.Pereti
			check("theme reaches the deep cellar and gallery walls", deepWall.Color == lava.culoare and deepWall.Material == lava.material and galleryWall.Material == lava.material)
			check("theme air on both floors", c.model.Floors.DeepBasement:FindFirstChild("ThemeAir") and c.model.Floors.UpperGallery:FindFirstChild("ThemeAir"))
			data.unlockedFloors = { basement = true, upperGallery = false }
			Cellar.refreshFloors(player)
			check("rebuilt floor keeps the theme", c.model.Floors:FindFirstChild("DeepWall", true).Material == lava.material)
			data.unlockedFloors = { basement = true, upperGallery = true }
			Cellar.refreshFloors(player)
			player.Character:PivotTo(c.origin * CFrame.new(18, -16, -33)) task.wait(1)
			view("theme_deep", Vector3.new(10, -13.5, -12), Vector3.new(12, -15, -40))
			player.Character:PivotTo(c.origin * CFrame.new(8, 25.4, 10)) task.wait(1)
			view("theme_gallery", Vector3.new(4, 27.5, 8), Vector3.new(-2, 25, -30))
			fire("SetTheme", "DefaultStone")
			deepWall = c.model.Floors:FindFirstChild("DeepWall", true)
			check("classic theme restores the floors", deepWall.Color == stone and not c.model.Floors.DeepBasement:FindFirstChild("ThemeAir"))
			-- previzualizare
			local secs = UP.ThemePreview.durata
			UP.ThemePreview.durata = 6
			fire("PreviewTheme", "WhiteMarble")
			check("preview shows a theme you don't own", c.model:GetAttribute("Theme") == "WhiteMarble" and player:GetAttribute("ThemePreview") == "WhiteMarble" and data.cellarTheme == "DefaultStone")
			local endAt = player:GetAttribute("ThemePreviewEnd")
			fire("PreviewTheme", "VolcanicObsidian")
			check("switching during a preview keeps the same end time", c.model:GetAttribute("Theme") == "VolcanicObsidian" and player:GetAttribute("ThemePreviewEnd") == endAt)
			view("theme_preview", Vector3.new(4, 27.5, 8), Vector3.new(-2, 25, -30), 1)
			cmd:FireClient(player, "look", nil) task.wait(0.4) shot("theme_preview_bar")
			waitFor(function() return player:GetAttribute("ThemePreview") == nil end, 8)
			check("preview ends by itself", c.model:GetAttribute("Theme") == "DefaultStone" and player:GetAttribute("ThemePreview") == nil)
			fire("PreviewTheme", "WhiteMarble")
			check("short pause between previews", c.model:GetAttribute("Theme") == "DefaultStone")
			UP.ThemePreview.durata = secs
			cmd:FireClient(player, "open", "Pivnita", "tab_themes") task.wait(1) shot("theme_tab") cmd:FireClient(player, "open", "Pivnita")
			data.unlockedFloors = { basement = false, upperGallery = false }
			Cellar.refreshFloors(player) Cellar.rebuildShelves(player)
			player.Character:PivotTo(c.origin * CFrame.new(0, 3, 24)) task.wait(1)
			cmd:FireClient(player, "look", nil)
		end
		do -- peretele din spate: placute deasupra usilor, fantana mutata, stalpii din crama
			data.microclimateItems = { "Hearth", "MossFountain" }
			data.unlockedFloors = { basement = true, upperGallery = false }
			Cellar.refreshFloors(player) Cellar.rebuildShelves(player) Cellar.refreshUpgrades(player)
			task.wait(1)
			local f = c.model:FindFirstChild("Floors")
			local signs = 0
			for _, d in (f and f:GetDescendants() or {}) do if d.Name == "SignFace" then signs += 1 end end
			check("both stair doors have a sign", signs == 2, signs)
			view("signs", Vector3.new(0, 6, -22), Vector3.new(0, 6, -40))
			view("sign_down", Vector3.new(-9, 6, -31), Vector3.new(-13.95, 6.5, -41))
			view("sign_up", Vector3.new(9, 6, -31), Vector3.new(13.95, 6.5, -41))
			view("fountain_path", Vector3.new(-6, 7, -16), Vector3.new(-12, 2, -40))
			view("deep_posts", Vector3.new(10, -13, -24), Vector3.new(10, -12.5, -41))
			view("deep_wall_close", Vector3.new(14, -14.5, -33), Vector3.new(9, -13.5, -41))
			data.unlockedFloors = { basement = false, upperGallery = false }
			Cellar.refreshFloors(player) Cellar.rebuildShelves(player)
		end
		do -- comenzile de test din chat (Studio)
			data.bani = 100
			cmd:FireClient(player, "fire", "DevCommand", "/bani 5000")
			check("test panel /bani gives coins", waitFor(function() return data.bani == 5100 end, 5), data.bani)
			cmd:FireClient(player, "open", "Dev") task.wait(1) shot("dev_panel") cmd:FireClient(player, "open", "Dev") task.wait(0.6)
		end
		do -- etajele: Galeria si Crama
			local Space = require(Shared.Modules.CellarSpace)
			local function at(x, y, z) return (c.origin * CFrame.new(x, y, z)).Position end
			local function spotOf(name) return c.model.Floors:FindFirstChild(name) end
			local function walk(...)
				for _, p in { ... } do
					cmd:FireClient(player, "walk", at(p[1], p[2], p[3]))
					local ok = waitFor(function()
						local lp = c.origin:PointToObjectSpace(player.Character.HumanoidRootPart.Position)
						return math.abs(lp.X - p[1]) < 1.6 and math.abs(lp.Z - p[3]) < 1.6 and math.abs(lp.Y - p[2] - 3) < 2
					end, 9)
					if not ok then return false, c.origin:PointToObjectSpace(player.Character.HumanoidRootPart.Position) end
				end
				return true
			end
			data.unlockedFloors = { basement = false, upperGallery = false }
			Cellar.refreshFloors(player) Cellar.rebuildShelves(player)
			check("floors start sealed", spotOf("UpperGallery"):FindFirstChild("SealedLeaf") and spotOf("DeepBasement"):FindFirstChild("SealedLeaf") and not Cellar.hasShelf(data, 9) and not Cellar.hasShelf(data, 11))
			view("floor_doors", Vector3.new(0, 6, -20), Vector3.new(0, 5, -40))
			view("floor_sealed", Vector3.new(9, 5, -31), Vector3.new(13.95, 4, -40))
			check("behind the hill is outside while sealed", not Cellar.isInside(c, at(0, 3, -44)) and not Cellar.isInside(c, at(0, 25, -20)))
			data.bani = 149999 Data.sync(player)
			fire("BuyUpgrade", "UpperGallery")
			check("floor refused without money", data.bani == 149999 and not data.unlockedFloors.upperGallery)
			cmd:FireClient(player, "look", nil)
			cmd:FireClient(player, "open", "Etaj", "UpperGallery") shot("ui_floor_poor") cmd:FireClient(player, "open", "Etaj")
			data.bani = 1000000 Data.sync(player) task.wait(0.5)
			cmd:FireClient(player, "open", "Etaj", "DeepBasement") shot("ui_floor") cmd:FireClient(player, "open", "Etaj")
			task.wait(0.5) cmd:FireClient(player, "open", "Pivnita", "tab_floors") shot("ui_floor_tab") cmd:FireClient(player, "open", "Pivnita")
			data.ultimulPlatou = require(Shared.Config.BoardsConfig).List[1].id
			fire("BuyUpgrade", "UpperGallery")
			check("gallery bought once", data.bani == 850000 and data.unlockedFloors.upperGallery and Cellar.hasShelf(data, 9) and Cellar.hasShelf(data, 10) and not Cellar.hasShelf(data, 11))
			check("board shown in the gallery", c.model:FindFirstChild("BoardDisplayGallery"))
			view("up_only_back", Vector3.new(-34, 22, -78), Vector3.new(0, 10, -44))
			fire("BuyUpgrade", "UpperGallery")
			fire("BuyUpgrade", "DeepBasement")
			fire("BuyUpgrade", "DeepBasement")
			check("no double charge, both open", data.bani == 450000 and data.unlockedFloors.basement and c.model:GetAttribute("Floors") == "upperGallery,basement")
			local slots = 0
			for _, s in c.slots:GetChildren() do if s:GetAttribute("Raft") > 8 then slots += 1 end end
			check("16 new slots", slots == 16 and c.shelves:FindFirstChild("Shelf12"), slots)
			check("odd shelf numbers refused", not Cellar.hasShelf(data, 13) and not Cellar.hasShelf(data, 9.5) and not Cellar.hasShelf(data, 0) and not Cellar.hasShelf(data, -1))
			check("every floor counts as inside", Cellar.isInside(c, at(10, -16, -20)) and Cellar.isInside(c, at(0, 25, 0)) and Cellar.isInside(c, at(0, -5, -44.5)) and not Cellar.isInside(c, at(0, 3, -52)) and not Cellar.isInside(c, at(0, 3, 46)))
			-- pe jos, ca un jucator
			cmd:FireClient(player, "look", nil)
			player.Character:PivotTo(CFrame.new(at(-13.95, 3, -36))) task.wait(0.6)
			local ok, where = walk({ -13.95, 0, -44.5 }, { 10, -19, -44.5 }, { 10, -19, -37 }, { 17, -19, -17.5 })
			check("walk down to the cellar", ok, where)
			data.inventarBaze.StrawberryJam = 3
			fire("PlaceItem", "StrawberryJam", { 12, 2 }) fire("PlaceItem", "StrawberryJam", { 9, 1 })
			local deep
			for _, p in data.plasate do if p.raftIndex == 12 then deep = p end end
			check("place in the deep cellar, not through floors", deep and #data.plasate == 1, #data.plasate)
			check("+10% only down there", math.abs(Aging.getSpeed(player, 12) - Aging.getSpeed(player, 1) - 0.1) < 0.001 and Aging.getSpeed(player, 9) == Aging.getSpeed(player) and waitFor(function() return Aging.getModel(player, deep.uid):GetAttribute("Speed") == Aging.getSpeed(player, 12) end, 3))
			local ok2, where2 = walk({ 10, -19, -37 }, { 10, -19, -44.5 }, { -14, 0, -44.5 }, { -13.95, 0, -36 }, { 13.95, 0, -36 }, { 13.95, 0, -44.5 }, { -12, 22.4, -44.5 }, { -12, 22.4, -36 })
			check("walk up to the gallery", ok2, where2)
			shot("walk_gallery")
			-- hotul din Crama
			c.model:SetAttribute("DoorOpen", true)
			deep.marimeMultiplicator = 1 deep.progres = 28
			local dm = Aging.getModel(player, deep.uid)
			check("steal prompt downstairs", waitFor(function() return dm.PrimaryPart:FindFirstChild("StealPrompt") end, 4))
			player.Character.Archivable = true
			local npc2 = player.Character:Clone()
			for _, d in npc2:GetDescendants() do if d:IsA("LuaSourceContainer") then d:Destroy() end end
			npc2.Parent = workspace npc2:PivotTo(Cellar.slotCFrame(c, 12, 2) * CFrame.new(0, 1, -5))
			local thief2 = fakePlayer(-91, "Mole", npc2, clone(data))
			check("thief can steal downstairs", Sec.steal(thief2, player, deep.uid) and deep.hasBeenSampled)
			player.Character:PivotTo(npc2:GetPivot() * CFrame.new(0, 0, 4)) task.wait(0.3)
			Sec.whack(player, thief2) task.wait(Sc.RagdollTime + 0.6)
			check("swept out of the deep cellar", not Cellar.isInside(c, npc2.HumanoidRootPart.Position), npc2.HumanoidRootPart.Position)
			npc2:PivotTo(CFrame.new(at(0, 25, 0))) task.wait(1.2)
			check("banned from the gallery too", not Cellar.isInside(c, npc2.HumanoidRootPart.Position))
			npc2:Destroy() Data.getAll()[thief2] = nil
			c.model:SetAttribute("DoorOpen", false)
			-- cadre
			view("down_door", Vector3.new(-12, 5, -31), Vector3.new(-14, 2, -44))
			view("down_stairs", Vector3.new(-13.5, 5.2, -44.5), Vector3.new(8, -14, -44.5))
			view("deep1", Vector3.new(10, -12.5, -39.5), Vector3.new(10, -15, -10))
			view("deep2", Vector3.new(12, -13, -10), Vector3.new(6, -15.5, -40))
			view("deep_shelf", Vector3.new(9, -14, -17.5), Vector3.new(22, -16, -17.5))
			player.Character:PivotTo(CFrame.new(at(-4, 25.4, -14))) task.wait(1)
			view("up_stairs", Vector3.new(14.5, 5.5, -43.6), Vector3.new(-2, 16, -44.8))
			view("up1", Vector3.new(6, 29, -40), Vector3.new(0, 27, 10))
			view("up2", Vector3.new(-5, 28.5, 11), Vector3.new(3, 27, -38))
			view("up_shelf", Vector3.new(1, 27.5, -4), Vector3.new(13, 25.5, -4))
			player.Character:PivotTo(CFrame.new(at(0, 3, 60))) task.wait(1)
			view("ext_front", Vector3.new(22, 12, 96), Vector3.new(0, 20, 20))
			view("ext_side", Vector3.new(-62, 42, 50), Vector3.new(0, 20, -10))
			view("ext_back", Vector3.new(40, 24, -84), Vector3.new(0, 14, -40))
			view("ext_plaza", Vector3.new(8, 8, 118), Vector3.new(0, 16, 20))
			-- inapoi la starea de dinainte
			Aging.removePlaced(player, data, deep.uid)
			data.unlockedFloors = { basement = false, upperGallery = false }
			Cellar.refreshFloors(player) Cellar.rebuildShelves(player)
			check("sealing again restores the hill", c.model:GetAttribute("Floors") == "" and not Cellar.isInside(c, at(0, 25, 0)))
			player.Character:PivotTo(CFrame.new(at(0, 3, 24))) task.wait(1)
			cmd:FireClient(player, "look", nil)
		end
		local Mon = require(S.MonetizationService)
		local MC = require(Shared.Config.MonetizationConfig)
		local Show2 = require(S.ShowcaseService)
		local G, L8 = Enum.ProductPurchaseDecision.PurchaseGranted, Enum.ProductPurchaseDecision.NotProcessedYet
		cmd:FireClient(player, "look", nil)
		data.jetoane, data.achizitii, data.plasate = {}, {}, {}
		MC.ById.CaravanRerollRobux.robuxId = 9002 MC.ById.SkipSmall.robuxId = 9003 MC.ById.SummonWarmBreeze.robuxId = 9001
		for _, k in { "VIP_Patron", "Theme_RoyalManor", "Theme_NightGarden" } do MC.ById[k].robuxId = 0 end -- pass-uri simulate in test
		check("real Robux ids set", MC.ById.VIP_Patron ~= nil and MC.ById.SkipLarge.robuxId > 0)
		local function receipt(product, id, user)
			return Mon.processReceipt({ PurchaseId = id, PlayerId = user or player.UserId, ProductId = product, CurrencySpent = 1 })
		end
		waitFor(function() return 300 - workspace:GetServerTimeNow() % 300 > 25 end, 30)
		Data.mutate(player, function() end)
		data.bani = 1e15 fire("RerollShop")
		local coin, paid = data.shopRerollCount, data.robuxReroll
		check("reroll receipt granted", receipt(9002, "r1") == G and data.robuxReroll == paid + 1)
		check("coin reroll price untouched", data.shopRerollCount == coin and coin >= 1)
		check("same receipt twice grants once", receipt(9002, "r1") == G and data.robuxReroll == paid + 1)
		check("unknown product / absent player wait", receipt(777, "r2") == L8 and receipt(9002, "r3", 12345) == L8 and #data.achizitii == 1)
		local realSave = Data.save
		Data.save = function() return false end
		check("failed save is not confirmed", receipt(9002, "r4") == L8)
		Data.save = realSave
		check("retry confirms without a second grant", receipt(9002, "r4") == G and data.robuxReroll == paid + 2)
		-- saritura
		MC.ById.SkipSmall.robuxId = 0
		local function put(slot)
			data.inventarBaze.StrawberryJam = 5
			cmd:FireClient(player, "fire", "VisitCellar", player.UserId) task.wait(0.8)
			player.Character:PivotTo(Cellar.slotCFrame(c, 1, slot) * CFrame.new(0, 3, -5)) task.wait(0.4)
			cmd:FireClient(player, "fire", "PlaceItem", "StrawberryJam", { 1, slot })
			return waitFor(function() for _, p in data.plasate do if p.slotIndex == slot then return p end end end, 4)
		end
		local a1 = put(1)
		cmd:FireClient(player, "select", a1.uid) task.wait(0.6) shot("finish")
		task.wait(0.6)
		local other = put(2)
		fire("RobuxRequest", "InstantFinishItem", { a1.uid })
		check("skip finishes only the chosen product", a1.progres == Items.ById.StrawberryJam.timpMaturare and #a1.mutatii == 0 and other.progres < a1.progres, other.progres)
		local realGrant = Mon.grant
		Mon.grant = function() return true end
		local n2 = #data.achizitii
		fire("RobuxRequest", "InstantFinishItem", { other.uid })
		Mon.grant = realGrant
		Aging.removePlaced(player, data, other.uid)
		check("product gone before payment: free token", Mon.grant(player, "SkipSmall", "s2") and data.jetoane.SkipSmall == 1 and #data.achizitii == n2 + 1)
		local third = put(3)
		fire("RobuxRequest", "InstantFinishItem", { third.uid })
		check("token used instead of Robux", third.progres == Items.ById.StrawberryJam.timpMaturare and data.jetoane.SkipSmall == nil and #data.achizitii == n2 + 1)
		fire("RobuxRequest", "InstantFinishItem", { "nope" }) fire("RobuxRequest", "SkipLarge") fire("RobuxRequest", 5) fire("RobuxRequest", "nope")
		check("bad requests ignored", #data.achizitii == n2 + 1 and next(data.jetoane) == nil)
		check("price tiers", MC.skipFor(900).id == "SkipSmall" and MC.skipFor(901).id == "SkipMedium" and MC.skipFor(7201).id == "SkipLarge" and MC.freeSkip({ SkipSmall = 1 }, "SkipLarge") == nil)
		-- briza
		-- porneste peste un eveniment in curs: cel nou incepe abia dupa pasul de mutatii al celui vechi
		local function startEvent(id)
			Env.trigger(id)
			local t0 = os.clock()
			repeat task.wait(0.1) until (Env.getCurrent() and Env.getCurrent().id == id) or os.clock() - t0 > 30
			return os.clock() - t0
		end
		startEvent("Spori")
		local took = startEvent("Umiditate")
		check("event replaces a running one", took < 30, took)
		local sp = Aging.getSpeed(player)
		check("breeze receipt", receipt(9001, "b1") == G and math.abs(Aging.getSpeed(player) - sp - 0.25) < 0.001, Aging.getSpeed(player))
		check("running event is not cancelled", Env.getCurrent() and Env.getCurrent().id == "Umiditate" and workspace:GetAttribute("Environment") == "Umiditate")
		for k = 2, 5 do receipt(9001, "b" .. k) end
		local left = workspace:GetAttribute("BreezeUntil") - workspace:GetServerTimeNow()
		check("breeze stacks to 10 minutes", left > 590 and left <= 601 and math.abs(Aging.getSpeed(player) - sp - 0.25) < 0.001, left)
		check("over the limit: token", not Env.canSummonBreeze() and receipt(9001, "b6") == G and data.jetoane.SummonWarmBreeze == 1)
		data.jetoane = {} Env.trigger("Briza")
		task.wait(0.5) check("breeze announced", announced.ann_breeze)
		shot("breeze")
		-- pass-uri
		MC.ById.SummonWarmBreeze.robuxId = 0 MC.ById.CaravanRerollRobux.robuxId = 0
		-- cu ID-uri reale, contul care testeaza (creatorul) detine deja pass-urile: le scoatem pentru test
		local ownedAtJoin = player:GetAttribute("Pass_VIP_Patron") == true
		print("[TEST] tester owns passes at join:", ownedAtJoin, player:GetAttribute("Pass_Theme_RoyalManor"), player:GetAttribute("Pass_Theme_NightGarden"))
		player:SetAttribute("Pass_Theme_RoyalManor", nil) player:SetAttribute("Pass_Theme_NightGarden", nil)
		data.unlockedThemes, data.cellarTheme = { "DefaultStone" }, "DefaultStone"
		Cellar.refreshUpgrades(player)
		data.bani = 1e6
		fire("BuyUpgrade", "RoyalManor") fire("SetTheme", "NightGarden")
		check("exclusive themes refused without the pass", data.cellarTheme == "DefaultStone" and data.bani == 1e6 and #data.unlockedThemes == 1)
		cmd:FireClient(player, "open", "Pivnita", "tab_themes") task.wait(0.8) shot("ui_robux_themes") cmd:FireClient(player, "open", "Pivnita") task.wait(0.8)
		cmd:FireClient(player, "open", "Magazin") task.wait(0.8) shot("ui_robux_shop") cmd:FireClient(player, "open", "Sanse") task.wait(0.8) shot("ui_odds") cmd:FireClient(player, "open", "Sanse") task.wait(0.8)
		if not ownedAtJoin then
			check("no VIP extras yet", not c.model:FindFirstChild("Showcase2") and not c.model:GetAttribute("VIP"))
		end
		for _, id in { "RoyalManor", "NightGarden" } do
			fire("RobuxRequest", "Theme_" .. id)
			check(id .. " pass applies the theme", data.cellarTheme == id and c.model:FindFirstChild("ThemeProps") and c.model.ThemeProps:GetAttribute("Theme") == id)
			view(id, Vector3.new(6, 6.5, 37), Vector3.new(-2, 4, 0))
			view(id .. "2", Vector3.new(-6, 4, 0), Vector3.new(-17, 3, -7.6), 0.6)
			view(id .. "3", Vector3.new(0, 4.5, -8), Vector3.new(0, 9, -40), 0.6)
			view(id .. "4", Vector3.new(3, 6, 12), Vector3.new(0, 7.5, 40), 0.6)
			view(id .. "5", Vector3.new(3, 6, 21), Vector3.new(-16, 5.5, 23.5), 0.6)
			view(id .. "6", Vector3.new(9, 5, 14), Vector3.new(0, 11.5, 0), 0.6)
			check(id .. " dresses the shelves", c.shelves:FindFirstChildWhichIsA("Model"):FindFirstChild("Dress"))
		end
		fire("SetTheme", "DefaultStone")
		check("classic look and lights restored", not c.model:FindFirstChild("ThemeProps") and not c.shelves:FindFirstChildWhichIsA("Model"):FindFirstChild("Dress") and c.model.Decor:FindFirstChild("LightCore", true).PointLight.Color == Color3.fromHex("FFE0B8"))
		fire("RobuxRequest", "VIP_Patron")
		local second = waitFor(function() return c.model:FindFirstChild("Showcase2") end, 5)
		check("VIP: second pedestal, sign, title", second and c.model:GetAttribute("VIP") and player.Character.Head.RankTitle.TextLabel:FindFirstChildOfClass("UIGradient"))
		if data.showcaseItem then Show2.take(player) end
		give("Honey", 5555) give("Parmesan", 7777)
		local nItems = #data.inventarProduseFinite
		check("two products on display", Show2.place(player) and Show2.place(player, nil, 2) and data.showcaseItem and data.showcaseItem2 and data.showcaseItem.uid ~= data.showcaseItem2.uid and #data.inventarProduseFinite == nItems - 2)
		view("vip_showcase", Vector3.new(6, 6.5, 24), Vector3.new(0, 4, -4))
		view("vip_sign", Vector3.new(4, 8, 54), Vector3.new(0, 10, 42))
		view("vip_front", Vector3.new(9, 7, 76), Vector3.new(0, 5.5, 42))
		view("vip_far", Vector3.new(-30, 16, 96), Vector3.new(0, 7, 42))
		check("VIP entrance, pedestal lights, golden steps", c.model:FindFirstChild("VipEntrance") and c.model.Showcase:FindFirstChild("VipLight") and c.model.Showcase2:FindFirstChild("VipLight") and player.Character.HumanoidRootPart:FindFirstChild("VipGlow"))
		check("second pedestal returns its product", Show2.take(player, 2) and data.showcaseItem2 == nil and #data.inventarProduseFinite == nItems - 1)
		player.Character:PivotTo(c.origin * CFrame.new(0, 3, 24) * CFrame.Angles(0, math.pi, 0)) task.wait(0.6)
		cmd:FireClient(player, "look", c.origin * CFrame.lookAt(Vector3.new(3, 6, 31), Vector3.new(0, 4, 24))) task.wait(0.5)
		cmd:FireClient(player, "fire", "BroomSwing")
		check("golden broom in hand", waitFor(function() local b = player.Character:FindFirstChild("Broom") return b and b:FindFirstChild("GoldGlints", true) and b:FindFirstChild("GoldTrail", true) end, 2))
		local br = require(Server.Cellar.CellarBuilder).buildBroom(c.origin * CFrame.new(1.5, 4, 26.5) * CFrame.Angles(0, 0, 0.5), Color3.new(), true)
		br.Parent = workspace task.wait(1) shot("vip_broom") br:Destroy()
		check("save with purchases", Data.save(player))
	end, debug.traceback)
	if not ok then check("no crash", false, err) end
	print(string.format("[TEST] DONE pass=%d fail=%d", pass, fail))
end)
