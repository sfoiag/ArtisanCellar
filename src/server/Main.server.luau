--!strict
-- Bootstrap server: Init() pe toate serviciile, apoi Start()
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

Remotes.setup()

local ORDER = {
	"DataService",
	"AtmosphereService",
	"CellarService",
	"AgingService",
	"EnvironmentService",
	"HarvestService",
	"CaravanService",
	"CellarSecurityService",
	"OnboardingService",
	"BoardService",
	"TradeService",
	"MonetizationService",
}

local servicesFolder = script.Parent:WaitForChild("Services")
local services: { { name: string, mod: any } } = {}
local seen: { [string]: boolean } = {}

local function add(name: string)
	local m = servicesFolder:FindFirstChild(name)
	if m and m:IsA("ModuleScript") and not seen[name] then
		seen[name] = true
		table.insert(services, { name = name, mod = (require :: any)(m) })
	end
end

for _, name in ORDER do
	add(name)
end
for _, child in servicesFolder:GetChildren() do
	add(child.Name)
end

for _, s in services do
	if s.mod.Init then
		s.mod.Init()
	end
end
for _, s in services do
	if s.mod.Start then
		task.spawn(s.mod.Start)
	end
end
print(`[ArtisanCellar] {#services} servicii pornite`)
