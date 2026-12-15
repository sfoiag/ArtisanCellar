--!strict
-- Muzica de fundal: playlist calm, cu trecere lina; in timpul unui jaf (hot sau pagubit)
-- intra piesa intensa, iar cea calma continua de unde a ramas.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MusicConfig = require(Shared.Config.MusicConfig)
local Remotes = require(Shared.Remotes)
local ClientState = require(script.Parent.ClientState)

local MusicController = {}

local calm: { Sound } = {}
local danger: Sound
local index = 1
local dangerUntil = 0
local muted = false

local function make(def: { name: string, id: string, volume: number }, looped: boolean): Sound
	local s = Instance.new("Sound")
	s.Name = "Music_" .. def.name
	s.SoundId = def.id
	s.Volume = 0
	s.Looped = looped
	s:SetAttribute("Max", def.volume)
	s.Parent = SoundService
	return s
end

local syncedCallback: (() -> ())? = nil

-- cand preferinta salvata a ajuns la client
function MusicController.onSynced(fn: () -> ())
	syncedCallback = fn
end

function MusicController.isMuted(): boolean
	return muted
end

function MusicController.toggle()
	muted = not muted
	Remotes.event("SetMusic"):FireServer(not muted)
end

local function approach(s: Sound, on: boolean, dt: number, seconds: number)
	local max = s:GetAttribute("Max") :: number
	local step = max * dt / seconds
	s.Volume = if on then math.min(max, s.Volume + step) else math.max(0, s.Volume - step)
	if on and not s.IsPlaying then
		s:Resume()
	elseif not on and s.Volume == 0 and s.IsPlaying then
		s:Pause()
	end
end

function MusicController.Init()
	for _, def in MusicConfig.Calm do
		table.insert(calm, make(def, false))
	end
	danger = make(MusicConfig.Danger, true)
	index = math.random(1, #calm)
	Remotes.event("HeistMusic").OnClientEvent:Connect(function(seconds: number)
		if os.clock() > dangerUntil then
			danger.TimePosition = 0
		end
		dangerUntil = os.clock() + seconds
	end)
end

function MusicController.Start()
	for i, s in calm do
		s.Ended:Connect(function()
			if i == index then
				index = index % #calm + 1
				calm[index].TimePosition = 0
			end
		end)
	end
	local synced = false
	RunService.Heartbeat:Connect(function(dt: number)
		local d = ClientState.data
		if not d then
			return
		end
		if not synced then
			synced = true
			muted = d.muzicaOprita
			if syncedCallback then
				syncedCallback()
			end
		end
		local tense = os.clock() < dangerUntil
		for i, s in calm do
			approach(s, i == index and not tense and not muted, dt, if tense then MusicConfig.FadeInDanger else MusicConfig.FadeSeconds)
		end
		approach(danger, tense and not muted, dt, if tense then MusicConfig.FadeInDanger else MusicConfig.FadeSeconds)
	end)
end

return MusicController
