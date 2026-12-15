--!strict
-- Traduce pe client textele 3D create de server (semne, etichete, prompturi)
-- care poarta tag-ul "Localized" si atribute Loc_<Proprietate> = {k, a}.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Locale = require(ReplicatedStorage:WaitForChild("Shared").Locale)

local LocalizeController = {}

local function apply(inst: Instance)
	for name, value in inst:GetAttributes() do
		if string.sub(name, 1, 4) == "Loc_" and type(value) == "string" then
			local ok, spec = pcall(function()
				return HttpService:JSONDecode(value)
			end)
			if ok and type(spec) == "table" and type(spec.k) == "string" then
				pcall(function()
					(inst :: any)[string.sub(name, 5)] = Locale.t(spec.k, spec.a)
				end)
			end
		end
	end
end

local function watch(inst: Instance)
	apply(inst)
	-- textele care se schimba pe parcurs (ex. usa incuiata / descuiata)
	inst.AttributeChanged:Connect(function(name: string)
		if string.sub(name, 1, 4) == "Loc_" then
			apply(inst)
		end
	end)
end

function LocalizeController.Start()
	CollectionService:GetInstanceAddedSignal("Localized"):Connect(watch)
	for _, inst in CollectionService:GetTagged("Localized") do
		watch(inst)
	end
end

return LocalizeController
