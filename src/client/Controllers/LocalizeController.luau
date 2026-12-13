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

function LocalizeController.Start()
	for _, inst in CollectionService:GetTagged("Localized") do
		apply(inst)
	end
	CollectionService:GetInstanceAddedSignal("Localized"):Connect(apply)
end

return LocalizeController
