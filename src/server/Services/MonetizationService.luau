--!strict
-- Cumparaturi cu Robux (MonetizationConfig).
-- Produse: PurchaseId si recompensa se scriu in acelasi profil, deci se salveaza impreuna; chitanta e
-- confirmata doar dupa salvarea reusita. Ce nu poate fi acordat devine jeton gratuit (PlayerData.jetoane).
-- Pass-uri: detinerea sta in atributele jucatorului ("Pass_<id>"), puse doar de server.
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Config = require(Shared.Config.MonetizationConfig)
local UpgradesPlusConfig = require(Shared.Config.UpgradesPlusConfig)
local Remotes = require(Shared.Remotes)
local CellarBuilder = require(script.Parent.Parent.Cellar.CellarBuilder)

local Services = script.Parent
local DataService = require(Services.DataService)
local CellarService = require(Services.CellarService)
local AgingService = require(Services.AgingService)
local CaravanService = require(Services.CaravanService)
local EnvironmentService = require(Services.EnvironmentService)
local RankService = require(Services.RankService)
local ShowcaseService = require(Services.ShowcaseService)

type PlayerData = Types.PlayerData
type RobuxDef = Config.RobuxDef

local MonetizationService = {}

local COOLDOWN = 0.5
local last: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
-- produsul de pe raft ales inainte de fereastra de plata: [jucator][SkipSmall/Medium/Large] = uid
local targets: { [Player]: { [string]: string } } = setmetatable({}, { __mode = "k" }) :: any

local function notify(p: Player, key: string, args: { [string]: any }?, kind: string)
	Remotes.event("Notify"):FireClient(p, key, args, kind)
end

function MonetizationService.owns(p: Player, passId: string): boolean
	return p:GetAttribute("Pass_" .. passId) == true
end

------------------------------------------------------------------
-- Produse repetabile
------------------------------------------------------------------
-- Aplica efectul; false = nu se poate acum. Fara asteptari: intre PurchaseId si recompensa nu incape o salvare
local function apply(p: Player, data: PlayerData, key: string, uid: string?): boolean
	if key == "SummonWarmBreeze" then
		if not data.hookFacut or not EnvironmentService.summonBreeze() then
			return false
		end
		Remotes.event("GlobalAnnounce"):FireAllClients("ann_breeze", { name = p.DisplayName })
		return true
	elseif key == "CaravanRerollRobux" then
		return CaravanService.paidReroll(p)
	end
	return uid ~= nil and AgingService.finish(p, uid)
end

local function tryApply(p: Player, data: PlayerData, key: string, uid: string?): boolean
	local ok, done = pcall(apply, p, data, key, uid)
	if not ok then
		warn("[Monetization] ", key, done)
	end
	return ok and done
end

-- Acorda o cumparatura o singura data. true doar dupa ce profilul (PurchaseId + recompensa) e salvat
function MonetizationService.grant(p: Player, key: string, purchaseId: string): boolean
	local data = DataService.get(p)
	if not data then
		return false
	end
	if not table.find(data.achizitii, purchaseId) then
		local chosen = targets[p]
		local uid = chosen and chosen[key]
		if chosen then
			chosen[key] = nil
		end
		local done = false
		DataService.mutate(p, function(d)
			table.insert(d.achizitii, purchaseId)
			if #d.achizitii > Config.MaxPurchaseIds then
				table.remove(d.achizitii, 1)
			end
			done = tryApply(p, d, key, uid)
			if not done then
				d.jetoane[key] = (d.jetoane[key] or 0) + 1
			end
		end)
		if not done then
			notify(p, "n_robux_token", { robux = key }, "rare")
		elseif key ~= "CaravanRerollRobux" then -- Caravana isi anunta singura marfa noua
			notify(p, "n_robux_thanks", { robux = key }, "rare")
		end
	end
	return DataService.save(p)
end

local function productKey(productId: number): string?
	for _, def in Config.Products do
		if def.robuxId == productId and productId > 0 then
			return def.id
		end
	end
	return nil
end

