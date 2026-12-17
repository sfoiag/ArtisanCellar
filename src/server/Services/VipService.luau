--!strict
-- Ce se vede la un Patron VIP: covorul si felinarele de la intrare, lumina de pe piedestale si
-- scanteile aurii de la picioare. Detinerea pass-ului e verificata in MonetizationService.
local CellarBuilder = require(script.Parent.Parent.Cellar.CellarBuilder)
local PropsBuilder = require(script.Parent.Parent.Cellar.PropsBuilder)

local Services = script.Parent
local CellarService = require(Services.CellarService)
local RankService = require(Services.RankService)
local ShowcaseService = require(Services.ShowcaseService)

local VipService = {}

local function onCharacter(char: Model)
	local root = char:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if root and hum and not root:FindFirstChild("VipGlow") then
		local legs = if hum.RigType == Enum.HumanoidRigType.R6 then 2 else 0
		PropsBuilder.vipSteps(root, hum.HipHeight + legs + root.Size.Y / 2)
	end
end

-- Se apeleaza o singura data pe jucator
function VipService.activate(p: Player)
	RankService.refresh(p)
	p.CharacterAdded:Connect(onCharacter)
	if p.Character then
		task.spawn(onCharacter, p.Character)
	end
	while p.Parent and not CellarService.get(p) do
		task.wait(0.1)
	end
	local c = CellarService.get(p)
	if c then
		CellarBuilder.setVip(c.model)
		PropsBuilder.vipEntrance(c.model, c.origin)
		ShowcaseService.addSecond(p)
	end
end

return VipService
