--!strict
-- Cumpararea imbunatatirilor din UpgradesPlusConfig si schimbarea temei pivnitei.
-- Clientul trimite doar un id; categoria, pretul si ce detine jucatorul se decid aici.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config.UpgradesPlusConfig)
local Remotes = require(Shared.Remotes)
local PropsBuilder = require(script.Parent.Parent.Cellar.PropsBuilder)
local Services = script.Parent
local DataService = require(Services.DataService)
local CellarService = require(Services.CellarService)
local BoardService = require(Services.BoardService)

type PlayerData = Types.PlayerData
type UpgradeDef = Types.UpgradeDef

local ExtrasService = {}

local COOLDOWN = 0.3 -- reconstruirea pivnitei nu poate fi ceruta in rafala
local last: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function notify(p: Player, key: string, args: { [string]: any }?, kind: string)
	Remotes.event("Notify"):FireClient(p, key, args, kind)
end

-- Definitia si lista din date in care se tine ce a fost cumparat
local function find(data: PlayerData, id: string): (UpgradeDef?, { string })
	if Config.MicroclimateById[id] then
		return Config.MicroclimateById[id], data.microclimateItems
	elseif Config.SpiritsById[id] then
		return Config.SpiritsById[id], data.spiritsHired
	elseif Config.TrapsById[id] then
		return Config.TrapsById[id], data.activeTraps
	elseif Config.ThemesById[id] then
		return Config.ThemesById[id], data.unlockedThemes
	end
	return nil, {}
end

local function allowed(p: Player, id: any): PlayerData?
	if type(id) ~= "string" or #id > 40 then
		return nil
	end
	local now = os.clock()
	if now - (last[p] or 0) < COOLDOWN then
		return nil
	end
	last[p] = now
	local data = DataService.get(p)
	if not data or p:GetAttribute("InTrade") then
		return nil
	end
	if not data.hookFacut then
		notify(p, "n_shop_locked", nil, "info")
		return nil
	end
	return data
end

-- Galeria si Crama: se platesc o data, apoi se construiesc pe loc
local function buyFloor(p: Player, data: PlayerData, def: UpgradeDef)
	local floors = data.unlockedFloors :: any
	local field = def.camp
	if not field or floors[field] then
		return
	end
	if data.bani < def.pret then
		notify(p, "n_need_money", { n = math.ceil(def.pret - data.bani) }, "error")
		return
	end
	DataService.mutate(p, function(d)
		d.bani -= def.pret
		floors[field] = true
	end)
	CellarService.refreshFloors(p)
	CellarService.rebuildShelves(p)
	BoardService.refreshDisplay(p)
	notify(p, "n_floor_bought", { upgrade = def.id }, "rare")
end

-- Previzualizarea temelor: serverul arata tema in pivnita si o retrage singur dupa ThemePreview.durata.
-- Schimbarea temei in timpul previzualizarii nu prelungeste timpul.
local previewToken: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local previewNext: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function clearPreview(p: Player): boolean
	local active = p:GetAttribute("ThemePreview") ~= nil
	previewToken[p] = (previewToken[p] or 0) + 1
	p:SetAttribute("ThemePreview", nil)
	p:SetAttribute("ThemePreviewEnd", nil)
	return active
end

local function endPreview(p: Player)
	if not clearPreview(p) then
		return
	end
	previewNext[p] = os.clock() + Config.ThemePreview.pauza
	local data = DataService.get(p)
	if data then
		CellarService.showTheme(p, data.cellarTheme)
	end
end

function ExtrasService.previewTheme(p: Player, id: any)
	if id == "" then
		endPreview(p)
		return
	end
	local data = allowed(p, id)
	local def = Config.ThemesById[id]
	if not data or not def then
		return
	end
	if id == data.cellarTheme then
		endPreview(p)
		return
	end
	local active = p:GetAttribute("ThemePreview") ~= nil
	local now = os.clock()
	if not active and now < (previewNext[p] or 0) then
		notify(p, "n_preview_wait", { n = math.ceil((previewNext[p] or now) - now) }, "info")
		return
	end
	local serverNow = workspace:GetServerTimeNow()
	local endAt = p:GetAttribute("ThemePreviewEnd")
	if not active or type(endAt) ~= "number" then
		endAt = serverNow + Config.ThemePreview.durata
	end
	local token = (previewToken[p] or 0) + 1
	previewToken[p] = token
	p:SetAttribute("ThemePreview", id)
	p:SetAttribute("ThemePreviewEnd", endAt)
	CellarService.showTheme(p, id)
	task.delay(math.max(0, (endAt :: number) - serverNow), function()
		if previewToken[p] == token and p.Parent then
			endPreview(p)
		end
	end)
end

function ExtrasService.buy(p: Player, id: any)
	local data = allowed(p, id)
	if not data then
		return
	end
	if Config.FloorsById[id] then
		buyFloor(p, data, Config.FloorsById[id])
		return
	end
	local def, owned = find(data, id)
	if not def or def.gamepass or table.find(owned, id) then
		return
	end
	if data.bani < def.pret then
		notify(p, "n_no_money", nil, "error")
		return
	end
	DataService.mutate(p, function(d)
		d.bani -= def.pret
		table.insert(owned, id)
		if Config.ThemesById[id] then
			d.cellarTheme = id
		end
	end)
	clearPreview(p)
	CellarService.refreshUpgrades(p)
	notify(p, "n_upgrade_bought", { upgrade = id }, "rare")
end

function ExtrasService.setTheme(p: Player, id: any)
	local data = allowed(p, id)
	local def = Config.ThemesById[id]
	if not data or not def or data.cellarTheme == id then
		return
	end
	local owned = if def.gamepass then p:GetAttribute("Pass_" .. def.gamepass) == true else table.find(data.unlockedThemes, id) ~= nil
	if not owned then
		return
	end
	DataService.mutate(p, function(d)
		d.cellarTheme = id
	end)
	clearPreview(p)
	CellarService.refreshUpgrades(p)
end

-- Copii ale obiectelor, pentru previzualizarea din fereastra "Pivnita mea"
function ExtrasService.Init()
	local folder = Instance.new("Folder")
	folder.Name = "UpgradeModels"
	for _, list in { Config.Microclimate, Config.Spirits, Config.Traps } :: { { UpgradeDef } } do
		for _, def in list do
			if PropsBuilder.has(def.id) then
				local m = PropsBuilder.build(def.id, folder, CFrame.new())
				for _, d in m:GetDescendants() do
					for _, tag in CollectionService:GetTags(d) do
						CollectionService:RemoveTag(d, tag)
					end
					if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Sound") then
						d:Destroy()
					end
				end
				for _, tag in CollectionService:GetTags(m) do
					CollectionService:RemoveTag(m, tag)
				end
			end
		end
	end
	folder.Parent = ReplicatedStorage
end

function ExtrasService.Start()
	Remotes.event("BuyUpgrade").OnServerEvent:Connect(ExtrasService.buy)
	Remotes.event("SetTheme").OnServerEvent:Connect(ExtrasService.setTheme)
	Remotes.event("PreviewTheme").OnServerEvent:Connect(ExtrasService.previewTheme)
end

return ExtrasService
