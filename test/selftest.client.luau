--!nocheck
-- Partea de client a auto-testului: executa comenzile trimise de server ca un jucator real.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Slice = require(Shared.Modules.Slice)
local SliceConfig = require(Shared.Config.SliceConfig)
local cmd = RS:WaitForChild("TestCmd")
local player = Players.LocalPlayer
local aim = false

Remotes.event("SliceStart").OnClientEvent:Connect(function(uid, gs, size)
	local t0 = os.clock()
	cmd:FireServer("sliceStart", aim)
	if not aim then
		return
	end
	-- momentul din prima trecere in care acul e in mijlocul zonei aurii
	local t = (gs + size / 2) * SliceConfig.Duration / SliceConfig.Sweeps
	assert(Slice.inZone(Slice.position(t), gs, size))
	task.wait(SliceConfig.LeadIn + t - (os.clock() - t0))
	Remotes.event("SliceStop"):FireServer(uid, t)
end)
Remotes.event("GlobalAnnounce").OnClientEvent:Connect(function(key)
	cmd:FireServer("announce", key)
end)
cmd.OnClientEvent:Connect(function(what, a, b, c)
	if what == "walk" then
		local hum = player.Character:WaitForChild("Humanoid")
		hum:MoveTo(a)
	elseif what == "aim" then
		aim = a
	elseif what == "fire" then
		Remotes.event(a):FireServer(b, table.unpack(c or {}))
	elseif what == "open" then
		require(player.PlayerScripts.Client.UI.Windows).open(a)
	elseif what == "light" then
		cmd:FireServer("light", game.Lighting.Brightness)
	elseif what == "look" then
		local cam = workspace.CurrentCamera
		cam.CameraType = if a then Enum.CameraType.Scriptable else Enum.CameraType.Custom
		if a then
			cam.CFrame = a
		end
	end
end)
cmd:FireServer("ready")
