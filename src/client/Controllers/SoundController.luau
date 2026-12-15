--!strict
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundsConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.SoundsConfig)

local SoundController = {}
local cache: { [string]: Sound } = {}

local function get(name: string): Sound?
	local def = SoundsConfig[name]
	if not def then
		return nil
	end
	local s = cache[name]
	if not s then
		local snd = Instance.new("Sound")
		snd.Name = "SFX_" .. name
		snd.SoundId = def.id
		snd.Volume = def.volume
		snd.Parent = SoundService
		cache[name] = snd
		s = snd
	end
	return s
end

-- Reda un sunet 2D cu o usoara variatie organica de pitch
function SoundController.play(name: string, pitchMul: number?)
	local base = get(name)
	local def = SoundsConfig[name]
	if not base or not def then
		return
	end
	local s = base:Clone()
	s.PlaybackSpeed = def.pitch * (pitchMul or 1) * (0.92 + math.random() * 0.16)
	s.Parent = SoundService
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
	task.delay(5, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

-- Sunet 3D la o pozitie
function SoundController.playAt(name: string, position: Vector3, pitchMul: number?)
	local def = SoundsConfig[name]
	if not def then
		return
	end
	local att = Instance.new("Attachment")
	att.WorldPosition = position
	att.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundId = def.id
	s.Volume = def.volume * 1.4
	s.PlaybackSpeed = def.pitch * (pitchMul or 1) * (0.92 + math.random() * 0.16)
	s.RollOffMaxDistance = 80
	s.Parent = att
	s:Play()
	task.delay(4, function()
		att:Destroy()
	end)
end

return SoundController
