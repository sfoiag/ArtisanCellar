--!strict
-- Asezarea pe ecran: telefon (atingere) sau PC. Ferestrele si HUD-ul se aranjeaza dupa `touch()`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Signal = require(ReplicatedStorage:WaitForChild("Shared").Modules.Signal)

local Layout = { Changed = Signal.new() :: Signal.Signal<boolean> }

function Layout.touch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- Ruleaza `place` acum si la fiecare schimbare intre atingere si tastatura
function Layout.bind(place: (boolean) -> ())
	place(Layout.touch())
	Layout.Changed:Connect(place)
end

function Layout.Init()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		Layout.Changed:Fire(Layout.touch())
	end)
end

return Layout
