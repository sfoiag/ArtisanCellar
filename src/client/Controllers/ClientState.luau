--!strict
-- Starea clientului: ultima copie a datelor (doar afisare), selectie, eveniment curent
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Modules.Signal)
local Locale = require(Shared.Locale)

type PlayerData = Types.PlayerData

local ClientState = {
	data = nil :: PlayerData?,
	selectedBase = nil :: string?,
	selectedProduct = nil :: Model?, -- produsul propriu la maturat pe care s-a dat clic
	environment = nil :: string?,
	environmentEndsAt = 0,
	busy = false, -- mini-jocul de taiere e pe ecran
	decorPlacing = false, -- se aseaza sau se muta decor (DecorPlacer): clicurile nu ajung la rafturi
	DataChanged = Signal.new() :: Signal.Signal<PlayerData>,
	SelectionChanged = Signal.new() :: Signal.Signal<string?>,
	EnvironmentChanged = Signal.new() :: Signal.Signal<string?, number>,
	Notified = Signal.new() :: Signal.Signal<string, string>,
}

function ClientState.select(itemId: string?)
	if ClientState.selectedBase == itemId then
		itemId = nil
	end
	ClientState.selectedBase = itemId
	ClientState.SelectionChanged:Fire(itemId)
end

function ClientState.notify(text: string, kind: string?)
	ClientState.Notified:Fire(text, kind or "info")
end

local function setData(d: PlayerData)
	ClientState.data = d
	-- deselecteaza daca nu mai ai baza
	if ClientState.selectedBase and (d.inventarBaze[ClientState.selectedBase] or 0) <= 0 then
		ClientState.selectedBase = nil
		ClientState.SelectionChanged:Fire(nil)
	end
	ClientState.DataChanged:Fire(d)
end

function ClientState.Init()
	Remotes.event("DataSync").OnClientEvent:Connect(setData)
	Remotes.event("Notify").OnClientEvent:Connect(function(key: string, args: { [string]: any }?, kind: string)
		ClientState.notify(Locale.t(key, args), kind)
	end)
	Remotes.event("EnvironmentChanged").OnClientEvent:Connect(function(id: string?, endsAt: number)
		ClientState.environment = id
		ClientState.environmentEndsAt = endsAt
		ClientState.EnvironmentChanged:Fire(id, endsAt)
	end)
end

function ClientState.Start()
	local d = Remotes.fn("GetInitialState"):InvokeServer()
	if d and not ClientState.data then
		setData(d)
	end
end

return ClientState