function MonetizationService.processReceipt(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local later = Enum.ProductPurchaseDecision.NotProcessedYet
	local key = productKey(receipt.ProductId)
	if not key then
		warn("[Monetization] Produs necunoscut: ", receipt.ProductId)
		return later
	end
	local p = Players:GetPlayerByUserId(receipt.PlayerId)
	if not p then
		return later
	end
	-- la intrarea in joc chitanta poate sosi inaintea datelor
	local t = 0
	while p.Parent and not DataService.get(p) and t < 60 do
		t += task.wait(0.25)
	end
	return if MonetizationService.grant(p, key, tostring(receipt.PurchaseId)) then Enum.ProductPurchaseDecision.PurchaseGranted else later
end

-- Foloseste un jeton gratuit, daca exista
local function useToken(p: Player, data: PlayerData, key: string, uid: string?): boolean
	local token: string? = if uid then Config.freeSkip(data.jetoane, key) elseif (data.jetoane[key] or 0) > 0 then key else nil
	if not token then
		return false
	end
	local name: string = token
	DataService.mutate(p, function(d)
		if tryApply(p, d, key, uid) then
			d.jetoane[name] -= 1
			if d.jetoane[name] <= 0 then
				d.jetoane[name] = nil
			end
		end
	end)
	return true
end

------------------------------------------------------------------
-- Pass-uri
------------------------------------------------------------------
local function waitForCellar(p: Player): CellarService.Cellar?
	while p.Parent and not CellarService.get(p) do
		task.wait(0.1)
	end
	return CellarService.get(p)
end

-- bought = cumparat chiar acum: tema se pune singura
function MonetizationService.activate(p: Player, passId: string, bought: boolean?)
	local def = Config.ById[passId]
	if not def or MonetizationService.owns(p, passId) then
		return
	end
	p:SetAttribute("Pass_" .. passId, true)
	if passId == "VIP_Patron" then
		task.spawn(function()
			local c = waitForCellar(p)
			if c then
				CellarBuilder.setVip(c.model)
				ShowcaseService.addSecond(p)
			end
		end)
		RankService.refresh(p)
	elseif def.tema and bought then
		local tema: string = def.tema
		DataService.mutate(p, function(d)
			d.cellarTheme = tema
		end)
		CellarService.refreshUpgrades(p)
	end
	if bought then
		notify(p, "n_robux_thanks", { robux = passId }, "rare")
	end
end

-- Roblox a confirmat ca pass-ul nu e detinut
local function notOwned(p: Player, data: PlayerData, def: RobuxDef)
	if MonetizationService.owns(p, def.id) then
		return -- cumparat intre timp
	end
	if def.tema and data.cellarTheme == def.tema then
		DataService.mutate(p, function(d)
			d.cellarTheme = UpgradesPlusConfig.DefaultTheme
		end)
		waitForCellar(p)
		CellarService.refreshUpgrades(p)
	elseif def.id == "VIP_Patron" and data.showcaseItem2 then
		local item = data.showcaseItem2
		DataService.mutate(p, function(d)
			d.showcaseItem2 = nil
			table.insert(d.inventarProduseFinite, item)
		end)
	end
end

local function checkPass(p: Player, data: PlayerData, def: RobuxDef)
	if def.robuxId <= 0 then
		notOwned(p, data, def)
		return
	end
	local delay = 2
	while p.Parent do
		local ok, owned = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(p.UserId, def.robuxId)
		end)
		if ok then
			if owned then
				MonetizationService.activate(p, def.id)
			else
				notOwned(p, data, def)
			end
			return
		end
		-- Roblox nu raspunde: nimic nu se ia, se incearca din nou
		task.wait(delay)
		delay = math.min(60, delay * 2)
	end
end

-- Unele tari interzic obiectele aleatorii platite: acolo reimprospatarea cu Robux nu se vinde
local function checkPolicy(p: Player)
	while p.Parent do
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(p)
		end)
		if ok then
			p:SetAttribute("PaidRandomOk", info.ArePaidRandomItemsRestricted == false)
			return
		end
		task.wait(30)
	end
end

------------------------------------------------------------------
-- Cererea clientului: (id din config | "InstantFinishItem", uid-ul produsului)
------------------------------------------------------------------
local function prompt(p: Player, def: RobuxDef, isPass: boolean)
	if def.robuxId > 0 then
		local ok, err = pcall(function()
			if isPass then
				MarketplaceService:PromptGamePassPurchase(p, def.robuxId)
			else
				MarketplaceService:PromptProductPurchase(p, def.robuxId)
			end
		end)
		if not ok then
			warn("[Monetization] ", err)
		end
	elseif RunService:IsStudio() then
		-- fara ID-uri, in Studio: cumparare simulata, ca totul sa poata fi incercat
		if isPass then
			MonetizationService.activate(p, def.id, true)
		else
			MonetizationService.grant(p, def.id, "studio-" .. HttpService:GenerateGUID(false))
		end
	else
		notify(p, "n_robux_soon", nil, "info")
	end
end

function MonetizationService.request(p: Player, key: any, uid: any)
	if type(key) ~= "string" or #key > 40 or (uid ~= nil and (type(uid) ~= "string" or #uid > 60)) then
		return
	end
	local now = os.clock()
	if now - (last[p] or -COOLDOWN) < COOLDOWN then
		return
	end
	last[p] = now
	local data = DataService.get(p)
	if not data or not data.hookFacut then
		return
	end
	if key == "InstantFinishItem" then
		local left = if uid then AgingService.secondsLeft(p, uid) else nil
		if not left then
			return
		end
		local def = Config.skipFor(left)
		if useToken(p, data, def.id, uid) then
			return
		end
		targets[p] = targets[p] or {}
		targets[p][def.id] = uid
		prompt(p, def, false)
		return
	end
	local def = Config.ById[key]
	if not def or def.panaLa then
		return
	end
	if table.find(Config.Passes, def) then
		if not MonetizationService.owns(p, key) then
			prompt(p, def, true)
		end
		return
	end
	if key == "SummonWarmBreeze" and not EnvironmentService.canSummonBreeze() then
		notify(p, "n_breeze_max", nil, "info")
		return
	end
	if useToken(p, data, key) then
		return
	end
	if key == "CaravanRerollRobux" and p:GetAttribute("PaidRandomOk") ~= true then
		notify(p, "n_robux_region", nil, "info")
		return
	end
	prompt(p, def, false)
end

function MonetizationService.Init()
	MarketplaceService.ProcessReceipt = MonetizationService.processReceipt
end

function MonetizationService.Start()
	DataService.onLoaded(function(p: Player, data: PlayerData)
		task.spawn(checkPolicy, p)
		for _, def in Config.Passes do
			task.spawn(checkPass, p, data, def)
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(p: Player, gamePassId: number, bought: boolean)
		if not bought then
			return
		end
		for _, def in Config.Passes do
			if def.robuxId == gamePassId then
				MonetizationService.activate(p, def.id, true)
			end
		end
	end)
	-- renuntare la plata: uita produsul ales
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number, bought: boolean)
		local p = Players:GetPlayerByUserId(userId)
		local key = productKey(productId)
		local chosen = p and targets[p]
		if chosen and key and not bought then
			chosen[key] = nil
		end
	end)
	Remotes.event("RobuxRequest").OnServerEvent:Connect(MonetizationService.request)
end

return MonetizationService
