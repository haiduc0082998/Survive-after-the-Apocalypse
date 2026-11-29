--!strict
-- DayNight: the main loop. Day (gather, feed the fire) -> Night (creatures attack, stay in the light)
-- -> dawn burns every creature and revives fallen players. Survive NIGHTS_TO_WIN nights to win;
-- if everyone falls it's game over and the forest starts again.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local World = require(script.Parent:WaitForChild("World"))
local Zombies = require(script.Parent:WaitForChild("Zombies"))

local DayNight = {}

-- Fallen players wait for dawn to come back
Players.CharacterAutoLoads = false

for name, value in pairs({
	State = "Waiting",
	Day = 0,
	Timer = 0,
	Creatures = 0,
	BestNight = 0,
	BossHealth = 0,
	BossMaxHealth = 0,
}) do
	workspace:SetAttribute(name, value)
end

local TICK = 0.5

local function setDayLighting(progress: number)
	Lighting.ClockTime = 7 + progress * 11 -- 7:00 -> 18:00
	Lighting.Brightness = 2
	Lighting.OutdoorAmbient = Color3.fromRGB(128, 128, 128)
	Lighting.FogColor = Color3.fromRGB(150, 170, 160)
	Lighting.FogStart = 60
	Lighting.FogEnd = 450
end

local function setNightLighting(progress: number)
	Lighting.ClockTime = (18.5 + progress * 11) % 24 -- 18:30 -> 05:30
	Lighting.Brightness = 0.6
	Lighting.OutdoorAmbient = Color3.fromRGB(35, 35, 55)
	Lighting.FogColor = Color3.fromRGB(10, 12, 20)
	Lighting.FogStart = 20
	Lighting.FogEnd = 160
end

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

-- Returns false if everyone fell
local function runDay(day: number): boolean
	workspace:SetAttribute("Day", day)
	workspace:SetAttribute("State", "Day")
	workspace:SetAttribute("Creatures", 0)
	respawnDeadPlayers()
	task.wait(1) -- let characters load before checking

	local elapsed = 0
	while elapsed < Config.DAY_LENGTH do
		setDayLighting(elapsed / Config.DAY_LENGTH)
		workspace:SetAttribute("Timer", math.ceil(Config.DAY_LENGTH - elapsed))
		World.tickFire(TICK, false)
		if countAlivePlayers() == 0 and #Players:GetPlayers() > 0 then
			return false
		end
		task.wait(TICK)
		elapsed += TICK
	end
	return true
end

local function runNight(night: number): boolean
	workspace:SetAttribute("State", "Night")

	local total = Config.NIGHT_BASE_CREATURES + (night - 1) * Config.CREATURES_PER_NIGHT
	local spawnEvery = (Config.NIGHT_LENGTH * Config.SPAWN_WINDOW) / total
	local spawned = 0
	local nextSpawn = 2
	local bossSpawned = not Config.isBossNight(night)

	local elapsed = 0
	while elapsed < Config.NIGHT_LENGTH do
		setNightLighting(elapsed / Config.NIGHT_LENGTH)
		workspace:SetAttribute("Timer", math.ceil(Config.NIGHT_LENGTH - elapsed))
		World.tickFire(TICK, true)

		if not bossSpawned and elapsed >= Config.NIGHT_LENGTH * 0.25 then
			Zombies.spawn(night, true)
			bossSpawned = true
		end
		if spawned < total and elapsed >= nextSpawn and Zombies.countAlive() < Config.MAX_ALIVE then
			Zombies.spawn(night, false)
			spawned += 1
			nextSpawn += spawnEvery
		end
		workspace:SetAttribute("Creatures", Zombies.countAlive())

		if countAlivePlayers() == 0 then
			return false
		end
		task.wait(TICK)
		elapsed += TICK
	end

	-- Dawn
	Zombies.burnAll()
	local best = (workspace:GetAttribute("BestNight") or 0) :: number
	if night > best then
		workspace:SetAttribute("BestNight", night)
	end
	return true
end

local function resetWorld(state: string)
	workspace:SetAttribute("State", state)
	task.wait(if state == "Victory" then 12 else 7)
	Zombies.clear()
	World.reset()
	for _, p in ipairs(Players:GetPlayers()) do
		PlayerData.reset(p)
		if p.Character then
			p.Character:Destroy() -- respawn with only a basic axe
		end
	end
end

function DayNight.init()
	local function onPlayerAdded(player: Player)
		-- small delay so every system has hooked CharacterAdded first
		task.delay(0.5, function()
			if player.Parent == Players and workspace:GetAttribute("State") ~= "Night" and not player.Character then
				player:LoadCharacter()
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end
end

function DayNight.start()
	setDayLighting(0)
	while true do
		while #Players:GetPlayers() == 0 do
			task.wait(1)
		end

		local day = 1
		while true do
			if not runDay(day) or not runNight(day) then
				resetWorld("GameOver")
				break
			end
			if day >= Config.NIGHTS_TO_WIN then
				resetWorld("Victory")
				break
			end
			day += 1
		end
	end
end

return DayNight
