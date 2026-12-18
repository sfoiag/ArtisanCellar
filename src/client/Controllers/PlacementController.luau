--!strict
-- Plasare: preview "ghost" pe slotul vizat, click => intentie catre server.
-- Click pe produs gata => intentie de recoltare. Clientul NU decide nimic.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Remotes = require(Shared.Remotes)
local Spring = require(Shared.Modules.Spring)
local ProductBuilder = require(Shared.Modules.ProductBuilder)
local GameConfig = require(Shared.Config.GameConfig)
local Locale = require(Shared.Locale)

local ClientState = require(script.Parent.ClientState)
local ShelfVisuals = require(script.Parent.ShelfVisuals)
local SoundController = require(script.Parent.SoundController)

local player = Players.LocalPlayer

local PlacementController = {}

local ghost: Model? = nil
local ghostItem: string? = nil
local ghostSpring = Spring.new(Vector3.zero, 0.6, 3)
local hoveredSlot: BasePart? = nil
local hoveredProduct: Model? = nil
local highlight: Highlight

local function screenRay(pos: Vector2, include: { Instance }): RaycastResult?
	local cam = workspace.CurrentCamera
	if not cam then
		return nil
	end
	local ray = cam:ViewportPointToRay(pos.X, pos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	return workspace:Raycast(ray.Origin, ray.Direction * 200, params)
end

local function mySlots(): { Instance }
	local list = {}
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, s in CollectionService:GetTagged("CellarSlot") do
		-- doar etajul pe care esti: un clic pe podea nu trebuie sa nimereasca raftul de dedesubt
		if s:GetAttribute("Owner") == player.UserId and root and math.abs((s :: BasePart).Position.Y - root.Position.Y) < 9 then
			table.insert(list, s)
		end
	end
	return list
end

local function slotOccupied(slot: BasePart): boolean
	local d = ClientState.data
	if not d then
		return true
	end
	local r, s = slot:GetAttribute("Raft"), slot:GetAttribute("Slot")
	for _, p in d.plasate do
		if p.raftIndex == r and p.slotIndex == s then
			return true
		end
	end
	return false
end

local function productFromPart(part: Instance): Model?
	local m = part:FindFirstAncestorOfClass("Model")
	while m and m:GetAttribute("Uid") == nil do
		m = m:FindFirstAncestorOfClass("Model")
	end
	return m
end

local function clearGhost()
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	ghostItem = nil
end

local function setSlotGlow(slot: BasePart?, on: boolean)
	if slot then
		slot.Transparency = if on then 0.75 else 1
	end
end

local function pointerPos(): Vector2
	return UserInputService:GetMouseLocation()
end

local function update(dt: number)
	local selected = ClientState.selectedBase
	local mouse = pointerPos()
	local cellars = workspace:FindFirstChild("Cellars")
	if not cellars then
		return
	end

	-- hover produs (pentru recoltare)
	local prodHit = screenRay(mouse, { cellars })
	local prod = if prodHit then productFromPart(prodHit.Instance) else nil
	if prod ~= hoveredProduct then
		hoveredProduct = prod
		highlight.Adornee = if prod and prod:GetAttribute("Ready") == true then prod else nil
	end

	-- ghost pe slot
	local newSlot: BasePart? = nil
	if selected then
		local hit = screenRay(mouse, mySlots())
		if hit and hit.Instance:IsA("BasePart") and not slotOccupied(hit.Instance) then
			newSlot = hit.Instance
		end
	end
	if newSlot ~= hoveredSlot then
		setSlotGlow(hoveredSlot, false)
		hoveredSlot = newSlot
		setSlotGlow(hoveredSlot, true)
	end

	if selected and hoveredSlot then
		if ghostItem ~= selected then
			clearGhost()
			local baseCF = hoveredSlot.CFrame * CFrame.new(0, -hoveredSlot.Size.Y / 2, 0)
			local g = ProductBuilder.build(selected, baseCF, 1)
			ProductBuilder.ghostify(g, Theme.Felinar)
			g.Name = "PlacementGhost"
			g.Parent = workspace
			ghost = g
			ghostItem = selected
			ghostSpring:SetPosition(baseCF.Position + Vector3.new(0, 1, 0))
		end
		local g = ghost :: Model
		local target = hoveredSlot.Position + Vector3.new(0, -hoveredSlot.Size.Y / 2 + 0.6 + math.sin(os.clock() * 3) * 0.15, 0)
		ghostSpring:SetTarget(target)
		local p = ghostSpring:Step(dt) :: Vector3
		local rot = hoveredSlot.CFrame.Rotation * CFrame.Angles(0, os.clock() * 0.8, 0)
		local root = g.PrimaryPart :: BasePart
		g:PivotTo(CFrame.new(p + Vector3.new(0, root.Size.Y / 2, 0)) * rot)
	else
		clearGhost()
	end
end

local function onActivate()
	if ClientState.busy or ClientState.decorPlacing then
		return
	end
	local selected = ClientState.selectedBase
	if selected and hoveredSlot then
		local raft = hoveredSlot:GetAttribute("Raft")
		local slot = hoveredSlot:GetAttribute("Slot")
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and (hrp.Position - hoveredSlot.Position).Magnitude > GameConfig.MaxInteractDistance then
			ClientState.notify(Locale.t("n_get_closer"), "info")
			SoundController.play("Error")
			return
		end
		Remotes.event("PlaceItem"):FireServer(selected, raft, slot)
		clearGhost()
		return
	end
	local prod = hoveredProduct
	local previous = ClientState.selectedProduct
	ClientState.selectedProduct = nil
	if prod and prod.Parent then
		if prod:GetAttribute("Owner") ~= player.UserId then
			ShelfVisuals.wobble(prod)
			return
		end
		if prod:GetAttribute("Ready") == true then
			Remotes.event("Harvest"):FireServer(prod:GetAttribute("Uid"))
		else
			ClientState.selectedProduct = if previous ~= prod then prod else nil
			ShelfVisuals.wobble(prod)
			SoundController.playAt("Wood", prod:GetPivot().Position, 1.2)
		end
	end
end

function PlacementController.Start()
	highlight = Instance.new("Highlight")
	highlight.Name = "ReadyHighlight"
	highlight.FillColor = Theme.Felinar
	highlight.FillTransparency = 0.85
	highlight.OutlineColor = Theme.Felinar
	highlight.OutlineTransparency = 0.1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = player:WaitForChild("PlayerGui")

	RunService.RenderStepped:Connect(update)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			onActivate()
		elseif input.UserInputType == Enum.UserInputType.Touch then
			-- pe mobil, hover-ul se actualizeaza la pozitia atingerii
			local inset = GuiService:GetGuiInset()
			local pos = Vector2.new(input.Position.X, input.Position.Y) + inset
			local cellars = workspace:FindFirstChild("Cellars")
			if cellars and ClientState.selectedBase then
				local hit = screenRay(pos, mySlots())
				if hit and hit.Instance:IsA("BasePart") and not slotOccupied(hit.Instance) then
					hoveredSlot = hit.Instance
				end
			elseif cellars then
				local hit = screenRay(pos, { cellars })
				hoveredProduct = if hit then productFromPart(hit.Instance) else nil
			end
			onActivate()
		elseif input.KeyCode == Enum.KeyCode.Q then
			ClientState.select(nil)
		end
	end)
	ClientState.SelectionChanged:Connect(function()
		clearGhost()
	end)
end

return PlacementController
