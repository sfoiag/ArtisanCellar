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
Remotes.event("ShopSync").OnClientEvent:Connect(function(stock)
	cmd:FireServer("scroll", (stock.PergamentSigilat or 0) > 0)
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
		local rest = c or {}
		Remotes.event(a):FireServer(b, table.unpack(rest, 1, rest.n or #rest)) -- n: argumente nil la mijloc
	elseif what == "chat" then
		game:GetService("TextChatService"):WaitForChild("TextChannels"):WaitForChild("RBXGeneral"):SendAsync(a)
	elseif what == "open" then
		require(player.PlayerScripts.Client.UI.Windows).open(a, b)
	elseif what == "select" then
		for _, m in workspace.Cellars:GetDescendants() do
			if m:IsA("Model") and m:GetAttribute("Uid") == a then
				require(player.PlayerScripts.Client.Controllers.ClientState).selectedProduct = m
			end
		end
	elseif what == "music" then
		local calmOn, danger, loaded = false, false, 0
		for _, s in game:GetService("SoundService"):GetChildren() do
			if string.sub(s.Name, 1, 6) == "Music_" then
				if s.IsLoaded and s.TimeLength > 60 then loaded += 1 end
				local on = s.IsPlaying and s.Volume > 0.2
				if s.Name == "Music_Roof Pursuit" then danger = on else calmOn = calmOn or on end
			end
		end
		cmd:FireServer("music", { calmOn, danger, loaded })
	elseif what == "duster" then
		local stop = os.clock() + 4
		while os.clock() < stop do
			local d = workspace:FindFirstChild("SootDuster")
			if d then
				local p = d:GetPivot()
				workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
				workspace.CurrentCamera.CFrame = CFrame.lookAt((p * CFrame.new(a)).Position, p.Position)
			end
			task.wait()
		end
	elseif what == "decorplace" then
		local P = require(player.PlayerScripts.Client.UI.DecorPlacer)
		if a then P.start(a, b) P.point(c) else P.stop() end
	elseif what == "caravan" then
		require(player.PlayerScripts.Client.UI.CaravanHUD).arrived()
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

-- un clic real pe fereastra de test nu trebuie sa influenteze rezultatele
local shield = Instance.new("ScreenGui")
shield.Name = "TestShield"
shield.IgnoreGuiInset = true
shield.ResetOnSpawn = false
shield.DisplayOrder = 1000
local catcher = Instance.new("TextButton")
catcher.Size = UDim2.fromScale(1, 1)
catcher.BackgroundTransparency = 1
catcher.Text = ""
catcher.Parent = shield
shield.Parent = player.PlayerGui
local State = require(player.PlayerScripts:WaitForChild("Client"):WaitForChild("Controllers"):WaitForChild("ClientState"))
game:GetService("RunService").RenderStepped:Connect(function()
	State.busy = not State.selectedProduct
end)
