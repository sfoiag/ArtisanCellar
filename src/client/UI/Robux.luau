--!strict
-- Ajutoare pentru butoanele cu Robux: ce e disponibil, pretul real si cererea catre server.
-- Serverul decide si deschide fereastra de plata Roblox (MonetizationService).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.MonetizationConfig)
local Remotes = require(Shared.Remotes)
local Locale = require(Shared.Locale)
local ClientState = require(script.Parent.Parent.Controllers.ClientState)

local Robux = {}

local GLYPH = utf8.char(0xE002) -- simbolul Robux din fonturile Roblox
local prices: { [string]: number } = {}

-- Fara ID in Creator Hub nu se poate cumpara; in Studio cumpararea e simulata de server
function Robux.enabled(id: string): boolean
	local def = Config.ById[id]
	return def ~= nil and (def.robuxId > 0 or RunService:IsStudio())
end

function Robux.owns(passId: string): boolean
	return Players.LocalPlayer:GetAttribute("Pass_" .. passId) == true
end

-- Pretul afisat; "gratis" daca exista un jeton
function Robux.price(id: string): string
	local d = ClientState.data
	local def = Config.ById[id]
	if d and (if def.panaLa then Config.freeSkip(d.jetoane, id) ~= nil else (d.jetoane[id] or 0) > 0) then
		return Locale.t("price_free")
	end
	return GLYPH .. tostring(prices[id] or def.pret)
end

function Robux.request(id: string, uid: string?)
	Remotes.event("RobuxRequest"):FireServer(id, uid)
end

-- Reroll-ul e un obiect aleatoriu platit: ascuns acolo unde legea nu-l permite
function Robux.canReroll(): boolean
	return Robux.enabled("CaravanRerollRobux") and Players.LocalPlayer:GetAttribute("PaidRandomOk") == true
end

function Robux.Start()
	for kind, list in { [Enum.InfoType.GamePass] = Config.Passes, [Enum.InfoType.Product] = Config.Products } do
		for _, def in list do
			if def.robuxId > 0 then
				task.spawn(function()
					local ok, info = pcall(function()
						return MarketplaceService:GetProductInfoAsync(def.robuxId, kind)
					end)
					if ok and type(info.PriceInRobux) == "number" then
						prices[def.id] = info.PriceInRobux
					end
				end)
			end
		end
	end
end

return Robux
