--!strict
-- Piedestalul de muzeu: proprietarul isi expune cel mai valoros produs. Cat timp e expus, produsul
-- nu mai e in inventar (nu poate fi vandut, schimbat sau pus in platou) si nici pe raft, deci
-- nu poate fi furat. Vizitatorii ii vad numele si valoarea.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local MutationsConfig = require(Shared.Config.MutationsConfig)
local ProductBuilder = require(Shared.Modules.ProductBuilder)
local Remotes = require(Shared.Remotes)

local Services = script.Parent
local DataService = require(Services.DataService)
local CellarService = require(Services.CellarService)
local CellarBuilder = require(script.Parent.Parent.Cellar.CellarBuilder)
local PropsBuilder = require(script.Parent.Parent.Cellar.PropsBuilder)

type FinishedItem = Types.FinishedItem
type PlayerData = Types.PlayerData
type Stand = { model: string, spot: string, get: (PlayerData) -> FinishedItem?, set: (PlayerData, FinishedItem?) -> () }

local ShowcaseService = {}

-- 1 = piedestalul fiecaruia, 2 = cel al Patronului VIP
local STANDS: { Stand } = {
	{
		model = "Showcase",
		spot = "Showcase",
		get = function(d)
			return d.showcaseItem
		end,
		set = function(d, item)
			d.showcaseItem = item
		end,
	},
	{
		model = "Showcase2",
		spot = "Showcase2",
		get = function(d)
			return d.showcaseItem2
		end,
		set = function(d, item)
			d.showcaseItem2 = item
		end,
	},
}

local function notify(p: Player, key: string, args: { [string]: any }?, kind: string)
	Remotes.event("Notify"):FireClient(p, key, args, kind)
end

-- 1234567 -> 1.234.567
local function money(n: number): string
	local s = tostring(math.floor(n))
	local out = ""
	for i = 1, #s do
		if i > 1 and (#s - i + 1) % 3 == 0 then
			out ..= "."
		end
		out ..= string.sub(s, i, i)
	end
	return out
end

local function plaque(item: FinishedItem, owner: string, parent: BasePart)
	local def = ItemsConfig.ById[item.itemId]
	local gui = Instance.new("BillboardGui")
	gui.Name = "ShowcasePlaque"
	gui.Size = UDim2.fromScale(5.2, 1.5)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 45
	gui.LightInfluence = 0
	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(0.94, 0.88)
	card.Position = UDim2.fromScale(0.03, 0.06)
	card.BackgroundColor3 = Color3.fromHex("FAF0DC")
	card.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.18, 0)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex("E0A952")
	stroke.Thickness = 3
	stroke.Parent = card
	local function line(y: number, hgt: number, color: Color3, key: string, args: { [string]: any })
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(0.9, hgt)
		l.Position = UDim2.fromScale(0.05, y)
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextColor3 = color
		CellarBuilder.localize(l, "Text", key, args)
		l.Parent = card
	end
	line(0.08, 0.4, Color3.fromHex("3D2516"), "showcase_name", { name = owner })
	line(0.52, 0.38, ItemsConfig.RarityColors[def.raritate], "showcase_value", { item = item.itemId, value = money(item.valoare) })
	gui.Adornee = parent
	gui.Parent = parent
end

-- Reconstruieste ce se vede pe piedestal
function ShowcaseService.refresh(player: Player, index: number?)
	local which = STANDS[index or 1]
	local data = DataService.get(player)
	local c = CellarService.get(player)
	local stand = c and c.model:FindFirstChild(which.model)
	local spot = stand and stand:FindFirstChild("Spot") :: BasePart?
	if not data or not stand or not spot then
		return
	end
	local old = stand:FindFirstChild("Display")
	if old then
		old:Destroy()
	end
	local item = which.get(data)
	local prompt = spot:FindFirstChild("ShowcasePrompt")
	if prompt then
		CellarBuilder.localize(prompt, "ActionText", if item then "showcase_take" else "showcase_put")
	end
	local def = item and ItemsConfig.ById[item.itemId]
	if not item or not def then
		return
	end
	local display = Instance.new("Folder")
	display.Name = "Display"
	local size = def.marime
	local fit = PropsBuilder.SHOWCASE_FIT / math.max(size.X, size.Y, size.Z)
	local model = ProductBuilder.build(item.itemId, spot.CFrame * CFrame.new(0, 0.02, 0), fit)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = false
		end
	end
	model:SetAttribute("Mutations", table.concat(item.mutatii, ","))
	model:SetAttribute("Giant", item.marimeMultiplicator >= MutationsConfig.Gigant.scalaMin)
	model:AddTag("ShowcaseItem") -- rotit pe client
	model.Parent = display
	plaque(item, player.DisplayName, PropsBuilder.showcaseLight(display, spot.CFrame))
	display.Parent = stand
