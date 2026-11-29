--!strict
-- Rounds: intermission -> wave -> (boss every N waves) -> game over loop, and respawning.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Zombies = require(script.Parent:WaitForChild("Zombies"))

local Rounds = {}

-- Players who die mid-wave wait for the next intermission to respawn
Players.CharacterAutoLoads = false

-- Night atmosphere
Lighting.ClockTime = 19
Lighting.FogColor = Color3.fromRGB(25, 30, 25)
Lighting.FogStart = 40
Lighting.FogEnd = 260

workspace:SetAttribute("State", "Waiting")
workspace:SetAttribute("Wave", 0)
workspace:SetAttribute("Timer", 0)
workspace:SetAttribute("ZombiesLeft", 0)
workspace:SetAttribute("BestWave", 0)
workspace:SetAttribute("BossHealth", 0)
workspace:SetAttribute("BossMaxHealth", 0)

local function countAlivePlayers(): number
	local n = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if PlayerData.getAliveHumanoid(p) then
			n += 1
		end
	end
	return n
end

local function respawnDeadPlayers()
	for _, p in ipairs(Players:GetPlayers()) do
		if not PlayerData.getAliveHumanoid(p) then
			task.spawn(function()
				p:LoadCharacter()
			end)
		end
	end
end

local function runWave(wave: number): boolean
	workspace:SetAttribute("Wave", wave)
	workspace:SetAttribute("State", "Wave")

	local isBoss = Config.isBossWave(wave)
	local total = Config.BASE_ZOMBIES + (wave - 1) * Config.ZOMBIES_PER_WAVE
	if isBoss then
		Zombies.spawn(wave, true)
	end
	local spawned = 0

	while true do
		if countAlivePlayers() == 0 then
			return false
		end
		local alive = Zombies.countAlive()
		if spawned < total and alive < Config.MAX_ALIVE then
			Zombies.spawn(wave, false)
			spawned += 1
			alive += 1
		end
		workspace:SetAttribute("ZombiesLeft", (total - spawned) + alive)
		if spawned >= total and alive == 0 then
			return true
		end
		task.wait(Config.SPAWN_INTERVAL)
	end
end

function Rounds.init()
	local function onPlayerAdded(player: Player)
		-- small delay so every system has hooked CharacterAdded first
		task.delay(0.5, function()
			if player.Parent == Players and workspace:GetAttribute("State") ~= "Wave" and not player.Character then
				player:LoadCharacter()
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end
end

function Rounds.start()
	local wave = 0
	while true do
		while #Players:GetPlayers() == 0 do
			task.wait(1)
		end

		workspace:SetAttribute("State", "Intermission")
		for t = Config.INTERMISSION, 1, -1 do
			workspace:SetAttribute("Timer", t)
			respawnDeadPlayers()
			task.wait(1)
		end

		wave += 1
		local survived = runWave(wave)

		if survived then
			for _, p in ipairs(Players:GetPlayers()) do
				PlayerData.addPoints(p, Config.WAVE_BONUS * wave)
			end
		else
			local best = (workspace:GetAttribute("BestWave") or 0) :: number
			if wave - 1 > best then
				workspace:SetAttribute("BestWave", wave - 1)
			end
			workspace:SetAttribute("State", "GameOver")
			task.wait(6)
			Zombies.clear()
			for _, p in ipairs(Players:GetPlayers()) do
				PlayerData.reset(p)
				-- strip weapons bought this run; they get a fresh pistol on respawn
				if p.Character then
					p.Character:Destroy()
				end
			end
			wave = 0
			workspace:SetAttribute("Wave", 0)
		end
	end
end

return Rounds
