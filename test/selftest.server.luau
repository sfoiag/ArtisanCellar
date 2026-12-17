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
local started = false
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
		npc:PivotTo(c.origin * CFrame.new(0, 3, 10)) task.wait(1.2)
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

		-- 8. eclipsa
		Env.trigger("Eclipsa")
		check("eclipse event runs", waitFor(function() return workspace:GetAttribute("Environment") == "Eclipsa" end, 5))
		task.wait(2) shot("eclipse")
		check("save ok", Data.save(player))
	end, debug.traceback)
	if not ok then check("no crash", false, err) end
	print(string.format("[TEST] DONE pass=%d fail=%d", pass, fail))
end)