end

-- Expune produsul cu uid-ul dat sau, fara uid, cel mai valoros din inventar
function ShowcaseService.place(player: Player, uid: string?, index: number?): boolean
	local which = STANDS[index or 1]
	local data = DataService.get(player)
	if not data or which.get(data) or player:GetAttribute("InTrade") then
		return false
	end
	local at: number? = nil
	for i, p in data.inventarProduseFinite do
		if uid then
			if p.uid == uid then
				at = i
				break
			end
		elseif not at or p.valoare > data.inventarProduseFinite[at].valoare then
			at = i
		end
	end
	if not at then
		notify(player, "n_showcase_empty", nil, "info")
		return false
	end
	local item = data.inventarProduseFinite[at]
	DataService.mutate(player, function(d)
		table.remove(d.inventarProduseFinite, at)
		which.set(d, item)
	end)
	ShowcaseService.refresh(player, index)
	notify(player, "n_showcase_on", { item = item.itemId }, "success")
	return true
end

function ShowcaseService.take(player: Player, index: number?): boolean
	local which = STANDS[index or 1]
	local data = DataService.get(player)
	local item = data and which.get(data)
	if not item or player:GetAttribute("InTrade") then
		return false
	end
	DataService.mutate(player, function(d)
		which.set(d, nil)
		table.insert(d.inventarProduseFinite, item)
	end)
	ShowcaseService.refresh(player, index)
	notify(player, "n_showcase_off", { item = item.itemId }, "info")
	return true
end

local function setup(player: Player, data: PlayerData, index: number)
	while player.Parent and not CellarService.get(player) do
		task.wait(0.1)
	end
	local c = CellarService.get(player)
	local which = STANDS[index]
	if not c or c.model:FindFirstChild(which.model) then
		return
	end
	local spot = PropsBuilder.buildShowcase(c.model, c.origin, which.spot)
	-- in primul minut nimic nu acopera Mostenirea Maestrului
	while player.Parent and not data.hookFacut do
		task.wait(1)
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ShowcasePrompt"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	CellarBuilder.localize(prompt, "ObjectText", "showcase")
	prompt:AddTag("OwnerPrompt")
	prompt.Parent = spot
	prompt.Triggered:Connect(function(p: Player)
		if p ~= player then
			return
		end
		if which.get(data) then
			ShowcaseService.take(player, index)
		else
			ShowcaseService.place(player, nil, index)
		end
	end)
	ShowcaseService.refresh(player, index)
end

-- Al doilea piedestal si lumina aurie de peste amandoua (Patron VIP)
function ShowcaseService.addSecond(player: Player)
	local data = DataService.get(player)
	if data then
		setup(player, data, 2)
		local c = CellarService.get(player)
		while c and player.Parent and not c.model:FindFirstChild("Showcase") do
			task.wait(0.1)
		end
		if not c then
			return
		end
		for _, which in STANDS do
			local stand = c.model:FindFirstChild(which.model)
			local spot = stand and stand:FindFirstChild("Spot") :: BasePart?
			if stand and spot and not stand:FindFirstChild("VipLight") then
				PropsBuilder.vipLight(stand, spot.CFrame)
			end
		end
	end
end

function ShowcaseService.Start()
	DataService.onLoaded(function(player: Player, data: PlayerData)
		setup(player, data, 1)
	end)
end

return ShowcaseService
