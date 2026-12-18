--!strict
-- Bootstrap client: Init() pe toate controllerele, apoi Start()
local ReplicatedStorage = game:GetService("ReplicatedStorage")
ReplicatedStorage:WaitForChild("Shared")
ReplicatedStorage:WaitForChild("Remotes")

local ORDER = {
	"LoadingScreen",
	"ClientState",
	"LocalizeController",
	"SoundController",
	"MusicController",
	"CellarController",
	"AtmosphereController",
	"ShelfVisuals",
	"PlacementController",
	"MutationVisuals",
	"EnvironmentFX",
	"HarvestFX",
	"Layout",
	"HUD",
	"RankBarHUD",
	"Robux",
	"BoardReveal",
	"Windows",
	"CellarExtrasUI",
	"DevPanel",
	"RobuxUI",
	"CaravanHUD",
}

local root = script.Parent
local mods: { any } = {}
local seen: { [string]: boolean } = {}

local function add(folder: Instance?, name: string)
	if not folder then
		return
	end
	local m = folder:FindFirstChild(name)
	if m and m:IsA("ModuleScript") and not seen[name] then
		seen[name] = true
		table.insert(mods, (require :: any)(m))
	end
end

local controllers = root:FindFirstChild("Controllers")
local ui = root:FindFirstChild("UI")
for _, name in ORDER do
	add(controllers, name)
	add(ui, name)
end
for _, folder in { controllers, ui } do
	if folder then
		for _, c in folder:GetChildren() do
			add(folder, c.Name)
		end
	end
end

for _, m in mods do
	if m.Init then
		m.Init()
	end
end
for _, m in mods do
	if m.Start then
		task.spawn(m.Start)
	end
end
