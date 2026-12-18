--!strict
-- Registru central de RemoteEvent/RemoteFunction.
-- Serverul le creeaza (Remotes.setup()), clientul le asteapta (Remotes.event/fn).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = {
	-- Server -> Client
	"DataSync", -- (data snapshot)
	"ItemPlaced", -- (ownerUserId, placedItem) pentru FX de plasare
	"HarvestResult", -- (HarvestResult)
	"EnvironmentChanged", -- (eventId | nil, endsAt)
	"ShopSync", -- (stoc, nextRestock, reimprospatari)
	"Notify", -- (text, kind)
	"TradeUpdate", -- (tradeState | nil)
	"TradeInvite", -- (fromUserId, fromName)
	"SliceStart", -- (uid, goldStart, goldSize)
	"GlobalAnnounce", -- (key, args)
	"CameraFace", -- () camera in spatele personajului dupa teleport
	"Knocked", -- (directie | nil) lovit cu matura / revenire
	"HeistMusic", -- (secunde) muzica intensa, pentru hot si pagubit
	"BoardCrafted", -- (boardId, plata)
	"TrapFX", -- (id capcana, ownerUserId, personajul hotului, durata)
	-- Client -> Server (doar intentii)
	"PlaceItem", -- (itemId, raftIndex, slotIndex)
	"Harvest", -- (uid)
	"HarvestFX", -- (ownerUserId, uid) pentru vizitatori
	"EquipTool", -- (toolId)
	"BuyItem", -- (itemId)
	"BuyTool", -- (toolId)
	"CraftTool", -- (toolId)
	"RerollShop", -- ()
	"BuyUpgrade", -- (id din UpgradesPlusConfig)
	"SetTheme", -- (id tema detinuta)
	"PreviewTheme", -- (id tema | "" = opreste) o arata in pivnita cateva secunde, fara s-o cumperi
	"BuyDecor", -- (id din DecorConfig) cumpara inca o bucata, care intra in cufar
	"DevCommand", -- (text comanda) doar in Studio: panoul de test
	"SellDecor", -- (id decor, cheia bucatii asezate | nil = una din cufar) o vinde pe SellShare din pret
	"PlaceDecor", -- (id decor, { x, y, z, rotatie } local | nil = in cufar, cheia bucatii mutate | nil = una din cufar)
	"RobuxRequest", -- (id din MonetizationConfig | "InstantFinishItem", uid produs)
	"SellProduct", -- (uid)
	"SellAll", -- ()
	"UpgradeShelf", -- ()
	"VisitCellar", -- (targetUserId) ; propriul userId = acasa
	"TradeRequest", -- (targetUserId)
	"TradeRespond", -- (fromUserId, accept)
	"TradeAction", -- (action, payload)
	"SliceStop", -- (uid, t)
	"BroomSwing", -- ()
	"CraftBoard", -- (index comanda)
	"RerollBoard", -- (index comanda)
	"SetMusic", -- (pornita)
}

local FUNCTIONS = {
	"GetInitialState",
}

local FOLDER_NAME = "Remotes"

local Remotes = {}

function Remotes.setup()
	assert(RunService:IsServer(), "Remotes.setup doar pe server")
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME) or Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in EVENTS do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = folder
		end
	end
	for _, name in FUNCTIONS do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteFunction")
			r.Name = name
			r.Parent = folder
		end
	end
	folder.Parent = ReplicatedStorage
end

local function folder(): Instance
	return ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

function Remotes.event(name: string): RemoteEvent
	return folder():WaitForChild(name) :: RemoteEvent
end

function Remotes.fn(name: string): RemoteFunction
	return folder():WaitForChild(name) :: RemoteFunction
end

return Remotes
