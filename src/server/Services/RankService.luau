--!strict
-- Ranguri de artizan: promovare automata din banii castigati in total si retetele descoperite.
-- Titlul sta discret deasupra numelui; textul e tradus pe fiecare client.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local UpgradesPlusConfig = require(Shared.Config.UpgradesPlusConfig)
local RankMath = require(Shared.Modules.RankMath)
local Remotes = require(Shared.Remotes)
local CellarBuilder = require(script.Parent.Parent.Cellar.CellarBuilder)
local DataService = require(script.Parent.DataService)

type PlayerData = Types.PlayerData

local RankService = {}

local ranks: { [Player]: number } = {}
local COLORS = { "D9C3A0", "8FC7A0", "7FB6E6", "C79BEA", "F2C14E", "FF9E5E" }

local function showTitle(p: Player)
	local index = ranks[p]
	local head = p.Character and p.Character:FindFirstChild("Head")
	if not index or not head then
		return
	end
	local old = head:FindFirstChild("RankTitle")
	if old then
		old:Destroy()
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "RankTitle"
	bb.Size = UDim2.fromScale(5, 0.62)
	bb.StudsOffset = Vector3.new(0, 2.7, 0)
	bb.MaxDistance = 45
	bb.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Merriweather
	label.TextScaled = true
	label.TextColor3 = Color3.fromHex(COLORS[index] or COLORS[1])
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex("2A170D")
	stroke.Thickness = 1.5
	stroke.Parent = label
	local vip = p:GetAttribute("Pass_VIP_Patron") == true
	if vip then
		bb.Size = UDim2.fromScale(6.2, 0.78)
		label.TextColor3 = Color3.new(1, 1, 1)
		local shine = Instance.new("UIGradient")
		shine.Rotation = 90
		shine.Color = ColorSequence.new(Color3.fromHex("FFF3B8"), Color3.fromHex("E8A92E"))
		shine.Parent = label
	end
	label.Parent = bb
	CellarBuilder.localize(label, "Text", if vip then "rank_title_vip" else "rank_title", { rank = UpgradesPlusConfig.Ranks[index].id })
	bb.Parent = head
end

local function update(p: Player, data: PlayerData, silent: boolean?)
	local index = RankMath.index(data)
	local before = ranks[p]
	if before == index then
		return
	end
	ranks[p] = index
	p:SetAttribute("Rank", index)
	showTitle(p)
	if silent or not before or index < before then
		return
	end
	local id = UpgradesPlusConfig.Ranks[index].id
	Remotes.event("Notify"):FireClient(p, "n_rank_up", { rank = id }, "rare")
	if index >= UpgradesPlusConfig.AnnounceRank then
		Remotes.event("GlobalAnnounce"):FireAllClients("ann_rank", { name = p.DisplayName, rank = id })
	end
end

function RankService.get(p: Player): number
	return ranks[p] or 1
end

-- Redeseneaza titlul (ex: dupa cumpararea Patron VIP)
function RankService.refresh(p: Player)
	showTitle(p)
end

function RankService.Start()
	DataService.onLoaded(function(p: Player, data: PlayerData)
		update(p, data, true)
		p.CharacterAdded:Connect(function(char: Model)
			char:WaitForChild("Head", 10)
			showTitle(p)
		end)
	end)
	DataService.onChanged(function(p: Player, data: PlayerData)
		if ranks[p] then
			update(p, data)
		end
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		ranks[p] = nil
	end)
end

return RankService
