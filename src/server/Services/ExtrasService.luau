--!strict
-- Cumpararea imbunatatirilor din UpgradesPlusConfig si schimbarea temei pivnitei.
-- Clientul trimite doar un id; categoria, pretul si ce detine jucatorul se decid aici.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config.UpgradesPlusConfig)
local Remotes = require(Shared.Remotes)
local Services = script.Parent
local DataService = require(Services.DataService)
local CellarService = require(Services.CellarService)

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

function ExtrasService.buy(p: Player, id: any)
	local data = allowed(p, id)
	if not data then
		return
	end
	local def, owned = find(data, id)
	if not def or table.find(owned, id) then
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
	CellarService.refreshUpgrades(p)
	notify(p, "n_upgrade_bought", { upgrade = id }, "rare")
end

function ExtrasService.setTheme(p: Player, id: any)
	local data = allowed(p, id)
	if not data or not Config.ThemesById[id] or data.cellarTheme == id or not table.find(data.unlockedThemes, id) then
		return
	end
	DataService.mutate(p, function(d)
		d.cellarTheme = id
	end)
	CellarService.refreshUpgrades(p)
end

function ExtrasService.Start()
	Remotes.event("BuyUpgrade").OnServerEvent:Connect(ExtrasService.buy)
	Remotes.event("SetTheme").OnServerEvent:Connect(ExtrasService.setTheme)
end

return ExtrasService
