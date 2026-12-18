--!strict
-- Previzualizare in Studio: la "Run" (F8, fara jucatori) construieste o pivnita demo
-- cu toate produsele si mutatiile, apoi muta camera intr-un tur de cadre (pentru capturi).
-- Nu face nimic in Play sau pe servere reale.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local UpgradesPlusConfig = require(Shared.Config.UpgradesPlusConfig)

local Services = script.Parent
local CellarService = require(Services.CellarService)
local AgingService = require(Services.AgingService)
local DataService = require(Services.DataService)

type PlayerData = Types.PlayerData

local StudioPreview = {}

local SHOTS: { { name: string, from: Vector3, to: Vector3 } } = {
	{ name = "entrance", from = Vector3.new(0, 6.5, 37), to = Vector3.new(0, 4, 0) },
	{ name = "from_fireplace", from = Vector3.new(4, 7, -27), to = Vector3.new(-2, 4.5, 20) },
	{ name = "shelf_left", from = Vector3.new(-5, 5, 22.8), to = Vector3.new(-15.5, 3.2, 22.8) },
	{ name = "shelf_right", from = Vector3.new(5, 5, 22.8), to = Vector3.new(15.5, 3.2, 22.8) },
	{ name = "products_macro", from = Vector3.new(-8.5, 3.6, 7.6), to = Vector3.new(-15.5, 2.8, 7.6) },
	{ name = "fireplace", from = Vector3.new(0, 5.5, -27), to = Vector3.new(0, 4.5, -40) },
	{ name = "ceiling", from = Vector3.new(6, 4, 2), to = Vector3.new(0, 13, -12) },
	{ name = "locked_bay", from = Vector3.new(-4, 5, -7.6), to = Vector3.new(-15, 3, -7.6) },
	{ name = "table", from = Vector3.new(5, 6, -6), to = Vector3.new(0, 3, 0) },
	{ name = "clock_corner", from = Vector3.new(-6, 5.5, 30), to = Vector3.new(-16, 4, 35.5) },
}

local function previewData(): PlayerData
	return {
		versiune = 1,
		bani = 0,
		inventarBaze = {},
		inventarProduseFinite = {},
		unelte = {},
		uneltaEchipata = "CutitMaslin",
		fragmenteUnelte = 0,
		reteteDeblocate = {},
		nivelPivnita = 3,
		plasate = {},
		statistici = { recoltari = 0, mutatiiGasite = {}, baniTotal = 0, platouri = 0 },
		lastLogoutTimestamp = os.time(),
		hookFacut = true,
		caravana = { ciclu = -1, cumparat = {} },
		norocMutatie = 0,
		norocCaravana = 0,
		comenzi = {},
		comandaSchimb = 0,
		ultimulPlatou = "",
		muzicaOprita = false,
		microclimateItems = {},
		spiritsHired = {},
		cellarTheme = UpgradesPlusConfig.DefaultTheme,
		unlockedThemes = { UpgradesPlusConfig.DefaultTheme },
		unlockedFloors = { basement = false, upperGallery = false },
		ownedDecor = {},
		placedDecor = {},
		showcaseItem = nil,
		showcaseItem2 = nil,
		activeTraps = {},
		shopRerollCount = 0,
		robuxReroll = 0,
		jetoane = {},
		achizitii = {},
		lifetimeEarned = 0,
	}
end

local function run()
	local owner = { UserId = -1, DisplayName = "Preview", Name = "Preview" }
	local data = previewData()
	CellarService.create(owner, data)
	local mutationsCycle = { {}, { "MucegaiAzuriu" }, {}, { "Cristalizat" }, {}, { "Bioluminiscent" }, {}, {} }
	local i = 0
	for raft = 1, 4 do
		for slot = 1, 4 do
			i += 1
			local item = ItemsConfig.List[((i - 1) % #ItemsConfig.List) + 1]
			local p = {
				uid = "preview-" .. i,
				itemId = item.id,
				raftIndex = raft,
				slotIndex = slot,
				timestampPlasare = os.time(),
				progres = item.timpMaturare * ((i % 4) / 3),
				mutatii = mutationsCycle[((i - 1) % #mutationsCycle) + 1],
				marimeMultiplicator = if i == 6 then 1.8 else 1,
			}
			table.insert(data.plasate, p)
			AgingService.spawnFor(owner, p, false)
		end
	end
	print("[PREVIEW] ready")
	local origin = (CellarService.get(owner) :: any).origin
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	task.wait(3)
	for n, shot in SHOTS do
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = origin * CFrame.lookAt(shot.from, shot.to)
		cam.FieldOfView = 70
		print(`[PREVIEW] shot {n} {shot.name}`)
		task.wait(5)
	end
	print("[PREVIEW] done")
end

-- Play (F5) cu proiectul preview.project.json: umple rafturile jucatorului si il pune
-- in fata primului raft, ca sa se vada etichetele si mutatiile pe client.
local function demoForPlayer(player: Player, data: PlayerData)
	task.wait(2)
	local c = CellarService.get(player)
	if not c then
		return
	end
	local muts = { {}, { "MucegaiAzuriu" }, { "Cristalizat" }, { "Bioluminiscent" } }
	local i = 0
	for raft = 1, math.min(2, CellarService.shelfCount(data)) do
		for slot = 1, 4 do
			i += 1
			local item = ItemsConfig.List[((i - 1) % #ItemsConfig.List) + 1]
			local p = {
				uid = "demo-" .. i,
				itemId = item.id,
				raftIndex = raft,
				slotIndex = slot,
				timestampPlasare = os.time(),
				progres = if i % 3 == 0 then item.timpMaturare else item.timpMaturare * 0.45,
				mutatii = muts[((i - 1) % #muts) + 1],
				marimeMultiplicator = 1,
			}
			table.insert(data.plasate, p)
			AgingService.spawnFor(player, p, true)
		end
	end
	local char = player.Character or player.CharacterAdded:Wait()
	task.wait(4)
	char:PivotTo(CFrame.lookAt((c.origin * CFrame.new(-7, 3.5, 22.8)).Position, (c.origin * CFrame.new(-16, 3.5, 22.8)).Position))
	print("[PREVIEW] demo ready")
end

function StudioPreview.Start()
	if not RunService:IsStudio() then
		return
	end
	if workspace:GetAttribute("PreviewDemo") == true then
		DataService.onLoaded(function(player: Player, data: PlayerData)
			data.hookFacut = true
			task.spawn(demoForPlayer, player, data)
		end)
	end
	if not RunService:IsRunMode() then
		return
	end
	task.wait(2)
	if #Players:GetPlayers() > 0 then
		return
	end
	run()
end

return StudioPreview
